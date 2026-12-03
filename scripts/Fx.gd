extends Node

enum Kind { BLOOD, SPARK, DUST, SMOKE, CASING, GIB, FLASH, GLINT, BUBBLE }
enum FxDecalKind { STAIN, SPLAT, HOLE, CASING, GIB }

const PIXEL := 10.0
const PLAYER_LIGHT_LAYER := 2

@export_group("Límites")
@export var max_stains: int = 300
@export var max_gibs: int = 60
@export var max_particles: int = 900
@export var max_flash_lights: int = 12

@export_group("Capas")
@export var decal_z: int = -9
@export var lit_z: int = 20
@export var glow_z: int = 21

@export_group("Física")
@export var gravity: float = 2600.0
@export var collide_with_walls: bool = true
@export_flags_2d_physics var wall_mask: int = 1

@export_group("Sangre")
@export var blood_colors: Array[Color] = [Color(0.8, 0.04, 0.06), Color(0.6, 0.0, 0.04), Color(0.92, 0.14, 0.12)]
@export var stain_color: Color = Color(0.2, 0.0, 0.02, 0.9)
@export var blood_base_count: int = 6
@export var blood_count_per_strength: int = 9
@export var blood_speed: Vector2 = Vector2(250.0, 750.0)
@export var blood_spread_degrees: float = 26.0
@export var blood_back_chance: float = 0.15
@export var splat_strength: float = 1.5

@export_group("Disparos")
@export var player_flash_color: Color = Color(1.0, 0.68, 0.32)
@export var enemy_flash_color: Color = Color(1.0, 0.5, 0.25)
@export var flash_light_energy: float = 1.6
@export var flash_light_radius: float = 380.0
@export var spark_color: Color = Color(3.2, 2.3, 1.1)
@export var smoke_color: Color = Color(0.62, 0.56, 0.54, 0.5)
@export var dust_color: Color = Color(0.5, 0.38, 0.34, 0.6)
@export var casing_lifetime: float = 4.0
@export var hole_lifetime: float = 6.0

@export_group("Vísceras")
@export var gib_base_count: int = 3
@export var gib_count_per_strength: float = 1.5
@export var gib_max_count: int = 9

@export_group("Números")
@export var popup_z: int = 40
@export var popup_big_size: int = 64
@export var popup_small_size: int = 36
@export var popup_rise: float = 110.0
@export var popup_time: float = 0.8

@export_group("Aparición")
@export var telegraph_radius_cells: float = 8.0
@export var telegraph_light_color: Color = Color(1.0, 0.1, 0.08)
@export var telegraph_light_energy: float = 1.6

var tex_flash: Texture2D = preload("res://assets/png/fx/fogonazo.png")
var tex_casing: Texture2D = preload("res://assets/png/fx/casquillo.png")
var tex_hole: Texture2D = preload("res://assets/png/fx/agujero_bala.png")
var tex_gibs: Texture2D = preload("res://assets/png/fx/visceras.png")
var tex_splats: Texture2D = preload("res://assets/png/fx/salpicaduras.png")
var light_texture: Texture2D = preload("res://assets/png/fx/luz_suave.tres")

const FLASH_FRAMES := 3
const GIB_FRAMES := 5
const SPLAT_FRAMES := 4


class Particle:
	var kind: int = 0
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var h: float = 0.0
	var vh: float = 0.0
	var life: float = 1.0
	var max_life: float = 1.0
	var color: Color = Color.WHITE
	var size: float = 10.0
	var grow: float = 0.0
	var drag: float = 0.0
	var frame: int = 0
	var rot: float = 0.0
	var spin: float = 0.0
	var flip: Vector2 = Vector2.ONE
	var bounces: int = 0
	var drip: float = 0.0


class FxDecal:
	var kind: int = 0
	var pos: Vector2 = Vector2.ZERO
	var frame: int = 0
	var rot: float = 0.0
	var flip: Vector2 = Vector2.ONE
	var color: Color = Color.WHITE
	var life: float = -1.0
	var max_life: float = -1.0
	var cells: PackedVector2Array = PackedVector2Array()


class Telegraph:
	var pos: Vector2 = Vector2.ZERO
	var time: float = 0.0
	var duration: float = 0.8
	var seed: int = 0
	var light: PointLight2D = null


var _scene: Node = null
var _decal_canvas: Node2D = null
var _lit_canvas: Node2D = null
var _glow_canvas: Node2D = null
var _lights_root: Node2D = null
var _lights: Array[PointLight2D] = []
var _light_tweens: Array[Tween] = []
var _light_index: int = 0
var _particles: Array[Particle] = []
var _stains: Array[FxDecal] = []
var _gibs: Array[FxDecal] = []
var _temp_decals: Array[FxDecal] = []
var _telegraphs: Array[Telegraph] = []
var _stain_cells: Dictionary = {}
var _decals_dirty: bool = false
var _time: float = 0.0


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Light2D:
		(node as Light2D).range_item_cull_mask |= PLAYER_LIGHT_LAYER


