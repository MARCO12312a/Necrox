extends Node2D

const DIR := "res://assets/png/decor/"

@export var map: TileMapLayer
@export var reserved_nodes: Array[NodePath] = []
@export var spawn_points_root: Node2D
@export var reserved_radius: float = 420.0
@export var random_seed: int = 0
@export var pixel: float = 10.0
@export var sort_offset: float = -95.0
@export var wall_sort_offset: float = -110.0
@export var wall_coords: Array[Vector2i] = [Vector2i(1, 0), Vector2i(3, 0)]

@export_group("Cantidades")
@export var floor_decals: int = 46
@export var bone_props: int = 14
@export var candle_count: int = 8
@export var meat_piles: int = 4
@export var destructible_groups: int = 9
@export var torch_spacing: int = 3
@export var chain_chance: float = 0.3
@export var brazier_cells: Array[Vector2i] = [Vector2i(6, 5), Vector2i(15, 5), Vector2i(6, 9), Vector2i(15, 9)]
@export var explosive_barrels: int = 5
@export var spike_traps: int = 4
@export var blocked_cells: Array[Vector2i] = [Vector2i(7, 5), Vector2i(8, 5), Vector2i(8, 6), Vector2i(8, 7), Vector2i(8, 8), Vector2i(7, 9), Vector2i(8, 9), Vector2i(6, 7), Vector2i(14, 5), Vector2i(13, 5), Vector2i(13, 6), Vector2i(13, 7), Vector2i(13, 8), Vector2i(14, 9), Vector2i(13, 9), Vector2i(15, 7)]

@export_group("Escenas")
@export var destructible_scene: PackedScene = preload("res://scenes/Destructible.tscn")
@export var flies_on_corpses: bool = true
@export var corpse_flies_time: float = 6.0

var _rng := RandomNumberGenerator.new()
var _floor: Array[Vector2i] = []
var _walls: Dictionary = {}
var _taken: Dictionary = {}
var _reserved: Array[Vector2] = []
var _ground: Node2D = null
var _rats: Node2D = null


func _ready() -> void:
	y_sort_enabled = true
	if random_seed != 0:
		_rng.seed = random_seed
	else:
		_rng.randomize()
	if map == null:
		return
	_read_map()
	_collect_reserved()
	for cell in blocked_cells:
		_taken[cell] = true
	_ground = Node2D.new()
	_ground.name = "Suelo"
	_ground.z_index = -9
	add_child(_ground)
	_place_cobwebs()
	_place_wall_dressing()
	_place_braziers()
	_place_destructibles()
	_place_explosives()
	_place_spikes()
	_place_meat()
	_place_candles()
	_place_bones()
	_place_floor_decals()
	_setup_rats()
	if flies_on_corpses:
		Run.enemy_killed.connect(_on_enemy_killed)


func _read_map() -> void:
	for cell in map.get_used_cells():
		if wall_coords.has(map.get_cell_atlas_coords(cell)):
			_walls[cell] = true
		else:
			_floor.append(cell)


func _collect_reserved() -> void:
	for path in reserved_nodes:
		var node := get_node_or_null(path) as Node2D
		if node != null:
			_reserved.append(node.global_position)
	if spawn_points_root != null:
		for child in spawn_points_root.get_children():
			if child is Node2D:
				_reserved.append((child as Node2D).global_position)


func is_wall(cell: Vector2i) -> bool:
	return _walls.has(cell)


func cell_rect(cell: Vector2i) -> Rect2:
	var a := map.to_global(map.map_to_local(cell) - Vector2(map.tile_set.tile_size) * 0.5)
	var b := map.to_global(map.map_to_local(cell) + Vector2(map.tile_set.tile_size) * 0.5)
	return Rect2(a, b - a)


func _free_spot(point: Vector2, radius: float = 0.0) -> bool:
	for r in _reserved:
		if point.distance_to(r) < reserved_radius + radius:
			return false
	return true


func _snap(point: Vector2) -> Vector2:
	return Vector2(snappedf(point.x, pixel), snappedf(point.y, pixel))


func _random_in_cell(cell: Vector2i, margin: float = 60.0) -> Vector2:
	var rect := cell_rect(cell).grow(-margin)
	return _snap(Vector2(_rng.randf_range(rect.position.x, rect.end.x), _rng.randf_range(rect.position.y, rect.end.y)))


