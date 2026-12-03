extends Node2D

signal enemy_spawned(enemy: Node2D)

@export_group("Sala")
@export var map: TileMapLayer
@export var navigation_region: NavigationRegion2D
@export var fog: Polygon2D
@export var spores: Node2D
@export var use_hdr: bool = true

@export_group("Enemigos")
@export var enemies_root: Node2D
@export var spawn_points_root: Node2D
@export var test_enemies: Array[PackedScene] = []
@export var spawn_test_enemies: bool = false
@export var first_spawn_delay: float = 0.6
@export var spawn_interval: float = 0.35
@export var telegraph_time: float = 0.8
@export var min_spawn_distance: float = 500.0


func _ready() -> void:
	$HUD.set_health_node($Character/Health)
	DevMode.reapply.call_deferred()
	Music.play_game()
	if use_hdr:
		get_viewport().use_hdr_2d = true
	var room := get_room_rect()
	_fit_room(room)
	var camera := get_node_or_null("Character/Camera2D")
	if camera != null and camera.has_method("set_bounds"):
		camera.set_bounds(room)
	if spawn_test_enemies and not test_enemies.is_empty():
		_spawn_tests()


func _exit_tree() -> void:
	if use_hdr and get_viewport() != null:
		get_viewport().use_hdr_2d = false


func get_room_rect() -> Rect2:
	if map == null or map.tile_set == null:
		return Rect2()
	var used := map.get_used_rect()
	var tile := Vector2(map.tile_set.tile_size)
	var top_left := map.to_global(Vector2(used.position) * tile)
	var bottom_right := map.to_global(Vector2(used.end) * tile)
	return Rect2(top_left, bottom_right - top_left)


func get_spawn_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	if spawn_points_root == null:
		return points
	for child in spawn_points_root.get_children():
		if child is Node2D:
			points.append((child as Node2D).global_position)
	return points


func pick_spawn_point() -> Vector2:
	var points := get_spawn_points()
	if points.is_empty():
		return get_room_rect().get_center()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var valid: Array[Vector2] = []
	for point in points:
		if player == null or point.distance_to(player.global_position) >= min_spawn_distance:
			valid.append(point)
	if valid.is_empty():
		valid = points
	if player != null and valid.size() > 2:
		valid.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(player.global_position) < b.distance_to(player.global_position))
		valid = valid.slice(0, maxi(2, ceili(valid.size() * 0.6)))
	return valid[randi() % valid.size()]


func spawn_enemy(scene: PackedScene, point: Vector2, setup: Callable = Callable()) -> Node2D:
	if scene == null:
		return null
	var enemy := scene.instantiate() as Node2D
	if enemy == null:
		return null
	var parent: Node = enemies_root if enemies_root != null else self
	var uses_telegraph := not enemy.has_method("is_underground")
	if uses_telegraph:
		await Fx.spawn_telegraph(point + _ground_offset(enemy), telegraph_time)
		if not is_inside_tree():
			enemy.free()
			return null
	enemy.position = (parent as Node2D).to_local(point) if parent is Node2D else point
	if setup.is_valid():
		setup.call(enemy)
	parent.add_child(enemy)
	if uses_telegraph:
		Fx.spawn_burst(Fx.feet_position(enemy))
	enemy_spawned.emit(enemy)
	return enemy


func _spawn_tests() -> void:
	await get_tree().create_timer(first_spawn_delay).timeout
	var used: Array[Vector2] = []
	for scene in test_enemies:
		var point := pick_spawn_point()
		for attempt in 6:
			if not used.has(point):
				break
			point = pick_spawn_point()
		used.append(point)
		spawn_enemy(scene, point)
		await get_tree().create_timer(spawn_interval).timeout


func _ground_offset(enemy: Node2D) -> Vector2:
	var shadow := enemy.get_node_or_null("Shadow") as Node2D
	if shadow != null:
		return shadow.position
	var shape := enemy.get_node_or_null("CollisionShape2D") as Node2D
	if shape != null:
		return shape.position
	return Vector2.ZERO


func _fit_room(room: Rect2) -> void:
	if room.size == Vector2.ZERO:
		return
	if fog != null:
		var local := fog.get_global_transform().affine_inverse()
		fog.polygon = PackedVector2Array([local * room.position, local * Vector2(room.end.x, room.position.y), local * room.end, local * Vector2(room.position.x, room.end.y)])
	if spores != null and spores.has_method("set_area"):
		spores.set_area(room)
	if navigation_region != null and navigation_region.navigation_polygon != null:
		var nav := navigation_region.navigation_polygon
		var inverse := navigation_region.get_global_transform().affine_inverse()
		nav.clear_outlines()
		nav.clear()
		nav.add_outline(PackedVector2Array([inverse * room.position, inverse * Vector2(room.end.x, room.position.y), inverse * room.end, inverse * Vector2(room.position.x, room.end.y)]))
		navigation_region.bake_navigation_polygon(false)


var _rebake_pending: bool = false


func request_nav_rebake() -> void:
	if _rebake_pending or navigation_region == null:
		return
	_rebake_pending = true
	await get_tree().create_timer(0.25, false).timeout
	_rebake_pending = false
	if is_inside_tree() and not navigation_region.is_baking():
		navigation_region.bake_navigation_polygon(true)