func soft_light_texture() -> Texture2D:
	return light_texture


func snap(point: Vector2) -> Vector2:
	return Vector2(floorf(point.x / PIXEL) * PIXEL, floorf(point.y / PIXEL) * PIXEL)


func feet_position(node: Node2D) -> Vector2:
	if node == null or not is_instance_valid(node):
		return Vector2.ZERO
	var shadow := node.get_node_or_null("Shadow") as Node2D
	if shadow != null:
		return shadow.global_position
	var shape := node.get_node_or_null("CollisionShape2D") as Node2D
	if shape != null:
		return shape.global_position
	return node.global_position


func body_center(node: Node2D) -> Vector2:
	if node == null or not is_instance_valid(node):
		return Vector2.ZERO
	var shape := node.get_node_or_null("HurtBox/CollisionShape2D") as Node2D
	if shape != null:
		return shape.global_position
	return node.global_position


func hit_strength(hit: HitInfo) -> float:
	if hit == null:
		return 1.0
	return clampf(hit.knockback_force / 300.0 + float(hit.damage) * 0.25, 0.6, 4.0)


func clear() -> void:
	_particles.clear()
	_stains.clear()
	_gibs.clear()
	_temp_decals.clear()
	_telegraphs.clear()
	_stain_cells.clear()
	_decals_dirty = true


func muzzle_flash(point: Vector2, direction: Vector2, ground_y: float, from_player: bool = true, casing: bool = true) -> void:
	if not _ensure():
		return
	var dir := direction.normalized() if direction != Vector2.ZERO else Vector2.RIGHT
	var flash := _new_particle(Kind.FLASH, point, 0.075)
	if flash != null:
		flash.rot = dir.angle()
		flash.color = Color(2.4, 1.9, 1.3) if from_player else Color(2.0, 1.4, 1.0)
	flash_light(point, player_flash_color if from_player else enemy_flash_color, flash_light_energy, flash_light_radius if from_player else flash_light_radius * 0.8, 0.09)
	for i in randi_range(2, 3):
		var smoke := _new_particle(Kind.SMOKE, point + dir * randf_range(10.0, 40.0), randf_range(0.5, 0.9))
		if smoke == null:
			break
		smoke.vel = dir * randf_range(60.0, 160.0) + Vector2(randf_range(-20.0, 20.0), -randf_range(30.0, 70.0))
		smoke.drag = 2.5
		smoke.size = 10.0
		smoke.grow = 20.0
		smoke.color = smoke_color
	for i in randi_range(2, 4):
		_spark(point, dir.rotated(randf_range(-0.5, 0.5)) * randf_range(700.0, 1300.0), randf_range(0.06, 0.14))
	if casing:
		_eject_casing(point, dir, ground_y)


func wall_impact(point: Vector2, normal: Vector2, direction: Vector2, from_player: bool = true) -> void:
	if not _ensure():
		return
	Sfx.play(&"ImpactoPared", point)
	var dir := direction.normalized() if direction != Vector2.ZERO else Vector2.RIGHT
	var n := normal.normalized() if normal != Vector2.ZERO else -dir
	var bounce := dir.bounce(n) if n != Vector2.ZERO else -dir
	for i in randi_range(5, 8):
		_spark(point, bounce.rotated(randf_range(-0.8, 0.8)) * randf_range(500.0, 1100.0), randf_range(0.08, 0.2))
	for i in randi_range(3, 4):
		var dust := _new_particle(Kind.DUST, point + n * 10.0, randf_range(0.4, 0.75))
		if dust == null:
			break
		dust.vel = n * randf_range(60.0, 180.0) + Vector2(randf_range(-60.0, 60.0), randf_range(-60.0, 20.0))
		dust.drag = 3.0
		dust.size = 10.0
		dust.grow = 10.0
		dust.color = dust_color
	var glint := _new_particle(Kind.GLINT, point, 0.05)
	if glint != null:
		glint.size = 1.0
		glint.color = Color(3.0, 2.4, 1.6)
	flash_light(point, Color(1.0, 0.62, 0.3) if from_player else Color(1.0, 0.35, 0.2), 0.8, 200.0, 0.08)
	var hole := FxDecal.new()
	hole.kind = FxDecalKind.HOLE
	hole.pos = snap(point - n * 12.0)
	hole.life = hole_lifetime
	hole.max_life = hole_lifetime
	hole.color = Color.WHITE
	_temp_decals.append(hole)
	_decals_dirty = true


