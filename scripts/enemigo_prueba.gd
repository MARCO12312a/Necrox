extends CharacterBody2D

enum State { NORMAL, TELEGRAPH, ATTACKING, STUNNED }

@export var velocidad: float = 150.0

@export_group("Ataque")
@export var attack_range: float = 48.0
@export var keep_distance: float= 36
@export var back_off_speed_ratio: float=0.5
@export var attack_arc_degrees: float = 120.0
@export var telegraph_duration: float = 0.4
@export var attack_recovery: float = 0.25
@export var attack_cooldown: float = 1.0
@export var damage_amount: int = 1
@export var knockback_force: float = 300.0
@export_flags_2d_physics var attack_mask: int = 0
@export var drops: Array[LootDrop] = []
@export_group("Golpes recibidos")
@export var knockback_friction: float = 800.0
@export var min_hitstun: float = 0.1

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurtbox: Hurtbox = $HurtBox
@onready var health: Health = $Health

var player: Node2D = null
var current_state: State = State.NORMAL
var state_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var flash_material: ShaderMaterial
var telegraph_tween: Tween = null


func _ready() -> void:
	player = get_tree().get_first_node_in_group("player") as Node2D
	health.died.connect(die)
	health.health_changed.connect(_on_health_changed)
	hurtbox.hit_received.connect(_on_hit_received)
	$HealthBar.max_value = health.max_health
	$HealthBar.value = health.current_health
	flash_material = ShaderMaterial.new()
	flash_material.shader = preload("res://scripts/flash.gdshader")
	sprite.material = flash_material


func _physics_process(delta: float) -> void:
	if player == null:
		return
	attack_cooldown_timer = maxf(attack_cooldown_timer - delta, 0.0)
	match current_state:
		State.NORMAL:
			_state_normal()
		State.TELEGRAPH:
			_state_telegraph(delta)
		State.ATTACKING:
			_state_attacking(delta)
		State.STUNNED:
			_state_stunned(delta)
	velocity += $PersonalSpace.get_separation_velocity()
	move_and_slide()


func die() -> void:
	for drop in drops:
		if drop == null or drop.item == null:
			continue
		var amount := drop.roll_amount()
		if amount > 0:
			ItemDrop.spawn(get_tree().current_scene, drop.item, amount, global_position)
	queue_free()


func _state_normal() -> void:
	var to_player := player.global_position - global_position
	var distance:= to_player.length()
	if distance<= attack_range and attack_cooldown_timer<=0:
		_start_telegraph()
		return
	var dir:= to_player/distance if distance> 0.001 else Vector2.RIGHT
	if distance>keep_distance:
		velocity=dir*velocidad
	elif distance < keep_distance*0.75:
		velocity= -dir*velocidad*back_off_speed_ratio
	else:
		velocity=Vector2.ZERO



func _start_telegraph() -> void:
	current_state = State.TELEGRAPH
	state_timer = telegraph_duration
	velocity = Vector2.ZERO
	telegraph_tween = create_tween().set_loops()
	telegraph_tween.tween_property(sprite, "modulate", Color(0.4, 0.4, 0.4), 0.1)
	telegraph_tween.tween_property(sprite, "modulate", Color.WHITE, 0.1)


func _state_telegraph(delta: float) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if state_timer <= 0.0:
		_cancel_telegraph()
		_strike()


func _strike() -> void:
	current_state = State.ATTACKING
	state_timer = attack_recovery
	attack_cooldown_timer = attack_cooldown
	var dir := (player.global_position - global_position).normalized()
	for target in AttackQuery.hurtboxes_in_arc(get_world_2d(), global_position, dir, attack_range, attack_arc_degrees, attack_mask):
		var hit := HitInfo.new()
		hit.damage = damage_amount
		hit.knockback_force = knockback_force
		hit.direction = (target.global_position - global_position).normalized()
		hit.source = self
		target.receive_hit(hit)


func _state_attacking(delta: float) -> void:
	velocity = Vector2.ZERO
	state_timer -= delta
	if state_timer <= 0.0:
		current_state = State.NORMAL


func _state_stunned(delta: float) -> void:
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
	velocity = knockback_velocity
	state_timer -= delta
	if state_timer <= 0.0:
		current_state = State.NORMAL


func _on_hit_received(hit: HitInfo) -> void:
	_cancel_telegraph()
	var previous_stun := state_timer if current_state == State.STUNNED else 0.0
	current_state = State.STUNNED
	state_timer = maxf(previous_stun, maxf(hit.stun_duration, min_hitstun))
	knockback_velocity = hit.direction * hit.knockback_force
	spawn_hit_particles(hit.direction)


func _cancel_telegraph() -> void:
	if telegraph_tween != null:
		telegraph_tween.kill()
		telegraph_tween = null
	sprite.modulate = Color.WHITE


func spawn_hit_particles(direction: Vector2) -> void:
	var particles = preload("res://scenes/HitParticles.tscn").instantiate()
	get_tree().current_scene.add_child(particles)
	particles.global_position = global_position
	particles.configure(direction, 30, 15, 1200, 1400, 0.3, 500, 600)
	particles.play()


func _on_health_changed(new_health: int) -> void:
	$HealthBar.value = new_health
	flash_white()


func flash_white() -> void:
	flash_material.set_shader_parameter("flash_amount", 1.0)
	var flash_tween := create_tween()
	flash_tween.tween_method(func(value: float): flash_material.set_shader_parameter("flash_amount", value), 1.0, 0.0, 0.15)