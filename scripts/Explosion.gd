extends Node2D

@export var radius: float = 300.0
@export var pixel: float = 10.0
@export var blood: bool = false
@export var fireball_time: float = 0.55
@export var ring_time: float = 0.35
@export var smoke_time: float = 3.2
@export var ember_count: int = 16

const FIRE := [Color(5.0, 4.6, 3.6), Color(4.2, 3.0, 1.0), Color(3.2, 1.5, 0.35), Color(2.0, 0.55, 0.12), Color(0.9, 0.18, 0.06), Color(0.25, 0.08, 0.06)]
const GORE := [Color(4.0, 2.4, 2.2), Color(3.2, 0.6, 0.5), Color(2.2, 0.15, 0.12), Color(1.3, 0.04, 0.05), Color(0.7, 0.0, 0.02), Color(0.25, 0.0, 0.01)]

var _time: float = 0.0
var _noise := FastNoiseLite.new()
var _embers: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []


func _ready() -> void:
	z_index = 15
	_noise.seed = randi()
	_noise.frequency = 0.08
	for i in ember_count:
		var angle := randf() * TAU
		_embers.append({"pos": Vector2.ZERO, "vel": Vector2.from_angle(angle) * randf_range(radius * 1.2, radius * 3.2), "h": randf_range(20.0, 80.0), "vh": randf_range(300.0, 900.0), "life": randf_range(0.6, 1.3), "trail": []})
	for i in 9:
		_puffs.append({"pos": Vector2(randf_range(-0.35, 0.35), randf_range(-0.2, 0.2)) * radius, "vel": Vector2(randf_range(-30.0, 30.0), randf_range(-110.0, -50.0)), "size": randf_range(0.18, 0.3) * radius, "delay": randf_range(0.15, 0.5), "seed": randf() * 100.0})


func _process(delta: float) -> void:
	_time += delta
	for e in _embers:
		if e["life"] <= 0.0:
			continue
		e["life"] -= delta
		e["vh"] -= 2200.0 * delta
		e["h"] = maxf(e["h"] + e["vh"] * delta, 0.0)
		e["vel"] *= 0.985
		e["pos"] += e["vel"] * delta
		var trail: Array = e["trail"]
		trail.push_front(e["pos"] - Vector2(0.0, e["h"]))
		if trail.size() > 5:
			trail.pop_back()
		if randf() < delta * 6.0 and not blood:
			Fx.smoke(global_position + e["pos"] - Vector2(0.0, e["h"]), Vector2(0.0, -40.0))
	for p in _puffs:
		if _time > p["delay"]:
			p["pos"] += p["vel"] * delta
			p["vel"] *= 0.99
	if _time > maxf(smoke_time, fireball_time) + 0.2:
		queue_free()
		return
	queue_redraw()


func _cell(point: Vector2, color: Color, size: float = 1.0) -> void:
	draw_rect(Rect2(Vector2(snappedf(point.x, pixel), snappedf(point.y, pixel)), Vector2(pixel, pixel) * size), color)


func _draw() -> void:
	var palette: Array = GORE if blood else FIRE
	if _time < ring_time:
		var t := _time / ring_time
		var r := radius * (0.3 + 1.1 * (1.0 - pow(1.0 - t, 3.0)))
		var alpha := 1.0 - t
		var steps := int(TAU * r / pixel)
		var ring_color: Color = palette[1] if not blood else palette[2]
		for i in steps:
			var a := TAU * float(i) / float(steps)
			var p := Vector2.from_angle(a) * Vector2(r, r * 0.6)
			_cell(p, Color(ring_color, alpha))
			if i % 2 == 0:
				_cell(p * 0.93, Color(ring_color, alpha * 0.5))
	for p in _puffs:
		var local_t: float = _time - p["delay"]
		if local_t <= 0.0:
			continue
		var life := local_t / smoke_time
		if life >= 1.0:
			continue
		var size: float = p["size"] * (1.0 + life * 1.6)
		var shade := lerpf(0.28, 0.12, life)
		var color := Color(shade * (1.4 if blood else 1.0), shade * 0.85, shade * 0.85, (1.0 - life) * 0.75)
		var center: Vector2 = p["pos"]
		var n := int(size / pixel)
		for y in range(-n, n + 1):
			for x in range(-n, n + 1):
				var d := Vector2(x, y).length() / float(maxi(n, 1))
				if d + _noise.get_noise_3d(x * 3.0, y * 3.0, p["seed"] + _time * 20.0) * 0.35 < 1.0:
					_cell(center + Vector2(x, y) * pixel, color)
	if _time < fireball_time:
		var t := _time / fireball_time
		var grow := 1.0 - pow(1.0 - minf(t * 2.2, 1.0), 3.0)
		var r := radius * 0.62 * grow * (1.0 - 0.35 * maxf(t - 0.5, 0.0))
		var n := int(r / pixel) + 1
		for y in range(-n, n + 1):
			for x in range(-n, n + 1):
				var offset := Vector2(x, y) * pixel
				var d := offset.length() / maxf(r, 1.0)
				var wobble := _noise.get_noise_3d(x * 7.0, y * 7.0, _time * 160.0) * 0.45
				var value := d + wobble * 0.6
				if value >= 1.0:
					continue
				var heat := clampf(value * 0.75 + t * 1.15 - 0.15, 0.0, 0.999)
				var index := int(heat * float(palette.size() - 1))
				var color: Color = palette[index]
				if t > 0.7:
					color.a = clampf((1.0 - t) / 0.3, 0.0, 1.0)
				_cell(offset - Vector2(0.0, r * 0.25 * t), color)
	for e in _embers:
		if e["life"] <= 0.0:
			continue
		var trail: Array = e["trail"]
		for i in trail.size():
			var c: Color = palette[mini(i + 1, palette.size() - 1)]
			c.a = clampf(e["life"] * 2.0, 0.0, 1.0) * (1.0 - float(i) / float(trail.size()))
			_cell(trail[i], c)