func blood_spray(center: Vector2, ground_y: float, direction: Vector2, strength: float = 1.0) -> void:
	if not _ensure():
		return
	var dir := direction.normalized() if direction != Vector2.ZERO else Vector2.DOWN
	var base_h := maxf(ground_y - center.y, 10.0)
	var count := int(round(blood_base_count + blood_count_per_strength * strength))
	var spread := deg_to_rad(blood_spread_degrees)
	for i in count:
		var d := dir.rotated(randf_range(-spread, spread))
		if randf() < blood_back_chance:
			d = (-dir).rotated(randf_range(-0.8, 0.8))
		var speed := randf_range(blood_speed.x, blood_speed.y) * (0.6 + 0.4 * strength)
		_drop(Vector2(center.x, ground_y), base_h + randf_range(-20.0, 20.0), d * speed, randf_range(100.0, 600.0), 20.0 if randf() < 0.25 else 10.0)
	var glint := _new_particle(Kind.GLINT, center, 0.05)
	if glint != null:
		glint.size = 2.0
		glint.color = Color(2.6, 0.5, 0.45)
	if strength >= splat_strength:
		_add_splat(Vector2(center.x, ground_y) + dir * randf_range(40.0, 100.0))


func gibs(center: Vector2, ground_y: float, direction: Vector2, strength: float = 1.0) -> void:
	if not _ensure():
		return
	var dir := direction.normalized() if direction != Vector2.ZERO else Vector2.DOWN
	var base_h := maxf(ground_y - center.y, 10.0)
	var count := clampi(gib_base_count + int(strength * gib_count_per_strength), 1, gib_max_count)
	for i in count:
		var gib := _new_particle(Kind.GIB, Vector2(center.x, ground_y), 6.0)
		if gib == null:
			break
		gib.h = base_h + randf_range(-30.0, 30.0)
		gib.vel = dir.rotated(randf_range(-1.0, 1.0)) * randf_range(200.0, 600.0) * (0.75 + 0.25 * minf(strength, 3.0))
		gib.vh = randf_range(500.0, 1000.0)
		gib.frame = randi() % GIB_FRAMES
		gib.spin = randf_range(-14.0, 14.0)
		gib.flip = Vector2(-1.0 if randf() < 0.5 else 1.0, 1.0)
		gib.bounces = 2
		gib.color = Color.WHITE
	blood_spray(center, ground_y, dir, strength + 1.0)
	for i in 10:
		_drop(Vector2(center.x, ground_y), base_h, Vector2.from_angle(randf() * TAU) * randf_range(150.0, 450.0), randf_range(300.0, 700.0), 10.0)
	_add_splat(Vector2(center.x, ground_y))


func smoke(point: Vector2, velocity: Vector2) -> void:
	if not _ensure():
		return
	var puff := _new_particle(Kind.SMOKE, point, randf_range(0.4, 0.7))
	if puff == null:
		return
	puff.vel = velocity + Vector2(randf_range(-30.0, 30.0), -randf_range(20.0, 60.0))
	puff.drag = 2.5
	puff.size = 10.0
	puff.grow = 30.0
	puff.color = smoke_color


func explosion(point: Vector2, radius: float, sound: StringName = &"ExplosionCohete") -> void:
	if not _ensure():
		return
	flash_light(point, Color(1.0, 0.6, 0.25), 3.5, radius * 2.2, 0.35)
	var core := _new_particle(Kind.GLINT, point, 0.12)
	if core != null:
		core.size = clampf(radius / 40.0, 3.0, 9.0)
		core.color = Color(3.2, 2.4, 1.2)
	for i in 26:
		_spark(point, Vector2.from_angle(randf() * TAU) * randf_range(600.0, 1600.0), randf_range(0.12, 0.35))
	for i in 12:
		var puff := _new_particle(Kind.SMOKE, point + Vector2.from_angle(randf() * TAU) * randf_range(0.0, radius * 0.5), randf_range(0.7, 1.3))
		if puff == null:
			break
		puff.vel = Vector2.from_angle(randf() * TAU) * randf_range(60.0, 220.0) + Vector2(0.0, -60.0)
		puff.drag = 2.0
		puff.size = 20.0
		puff.grow = 50.0
		puff.color = Color(0.35, 0.3, 0.3, 0.7)
	var scorch := FxDecal.new()
	scorch.kind = FxDecalKind.STAIN
	scorch.pos = snap(point)
	scorch.color = Color(0.05, 0.03, 0.03, 0.85)
	var cells := PackedVector2Array()
	var r := int(clampf(radius / 40.0, 2.0, 8.0))
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var d := sqrt(float(x * x) + float(y * y) * 2.4)
			if d <= float(r) * (0.7 + 0.3 * randf()):
				cells.append(Vector2(x, y))
	scorch.cells = cells
	_push_stain(scorch)
	spawn_explosion_visual(point, radius, false)
	Sfx.play(sound, point)


