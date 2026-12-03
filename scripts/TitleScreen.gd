extends Control

@export_file("*.tscn") var endless_scene: String = "res://scenes/main.tscn"
@export var normal_color: Color = Color(0.85, 0.85, 0.85)
@export var hover_color: Color = Color(1, 1, 1)
@export var locked_color: Color = Color(0.9, 0.1, 0.1)
@export var hover_prefix: String = "> "
@export var unavailable_text: String = "CURRENTLY UNAVAILABLE"
@export var camera_name: String = "CAM 01"
@export var glitch_interval: Vector2 = Vector2(2.5, 6.0)
@export var static_burst_interval: Vector2 = Vector2(6.0, 12.0)
@export var background_color: Color = Color(0, 0, 0)
@export var frame_color: Color = Color(1, 1, 1, 0.5)
@export var frame_margin: float = 48.0
@export var frame_corner: float = 70.0
@export var frame_thickness: float = 4.0

@onready var title_label: Label = %Title
@onready var title_red: Label = %TitleRed
@onready var title_cyan: Label = %TitleCyan
@onready var menu: Control = %Menu
@onready var play_label: Label = %Play
@onready var endless_label: Label = %Endless
@onready var credits_label: Label = %Credits
@onready var hint_label: Label = %Hint
@onready var credits_panel: Control = %CreditsPanel
@onready var back_label: Label = %Back
@onready var rec_dot: ColorRect = %RecDot
@onready var rec_label: Label = %Rec
@onready var cam_label: Label = %Cam
@onready var clock_label: Label = %Clock
@onready var crt: ColorRect = %CRT

var _options: Array[Label] = []
var _names: Array[String] = ["PLAY", "ENDLESS", "CREDITS"]
var _selected: int = 1
var _elapsed: float = 0.0
var _glitch_timer: float = 0.0
var _burst_timer: float = 0.0
var _busy: bool = false
var _crt_material: ShaderMaterial = null
var _play_base_x: float = 0.0
var _shake_tween: Tween = null
var _dev_label: Label = null


func _ready() -> void:
	_options = [play_label, endless_label, credits_label]
	for i in _options.size():
		var option := _options[i]
		option.mouse_filter = Control.MOUSE_FILTER_STOP
		option.mouse_entered.connect(_on_option_hovered.bind(i))
		option.gui_input.connect(_on_option_input.bind(i))
	back_label.mouse_filter = Control.MOUSE_FILTER_STOP
	back_label.gui_input.connect(_on_back_input)
	back_label.mouse_entered.connect(func(): back_label.modulate = hover_color)
	back_label.mouse_exited.connect(func(): back_label.modulate = normal_color)
	back_label.modulate = normal_color
	cam_label.text = camera_name
	hint_label.text = unavailable_text
	hint_label.modulate = locked_color
	credits_panel.visible = false
	_crt_material = crt.material as ShaderMaterial
	title_red.modulate.a = 0.0
	title_cyan.modulate.a = 0.0
	_glitch_timer = randf_range(glitch_interval.x, glitch_interval.y)
	_burst_timer = randf_range(static_burst_interval.x, static_burst_interval.y)
	_refresh()
	_static_burst(0.6, 0.5)
	_build_dev_label()
	Music.play_menu()


