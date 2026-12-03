class_name EnemyBase
extends CharacterBody2D

enum Mode { MOVE, TELEGRAPH, ACTION, RECOVER, STUNNED, DODGE }

@export var velocidad: float = 150.0
@export var drops: Array[LootDrop] = []
@export var hit_particles_scene: PackedScene

@export_group("Equipo")
@export var surround_radius: float = 110.0
@export var engage_distance: float = 170.0
@export var can_intercept: bool = true
@export var intercept_priority: float = 1.0

@export_group("Movimiento")
@export var acceleration: float = 1400.0
@export var separation_radius: float = 115.0
@export var separation_strength: float = 340.0
@export var path_update_distance: float = 12.0
@export_flags_2d_physics var sight_mask: int = 1

@export_group("Recorrido")
@export var catch_up_distance: float = 1400.0
@export var catch_up_multiplier: float = 2.4

@export_group("Peligros")
@export var hazard_avoid_strength: float = 700.0

@export_group("Atascos")
@export var stuck_check_time: float = 0.45
@export var stuck_min_progress: float = 22.0
@export var unstuck_time: float = 0.45
@export var prop_bash_interval: float = 0.45
@export var prop_bash_damage: int = 1

@export_group("Esquivar")
@export var dodge_chance: float = 0.3
@export var dodge_cooldown: float = 1.5
@export var dodge_speed: float = 420.0
@export var dodge_duration: float = 0.18
@export var dodge_iframes: float = 0.15
@export var dodges_melee: bool = true
@export var dodges_projectiles: bool = true

@export_group("Golpes recibidos")
@export var knockback_friction: float = 800.0
@export var min_hitstun: float = 0.1
@export var super_armor_while_attacking: bool = false

@export_group("Animaciones")
@export var anim_idle: StringName = &"idle"
@export var anim_walk: StringName = &"walk"
@export var anim_hurt: StringName = &"hurt"
@export var anim_death: StringName = &"death"
@export var anim_corpse: StringName = &"corpse"
@export var anim_corpse_fade: StringName = &"corpse_fade"
@export var up_suffix: String = "_up"
@export var walk_threshold: float = 30.0
@export var scale_walk_speed: bool = true
@export var hurt_flash_time: float = 0.12
@export var telegraph_flash: bool = true
@export var corpse_time: float = 4.0
@export var corpse_z_index: int = -1

@export_group("Efectos")
@export var bleeds: bool = true
@export var blood_scale: float = 1.0
@export var gib_on_death: bool = true
@export var hit_sound: StringName = &"GolpeCarne"
@export var telegraph_light: bool = true
@export var telegraph_light_color: Color = Color(1.0, 0.12, 0.08)
@export var telegraph_light_energy: float = 1.3
@export var telegraph_light_radius: float = 260.0

@export_group("Muerte")
@export var kill_hitstop: float = 0.05
@export var kill_trauma: float = 0.25
@export var fling_on_heavy_kill: bool = true
@export var hit_credit_interval_ms: int = 250
@export var fling_speed: float = 2600.0
@export var fling_max_time: float = 0.6
@export var explosion_delay: float = 0.45
@export var explosion_radius: float = 280.0
@export var explosion_damage: int = 1
@export var explosion_enemy_damage: int = 5
@export var explosion_knockback: float = 700.0
@export_flags_2d_physics var explosion_mask: int = 24

@export_group("Revivir")
@export var can_revive: bool = false
@export var revive_base_chance: float = 0.04
@export var revive_chance_per_wave: float = 0.025
@export var revive_max_chance: float = 0.4
@export var revive_delay: float = 1.0
@export var revive_window: float = 2.4
@export var revive_crawl_speed: float = 45.0
@export var revive_health_multiplier: float = 1.75
@export var revive_speed_multiplier: float = 1.35
@export var revive_tint: Color = Color(1.0, 0.55, 0.55)
@export var revive_scale: float = 1.1

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hurtbox: Hurtbox = $HurtBox
@onready var health: Health = $Health
@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavigationAgent2D")
@onready var health_bar: Range = get_node_or_null("HealthBar")

