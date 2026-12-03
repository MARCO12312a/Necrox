extends Control

@export var label: Label
@export var head_offset: float = 250.0
@export var low_ratio: float = 0.25
@export var reload_text: String = "RECARGA"
@export var empty_text: String = "SIN BALAS"
@export var low_color: Color = Color(1.0, 0.92, 0.6)
@export var urgent_color: Color = Color(1.0, 0.3, 0.25)
@export var bar_size: Vector2 = Vector2(120, 10)
@export var bar_color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var bar_back_color: Color = Color(0.0, 0.0, 0.0, 0.6)

var _player: Node2D = null
var _time: float = 0.0
var _anchor: Vector2 = Vector2.ZERO
var _show_bar: bool = false
var _progress: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_time += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	_show_bar = false
	var text := ""
	var color := low_color
	var blink := 1.0
	if _player != null and _player.has_method("get_weapon"):
		var weapon: WeaponBase = _player.get_weapon()
		if weapon != null and is_instance_valid(weapon) and weapon.uses_ammo():
			var capacity := maxi(weapon.get_magazine_size(), 1)
			var current := weapon.get_magazine()
			if weapon.is_reloading():
				_show_bar = true
				_progress = weapon.reload_progress()
			elif current <= 0 and weapon.get_reserve() == 0:
				text = empty_text
				color = urgent_color
				blink = 2.0
			elif current <= 0:
				text = reload_text
				color = urgent_color
				blink = 6.0
			elif current <= int(ceil(capacity * low_ratio)):
				text = reload_text
				blink = 3.0
		var world := _player.global_position + Vector2(0.0, -head_offset)
		_anchor = get_viewport().get_canvas_transform() * world
	if label != null:
		label.visible = text != "" and fmod(_time * blink, 1.0) < 0.6
		label.text = text
		label.modulate = color
		label.position = (_anchor - Vector2(label.size.x * 0.5, label.size.y)).floor()
	queue_redraw()


func _draw() -> void:
	if not _show_bar:
		return
	var origin := (_anchor - Vector2(bar_size.x * 0.5, bar_size.y)).floor()
	draw_rect(Rect2(origin - Vector2(4, 4), bar_size + Vector2(8, 8)), bar_back_color)
	draw_rect(Rect2(origin, Vector2(bar_size.x, 2)), bar_color * Color(1, 1, 1, 0.4))
	draw_rect(Rect2(origin + Vector2(0, bar_size.y - 2), Vector2(bar_size.x, 2)), bar_color * Color(1, 1, 1, 0.4))
	var x := floorf(bar_size.x * _progress)
	draw_rect(Rect2(origin + Vector2(x - 3, -6), Vector2(6, bar_size.y + 12)), bar_color)