func spawn_explosion_visual(point: Vector2, radius: float, gore: bool) -> void:
	if not _ensure():
		return
	var visual := preload("res://scripts/Explosion.gd").new()
	visual.radius = radius
	visual.blood = gore
	_scene.add_child(visual)
	visual.global_position = snap(point)
	get_tree().call_group("postfx", "explosion_pulse", clampf(radius / 300.0, 0.4, 1.5))


func gibs_deferred(source: Node2D, center: Vector2, ground_y: float, scale: float = 1.0) -> void:
	_gibs_from.call_deferred(weakref(source), center, ground_y, scale)


func _gibs_from(ref: WeakRef, center: Vector2, ground_y: float, scale: float) -> void:
	var direction := Vector2.DOWN
	var strength := 1.0
	var source: Object = ref.get_ref()
	if source != null:
		var d: Variant = source.get("_last_hit_direction")
		var s: Variant = source.get("_last_hit_strength")
		if d is Vector2:
			direction = d
		if s is float:
			strength = s
	gibs(center, ground_y, direction, strength * scale)


func popup(text: String, point: Vector2, color: Color = Color.WHITE, big: bool = false) -> void:
	if not _ensure():
		return
	var label := Label.new()
	label.text = text
	label.z_index = popup_z
	label.z_as_relative = false
	label.add_theme_font_size_override("font_size", popup_big_size if big else popup_small_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 12 if big else 8)
	label.modulate = color
	var material := CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	label.material = material
	_scene.add_child(label)
	var size := label.get_minimum_size()
	label.size = size
	label.pivot_offset = size * 0.5
	label.position = (point - size * 0.5).floor()
	label.scale = Vector2.ONE * (1.6 if big else 1.2)
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "position:y", label.position.y - popup_rise, popup_time).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, popup_time * 0.4).set_delay(popup_time * 0.6)
	tween.tween_callback(label.queue_free)


func blood_bag(center: Vector2, ground_y: float, delay: float, radius: float, damage: int, knockback: float, mask: int, enemy_damage: int = 3) -> void:
	if not _ensure():
		return
	var scene := _scene
	var warning := _grab_light()
	if warning != null:
		warning.global_position = center
		warning.color = Color(1.0, 0.1, 0.08)
		warning.texture_scale = radius * 2.0 / 256.0
		warning.energy = 0.0
		warning.enabled = true
		var pulse := warning.create_tween()
		pulse.tween_property(warning, "energy", 2.5, delay).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		_light_tweens[_lights.find(warning)] = pulse
	var world := (scene as Node2D).get_world_2d() if scene is Node2D else null
	await get_tree().create_timer(delay, false).timeout
	if scene != _scene or not is_instance_valid(scene):
		return
	if warning != null and is_instance_valid(warning):
		_fade_light(warning, 0.3)
	gibs(center, ground_y, Vector2.from_angle(randf() * TAU), 3.0)
	for i in 3:
		blood_spray(center, ground_y, Vector2.from_angle(TAU * float(i) / 3.0), 3.0)
	flash_light(center, Color(1.0, 0.2, 0.1), 3.0, radius * 1.6, 0.35)
	spawn_explosion_visual(center, radius, true)
	Sfx.play(&"ExplosionGranada", center, 0.7)
	CameraShake.add_trauma(0.45)
	if world == null:
		return
	for hurtbox in AttackQuery.hurtboxes_in_arc(world, center, Vector2.RIGHT, radius, 360.0, mask):
		var target := hurtbox.get_parent()
		if target != null and target.get("is_dead") == true:
			continue
		var hit := HitInfo.new()
		hit.damage = damage if target != null and target.is_in_group("player") else enemy_damage
		hit.knockback_force = knockback
		var away := hurtbox.global_position - center
		hit.direction = away.normalized() if away.length_squared() > 1.0 else Vector2.from_angle(randf() * TAU)
		hurtbox.receive_hit(hit)


func spawn_telegraph(point: Vector2, duration: float = 0.8) -> void:
	if not _ensure():
		return
	Sfx.play(&"AvisoAparicion", point)
	var t := Telegraph.new()
	t.pos = snap(point)
	t.duration = maxf(duration, 0.05)
	t.seed = randi()
	t.light = _grab_light()
	if t.light != null:
		t.light.global_position = point
		t.light.color = telegraph_light_color
		t.light.texture_scale = telegraph_radius_cells * PIXEL * 4.0 / 256.0
		t.light.energy = 0.0
		t.light.enabled = true
		var tween := t.light.create_tween()
		tween.tween_property(t.light, "energy", telegraph_light_energy, t.duration)
		_light_tweens[_lights.find(t.light)] = tween
	_telegraphs.append(t)
	await get_tree().create_timer(t.duration, false).timeout
	_telegraphs.erase(t)
	if t.light != null and is_instance_valid(t.light):
		_fade_light(t.light, 0.25)
	_add_pool_stain(t)