var player: Node2D = null
var mode: Mode = Mode.MOVE
var mode_timer: float = 0.0
var attack_cooldown_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var flash_material: ShaderMaterial = null
var telegraph_tween: Tween = null
var _dodge_cooldown_timer: float = 0.0
var _dodge_direction: Vector2 = Vector2.ZERO
var _last_nav_target: Vector2 = Vector2.INF
var is_dead: bool = false
var _hurt_timer: float = 0.0
var _facing_up: bool = false
var _telegraph_light: PointLight2D = null
var _light_tween: Tween = null
var _last_hit_direction: Vector2 = Vector2.DOWN
var _last_hit_strength: float = 1.0
var _last_hit_heavy: bool = false
var _flinging: bool = false
var _last_hit_credit: int = -100000
var _fling_timer: float = 0.0
var _revive_state: int = 0
var _revive_time: float = 0.0
var _revive_pulse: float = 0.0
var _has_revived: bool = false
var _revive_body_layer: int = 0
var _revive_hurtbox_layer: int = 0
var _base_z: int = 0
var _sprite_rest: Vector2 = Vector2.ZERO
var _stuck_timer: float = 0.0
var _stuck_origin: Vector2 = Vector2.INF
var _stuck_want: float = 0.0
var _unstuck_timer: float = 0.0
var _unstuck_dir: Vector2 = Vector2.ZERO
var _bash_timer: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	player = get_tree().get_first_node_in_group("player") as Node2D
	health.died.connect(die)
	health.health_changed.connect(_on_health_changed)
	hurtbox.hit_received.connect(_on_hit_received)
	hurtbox.hit_incoming.connect(_on_hit_incoming)
	if health_bar != null:
		health_bar.max_value = health.max_health
		health_bar.value = health.current_health
	flash_material = ShaderMaterial.new()
	flash_material.shader = preload("res://scripts/flash.gdshader")
	sprite.material = flash_material
	_create_telegraph_light()
	_base_z = z_index
	EnemyDirector.register(self)


func _create_telegraph_light() -> void:
	if not telegraph_light:
		return
	_telegraph_light = PointLight2D.new()
	_telegraph_light.name = "TelegraphLight"
	_telegraph_light.texture = Fx.soft_light_texture()
	_telegraph_light.texture_scale = telegraph_light_radius * 2.0 / 256.0
	_telegraph_light.color = telegraph_light_color
	_telegraph_light.energy = 0.0
	_telegraph_light.enabled = false
	var shape := hurtbox.get_node_or_null("CollisionShape2D") as Node2D
	_telegraph_light.position = hurtbox.position + (shape.position if shape != null else Vector2.ZERO)
	add_child(_telegraph_light)


func _show_telegraph_light(on: bool) -> void:
	if _telegraph_light == null:
		return
	if _light_tween != null:
		_light_tween.kill()
		_light_tween = null
	if not on:
		_telegraph_light.enabled = false
		return
	_telegraph_light.enabled = true
	_telegraph_light.energy = 0.0
	_light_tween = create_tween().set_loops()
	_light_tween.tween_property(_telegraph_light, "energy", telegraph_light_energy, 0.08)
	_light_tween.tween_property(_telegraph_light, "energy", telegraph_light_energy * 0.45, 0.12)


func _exit_tree() -> void:
	EnemyDirector.unregister(self)


func _physics_process(delta: float) -> void:
	if _flinging:
		_process_fling(delta)
		return
	if is_dead:
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
		velocity = knockback_velocity
		if _revive_state == 1:
			_process_revive_twitch(delta)
		move_and_slide()
		return
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D
		if player == null:
			return
	attack_cooldown_timer = maxf(attack_cooldown_timer - delta, 0.0)
	_dodge_cooldown_timer = maxf(_dodge_cooldown_timer - delta, 0.0)
	match mode:
		Mode.STUNNED:
			_process_stun(delta)
		Mode.DODGE:
			_process_dodge(delta)
		_:
			_think(delta)
	if mode == Mode.MOVE:
		velocity += _separation_push()
		velocity += _hazard_push()
		if _unstuck_timer > 0.0:
			_unstuck_timer -= delta
			velocity = _unstuck_dir * maxf(velocidad, 120.0)
	var wanted := velocity.length()
	move_and_slide()
	_check_props(delta)
	_check_stuck(delta, wanted)
	_update_animation()


