extends Control

@export var bullet_texture: Texture2D
@export var infinity_texture: Texture2D
@export var reserve_label: Label
@export var name_label: Label
@export var pixel_scale: float = 4.0
@export var gap: float = 4.0
@export var rows_per_column: int = 15
@export var max_columns: int = 4
@export var full_color: Color = Color.WHITE
@export var empty_color: Color = Color(1.0, 1.0, 1.0, 0.16)
@export var low_color: Color = Color(1.0, 0.4, 0.35)
@export var reload_color: Color = Color(1.0, 1.0, 1.0, 0.55)
@export var low_ratio: float = 0.25

var _player: Node = null
var _weapon: WeaponBase = null
var _top: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	_weapon = null
	if _player != null and _player.has_method("get_weapon"):
		_weapon = _player.get_weapon()
	var show := _weapon != null and is_instance_valid(_weapon) and _weapon.uses_ammo()
	visible = show
	if not show:
		return
	queue_redraw()
	_update_labels()


func _update_labels() -> void:
	var reserve := _weapon.get_reserve()
	if reserve_label != null:
		reserve_label.text = "" if reserve < 0 else str(reserve)
		reserve_label.modulate = low_color if reserve == 0 else Color.WHITE
		reserve_label.position = Vector2(size.x - reserve_label.size.x, _top - reserve_label.size.y - 6.0)
	if name_label != null:
		name_label.text = _weapon.get_weapon_name()
		var above := reserve_label.size.y + 6.0 if reserve_label != null else 0.0
		name_label.position = Vector2(size.x - name_label.size.x, _top - above - name_label.size.y - 2.0)


func _draw() -> void:
	if _weapon == null or bullet_texture == null:
		return
	var capacity := maxi(_weapon.get_magazine_size(), 1)
	var current := _weapon.get_magazine()
	var reloading := _weapon.is_reloading()
	var tex_size := bullet_texture.get_size() * pixel_scale
	var step := tex_size.y + gap
	var rows := mini(capacity, rows_per_column)
	var columns := int(ceil(float(capacity) / float(rows)))
	var low := current <= int(ceil(capacity * low_ratio))
	if columns > max_columns:
		_draw_bar(capacity, current, reloading, low, tex_size)
	else:
		for i in capacity:
			var column := i / rows
			var row := i % rows
			var pos := Vector2(size.x - tex_size.x - column * (tex_size.x + gap * 2.0), size.y - tex_size.y - row * step)
			var color := empty_color
			if reloading:
				color = reload_color if float(i) < _weapon.reload_progress() * capacity else empty_color
			elif i < current:
				color = low_color if low else full_color
			draw_texture_rect(bullet_texture, Rect2(pos.floor(), tex_size), false, color)
		_top = size.y - rows * step
	var reserve := _weapon.get_reserve()
	if reserve < 0 and infinity_texture != null:
		var inf_size := infinity_texture.get_size() * pixel_scale
		draw_texture_rect(infinity_texture, Rect2(Vector2(size.x - inf_size.x, _top - inf_size.y - 8.0).floor(), inf_size), false, full_color)
		_top -= inf_size.y + 8.0


func _draw_bar(capacity: int, current: int, reloading: bool, low: bool, tex_size: Vector2) -> void:
	var height := rows_per_column * (tex_size.y + gap)
	var width := tex_size.x * 0.6
	var rect := Rect2(Vector2(size.x - width, size.y - height), Vector2(width, height))
	draw_rect(rect, empty_color)
	var ratio := _weapon.reload_progress() if reloading else float(current) / float(capacity)
	var fill := Rect2(Vector2(rect.position.x, rect.end.y - height * ratio), Vector2(width, height * ratio))
	draw_rect(fill, reload_color if reloading else (low_color if low else full_color))
	_top = rect.position.y