func spawn_burst(point: Vector2) -> void:
	if not _ensure():
		return
	for i in 16:
		_drop(point, 0.0, Vector2.from_angle(randf() * TAU) * randf_range(200.0, 600.0), randf_range(500.0, 900.0), 20.0 if randf() < 0.3 else 10.0)
	for i in 4:
		_drop(point, 0.0, Vector2.from_angle(randf() * TAU) * randf_range(20.0, 80.0), randf_range(900.0, 1300.0), 10.0)
	var glint := _new_particle(Kind.GLINT, point - Vector2(0.0, 40.0), 0.08)
	if glint != null:
		glint.size = 3.0
		glint.color = Color(2.6, 0.4, 0.35)
	flash_light(point, telegraph_light_color, telegraph_light_energy * 1.6, telegraph_radius_cells * PIXEL * 5.0, 0.3)
	_add_splat(point)


func flash_light(point: Vector2, color: Color, energy: float, radius: float, duration: float) -> void:
	var light := _grab_light()
	if light == null:
		return
	light.global_position = point
	light.color = color
	light.texture_scale = radius * 2.0 / 256.0
	light.energy = energy
	light.enabled = true
	_fade_light(light, duration)


func _fade_light(light: PointLight2D, duration: float) -> void:
	var index := _lights.find(light)
	if index < 0:
		return
	if _light_tweens[index] != null and _light_tweens[index].is_valid():
		_light_tweens[index].kill()
	var tween := light.create_tween()
	tween.tween_property(light, "energy", 0.0, duration)
	tween.tween_callback(func(): light.enabled = false)
	_light_tweens[index] = tween


func _grab_light() -> PointLight2D:
	if not _ensure():
		return null
	if _lights.size() < max_flash_lights:
		var light := PointLight2D.new()
		light.texture = light_texture
		light.enabled = false
		light.shadow_enabled = false
		_lights_root.add_child(light)
		_lights.append(light)
		_light_tweens.append(null)
		return light
	if _lights.is_empty():
		return null
	_light_index = (_light_index + 1) % _lights.size()
	var chosen := _lights[_light_index]
	for i in _lights.size():
		var candidate := _lights[(_light_index + i) % _lights.size()]
		if not candidate.enabled:
			chosen = candidate
			break
	var index := _lights.find(chosen)
	if _light_tweens[index] != null and _light_tweens[index].is_valid():
		_light_tweens[index].kill()
	return chosen


func _spark(point: Vector2, velocity: Vector2, life: float) -> void:
	var spark := _new_particle(Kind.SPARK, point, life)
	if spark == null:
		return
	spark.vel = velocity
	spark.drag = 7.0
	spark.color = spark_color


func _drop(ground: Vector2, height: float, velocity: Vector2, up_speed: float, size: float) -> void:
	var drop := _new_particle(Kind.BLOOD, ground, 3.0)
	if drop == null:
		return
	drop.h = height
	drop.vel = velocity
	drop.vh = up_speed
	drop.size = size
	drop.drag = 0.6
	drop.color = blood_colors[randi() % blood_colors.size()] if not blood_colors.is_empty() else Color(0.5, 0.0, 0.05)


func _eject_casing(point: Vector2, dir: Vector2, ground_y: float) -> void:
	var casing := _new_particle(Kind.CASING, Vector2(point.x, ground_y), 3.0)
	if casing == null:
		return
	var side := dir.orthogonal()
	if side.y > 0.0:
		side = -side
	casing.h = maxf(ground_y - point.y, 20.0)
	casing.vel = (side * 0.5 - dir * 0.5).normalized() * randf_range(150.0, 320.0)
	casing.vh = randf_range(450.0, 700.0)
	casing.spin = randf_range(-20.0, 20.0)
	casing.bounces = 2
	casing.flip = Vector2(-1.0 if dir.x < 0.0 else 1.0, 1.0)
	casing.color = Color.WHITE


func _new_particle(kind: int, point: Vector2, life: float) -> Particle:
	if _particles.size() >= max_particles:
		return null
	var p := Particle.new()
	p.kind = kind
	p.pos = point
	p.life = life
	p.max_life = life
	_particles.append(p)
	return p