func _hazard_push() -> Vector2:
	var push := Vector2.ZERO
	for hazard in get_tree().get_nodes_in_group("peligros"):
		if hazard.has_method("hazard_push"):
			push += hazard.hazard_push(global_position + (Fx.feet_position(self) - global_position))
	return push * hazard_avoid_strength


func _check_props(delta: float) -> void:
	_bash_timer = maxf(_bash_timer - delta, 0.0)
	if _bash_timer > 0.0 or prop_bash_damage <= 0:
		return
	for i in get_slide_collision_count():
		var collider := get_slide_collision(i).get_collider() as Node
		if collider == null or not collider.is_in_group("destructibles"):
			continue
		var box := collider.get_node_or_null("HurtBox") as Hurtbox
		if box == null:
			continue
		var hit := HitInfo.new()
		hit.damage = prop_bash_damage
		hit.direction = ((collider as Node2D).global_position - global_position).normalized()
		hit.source = self
		box.receive_hit(hit)
		_bash_timer = prop_bash_interval
		squash_bash()
		return


func squash_bash() -> void:
	var tween := create_tween()
	var base := sprite.scale
	tween.tween_property(sprite, "scale", base * Vector2(1.15, 0.88), 0.06)
	tween.tween_property(sprite, "scale", base, 0.1)


func _check_stuck(delta: float, wanted: float) -> void:
	if mode != Mode.MOVE or wanted < 60.0:
		_stuck_timer = 0.0
		_stuck_origin = Vector2.INF
		return
	if _stuck_origin == Vector2.INF:
		_stuck_origin = global_position
		_stuck_timer = 0.0
		return
	_stuck_timer += delta
	if _stuck_timer < stuck_check_time:
		return
	var moved := global_position.distance_to(_stuck_origin)
	_stuck_origin = global_position
	_stuck_timer = 0.0
	if moved >= stuck_min_progress:
		return
	_last_nav_target = Vector2.INF
	var forward := velocity.normalized() if velocity.length_squared() > 1.0 else direction_to_player()
	var side := forward.orthogonal()
	if randf() < 0.5:
		side = -side
	if test_move(global_transform, side * 60.0):
		side = -side
		if test_move(global_transform, side * 60.0):
			side = -forward
	_unstuck_dir = side
	_unstuck_timer = unstuck_time


func _think(_delta: float) -> void:
	pass


func _update_animation() -> void:
	if _hurt_timer > 0.0 and has_anim(anim_hurt):
		play_anim(anim_hurt)
		return
	if mode == Mode.TELEGRAPH or mode == Mode.ACTION or mode == Mode.RECOVER:
		return
	var speed := velocity.length()
	var moving := speed > walk_threshold and mode != Mode.STUNNED
	var look := velocity if moving else (player.global_position - global_position if player != null else Vector2.DOWN)
	_facing_up = look.y < -absf(look.x) * 0.5
	if moving and has_anim(anim_walk):
		play_anim(anim_walk, _facing_up)
		if scale_walk_speed and velocidad > 0.0:
			sprite.speed_scale = clampf(speed / velocidad, 0.6, 1.6)
	else:
		play_anim(anim_idle, _facing_up)


func has_anim(animation_name: StringName) -> bool:
	return animation_name != &"" and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(animation_name)


func play_anim(animation_name: StringName, facing_up: bool = false, speed: float = 1.0) -> bool:
	var chosen := animation_name
	if facing_up and up_suffix != "" and has_anim(StringName(String(animation_name) + up_suffix)):
		chosen = StringName(String(animation_name) + up_suffix)
	if not has_anim(chosen):
		return false
	if sprite.animation != chosen or not sprite.is_playing():
		sprite.play(chosen)
	sprite.speed_scale = speed
	return true


