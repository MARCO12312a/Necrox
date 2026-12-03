extends Camera2D

@export var offset_strth: float = 0.15
@export var speed: float = 8.0
@export var max_offset: float = 250.0
@export var clamp_to_bounds: bool = true

var current_mouse_offset: Vector2 = Vector2.ZERO
var _bounds: Rect2 = Rect2()


func set_bounds(rect: Rect2) -> void:
	_bounds = rect


func _process(delta: float) -> void:
	var viewport_size := get_viewport_rect().size
	var mouse_delta := get_viewport().get_mouse_position() - viewport_size / 2.0
	mouse_delta = mouse_delta.limit_length(max_offset / offset_strth)
	current_mouse_offset = current_mouse_offset.lerp(mouse_delta * offset_strth, speed * delta)
	var target := current_mouse_offset
	if clamp_to_bounds and _bounds.size != Vector2.ZERO:
		target = _clamped(target, viewport_size)
	var shake: Vector2 = CameraShake.consume_shake(delta)
	offset = target + shake


func _clamped(desired: Vector2, viewport_size: Vector2) -> Vector2:
	var half := viewport_size / zoom / 2.0
	var center := global_position + desired
	var low := _bounds.position + half
	var high := _bounds.end - half
	center.x = _bounds.get_center().x if low.x > high.x else clampf(center.x, low.x, high.x)
	center.y = _bounds.get_center().y if low.y > high.y else clampf(center.y, low.y, high.y)
	return center - global_position
