extends CanvasLayer

signal closed

@export var icon_scale: float = 8.0
@export var card_size: Vector2 = Vector2(380, 430)
@export var card_color: Color = Color(0.12, 0.02, 0.03, 0.95)
@export var card_border: Color = Color(0.55, 0.08, 0.1)
@export var card_hover_border: Color = Color(1.0, 0.35, 0.3)
@export var choose_sound: AudioStreamPlayer
@export var resume_delay: float = 0.2

var _manager: Node = null
var _options: Array[int] = []
var _cards: Array[PanelContainer] = []
var _root: Control = null
var _choosing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 4
	visible = false


func open(options: Array[int], manager: Node) -> void:
	_manager = manager
	_options = options
	_build()
	visible = true
	_choosing = true
	get_tree().paused = true


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_cards.clear()
	var screen := get_viewport().get_visible_rect().size
	_root = Control.new()
	add_child(_root)
	_root.position = Vector2.ZERO
	_root.size = screen
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.0, 0.01, 0.75)
	_root.add_child(shade)
	shade.position = Vector2.ZERO
	shade.size = screen
	var center := CenterContainer.new()
	_root.add_child(center)
	center.position = Vector2.ZERO
	center.size = screen
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 40)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)
	var title := _label("ELIGE UNA MUTACIÓN", 64, Color(1.0, 0.25, 0.2))
	column.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 48)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	for i in _options.size():
		var card := _card(_options[i], i)
		row.add_child(card)
		_cards.append(card)
	column.add_child(_label("CLIC O TECLAS 1 - %d" % _options.size(), 26, Color(0.75, 0.7, 0.7)))
	column.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(column, "modulate:a", 1.0, 0.25)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	return label


func _card(id: int, index: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = card_size
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _style(card_border))
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	card.add_child(box)
	box.add_child(_label(str(index + 1), 28, Color(0.6, 0.5, 0.5)))
	var icon := TextureRect.new()
	if _manager.icons != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = _manager.icons
		var frame := float(_manager.icons.get_height())
		atlas.region = Rect2(float(id) * frame, 0.0, frame, frame)
		icon.texture = atlas
		icon.custom_minimum_size = Vector2(frame, frame) * icon_scale
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.add_child(icon)
	box.add_child(_label(_manager.NAMES[id], 36, Color(1.0, 0.85, 0.6)))
	var desc := _label(_manager.DESCRIPTIONS[id], 24, Color(0.92, 0.88, 0.84))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(card_size.x - 40.0, 0)
	box.add_child(desc)
	card.pivot_offset = card_size * 0.5
	card.mouse_entered.connect(func(): _hover(card, true))
	card.mouse_exited.connect(func(): _hover(card, false))
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_choose(index))
	return card


func _style(border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = card_color
	style.border_color = border
	style.set_border_width_all(6)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	return style


func _hover(card: PanelContainer, on: bool) -> void:
	if not _choosing:
		return
	card.add_theme_stylebox_override("panel", _style(card_hover_border if on else card_border))
	var tween := card.create_tween()
	tween.tween_property(card, "scale", Vector2.ONE * (1.06 if on else 1.0), 0.1)


func _unhandled_input(event: InputEvent) -> void:
	if not _choosing or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	if key >= KEY_1 and key < KEY_1 + _options.size():
		_choose(key - KEY_1)
		get_viewport().set_input_as_handled()


func _choose(index: int) -> void:
	if not _choosing or index < 0 or index >= _options.size():
		return
	_choosing = false
	var id := _options[index]
	if choose_sound != null:
		choose_sound.play()
	var card := _cards[index]
	var tween := create_tween()
	tween.tween_property(card, "scale", Vector2.ONE * 1.15, 0.12)
	for i in _cards.size():
		if i != index:
			tween.parallel().tween_property(_cards[i], "modulate:a", 0.0, 0.2)
	tween.tween_interval(0.35)
	tween.tween_property(_root, "modulate:a", 0.0, 0.2)
	await tween.finished
	_manager.add(id)
	visible = false
	get_tree().call_group("game_hud", "announce", _manager.NAMES[id], _manager.DESCRIPTIONS[id].to_upper(), Color(1.0, 0.3, 0.25))
	await get_tree().create_timer(resume_delay, true, false, true).timeout
	get_tree().paused = false
	closed.emit()
