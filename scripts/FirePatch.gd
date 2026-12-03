extends Node2D

@export var life: float = 2.5
@export var radius: float = 85.0
@export var damage: int = 1
@export var tick: float = 0.4
@export var pixel: float = 10.0
@export_flags_2d_physics var hit_mask: int = 16

var source: Node2D = null
var _time: float = 0.0
var _tick_timer: float = 0.0
var _seed: int = 0
var _light: PointLight2D = null
var _max_life: float = 0.0


func _ready() -> void:
	z_index = -5
	z_as_relative = false
	_seed = randi()
	_max_life = life
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded
	_light = PointLight2D.new()
	_light.texture = Fx.soft_light_texture()
	_light.texture_scale = radius * 3.0 / 256.0
	_light.color = Color(1.0, 0.55, 0.2)
	_light.energy = 1.0
	_light.position = Vector2(0, -30)
	add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = tick
		_burn()
	var fade := clampf(life / 0.6, 0.0, 1.0)
	_light.energy = (0.8 + 0.3 * sin(_time * 23.0 + float(_seed % 7))) * fade
	queue_redraw()


func _burn() -> void:
	for hurtbox in AttackQuery.hurtboxes_in_arc(get_world_2d(), global_position + Vector2(0, -20), Vector2.RIGHT, radius, 360.0, hit_mask):
		var owner_node := hurtbox.get_parent()
		if owner_node is EnemyBase and owner_node.is_dead:
			continue
		var now := Time.get_ticks_msec()
		if int(hurtbox.get_meta("burn_time", -100000)) > now - int(tick * 1000.0):
			continue
		hurtbox.set_meta("burn_time", now)
		var hit := HitInfo.new()
		hit.damage = damage
		hit.knockback_force = 0.0
		hit.direction = (hurtbox.global_position - global_position).normalized()
		hit.source = source if is_instance_valid(source) else null
		hurtbox.receive_hit(hit)


func _draw() -> void:
	var fade := clampf(life / 0.6, 0.0, 1.0)
	var grow := clampf(_time / 0.15, 0.0, 1.0)
	var columns := 7
	for i in columns:
		var x := (float(i) - float(columns - 1) * 0.5) * pixel
		var phase := float((_seed >> i) % 97) * 0.13
		var edge := 1.0 - absf(float(i) - float(columns - 1) * 0.5) / float(columns)
		var height := int(round((2.0 + 4.0 * edge + 1.5 * sin(_time * 14.0 + phase)) * grow * fade))
		for h in height:
			var t := float(h) / maxf(float(height), 1.0)
			var color := Color(3.0, 2.4, 0.8) if t < 0.3 else (Color(2.6, 1.0, 0.25) if t < 0.7 else Color(1.4, 0.25, 0.1, 0.8))
			draw_rect(Rect2(Vector2(x, -float(h + 1) * pixel).floor(), Vector2(pixel, pixel)), Color(color, color.a * fade))
	draw_rect(Rect2(Vector2(-float(columns) * 0.5 * pixel, 0.0), Vector2(float(columns) * pixel, pixel)), Color(0.15, 0.03, 0.02, 0.6 * fade))