func _process(delta: float) -> void:
	_elapsed += delta
	rec_dot.visible = fmod(_elapsed, 1.0) < 0.6
	rec_label.visible = rec_dot.visible
	var total := int(_elapsed)
	clock_label.text = "%02d:%02d:%02d" % [(total / 3600 + 3) % 24, (total / 60) % 60, total % 60]
	hint_label.visible = _selected == 0 and menu.visible
	if hint_label.visible:
		hint_label.modulate.a = 0.55 + 0.45 * absf(sin(_elapsed * 4.0))
	_glitch_timer -= delta
	if _glitch_timer <= 0.0:
		_glitch_timer = randf_range(glitch_interval.x, glitch_interval.y)
		_glitch_title()
	_burst_timer -= delta
	if _burst_timer <= 0.0:
		_burst_timer = randf_range(static_burst_interval.x, static_burst_interval.y)
		_static_burst(0.25, 0.25)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background_color)
	var r := Rect2(Vector2(frame_margin, frame_margin), size - Vector2(frame_margin, frame_margin) * 2.0)
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var directions := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for i in 4:
		var c: Vector2 = corners[i]
		var d: Vector2 = directions[i]
		draw_line(c, c + Vector2(d.x * frame_corner, 0.0), frame_color, frame_thickness)
		draw_line(c, c + Vector2(0.0, d.y * frame_corner), frame_color, frame_thickness)
	var center := size * 0.5
	var cross := 18.0
	draw_line(center - Vector2(cross, 0), center + Vector2(cross, 0), Color(frame_color, frame_color.a * 0.35), 2.0)
	draw_line(center - Vector2(0, cross), center + Vector2(0, cross), Color(frame_color, frame_color.a * 0.35), 2.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_SPACE and (event as InputEventKey).ctrl_pressed:
		_toggle_dev_mode()
		get_viewport().set_input_as_handled()
		return
	if credits_panel.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
			_close_credits()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_up"):
		_select(posmod(_selected - 1, _options.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		_select(posmod(_selected + 1, _options.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_activate(_selected)
		get_viewport().set_input_as_handled()


func _on_option_hovered(index: int) -> void:
	if not _busy:
		_select(index)


func _on_option_input(event: InputEvent, index: int) -> void:
	if _busy:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_select(index)
		_activate(index)


func _on_back_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_close_credits()


func _select(index: int) -> void:
	if index == _selected:
		return
	_selected = index
	_refresh()
	_static_burst(0.08, 0.12)


func _refresh() -> void:
	for i in _options.size():
		var option := _options[i]
		var selected := i == _selected
		option.text = (hover_prefix if selected else "") + _names[i]
		if i == 0 and selected:
			option.modulate = locked_color
		else:
			option.modulate = hover_color if selected else normal_color


func _activate(index: int) -> void:
	match index:
		0:
			_shake_play()
		1:
			_start_endless()
		2:
			_open_credits()


func _shake_play() -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	else:
		_play_base_x = play_label.position.x
	_shake_tween = create_tween()
	for i in 4:
		_shake_tween.tween_property(play_label, "position:x", _play_base_x + (12.0 if i % 2 == 0 else -12.0), 0.04)
	_shake_tween.tween_property(play_label, "position:x", _play_base_x, 0.04)
	_static_burst(0.2, 0.2)


func _start_endless() -> void:
	_busy = true
	_static_burst(1.0, 0.6)
	await get_tree().create_timer(0.6).timeout
	get_tree().change_scene_to_file(endless_scene)


func _open_credits() -> void:
	_static_burst(0.5, 0.3)
	menu.visible = false
	credits_panel.visible = true


func _close_credits() -> void:
	_static_burst(0.5, 0.3)
	credits_panel.visible = false
	menu.visible = true
	_refresh()


func _glitch_title() -> void:
	var offset := Vector2(randf_range(4.0, 10.0), randf_range(-3.0, 3.0))
	var tween := create_tween()
	tween.tween_callback(func():
		title_red.position = title_label.position + offset
		title_cyan.position = title_label.position - offset
		title_red.modulate.a = 0.7
		title_cyan.modulate.a = 0.7
		_set_crt("tear_amount", 0.02))
	tween.tween_interval(randf_range(0.06, 0.18))
	tween.tween_callback(func():
		title_red.modulate.a = 0.0
		title_cyan.modulate.a = 0.0
		_set_crt("tear_amount", 0.0))


func _static_burst(amount: float, duration: float) -> void:
	if _crt_material == null:
		return
	var tween := create_tween()
	tween.tween_method(func(v: float): _set_crt("static_amount", v), amount, 0.0, duration)


func _set_crt(parameter: String, value: float) -> void:
	if _crt_material != null:
		_crt_material.set_shader_parameter(parameter, value)


func _build_dev_label() -> void:
	_dev_label = Label.new()
	_dev_label.text = "MODO DESARROLLADOR  ·  F1 EN PARTIDA"
	_dev_label.add_theme_font_size_override("font_size", 34)
	_dev_label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.45))
	_dev_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_dev_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_dev_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dev_label.position -= Vector2(frame_margin + 30.0, frame_margin + 20.0)
	_dev_label.visible = DevMode.enabled
	add_child(_dev_label)


func _toggle_dev_mode() -> void:
	DevMode.set_enabled(not DevMode.enabled)
	_dev_label.visible = DevMode.enabled
	_static_burst(0.9, 0.35)
	Sfx.play(&"AbrirInventario" if DevMode.enabled else &"CerrarInventario")
	if DevMode.enabled:
		var tween := create_tween()
		_dev_label.modulate.a = 0.0
		tween.tween_property(_dev_label, "modulate:a", 1.0, 0.08)
		tween.tween_property(_dev_label, "modulate:a", 0.3, 0.08)
		tween.tween_property(_dev_label, "modulate:a", 1.0, 0.08)