func _sprite(texture_name: String, parent: Node, position_: Vector2, grounded: bool = true, flip: bool = false) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(DIR + texture_name + ".png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(pixel, pixel)
	sprite.centered = not grounded
	if grounded:
		sprite.offset = Vector2(-sprite.texture.get_width() / 2.0, -sprite.texture.get_height())
	sprite.flip_h = flip
	parent.add_child(sprite)
	sprite.global_position = _snap(position_)
	if grounded and parent == self:
		sprite.offset.y -= sort_offset / pixel
		sprite.global_position.y += sort_offset
	return sprite


func _wall_adjacent_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in _floor:
		for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if is_wall(cell + dir):
				out.append(cell)
				break
	return out


func _place_cobwebs() -> void:
	for cell in _floor:
		var rect := cell_rect(cell)
		if is_wall(cell + Vector2i.UP) and is_wall(cell + Vector2i.LEFT) and _rng.randf() < 0.8:
			var web := _sprite("telarana", _ground, rect.position, false)
			web.centered = false
			web.global_position = rect.position
		if is_wall(cell + Vector2i.UP) and is_wall(cell + Vector2i.RIGHT) and _rng.randf() < 0.8:
			var web := _sprite("telarana_der", _ground, rect.position, false)
			web.centered = false
			web.global_position = Vector2(rect.end.x - web.texture.get_width() * pixel, rect.position.y)


func _place_wall_dressing() -> void:
	var count := 0
	for cell in _floor:
		if not is_wall(cell + Vector2i.UP):
			continue
		var rect := cell_rect(cell)
		count += 1
		if count % torch_spacing == 0:
			_flame("antorcha", Vector2(rect.get_center().x, rect.position.y + 40.0), [Vector2(2, 1)], 2, 0.55, 460.0, false, wall_sort_offset)
		elif _rng.randf() < chain_chance:
			var chain := _sprite("cadena_1" if _rng.randf() < 0.5 else "cadena_2", self, Vector2(rect.position.x + _rng.randf_range(60.0, rect.size.x - 60.0), rect.position.y), false)
			chain.centered = false
			chain.offset.y -= wall_sort_offset / pixel
			chain.global_position.y += wall_sort_offset


func _flame(texture_name: String, at: Vector2, points: Array, size: int, energy: float, radius: float, shadows: bool, offset: float = INF) -> Node2D:
	if offset == INF:
		offset = sort_offset
	var prop := Node2D.new()
	prop.set_script(preload("res://scripts/FlameProp.gd"))
	prop.set("texture", load(DIR + texture_name + ".png"))
	prop.set("flame_points", PackedVector2Array(points))
	prop.set("flame_size", size)
	prop.set("light_energy", energy)
	prop.set("light_radius", radius)
	prop.set("light_shadows", shadows)
	prop.set("pixel", pixel)
	prop.set("sort_offset", offset)
	add_child(prop)
	prop.global_position = _snap(at) + Vector2(0.0, offset)
	return prop


func _place_braziers() -> void:
	for cell in brazier_cells:
		if is_wall(cell) or not _floor.has(cell):
			continue
		var rect := cell_rect(cell)
		var at := rect.get_center() + Vector2(0.0, 40.0)
		var prop := _flame("brasero", at, [Vector2(3, 2), Vector2(6, 2), Vector2(9, 2)], 3, 0.6, 820.0, true)
		var body := StaticBody2D.new()
		body.add_to_group("nav_fuente")
		var shape := CollisionShape2D.new()
		var rect_shape := RectangleShape2D.new()
		rect_shape.size = Vector2(80.0, 40.0)
		shape.shape = rect_shape
		shape.position = Vector2(0.0, -20.0 - sort_offset)
		body.add_child(shape)
		prop.add_child(body)
		_taken[cell] = true


func _place_destructibles() -> void:
	if destructible_scene == null:
		return
	var candidates := _wall_adjacent_cells()
	var placed := 0
	var tries := 0
	while placed < destructible_groups and tries < 200:
		tries += 1
		var cell: Vector2i = candidates[_rng.randi() % candidates.size()]
		if _taken.has(cell):
			continue
		var center := cell_rect(cell).get_center()
		if not _free_spot(center, 100.0):
			continue
		var group_size := _rng.randi_range(1, 3)
		for i in group_size:
			var item := destructible_scene.instantiate()
			item.set("texture", load(DIR + ("barril" if _rng.randf() < 0.55 else "caja") + ".png"))
			add_child(item)
			var offset := Vector2(_rng.randf_range(-90.0, 90.0), _rng.randf_range(-60.0, 90.0)) if i > 0 else Vector2.ZERO
			(item as Node2D).global_position = _snap(center + offset + Vector2(0.0, 60.0)) + Vector2(0.0, item.get("sort_offset"))
		_taken[cell] = true
		placed += 1


func _place_explosives() -> void:
	if destructible_scene == null:
		return
	var placed := 0
	var tries := 0
	while placed < explosive_barrels and tries < 150:
		tries += 1
		var cell: Vector2i = _floor[_rng.randi() % _floor.size()]
		if _taken.has(cell):
			continue
		var at := _random_in_cell(cell, 90.0)
		if not _free_spot(at, 120.0):
			continue
		var item := destructible_scene.instantiate()
		item.set("texture", load(DIR + "barril_explosivo.png"))
		item.set("explosive", true)
		item.set("max_health", 2)
		item.set("debris_count", 8)
		add_child(item)
		(item as Node2D).global_position = _snap(at) + Vector2(0.0, item.get("sort_offset"))
		_taken[cell] = true
		placed += 1


func _place_spikes() -> void:
	var placed := 0
	var tries := 0
	while placed < spike_traps and tries < 150:
		tries += 1
		var cell: Vector2i = _floor[_rng.randi() % _floor.size()]
		if _taken.has(cell):
			continue
		var center := cell_rect(cell).get_center()
		if not _free_spot(center, 150.0):
			continue
		var trap := Node2D.new()
		trap.set_script(preload("res://scripts/SpikeTrap.gd"))
		trap.set("pixel", pixel)
		add_child(trap)
		trap.global_position = _snap(center)
		_taken[cell] = true
		placed += 1


func _place_meat() -> void:
	var placed := 0
	var tries := 0
	while placed < meat_piles and tries < 100:
		tries += 1
		var cell: Vector2i = _floor[_rng.randi() % _floor.size()]
		var at := _random_in_cell(cell, 80.0)
		if _taken.has(cell) or not _free_spot(at, 60.0):
			continue
		_sprite("carne", _ground, at, true, _rng.randf() < 0.5)
		_sprite("charco_" + str(_rng.randi_range(1, 3)), _ground, at + Vector2(0.0, 20.0), true).z_index = -1
		var flies := Node2D.new()
		flies.set_script(preload("res://scripts/Flies.gd"))
		flies.set("count", _rng.randi_range(5, 9))
		flies.set("worms", _rng.randi_range(2, 4))
		flies.set("worm_area", Vector2(50.0, 20.0))
		flies.set("pixel", pixel)
		add_child(flies)
		flies.global_position = at + Vector2(0.0, -30.0)
		_taken[cell] = true
		placed += 1


func _place_candles() -> void:
	var candidates := _wall_adjacent_cells()
	var placed := 0
	var tries := 0
	while placed < candle_count and tries < 120:
		tries += 1
		var cell: Vector2i = candidates[_rng.randi() % candidates.size()]
		var at := _random_in_cell(cell, 70.0)
		if _taken.has(cell) or not _free_spot(at, 30.0):
			continue
		_flame("velas", at, [Vector2(1, 2), Vector2(4, 1), Vector2(7, 2)], 1, 0.4, 300.0, false)
		_taken[cell] = true
		placed += 1


func _place_bones() -> void:
	var names := ["craneo", "huesos_cruz", "hueso", "costillar", "pila_craneos", "hueso", "craneo"]
	var placed := 0
	var tries := 0
	while placed < bone_props and tries < 200:
		tries += 1
		var cell: Vector2i = _floor[_rng.randi() % _floor.size()]
		var at := _random_in_cell(cell, 50.0)
		if not _free_spot(at, 0.0):
			continue
		var name_: String = names[_rng.randi() % names.size()]
		var parent: Node = self if name_ == "pila_craneos" else _ground
		if name_ == "pila_craneos" and _taken.has(cell):
			continue
		_sprite(name_, parent, at, true, _rng.randf() < 0.5)
		if name_ == "pila_craneos":
			_taken[cell] = true
		placed += 1


func _place_floor_decals() -> void:
	var names := ["charco_1", "charco_2", "charco_3", "grieta_1", "grieta_2", "escombros", "escombros", "rejilla", "grieta_1"]
	for i in floor_decals:
		var cell: Vector2i = _floor[_rng.randi() % _floor.size()]
		var at := _random_in_cell(cell, 40.0)
		var name_: String = names[_rng.randi() % names.size()]
		if name_ == "rejilla" and _taken.has(cell):
			continue
		var sprite := _sprite(name_, _ground, at, false, _rng.randf() < 0.5)
		sprite.z_index = -2
		if name_.begins_with("charco"):
			sprite.modulate.a = _rng.randf_range(0.6, 0.95)


func _setup_rats() -> void:
	_rats = Node2D.new()
	_rats.set_script(preload("res://scripts/Rats.gd"))
	_rats.set("pixel", pixel)
	add_child(_rats)
	var spots: Array[Vector2] = []
	for cell in _wall_adjacent_cells():
		spots.append(cell_rect(cell).get_center())
	_rats.set("spots", spots)


func _on_enemy_killed(enemy: Node2D, _reward: int, heavy: bool) -> void:
	if heavy or not is_instance_valid(enemy):
		return
	var flies := Node2D.new()
	flies.set_script(preload("res://scripts/Flies.gd"))
	flies.set("count", 4)
	flies.set("lifetime", corpse_flies_time)
	flies.set("pixel", pixel)
	add_child.call_deferred(flies)
	flies.set_deferred("global_position", Fx.feet_position(enemy) + Vector2(0.0, -10.0))