func restart_anim(animation_name: StringName, duration: float = 0.0) -> bool:
	if not has_anim(animation_name):
		return false
	sprite.play(animation_name)
	sprite.frame = 0
	sprite.frame_progress = 0.0
	var length := anim_length(animation_name)
	sprite.speed_scale = length / duration if duration > 0.0 and length > 0.0 else 1.0
	return true


func anim_length(animation_name: StringName) -> float:
	if not has_anim(animation_name):
		return 0.0
	var frames := sprite.sprite_frames
	var fps := frames.get_animation_speed(animation_name)
	var units := 0.0
	for i in frames.get_frame_count(animation_name):
		units += frames.get_frame_duration(animation_name, i)
	if fps <= 0.0:
		return 0.0
	return units / fps


func _on_interrupted() -> void:
	pass


func is_attacking() -> bool:
	return mode == Mode.TELEGRAPH or mode == Mode.ACTION


func has_token() -> bool:
	return EnemyDirector.has_attack_token(self)


func request_token() -> bool:
	return EnemyDirector.request_attack_token(self)


func release_token() -> void:
	EnemyDirector.release_attack_token(self)


func distance_to_player() -> float:
	return global_position.distance_to(player.global_position)


func direction_to_player() -> Vector2:
	var to_player := player.global_position - global_position
	return to_player.normalized() if to_player.length_squared() > 0.0001 else Vector2.RIGHT


func get_team_move_target() -> Vector2:
	if EnemyDirector.is_interceptor(self):
		return EnemyDirector.get_intercept_point(self)
	return EnemyDirector.get_surround_point(self)


func steer_towards(point: Vector2, speed: float, delta: float, arrive_distance: float = 6.0) -> void:
	var next := _next_path_point(point)
	var to_next := next - global_position
	var desired := Vector2.ZERO
	if global_position.distance_to(point) > arrive_distance and to_next.length() > 0.5:
		desired = to_next.normalized() * speed * travel_multiplier()
	velocity = velocity.move_toward(desired, acceleration * delta)


func travel_multiplier() -> float:
	if player == null or not is_instance_valid(player):
		return 1.0
	if global_position.distance_to(player.global_position) < catch_up_distance:
		return 1.0
	var screen := get_viewport().get_canvas_transform() * global_position
	if get_viewport().get_visible_rect().grow(100.0).has_point(screen):
		return 1.0
	return catch_up_multiplier


func steer_direction(direction: Vector2, speed: float, delta: float) -> void:
	velocity = velocity.move_toward(direction.normalized() * speed, acceleration * delta)


func stop_moving(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, acceleration * delta)