func _add_stain(point: Vector2, size: float) -> void:
	var stain := FxDecal.new()
	stain.kind = FxDecalKind.STAIN
	stain.pos = snap(point)
	stain.color = stain_color
	var cells := PackedVector2Array([Vector2.ZERO])
	if size > 10.0:
		cells.append(Vector2(1, 0))
		cells.append(Vector2(0, 1))
		if randf() < 0.6:
			cells.append(Vector2(1, 1))
	elif randf() < 0.3:
		cells.append(Vector2(1, 0) if randf() < 0.5 else Vector2(0, 1))
	stain.cells = cells
	var fresh := false
	for c in cells:
		if not _stain_cells.has(Vector2i(stain.pos / PIXEL + c)):
			fresh = true
			break
	if not fresh:
		return
	_push_stain(stain)


func _add_splat(point: Vector2) -> void:
	var splat := FxDecal.new()
	splat.kind = FxDecalKind.SPLAT
	splat.pos = snap(point)
	splat.frame = randi() % SPLAT_FRAMES
	splat.flip = Vector2(-1.0 if randf() < 0.5 else 1.0, -1.0 if randf() < 0.5 else 1.0)
	splat.color = Color.WHITE
	_push_stain(splat)


func _add_pool_stain(t: Telegraph) -> void:
	var stain := FxDecal.new()
	stain.kind = FxDecalKind.STAIN
	stain.pos = t.pos
	stain.color = stain_color
	stain.cells = _pool_cells(t, telegraph_radius_cells * 0.75)
	_push_stain(stain)


func _push_stain(stain: FxDecal) -> void:
	_stains.append(stain)
	_mark_cells(stain, 1)
	while _stains.size() > max_stains:
		_mark_cells(_stains.pop_front(), -1)
	_decals_dirty = true


func _mark_cells(stain: FxDecal, amount: int) -> void:
	var base := Vector2i(stain.pos / PIXEL)
	var cells := stain.cells
	if stain.kind == FxDecalKind.SPLAT:
		cells = PackedVector2Array([Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0), Vector2.ZERO, Vector2(1, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1)])
	for c in cells:
		var key := base + Vector2i(c)
		var value: int = _stain_cells.get(key, 0) + amount
		if value <= 0:
			_stain_cells.erase(key)
		else:
			_stain_cells[key] = value


func _pool_cells(t: Telegraph, radius: float) -> PackedVector2Array:
	var cells := PackedVector2Array()
	var r := int(ceil(radius))
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var dist := sqrt(float(x * x) + float(y * y) * 2.6)
			var jitter := float(absi(hash(Vector3i(x, y, t.seed))) % 1000) / 1000.0
			if dist <= radius * (0.78 + 0.22 * jitter):
				cells.append(Vector2(x, y))
	return cells


func _ensure() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var scene := tree.current_scene
	if scene == null:
		return false
	if scene == _scene and is_instance_valid(_decal_canvas) and is_instance_valid(_lit_canvas) and is_instance_valid(_glow_canvas) and is_instance_valid(_lights_root):
		return true
	_scene = scene
	clear()
	_lights.clear()
	_light_tweens.clear()
	_light_index = 0
	_decal_canvas = _make_canvas("FxDecals", decal_z, _draw_decals, false)
	_lit_canvas = _make_canvas("FxParticulas", lit_z, _draw_lit, false)
	_glow_canvas = _make_canvas("FxBrillo", glow_z, _draw_glow, true)
	_lights_root = Node2D.new()
	_lights_root.name = "FxLuces"
	scene.add_child(_lights_root)
	return true


func _make_canvas(node_name: String, z: int, painter: Callable, unshaded: bool) -> Node2D:
	var canvas := Node2D.new()
	canvas.set_script(preload("res://scripts/FxCanvas.gd"))
	canvas.name = node_name
	canvas.z_index = z
	canvas.z_as_relative = false
	canvas.set("painter", painter)
	if unshaded:
		var material := CanvasItemMaterial.new()
		material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		canvas.material = material
	_scene.add_child(canvas)
	return canvas


func _process(delta: float) -> void:
	if _scene == null or not is_instance_valid(_scene) or not is_instance_valid(_decal_canvas):
		return
	_time += delta
	_update_particles(delta)
	_update_decals(delta)
	_update_telegraphs(delta)
	_lit_canvas.queue_redraw()
	_glow_canvas.queue_redraw()
	if _decals_dirty or not _telegraphs.is_empty():
		_decal_canvas.queue_redraw()
		_decals_dirty = false


func _update_particles(delta: float) -> void:
	var i := 0
	while i < _particles.size():
		var p := _particles[i]
		p.life -= delta
		var alive := p.life > 0.0
		if alive:
			alive = _step(p, delta)
		if not alive:
			_particles[i] = _particles[_particles.size() - 1]
			_particles.pop_back()
			continue
		i += 1


