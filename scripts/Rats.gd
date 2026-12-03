extends Node2D

@export var max_rats: int = 5
@export var spawn_interval: Vector2 = Vector2(4.0, 10.0)
@export var walk_speed: float = 150.0
@export var flee_speed: float = 720.0
@export var scare_distance: float = 420.0
@export var flee_time: float = 1.4
@export var pixel: float = 10.0
@export var body_color: Color = Color(0.25, 0.19, 0.2)
@export var belly_color: Color = Color(0.36, 0.28, 0.28)
@export var tail_color: Color = Color(0.78, 0.5, 0.52)
@export var eye_color: Color = Color(1.6, 0.1, 0.1)
@export_flags_2d_physics var wall_mask: int = 1

var spots: Array[Vector2] = []
var _rats: Array[Dictionary] = []
var _timer: float = 2.0
var _time: float = 0.0


func _ready() -> void:
	z_index = -7


func _physics_process(delta: float) -> void:
	_time += delta
	_timer -= delta
	if _timer <= 0.0:
		_timer = randf_range(spawn_interval.x, spawn_interval.y)
		if _rats.size() < max_rats and not spots.is_empty():
			_spawn()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for i in range(_rats.size() - 1, -1, -1):
		var rat := _rats[i]
		rat["life"] += delta
		if player != null:
			var d: float = rat["pos"].distance_to(player.global_position)
			if player.get("current_state") == 1 and d < 90.0:
				_squash(i)
				continue
			if d < scare_distance and rat["state"] != "flee":
				_start_flee(rat, rat["pos"] - player.global_position)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if rat["state"] != "flee" and (enemy as Node2D).global_position.distance_to(rat["pos"]) < 260.0:
				_start_flee(rat, rat["pos"] - (enemy as Node2D).global_position)
				break
		match rat["state"]:
			"walk":
				var to: Vector2 = rat["target"] - rat["pos"]
				if to.length() < 12.0:
					rat["state"] = "idle"
					rat["timer"] = randf_range(0.5, 2.5)
				else:
					rat["vel"] = to.normalized() * walk_speed
			"idle":
				rat["vel"] = Vector2.ZERO
				rat["timer"] -= delta
				if rat["timer"] <= 0.0:
					_pick_target(rat)
			"flee":
				rat["timer"] -= delta
				if rat["timer"] <= 0.0:
					_rats.remove_at(i)
					continue
		var step: Vector2 = rat["vel"] * delta
		if step != Vector2.ZERO and _blocked(rat["pos"], rat["pos"] + step * 3.0):
			if rat["state"] == "flee":
				rat["vel"] = rat["vel"].rotated(PI * 0.5 * (1.0 if randf() < 0.5 else -1.0))
			else:
				_pick_target(rat)
			step = Vector2.ZERO
		rat["pos"] += step
		if rat["vel"].x != 0.0:
			rat["face"] = signf(rat["vel"].x)
	queue_redraw()


func _spawn() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for attempt in 6:
		var spot: Vector2 = spots[randi() % spots.size()]
		if player != null and spot.distance_to(player.global_position) < scare_distance * 1.6:
			continue
		var rat := {"pos": spot, "vel": Vector2.ZERO, "state": "idle", "timer": randf_range(0.3, 1.0), "target": spot, "face": 1.0, "life": 0.0, "seed": randf() * 10.0}
		_rats.append(rat)
		return


func _pick_target(rat: Dictionary) -> void:
	for attempt in 5:
		var target: Vector2 = rat["pos"] + Vector2.from_angle(randf() * TAU) * randf_range(150.0, 520.0)
		if not _blocked(rat["pos"], target):
			rat["target"] = target
			rat["state"] = "walk"
			return
	rat["state"] = "idle"
	rat["timer"] = randf_range(0.5, 1.5)


func _start_flee(rat: Dictionary, away: Vector2) -> void:
	rat["state"] = "flee"
	rat["timer"] = flee_time
	rat["vel"] = away.normalized().rotated(randf_range(-0.4, 0.4)) * flee_speed


func _blocked(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, wall_mask)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _squash(index: int) -> void:
	var pos: Vector2 = _rats[index]["pos"]
	_rats.remove_at(index)
	Fx.blood_spray(pos + Vector2(0, -10), pos.y, Vector2.from_angle(randf() * TAU), 0.5)
	Sfx.play(&"GolpeCarne", pos, 1.8)


func _draw() -> void:
	for rat in _rats:
		var alpha := 1.0
		if rat["state"] == "flee":
			alpha = clampf(rat["timer"] / 0.4, 0.0, 1.0)
		alpha = minf(alpha, clampf(rat["life"] / 0.3, 0.0, 1.0))
		var face: float = rat["face"]
		var base := Vector2(snappedf(rat["pos"].x, pixel), snappedf(rat["pos"].y, pixel))
		var moving: bool = rat["vel"].length() > 1.0
		var step := 1 if moving and int(_time * (18.0 if rat["state"] == "flee" else 9.0)) % 2 == 0 else 0
		var body := Color(body_color, alpha)
		_px(base, face, -3, -2, 5, 2, body)
		_px(base, face, -2, -3, 3, 1, body)
		_px(base, face, 2, -2, 2, 1, body)
		_px(base, face, 3, -1, 1, 1, Color(belly_color, alpha))
		_px(base, face, 2, -3, 1, 1, Color(tail_color, alpha))
		_px(base, face, 3, -2, 1, 1, Color(eye_color, alpha))
		_px(base, face, -4, -1 - step, 1, 1, Color(tail_color, alpha))
		_px(base, face, -5, -1 + step, 1, 1, Color(tail_color, alpha))
		_px(base, face, -1 + step, 0, 1, 1, body)
		_px(base, face, 1 - step, 0, 1, 1, body)


func _px(base: Vector2, face: float, x: int, y: int, w: int, h: int, color: Color) -> void:
	var left := float(x) if face > 0.0 else float(-x - w)
	draw_rect(Rect2(base + Vector2(left, y) * pixel, Vector2(w, h) * pixel), color)
