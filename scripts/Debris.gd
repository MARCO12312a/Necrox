extends Node2D

var _pieces: Array[Dictionary] = []
var _pixel: float = 10.0
var _time: float = 0.0
@export var lifetime: float = 5.0


func burst(origin: Vector2, colors: Array[Color], count: int, pixel: float) -> void:
	_pixel = pixel
	z_index = -9
	for i in count:
		var angle := randf() * TAU
		var speed := randf_range(200.0, 700.0)
		_pieces.append({
			"pos": origin + Vector2(randf_range(-30, 30), randf_range(-20, 20)),
			"vel": Vector2.from_angle(angle) * speed,
			"h": -origin.y,
			"vh": randf_range(300.0, 900.0),
			"color": colors[randi() % colors.size()],
			"size": Vector2(randi_range(1, 2), 1) * pixel,
			"rest": false,
		})
		_pieces[-1]["pos"].y = 0.0
	z_index = 0


func _process(delta: float) -> void:
	_time += delta
	for p in _pieces:
		if p["rest"]:
			continue
		p["vh"] -= 2600.0 * delta
		p["h"] += p["vh"] * delta
		p["pos"] += p["vel"] * delta
		p["vel"] *= 0.97
		if p["h"] <= 0.0:
			p["h"] = 0.0
			if absf(p["vh"]) < 150.0:
				p["rest"] = true
			else:
				p["vh"] = -p["vh"] * 0.35
				p["vel"] *= 0.5
	if _time > lifetime:
		modulate.a = maxf(0.0, 1.0 - (_time - lifetime))
		if modulate.a <= 0.0:
			queue_free()
	queue_redraw()


func _draw() -> void:
	for p in _pieces:
		var pos: Vector2 = p["pos"] - Vector2(0.0, p["h"])
		draw_rect(Rect2(Vector2(snappedf(pos.x, _pixel), snappedf(pos.y, _pixel)), p["size"]), p["color"])