func _step(p: Particle, delta: float) -> bool:
	match p.kind:
		Kind.BLOOD, Kind.CASING, Kind.GIB:
			var next := p.pos + p.vel * delta
			if collide_with_walls and _solid(next):
				p.vel = -p.vel * 0.35
			else:
				p.pos = next
			p.vel = p.vel.move_toward(Vector2.ZERO, p.vel.length() * p.drag * delta)
			p.vh -= gravity * delta
			p.h += p.vh * delta
			p.rot += p.spin * delta
			if p.kind == Kind.GIB:
				p.drip -= delta
				if p.drip <= 0.0 and p.h > 10.0:
					p.drip = randf_range(0.07, 0.13)
					_drop(p.pos, p.h, p.vel * 0.3, 0.0, 10.0)
			if p.h <= 0.0:
				p.h = 0.0
				if p.kind == Kind.BLOOD:
					if not _solid(p.pos):
						_add_stain(p.pos, p.size)
					return false
				if p.bounces > 0 and p.vh < -150.0:
					p.bounces -= 1
					p.vh = -p.vh * 0.35
					p.vel *= 0.55
					p.spin *= 0.5
				else:
					_settle(p)
					return false
		Kind.SPARK:
			p.pos += p.vel * delta
			p.vel = p.vel.move_toward(Vector2.ZERO, p.vel.length() * p.drag * delta)
		Kind.DUST, Kind.SMOKE:
			p.pos += p.vel * delta
			p.vel = p.vel.move_toward(Vector2.ZERO, p.vel.length() * p.drag * delta)
		Kind.BUBBLE:
			p.h = (1.0 - p.life / p.max_life) * 20.0
			if p.life - delta <= 0.0:
				for k in 2:
					_drop(p.pos, 10.0, Vector2.from_angle(randf() * TAU) * randf_range(30.0, 90.0), randf_range(200.0, 350.0), 10.0)
	return true


func _settle(p: Particle) -> void:
	var decal := FxDecal.new()
	decal.pos = snap(p.pos)
	decal.frame = p.frame
	decal.rot = snappedf(p.rot, PI * 0.5)
	decal.flip = p.flip
	decal.color = p.color
	if p.kind == Kind.CASING:
		decal.kind = FxDecalKind.CASING
		decal.life = casing_lifetime
		decal.max_life = casing_lifetime
		_temp_decals.append(decal)
	else:
		decal.kind = FxDecalKind.GIB
		_gibs.append(decal)
		while _gibs.size() > max_gibs:
			_gibs.pop_front()
		_add_stain(p.pos, 20.0)
	_decals_dirty = true


func _update_decals(delta: float) -> void:
	var i := 0
	while i < _temp_decals.size():
		var d := _temp_decals[i]
		d.life -= delta
		if d.life <= 0.0:
			_temp_decals.remove_at(i)
			_decals_dirty = true
			continue
		if d.life < 1.5:
			_decals_dirty = true
		i += 1


func _update_telegraphs(delta: float) -> void:
	for t in _telegraphs:
		t.time += delta
		var k := clampf(t.time / t.duration, 0.0, 1.0)
		var radius := lerpf(1.0, telegraph_radius_cells, ease(k, 0.4)) * 0.7
		if randf() < delta * 16.0:
			var offset := Vector2(randf_range(-radius, radius), randf_range(-radius, radius) * 0.6).round()
			var bubble := _new_particle(Kind.BUBBLE, t.pos + offset * PIXEL, randf_range(0.18, 0.3))
			if bubble != null:
				bubble.color = Color(0.78, 0.08, 0.1)


func _solid(point: Vector2) -> bool:
	if _scene == null or not _scene is Node2D:
		return false
	var params := PhysicsPointQueryParameters2D.new()
	params.position = point
	params.collision_mask = wall_mask
	params.collide_with_bodies = true
	params.collide_with_areas = false
	return not (_scene as Node2D).get_world_2d().direct_space_state.intersect_point(params, 1).is_empty()


func _cell(canvas: Node2D, point: Vector2, size: float, color: Color) -> void:
	var s := maxf(snappedf(size, PIXEL), PIXEL)
	canvas.draw_rect(Rect2(snap(point - Vector2(s, s) * 0.5 + Vector2(5.0, 5.0)), Vector2(s, s)), color)


func _blob(canvas: Node2D, center: Vector2, radius_cells: int, color: Color) -> void:
	var origin := snap(center)
	if radius_cells <= 0:
		canvas.draw_rect(Rect2(origin, Vector2(PIXEL, PIXEL)), color)
		return
	var limit := float(radius_cells * radius_cells) + float(radius_cells) * 0.8
	for y in range(-radius_cells, radius_cells + 1):
		for x in range(-radius_cells, radius_cells + 1):
			if float(x * x + y * y) <= limit:
				canvas.draw_rect(Rect2(origin + Vector2(x, y) * PIXEL, Vector2(PIXEL, PIXEL)), color)


