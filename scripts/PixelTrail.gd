extends Node2D

@export var length: float = 90.0
@export var color: Color = Color(1.6, 0.8, 0.3, 0.7)
@export var pixel: float = 10.0

var _origin: Vector2 = Vector2.ZERO
var _started: bool = false
var _host: Node2D = null


func _ready() -> void:
	_host = get_parent() as Node2D
	top_level = true
	global_position = Vector2.ZERO
	global_rotation = 0.0


func _physics_process(_delta: float) -> void:
	if _host == null:
		return
	if not _started:
		_started = true
		_origin = _host.global_position
	queue_redraw()


func _draw() -> void:
	if _host == null or not _started:
		return
	var head := _host.global_position
	var dir := Vector2.RIGHT.rotated(_host.global_rotation)
	var span := minf(length, head.distance_to(_origin))
	var steps := int(span / pixel)
	for i in steps:
		var t := float(i) / float(maxi(steps, 1))
		var point := head - dir * (float(i) * pixel + pixel)
		var cell := Vector2(floorf(point.x / pixel) * pixel, floorf(point.y / pixel) * pixel)
		draw_rect(Rect2(cell, Vector2(pixel, pixel)), Color(color, color.a * (1.0 - t)))
