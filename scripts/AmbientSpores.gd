extends Node2D

@export var area: Rect2 = Rect2(0, 0, 4620, 3300)
@export var count: int = 70
@export var color: Color = Color(1.0, 0.84, 0.7, 0.6)
@export var drift_speed: Vector2 = Vector2(6.0, 22.0)
@export var wobble: float = 40.0
@export var big_chance: float = 0.15
@export var twinkle_speed: float = 1.3
@export var pixel: float = 10.0

var _pos: PackedVector2Array = PackedVector2Array()
var _vel: PackedVector2Array = PackedVector2Array()
var _phase: PackedFloat32Array = PackedFloat32Array()
var _size: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0


func _ready() -> void:
	rebuild()


func set_area(rect: Rect2) -> void:
	area = rect
	rebuild()


func rebuild() -> void:
	_pos.resize(count)
	_vel.resize(count)
	_phase.resize(count)
	_size.resize(count)
	for i in count:
		_pos[i] = area.position + Vector2(randf() * area.size.x, randf() * area.size.y)
		_vel[i] = Vector2(randf_range(-drift_speed.x, drift_speed.x), -randf_range(drift_speed.x, drift_speed.y))
		_phase[i] = randf() * TAU
		_size[i] = pixel * 2.0 if randf() < big_chance else pixel


func _process(delta: float) -> void:
	_time += delta
	for i in count:
		var p := _pos[i] + _vel[i] * delta
		if p.y < area.position.y:
			p.y = area.end.y
			p.x = area.position.x + randf() * area.size.x
		if p.x < area.position.x:
			p.x = area.end.x
		elif p.x > area.end.x:
			p.x = area.position.x
		_pos[i] = p
	queue_redraw()


func _draw() -> void:
	for i in count:
		var p := _pos[i] + Vector2(sin(_time * 0.7 + _phase[i]) * wobble, 0.0)
		var a := color.a * (0.45 + 0.55 * (0.5 + 0.5 * sin(_time * twinkle_speed + _phase[i] * 2.0)))
		var cell := Vector2(floorf(p.x / pixel) * pixel, floorf(p.y / pixel) * pixel)
		draw_rect(Rect2(cell, Vector2(_size[i], _size[i])), Color(color, a))