func has_line_of_sight(target: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, target, sight_mask, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _next_path_point(point: Vector2) -> Vector2:
	if nav_agent == null or not EnemyDirector.has_navigation(get_world_2d()):
		return point
	if _last_nav_target.distance_to(point) > path_update_distance:
		nav_agent.target_position = point
		_last_nav_target = point
	if nav_agent.is_navigation_finished():
		return point
	return nav_agent.get_next_path_position()


func _separation_push() -> Vector2:
	var push := Vector2.ZERO
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not other is Node2D:
			continue
		var away: Vector2 = global_position - other.global_position
		var distance := away.length()
		if distance < 0.01:
			away = Vector2.RIGHT.rotated(randf() * TAU)
			distance = 0.01
		if distance < separation_radius:
			push += away / distance * (1.0 - distance / separation_radius)
	return push * separation_strength


func on_threat(threat_direction: Vector2, from_projectile: bool) -> bool:
	if from_projectile and not dodges_projectiles:
		return false
	if not from_projectile and not dodges_melee:
		return false
	if mode != Mode.MOVE and mode != Mode.RECOVER:
		return false
	if _dodge_cooldown_timer > 0.0 or randf() >= dodge_chance:
		return false
	var distance := dodge_speed * dodge_duration
	var side := threat_direction.orthogonal()
	if randf() < 0.5:
		side = -side
	var away := Vector2.ZERO if from_projectile else threat_direction * 0.5
	var direction := (side + away).normalized()
	if test_move(global_transform, direction * distance):
		direction = (-side + away).normalized()
		if test_move(global_transform, direction * distance):
			direction = threat_direction if not from_projectile else -side
	_dodge_direction = direction
	mode = Mode.DODGE
	mode_timer = dodge_duration
	_dodge_cooldown_timer = dodge_cooldown
	if dodge_iframes > 0.0:
		hurtbox.grant_invincibility(dodge_iframes)
	return true


func _process_dodge(delta: float) -> void:
	velocity = _dodge_direction * dodge_speed
	mode_timer -= delta
	if mode_timer <= 0.0:
		mode = Mode.MOVE


func _process_stun(delta: float) -> void:
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
	velocity = knockback_velocity
	mode_timer -= delta
	if mode_timer <= 0.0:
		mode = Mode.MOVE


func _on_hit_incoming(hit: HitInfo) -> void:
	_last_hit_direction = hit.direction if hit.direction != Vector2.ZERO else Vector2.DOWN
	_last_hit_strength = Fx.hit_strength(hit)
	_last_hit_heavy = hit.heavy
	var from_player := hit.source != null and is_instance_valid(hit.source) and hit.source.is_in_group("player")
	if from_player and Run.instakill:
		hit.damage = maxi(hit.damage, health.current_health + 9999)
	if from_player and not is_dead and Time.get_ticks_msec() - _last_hit_credit >= hit_credit_interval_ms:
		_last_hit_credit = Time.get_ticks_msec()
		Run.register_hit(Fx.body_center(self))


func _on_hit_received(hit: HitInfo) -> void:
	if _revive_state == 1:
		_cancel_revive()
		return
	Sfx.play(hit_sound, global_position)
	if bleeds:
		Fx.blood_spray(Fx.body_center(self), Fx.feet_position(self).y, _last_hit_direction, _last_hit_strength * blood_scale)
	spawn_hit_particles(hit.direction)
	_hurt_timer = hurt_flash_time
	if super_armor_while_attacking and is_attacking():
		return
	cancel_telegraph()
	release_token()
	_on_interrupted()
	var previous_stun := mode_timer if mode == Mode.STUNNED else 0.0
	mode = Mode.STUNNED
	mode_timer = maxf(previous_stun, maxf(hit.stun_duration, min_hitstun))
	knockback_velocity = hit.direction * hit.knockback_force


func start_telegraph(duration: float) -> void:
	mode = Mode.TELEGRAPH
	mode_timer = duration
	cancel_telegraph()
	_show_telegraph_light(true)
	if not telegraph_flash:
		return
	telegraph_tween = create_tween().set_loops()
	telegraph_tween.tween_property(sprite, "modulate", Color(0.4, 0.4, 0.4), 0.1)
	telegraph_tween.tween_property(sprite, "modulate", Color.WHITE, 0.1)


func cancel_telegraph() -> void:
	if telegraph_tween != null:
		telegraph_tween.kill()
		telegraph_tween = null
	_show_telegraph_light(false)
	sprite.modulate = Color.WHITE


func die() -> void:
	if is_dead:
		return
	is_dead = true
	cancel_telegraph()
	release_token()
	EnemyDirector.unregister(self)
	if is_in_group("enemies"):
		remove_from_group("enemies")
	_revive_body_layer = collision_layer
	_revive_hurtbox_layer = hurtbox.collision_layer
	collision_layer = 0
	hurtbox.set_deferred("collision_layer", 0)
	if health_bar != null:
		health_bar.visible = false
	Run.register_kill(self, _last_hit_heavy)
	if has_meta("explode_on_death"):
		Fx.blood_bag(Fx.body_center(self), Fx.feet_position(self).y, explosion_delay, explosion_radius, explosion_damage, explosion_knockback, explosion_mask, explosion_enemy_damage)
	HitStop.trigger(kill_hitstop, 0.05)
	CameraShake.add_trauma(kill_trauma)
	_death_flash()
	if fling_on_heavy_kill and _last_hit_heavy:
		_start_fling()
	elif gib_on_death:
		Fx.gibs(Fx.body_center(self), Fx.feet_position(self).y, _last_hit_direction, _last_hit_strength * blood_scale)
	for drop in drops:
		if drop == null or drop.item == null:
			continue
		var amount := drop.roll_amount()
		if amount > 0:
			ItemDrop.spawn(get_tree().current_scene, drop.item, amount, global_position)
	if _flinging:
		return
	if not has_anim(anim_death):
		_die_without_animation()
		return
	if _rolls_revive():
		_play_revive_sequence()
		return
	_play_death_sequence()


func _death_flash() -> void:
	if flash_material == null:
		return
	flash_material.set_shader_parameter("flash_color", Color.WHITE)
	flash_material.set_shader_parameter("flash_amount", 1.0)
	var tween := create_tween()
	tween.tween_interval(0.06)
	tween.tween_method(func(value: float): flash_material.set_shader_parameter("flash_amount", value), 1.0, 0.0, 0.2)


func _start_fling() -> void:
	_flinging = true
	_fling_timer = fling_max_time
	knockback_velocity = _last_hit_direction * fling_speed
	z_index = 5


func _process_fling(delta: float) -> void:
	_fling_timer -= delta
	velocity = knockback_velocity
	sprite.rotation += signf(_last_hit_direction.x if _last_hit_direction.x != 0.0 else 1.0) * 18.0 * delta
	move_and_slide()
	if get_slide_collision_count() > 0 or _fling_timer <= 0.0:
		_burst()


func _burst() -> void:
	_flinging = false
	var center := Fx.body_center(self)
	var ground := Fx.feet_position(self).y
	Fx.gibs(center, ground, -_last_hit_direction if get_slide_collision_count() > 0 else _last_hit_direction, 4.0 * blood_scale)
	Fx.blood_spray(center, ground, Vector2.from_angle(randf() * TAU), 4.0 * blood_scale)
	CameraShake.add_trauma(0.45)
	HitStop.trigger(0.07, 0.05)
	queue_free()


func _die_without_animation() -> void:
	queue_free()


func _play_death_sequence() -> void:
	restart_anim(anim_death)
	await get_tree().create_timer(anim_length(anim_death)).timeout
	z_index = corpse_z_index
	if has_anim(anim_corpse) and corpse_time > 0.0:
		restart_anim(anim_corpse)
		await get_tree().create_timer(corpse_time).timeout
	if has_anim(anim_corpse_fade):
		restart_anim(anim_corpse_fade)
		await get_tree().create_timer(anim_length(anim_corpse_fade)).timeout
	else:
		var fade := create_tween()
		fade.tween_property(self, "modulate:a", 0.0, 0.5)
		await fade.finished
	queue_free()


func revive_chance() -> float:
	var wave_number := int(get_meta("wave", 1))
	return minf(revive_base_chance + revive_chance_per_wave * float(maxi(wave_number - 1, 0)), revive_max_chance)


func _rolls_revive() -> bool:
	if not can_revive or _has_revived or has_meta("explode_on_death") or not has_anim(anim_corpse):
		return false
	return randf() < revive_chance()


func _play_revive_sequence() -> void:
	_revive_state = 3
	get_tree().call_group("wave_director", "hold_revive", self)
	restart_anim(anim_death)
	await get_tree().create_timer(anim_length(anim_death), false).timeout
	if not is_inside_tree() or _revive_state != 3:
		return
	z_index = corpse_z_index
	restart_anim(anim_corpse)
	await get_tree().create_timer(revive_delay, false).timeout
	if not is_inside_tree() or _revive_state != 3:
		return
	_sprite_rest = sprite.position
	_revive_state = 1
	_revive_time = revive_window
	_revive_pulse = 0.0
	health.is_dead = false
	health.current_health = 1
	hurtbox.set_deferred("collision_layer", _revive_hurtbox_layer)
	Fx.blood_spray(Fx.body_center(self), Fx.feet_position(self).y, Vector2.UP, 0.8 * blood_scale)


func _process_revive_twitch(delta: float) -> void:
	_revive_time -= delta
	var progress := 1.0 - clampf(_revive_time / maxf(revive_window, 0.01), 0.0, 1.0)
	var shake := 2.0 + 10.0 * progress
	sprite.position = _sprite_rest + Vector2(randf_range(-shake, shake), randf_range(-shake * 0.4, shake * 0.4))
	_revive_pulse -= delta
	if _revive_pulse <= 0.0:
		_revive_pulse = lerpf(0.45, 0.12, progress)
		Sfx.play(hit_sound, global_position, randf_range(0.55, 0.75))
		if randf() < 0.5:
			Fx.blood_spray(Fx.body_center(self), Fx.feet_position(self).y, Vector2.from_angle(randf() * TAU), 0.4 * blood_scale)
	if player != null and is_instance_valid(player):
		var toward := (player.global_position - global_position).normalized()
		velocity = knockback_velocity + toward * revive_crawl_speed * (0.4 + progress)
	if _revive_time <= 0.0:
		_rise()


func _cancel_revive() -> void:
	_revive_state = 4
	health.is_dead = true
	hurtbox.set_deferred("collision_layer", 0)
	Fx.gibs(Fx.body_center(self), Fx.feet_position(self).y, _last_hit_direction, 2.5 * blood_scale)
	Fx.blood_spray(Fx.body_center(self), Fx.feet_position(self).y, _last_hit_direction, 2.5 * blood_scale)
	CameraShake.add_trauma(0.2)
	get_tree().call_group("wave_director", "release_revive", self, false)
	queue_free()


func _rise() -> void:
	_revive_state = 2
	sprite.position = _sprite_rest
	hurtbox.set_deferred("collision_layer", 0)
	health.is_dead = true
	sprite.play_backwards(anim_death)
	CameraShake.add_trauma(0.25)
	Fx.popup("¡REVIVIÓ!", Fx.body_center(self) + Vector2(0.0, -120.0), Color(1.0, 0.2, 0.15), true)
	await get_tree().create_timer(anim_length(anim_death), false).timeout
	if not is_inside_tree():
		return
	_revive()


func _revive() -> void:
	_revive_state = 0
	_has_revived = true
	is_dead = false
	z_index = _base_z
	collision_layer = _revive_body_layer
	hurtbox.set_deferred("collision_layer", _revive_hurtbox_layer)
	health.max_health = maxi(1, roundi(float(health.max_health) * revive_health_multiplier))
	health.current_health = health.max_health
	health.is_dead = false
	if health_bar != null:
		health_bar.max_value = health.max_health
		health_bar.value = health.current_health
		health_bar.visible = true
	velocidad *= revive_speed_multiplier
	sprite.scale *= revive_scale
	knockback_velocity = Vector2.ZERO
	mode = Mode.MOVE
	mode_timer = 0.0
	attack_cooldown_timer = 0.0
	add_to_group("enemies")
	EnemyDirector.register(self)
	_on_revived()
	flash_material.set_shader_parameter("flash_color", Color(1.0, 0.15, 0.1))
	flash_material.set_shader_parameter("flash_amount", 1.0)
	var flash := create_tween()
	flash.tween_method(func(value: float): flash_material.set_shader_parameter("flash_amount", value), 1.0, 0.0, 0.4)
	get_tree().call_group("wave_director", "release_revive", self, true)


func _on_revived() -> void:
	sprite.self_modulate = sprite.self_modulate * revive_tint


func spawn_hit_particles(direction: Vector2) -> void:
	if hit_particles_scene == null:
		return
	var particles := hit_particles_scene.instantiate()
	get_tree().current_scene.add_child(particles)
	particles.global_position = global_position
	if particles.has_method("configure"):
		particles.configure(direction, 30, 15, 1200, 1400, 0.3, 500, 600)
	if particles.has_method("play"):
		particles.play()


func _on_health_changed(new_health: int) -> void:
	if health_bar != null:
		health_bar.value = new_health
	flash_white()


func flash_white() -> void:
	flash_material.set_shader_parameter("flash_color", Color.WHITE)
	flash_material.set_shader_parameter("flash_amount", 1.0)
	var flash_tween := create_tween()
	flash_tween.tween_method(func(value: float): flash_material.set_shader_parameter("flash_amount", value), 1.0, 0.0, 0.15)