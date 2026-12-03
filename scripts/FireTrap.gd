extends Node2D

@export var map: TileMapLayer
@export var cells: Array[Vector2i] = []
@export var lever_cell: Vector2i = Vector2i.ZERO
@export var price: int = 1000
@export var active_time: float = 20.0
@export var cooldown_time: float = 45.0
@export var interact_radius: float = 260.0
@export var tick_time: float = 0.35
@export var enemy_damage: int = 2
@export var player_damage: int = 1
@export var pixel: float = 10.0
@export var avoid_margin: float = 160.0
@export var prompt_color: Color = Color(1.0, 0.86, 0.4)
@export var error_color: Color = Color(1.0, 0.3, 0.25)

const FLAME := [Color(4.0, 3.2, 1.6), Color(3.2, 1.6, 0.4), Color(2.2, 0.7, 0.15), Color(1.2, 0.3, 0.08)]

var _rects: Array[Rect2] = []
var _active_left: float = 0.0
var _cooldown_left: float = 0.0
var _tick: float = 0.0
var _time: float = 0.0
var _error_timer: float = 0.0
var _crackle: float = 0.0
var _player: Node2D = null
var _lever: Sprite2D = null
var _prompt: Label = null
var _lights: Array[PointLight2D] = []
var _noise := FastNoiseLite.new()
var _lever_pos: Vector2 = Vector2.ZERO
var _tex_on: Texture2D = preload("res://assets/png/decor/palanca_on.png")
var _tex_off: Texture2D = preload("res://assets/png/decor/palanca_off.png")


func _ready() -> void:
	add_to_group("peligros")
	z_index = -7
	_noise.seed = randi()
	_noise.frequency = 3.0
	if map == null:
		map = get_tree().current_scene.get_node_or_null("Mapa") as TileMapLayer
	if map == null:
		return
	var tile := Vector2(map.tile_set.tile_size) * map.scale
	for cell in cells:
		var center := map.to_global(map.map_to_local(cell))
		_rects.append(Rect2(center - tile * 0.5, tile))
		var grate := Sprite2D.new()
		grate.texture = preload("res://assets/png/decor/rejilla.png")
		grate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		grate.scale = Vector2(pixel, pixel) * 2.2
		grate.modulate = Color(0.75, 0.7, 0.75)
		grate.z_index = -1
		add_child(grate)
		grate.global_position = center
	if not _rects.is_empty():
		var bounds := _rects[0]
		for rect in _rects:
			bounds = bounds.merge(rect)
		var light := PointLight2D.new()
		light.texture = preload("res://assets/png/fx/luz_suave.tres")
		light.color = Color(1.0, 0.5, 0.15)
		light.texture_scale = maxf(bounds.size.x, bounds.size.y) / 128.0
		light.energy = 0.0
		add_child(light)
		light.global_position = bounds.get_center()
		_lights.append(light)
	_lever_pos = map.to_global(map.map_to_local(lever_cell))
	_lever = Sprite2D.new()
	_lever.texture = _tex_off
	_lever.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_lever.centered = false
	_lever.scale = Vector2(pixel, pixel)
	_lever.offset = Vector2(-_tex_off.get_width() / 2.0, -_tex_off.get_height() + 9.5)
	_lever.z_as_relative = false
	_lever.z_index = 0
	get_parent().add_child.call_deferred(_lever)
	_lever.set_deferred("global_position", _lever_pos + Vector2(0.0, 40.0 - 95.0))
	_prompt = Label.new()
	_prompt.z_as_relative = false
	_prompt.z_index = 30
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.add_theme_constant_override("outline_size", 10)
	_prompt.add_theme_font_size_override("font_size", 34)
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_prompt.material = unshaded
	_prompt.visible = false
	add_child(_prompt)


func is_active() -> bool:
	return _active_left > 0.0


func hazard_push(point: Vector2) -> Vector2:
	if _active_left <= 0.0:
		return Vector2.ZERO
	var push := Vector2.ZERO
	for rect in _rects:
		var closest := Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))
		var away := point - closest
		var distance := away.length()
		if distance < 0.01:
			away = point - rect.get_center()
			distance = 0.01
			push += away.normalized() * 2.0
			continue
		if distance < avoid_margin:
			push += away / distance * (1.0 - distance / avoid_margin)
	return push


