class_name SlotUI
extends Control

signal pressed(slot: SlotUI, button: int)

@export var icon_rect: TextureRect
@export var amount_label: Label
@export var name_label: Label
@export var key_label: Label
@export var selected_marker: CanvasItem

var index: int = -1
var _lock: Control = null
var _fist: TextureRect = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ignore_mouse_on_children(self)
	set_selected(false)


func _ignore_mouse_on_children(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse_on_children(child)


func show_stack(stack: ItemStack) -> void:
	var has_item := stack != null
	if icon_rect != null:
		icon_rect.texture = stack.item.icon if has_item else null
	if amount_label != null:
		amount_label.text = str(stack.amount) if has_item and stack.amount > 1 else ""
	if name_label != null:
		name_label.text = stack.item.display_name.left(4) if has_item and stack.item.icon == null else ""


func set_locked(value: bool, lock_texture: Texture2D = null) -> void:
	if value and _lock == null:
		_lock = Control.new()
		_lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lock.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_lock)
		var shade := ColorRect.new()
		shade.color = Color(0.05, 0.0, 0.01, 0.7)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		_lock.add_child(shade)
		if lock_texture != null:
			var icon := TextureRect.new()
			icon.texture = lock_texture
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.anchor_left = 0.28
			icon.anchor_top = 0.25
			icon.anchor_right = 0.72
			icon.anchor_bottom = 0.75
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_lock.add_child(icon)
	if _lock != null:
		_lock.visible = value
	if key_label != null:
		key_label.visible = not value


func set_fist(value: bool, fist_texture: Texture2D = null) -> void:
	if value and _fist == null and fist_texture != null:
		_fist = TextureRect.new()
		_fist.texture = fist_texture
		_fist.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_fist.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fist.anchor_left = 0.2
		_fist.anchor_top = 0.2
		_fist.anchor_right = 0.8
		_fist.anchor_bottom = 0.8
		_fist.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_fist.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(_fist)
	if _fist != null:
		_fist.visible = value


func set_selected(value: bool) -> void:
	if selected_marker != null:
		selected_marker.visible = value


func set_key_text(text: String) -> void:
	if key_label != null:
		key_label.text = text


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			pressed.emit(self, event.button_index)
			accept_event()