func _sprite(canvas: Node2D, texture: Texture2D, point: Vector2, frame: int, frames: int, rot: float, flip: Vector2, color: Color, pivot_left: bool = false) -> void:
	var frame_size := Vector2(float(texture.get_width()) / float(frames), float(texture.get_height()))
	var origin := Vector2(0.0, -floorf(frame_size.y * 0.5)) if pivot_left else -(frame_size * 0.5).floor()
	canvas.draw_set_transform(snap(point), rot, Vector2(PIXEL * flip.x, PIXEL * flip.y))
	canvas.draw_texture_rect_region(texture, Rect2(origin, frame_size), Rect2(Vector2(frame * frame_size.x, 0.0), frame_size), color)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_decals(canvas: Node2D) -> void:
	for s in _stains:
		if s.kind == FxDecalKind.SPLAT:
			_sprite(canvas, tex_splats, s.pos, s.frame, SPLAT_FRAMES, 0.0, s.flip, s.color)
		else:
			for c in s.cells:
				canvas.draw_rect(Rect2(s.pos + c * PIXEL, Vector2(PIXEL, PIXEL)), s.color)
	for t in _telegraphs:
		var k := clampf(t.time / t.duration, 0.0, 1.0)
		var radius := lerpf(1.0, telegraph_radius_cells, ease(k, 0.4))
		var inner := radius * 0.55
		for c in _pool_cells(t, radius):
			var d := sqrt(c.x * c.x + c.y * c.y * 2.6)
			var color := Color(0.62, 0.04, 0.07, 0.95) if d < inner else Color(0.14, 0.0, 0.02, 0.92)
			var shimmer := float(absi(hash(Vector3i(int(c.x), int(c.y), t.seed + int(_time * 8.0)))) % 100)
			if shimmer < 4.0 and d < inner:
				color = Color(0.85, 0.18, 0.2, 1.0)
			canvas.draw_rect(Rect2(t.pos + c * PIXEL, Vector2(PIXEL, PIXEL)), color)
	for g in _gibs:
		_sprite(canvas, tex_gibs, g.pos, g.frame, GIB_FRAMES, g.rot, g.flip, g.color)
	for d in _temp_decals:
		var alpha := clampf(d.life / 1.5, 0.0, 1.0)
		if d.kind == FxDecalKind.CASING:
			_sprite(canvas, tex_casing, d.pos, 0, 1, d.rot, d.flip, Color(d.color, alpha))
		elif d.kind == FxDecalKind.HOLE:
			_sprite(canvas, tex_hole, d.pos, 0, 1, 0.0, Vector2.ONE, Color(1.0, 1.0, 1.0, alpha))


func _draw_lit(canvas: Node2D) -> void:
	for p in _particles:
		match p.kind:
			Kind.BLOOD:
				_cell(canvas, p.pos - Vector2(0.0, p.h), p.size, p.color)
			Kind.DUST, Kind.SMOKE:
				var t := 1.0 - p.life / p.max_life
				var a := p.color.a * (1.0 - t)
				var radius := int(floorf((p.size + p.grow * t) / PIXEL * 0.5))
				_blob(canvas, p.pos, radius, Color(p.color, a))
			Kind.CASING:
				_sprite(canvas, tex_casing, p.pos - Vector2(0.0, p.h), 0, 1, snappedf(p.rot, PI * 0.5), p.flip, p.color)
			Kind.GIB:
				_sprite(canvas, tex_gibs, p.pos - Vector2(0.0, p.h), p.frame, GIB_FRAMES, snappedf(p.rot, PI * 0.5), p.flip, p.color)
			Kind.BUBBLE:
				_cell(canvas, p.pos - Vector2(0.0, p.h), PIXEL, p.color)
				_cell(canvas, p.pos - Vector2(-PIXEL, p.h + PIXEL), PIXEL, Color(1.0, 0.55, 0.5, 0.9))


func _draw_glow(canvas: Node2D) -> void:
	for p in _particles:
		match p.kind:
			Kind.SPARK:
				var t := p.life / p.max_life
				var color := Color(p.color.r, p.color.g * (0.6 + 0.4 * t), p.color.b * t, t)
				_cell(canvas, p.pos, PIXEL, color)
				if p.vel.length() > 250.0:
					_cell(canvas, p.pos - p.vel.normalized() * PIXEL, PIXEL, Color(color, t * 0.6))
			Kind.FLASH:
				var frame := clampi(int((1.0 - p.life / p.max_life) * FLASH_FRAMES), 0, FLASH_FRAMES - 1)
				_sprite(canvas, tex_flash, p.pos, frame, FLASH_FRAMES, p.rot, Vector2.ONE, p.color, true)
			Kind.GLINT:
				_blob(canvas, p.pos, int(p.size) - 1, Color(p.color, p.life / p.max_life))
