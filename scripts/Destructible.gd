extends StaticBody2D

@export var texture: Texture2D
@export var max_health: int = 3
@export var pixel: float = 10.0
@export var sort_offset: float = -95.0
@export var credit_chance: float = 0.4
@export var credit_range: Vector2i = Vector2i(30, 80)
@export var powerup_chance: float = 0.05
@export var debris_count: int = 14
@export var break_sound: StringName = &"RomperMadera"
@export var hit_sound: StringName = &"GolpeMadera"

@export_group("Explosivo")
@export var explosive: bool = false
@export var fuse_time: float = 0.5
@export var explosion_radius: float = 340.0
@export var enemy_damage: int = 6
@export var player_damage: int = 1
@export var explosion_knockback: float = 900.0
@export_flags_2d_physics var explosion_mask: int = 24

@onready var sprite: Sprite2D = $Sprite2D
@onready var health: Health = $Health
@onready var hurtbox: Hurtbox = $HurtBox

var _colors: Array[Color] = []
var _broken: bool = false
var _player_hit: bool = false
var _fusing: bool = false
var _fuse_left: float = 0.0
var _glow: PointLight2D = null
var _time: float = 0.0


func _ready() -> void:
	add_to_group("nav_fuente")
	add_to_group("destructibles")
	if texture != null:
		sprite.texture = texture
	var size := Vector2(sprite.texture.get_width(), sprite.texture.get_height()) * pixel
	sprite.centered = false
	sprite.offset = Vector2(-sprite.texture.get_width() / 2.0, -sprite.texture.get_height() - sort_offset / pixel)
	sprite.scale = Vector2(pixel, pixel)
	var body := RectangleShape2D.new()
	body.size = Vector2(size.x * 0.9, size.y * 0.45)
	($CollisionShape2D as CollisionShape2D).shape = body
	($CollisionShape2D as CollisionShape2D).position = Vector2(0.0, -size.y * 0.25 - sort_offset)
	var hit_shape := RectangleShape2D.new()
	hit_shape.size = Vector2(size.x + 20.0, size.y + 10.0)
	($HurtBox/CollisionShape2D as CollisionShape2D).shape = hit_shape
	($HurtBox/CollisionShape2D as CollisionShape2D).position = Vector2(0.0, -size.y * 0.5 - sort_offset)
	health.max_health = max_health
	health.current_health = max_health
	health.died.connect(_break)
	hurtbox.hit_received.connect(_on_hit)
	var image := sprite.texture.get_image()
	if image != null:
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x, y)
				if c.a > 0.5 and c.v > 0.2:
					_colors.append(c)
	if _colors.is_empty():
		_colors.append(Color(0.5, 0.3, 0.2))
	if explosive:
		add_to_group("peligros")
		_glow = PointLight2D.new()
		_glow.texture = preload("res://assets/png/fx/luz_suave.tres")
		_glow.color = Color(1.0, 0.15, 0.1)
		_glow.energy = 0.45
		_glow.texture_scale = 1.6
		_glow.position = Vector2(0.0, -size.y * 0.5 - sort_offset)
		add_child(_glow)


func hazard_push(point: Vector2) -> Vector2:
	if not _fusing:
		return Vector2.ZERO
	var away := point - (global_position - Vector2(0.0, sort_offset))
	var distance := away.length()
	if distance >= explosion_radius * 1.15 or distance < 0.01:
		return Vector2.ZERO
	return away / distance * (1.0 - distance / (explosion_radius * 1.15)) * 2.0


func _process(delta: float) -> void:
	if not explosive:
		return
	_time += delta
	if _glow != null:
		_glow.energy = (0.45 + 0.2 * sin(_time * 4.0)) if not _fusing else (1.2 + 1.0 * sin(_time * 40.0))
	if not _fusing:
		return
	_fuse_left -= delta
	sprite.position = Vector2(randf_range(-6.0, 6.0), randf_range(-3.0, 3.0))
	sprite.modulate = Color(2.5, 1.2, 1.0) if int(_time * 20.0) % 2 == 0 else Color.WHITE
	if _fuse_left <= 0.0:
		_explode()


func _explode() -> void:
	_fusing = false
	var center := global_position - Vector2(0.0, sort_offset + sprite.texture.get_height() * pixel * 0.4)
	collision_layer = 0
	hurtbox.set_deferred("collision_layer", 0)
	remove_from_group("nav_fuente")
	remove_from_group("peligros")
	Fx.explosion(center, explosion_radius, &"ExplosionCohete")
	CameraShake.add_trauma(0.5)
	HitStop.trigger(0.05, 0.1)
	var source: Node = get_tree().get_first_node_in_group("player") if _player_hit else null
	for target in AttackQuery.hurtboxes_in_arc(get_world_2d(), center, Vector2.RIGHT, explosion_radius, 360.0, explosion_mask):
		if target == hurtbox:
			continue
		var owner_node := target.get_parent()
		var hit := HitInfo.new()
		hit.damage = player_damage if owner_node != null and owner_node.is_in_group("player") else enemy_damage
		hit.knockback_force = explosion_knockback
		var away := target.global_position - center
		hit.direction = away.normalized() if away.length_squared() > 1.0 else Vector2.from_angle(randf() * TAU)
		hit.source = source
		target.receive_hit(hit)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("request_nav_rebake"):
		scene.request_nav_rebake()
	queue_free()


func _on_hit(hit: HitInfo) -> void:
	if _broken:
		return
	_player_hit = hit.source != null and is_instance_valid(hit.source) and hit.source.is_in_group("player")
	Sfx.play(hit_sound, global_position)
	var tween := create_tween()
	sprite.position = hit.direction * 12.0
	tween.tween_property(sprite, "position", Vector2.ZERO, 0.12)
	sprite.modulate = Color(2.0, 2.0, 2.0)
	tween.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.12)


func _break() -> void:
	if _broken:
		return
	_broken = true
	if explosive:
		_fusing = true
		_fuse_left = fuse_time
		Sfx.play(&"Mecha", global_position)
		return
	var base := global_position - Vector2(0.0, sort_offset)
	var center := base - Vector2(0.0, sprite.texture.get_height() * pixel * 0.5)
	Sfx.play(break_sound, base)
	CameraShake.add_trauma(0.12)
	var debris := preload("res://scripts/Debris.gd").new()
	get_parent().add_child(debris)
	debris.global_position = base
	debris.burst(center - base, _colors, debris_count, pixel)
	for i in 3:
		Fx.smoke(center + Vector2(randf_range(-40, 40), randf_range(-30, 30)), Vector2(randf_range(-60, 60), randf_range(-90, -20)))
	if _player_hit and randf() < credit_chance:
		Run.add_credits(randi_range(credit_range.x, credit_range.y), center + Vector2(0.0, -60.0), false)
		Sfx.play(&"Moneda", global_position)
	if _player_hit and randf() < powerup_chance:
		var manager := get_tree().get_first_node_in_group("powerups")
		if manager != null and manager.has_method("spawn_pickup") and manager.has_method("_roll_kind"):
			manager.spawn_pickup(manager._roll_kind(), base)
	collision_layer = 0
	hurtbox.set_deferred("collision_layer", 0)
	remove_from_group("nav_fuente")
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("request_nav_rebake"):
		scene.request_nav_rebake()
	queue_free()