func _process(delta: float) -> void:
	_time += delta
	_error_timer = maxf(_error_timer - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _active_left > 0.0:
		_active_left -= delta
		_tick -= delta
		if _tick <= 0.0:
			_tick = tick_time
			_burn()
		_crackle -= delta
		if _crackle <= 0.0:
			_crackle = 0.7
			Sfx.play(&"TrampaFuego", _rects[randi() % _rects.size()].get_center())
		if randf() < delta * 10.0 and not _rects.is_empty():
			var rect := _rects[randi() % _rects.size()]
			Fx.smoke(rect.position + Vector2(randf(), randf()) * rect.size, Vector2(randf_range(-20, 20), -90))
		if _active_left <= 0.0:
			_cooldown_left = cooldown_time
			if _lever != null:
				_lever.texture = _tex_off
	elif _cooldown_left > 0.0:
		_cooldown_left -= delta
	for i in _lights.size():
		var target := 1.3 + 0.3 * _noise.get_noise_2d(_time * 4.0, float(i) * 10.0) if _active_left > 0.0 else 0.0
		_lights[i].energy = lerpf(_lights[i].energy, target, minf(delta * 8.0, 1.0))
	var near := _player != null and _player.global_position.distance_to(_lever_pos) <= interact_radius
	_update_prompt(near)
	if near and _can_interact() and Input.is_action_just_pressed("interact"):
		_try_activate()
	queue_redraw()


func _can_interact() -> bool:
	if _player == null or get_tree().paused:
		return false
	if "inventory" in _player and _player.inventory != null and _player.inventory.is_open:
		return false
	var health := _player.get_node_or_null("Health") as Health
	return health == null or not health.is_dead


func _try_activate() -> void:
	if _active_left > 0.0 or _cooldown_left > 0.0:
		return
	if not Run.spend(price):
		_error_timer = 1.0
		Sfx.play(&"CerrarInventario", _lever_pos)
		return
	Sfx.play(&"Palanca", _lever_pos)
	Sfx.play(&"TrampaFuego", _lever_pos)
	_active_left = active_time
	_tick = 0.0
	if _lever != null:
		_lever.texture = _tex_on
	CameraShake.add_trauma(0.15)


func _burn() -> void:
	var victims: Array[Node2D] = []
	if _player != null:
		victims.append(_player)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.get("is_dead") != true and (enemy as Node2D).visible:
			victims.append(enemy)
	for victim in victims:
		var feet := Fx.feet_position(victim)
		var inside := false
		for rect in _rects:
			if rect.grow(-20.0).has_point(feet):
				inside = true
				break
		if not inside:
			continue
		var box := victim.get_node_or_null("HurtBox") as Hurtbox
		if box == null:
			continue
		var is_player := victim.is_in_group("player")
		var hit := HitInfo.new()
		hit.damage = player_damage if is_player else enemy_damage
		hit.knockback_force = 120.0
		hit.direction = Vector2.from_angle(randf() * TAU)
		hit.source = null if is_player else _player
		box.receive_hit(hit)


func _update_prompt(near: bool) -> void:
	var text := ""
	var color := prompt_color
	if _error_timer > 0.0:
		text = "CRÉDITOS INSUFICIENTES"
		color = error_color
	elif near and _active_left > 0.0:
		text = "TRAMPA ACTIVA  %d" % ceili(_active_left)
		color = Color(1.0, 0.55, 0.2)
	elif near and _cooldown_left > 0.0:
		text = "RECARGANDO  %d" % ceili(_cooldown_left)
		color = Color(0.7, 0.7, 0.7)
	elif near:
		text = "[E] TRAMPA DE FUEGO   %d" % price
		color = prompt_color if Run.credits >= price or DevMode.infinite_credits else error_color
	_prompt.visible = text != ""
	_prompt.text = text
	_prompt.modulate = color
	_prompt.reset_size()
	_prompt.global_position = _lever_pos + Vector2(-_prompt.size.x * 0.5, 40.0)


func _draw() -> void:
	if _active_left <= 0.0:
		return
	var fade := clampf(_active_left / 0.6, 0.0, 1.0) * clampf((active_time - _active_left) / 0.3, 0.0, 1.0)
	for r in _rects.size():
		var rect := _rects[r]
		var step := pixel * 5.0
		var cols := int(rect.size.x / step)
		var rows := int(rect.size.y / step)
		for cy in rows:
			for cx in cols:
				var jitter := Vector2(float((cx * 7 + cy * 3) % 3) - 1.0, 0.0) * pixel
				var base := to_local(rect.position + Vector2((cx + 0.5) * step, (cy + 1.0) * step) + jitter)
				var n := _noise.get_noise_3d(float(cx) * 5.0, float(cy) * 5.0 + float(r) * 30.0, _time * 3.0)
				var height := int(round((4.0 + n * 3.0) * fade))
				for k in height:
					var t := float(k) / float(maxi(height, 1))
					var color: Color = FLAME[mini(int(t * 4.0), 3)]
					var width := 2 if k < height / 2 else 1
					var sway := int(round(_noise.get_noise_2d(_time * 6.0 + cx, cy * 4.0) * 1.2)) if k > 1 else 0
					draw_rect(Rect2(Vector2(snappedf(base.x - pixel * width * 0.5 + sway * pixel, pixel), snappedf(base.y - pixel * (k + 1), pixel)), Vector2(pixel * width, pixel)), color)
