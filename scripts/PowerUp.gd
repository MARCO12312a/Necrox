extends Node2D

var kind: int = 0
var manager: Node = null
var icons: Texture2D = null
var frame_count: int = 5
var color: Color = Color.WHITE
var life: float = 20.0
var pickup_radius: float = 140.0
var icon_scale: float = 8.0

var _time: float = 0.0
var _light: PointLight2D = null
var _player: Node2D = null


func _ready() -> void:
	z_index = 25
	z_as_relative = false
	var material_unshaded := CanvasItemMaterial.new()
	material_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = material_unshaded
	_light = PointLight2D.new()
	_light.texture = Fx.soft_light_texture()
	_light.texture_scale = 2.4
	_light.color = color
	_light.energy = 1.2
	add_child(_light)
	scale = Vector2.ZERO
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_time += delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	visible = life > 5.0 or fmod(_time * (4.0 if life > 2.0 else 9.0), 1.0) < 0.6
	_light.energy = 1.0 + 0.4 * sin(_time * 5.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player != null and Fx.feet_position(_player).distance_to(global_position) <= pickup_radius:
		if manager != null and manager.has_method("activate"):
			manager.activate(kind)
		Fx.flash_light(global_position, color, 2.5, 400.0, 0.3)
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if icons == null:
		return
	var bob := floorf(sin(_time * 3.0) * 1.5) * 10.0
	var size := Vector2(float(icons.get_width()) / float(frame_count), float(icons.get_height()))
	var draw_size := size * icon_scale
	var origin := Vector2(-draw_size.x * 0.5, -draw_size.y - 40.0 + bob).floor()
	draw_rect(Rect2(Vector2(-60, -6), Vector2(120, 12)), Color(0, 0, 0, 0.35))
	var outline := Color(color.r * 0.5, color.g * 0.5, color.b * 0.5, 0.9)
	for offset in [Vector2(-10, 0), Vector2(10, 0), Vector2(0, -10), Vector2(0, 10)]:
		draw_texture_rect_region(icons, Rect2(origin + offset, draw_size), Rect2(Vector2(kind * size.x, 0.0), size), Color(outline, 0.6))
	draw_texture_rect_region(icons, Rect2(origin, draw_size), Rect2(Vector2(kind * size.x, 0.0), size), Color(1.3, 1.3, 1.3))
