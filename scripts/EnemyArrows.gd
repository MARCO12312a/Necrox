extends Control

@export var color: Color = Color(1.0, 0.16, 0.12)
@export var edge_margin: float = 70.0
@export var arrow_size: float = 34.0
@export var pixel: float = 6.0
@export var pulse_speed: float = 5.0

var _director: Node = null
var _time: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	if _director == null or not is_instance_valid(_director):
		_director = get_tree().get_first_node_in_group("wave_director")
	queue_redraw()


func _draw() -> void:
	if _director == null or not _director.has_method("is_final_stretch") or not _director.is_final_stretch():
		return
	var view := get_viewport_rect()
	var to_screen := get_viewport().get_canvas_transform()
	var center := view.size * 0.5
	var inner := Rect2(Vector2(edge_margin, edge_margin), view.size - Vector2(edge_margin, edge_margin) * 2.0)
	var alpha := 0.65 + 0.35 * sin(_time * pulse_speed)
	for enemy in _director.remaining_enemies():
		if not enemy.visible:
			continue
		var target := to_screen * Fx.body_center(enemy)
		if view.grow(-20.0).has_point(target):
			continue
		var dir := (target - center).normalized()
		var point := _edge_point(center, dir, inner)
		_draw_arrow(point, dir, Color(color, alpha))


func _edge_point(center: Vector2, dir: Vector2, rect: Rect2) -> Vector2:
	var t := INF
	if dir.x > 0.0:
		t = minf(t, (rect.end.x - center.x) / dir.x)
	elif dir.x < 0.0:
		t = minf(t, (rect.position.x - center.x) / dir.x)
	if dir.y > 0.0:
		t = minf(t, (rect.end.y - center.y) / dir.y)
	elif dir.y < 0.0:
		t = minf(t, (rect.position.y - center.y) / dir.y)
	return center + dir * t


func _draw_arrow(at: Vector2, dir: Vector2, tint: Color) -> void:
	var side := dir.orthogonal()
	var tip := at + dir * arrow_size * 0.6
	var back := at - dir * arrow_size * 0.5
	var shadow := Color(0.0, 0.0, 0.0, tint.a * 0.6)
	var points := PackedVector2Array([tip, back + side * arrow_size * 0.55, back + dir * arrow_size * 0.15, back - side * arrow_size * 0.55])
	var offset_points := PackedVector2Array()
	for p in points:
		offset_points.append(p + Vector2(4, 4))
	draw_colored_polygon(offset_points, shadow)
	draw_colored_polygon(points, tint)
	draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), Color(0.25, 0.0, 0.0, tint.a), 3.0)
