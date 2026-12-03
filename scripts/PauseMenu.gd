extends CanvasLayer

const MUTATIONS := preload("res://scripts/MutationManager.gd")
const POWERUPS := preload("res://scripts/PowerUpManager.gd")

@export_file("*.tscn") var menu_scene: String = "res://scenes/TitleScreen.tscn"
@export var background_color: Color = Color(0.02, 0.0, 0.01, 0.78)
@export var accent_color: Color = Color(0.85, 0.12, 0.1)
@export var text_color: Color = Color(0.88, 0.84, 0.82)
@export var title_size: int = 110
@export var button_size: int = 46
@export var small_size: int = 34

var _root: Control = null
var _main: VBoxContainer = null
var _controls: VBoxContainer = null
var _hacks: VBoxContainer = null
var _hacks_button: Button = null
var _bind_buttons: Dictionary = {}
var _waiting_action: String = ""
var _open: bool = false
var _god_check: CheckButton = null
var _ammo_check: CheckButton = null
var _credits_check: CheckButton = null
var _wave_spin: SpinBox = null
var _weapon_option: OptionButton = null
var _mutation_option: OptionButton = null
var _powerup_option: OptionButton = null
var _weapons: Array[ItemData] = []


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false
	Controls.changed.connect(_refresh_bindings)
	DevMode.hacks_changed.connect(_refresh_hacks)


func is_open() -> bool:
	return _open


func _unhandled_input(event: InputEvent) -> void:
	if _waiting_action != "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).physical_keycode
		if key == KEY_ESCAPE:
			if _open:
				_back()
			elif _can_open():
				open_menu()
			get_viewport().set_input_as_handled()
		elif key == KEY_F1 and DevMode.enabled:
			if not _open and _can_open():
				open_menu()
				_show_panel(_hacks)
			elif _open:
				close_menu()
			get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _waiting_action == "":
		return
	if event is InputEventKey and event.pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		_finish_rebind()
		get_viewport().set_input_as_handled()
		return
	if Controls.is_bindable(event):
		Controls.rebind(_waiting_action, event)
		_finish_rebind()
		get_viewport().set_input_as_handled()


func _can_open() -> bool:
	if get_tree().paused:
		return false
	var player := get_tree().get_first_node_in_group("player")
	if player != null and "inventory" in player and player.inventory != null and player.inventory.is_open:
		return false
	if player != null:
		var health := player.get_node_or_null("Health") as Health
		if health != null and health.is_dead:
			return false
	return true


func open_menu() -> void:
	_open = true
	get_tree().paused = true
	_root.visible = true
	_hacks_button.visible = DevMode.enabled
	_show_panel(_main)
	Music.set_muffled(true)
	Sfx.play(&"AbrirInventario")


func close_menu() -> void:
	_open = false
	_waiting_action = ""
	_root.visible = false
	get_tree().paused = false
	Music.set_muffled(false)
	Sfx.play(&"CerrarInventario")


func _back() -> void:
	if _main.visible:
		close_menu()
	else:
		_show_panel(_main)


func _show_panel(panel: Control) -> void:
	_main.visible = panel == _main
	_controls.visible = panel == _controls
	_hacks.visible = panel == _hacks
	if panel == _controls:
		_refresh_bindings()
	if panel == _hacks:
		_refresh_hacks()
	var first := _first_button(panel)
	if first != null:
		first.grab_focus.call_deferred()


func _first_button(node: Node) -> Control:
	for child in node.get_children():
		if child is BaseButton and (child as Control).visible:
			return child
		var nested := _first_button(child)
		if nested != null:
			return nested
	return null


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = background_color
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_main = _panel(center, "PAUSA")
	_button(_main, "CONTINUAR", close_menu)
	_button(_main, "CONTROLES", func(): _show_panel(_controls))
	_hacks_button = _button(_main, "HACKS", func(): _show_panel(_hacks))
	_button(_main, "SALIR AL MENÚ", _quit_to_menu)
	_controls = _panel(center, "CONTROLES")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 60)
	grid.add_theme_constant_override("v_separation", 8)
	_controls.add_child(grid)
	for entry in Controls.ACTIONS:
		var action: String = entry[0]
		var label := _label(entry[1], small_size)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(label)
		var bind := _button(grid, "-", _start_rebind.bind(action), small_size)
		bind.custom_minimum_size = Vector2(300, 0)
		_bind_buttons[action] = bind
	_controls.add_child(_label("CLIC EN UNA TECLA PARA CAMBIARLA  ·  ESC CANCELA", 24, Color(text_color, 0.6)))
	_button(_controls, "RESTAURAR", Controls.reset_defaults, small_size)
	_button(_controls, "VOLVER", func(): _show_panel(_main), small_size)
	_hacks = _panel(center, "HACKS")
	_god_check = _check(_hacks, "INMORTAL", DevMode.set_god_mode)
	_ammo_check = _check(_hacks, "MUNICIÓN INFINITA", DevMode.set_infinite_ammo)
	_credits_check = _check(_hacks, "CRÉDITOS INFINITOS", DevMode.set_infinite_credits)
	var wave_row := _row(_hacks)
	wave_row.add_child(_label("OLEADA", small_size))
	_wave_spin = SpinBox.new()
	_wave_spin.min_value = 1
	_wave_spin.max_value = 99
	_wave_spin.value = 5
	_wave_spin.custom_minimum_size = Vector2(250, 0)
	_wave_spin.get_line_edit().add_theme_font_size_override("font_size", small_size)
	wave_row.add_child(_wave_spin)
	_button(wave_row, "IR", func(): DevMode.jump_to_wave(int(_wave_spin.value)); close_menu(), small_size).custom_minimum_size = Vector2(260, 0)
	_button(_hacks, "MATAR A TODOS", func(): close_menu(); DevMode.kill_all.call_deferred(), small_size)
	var weapon_row := _row(_hacks)
	_weapon_option = _option(weapon_row)
	_button(weapon_row, "DAR ARMA", _give_weapon, small_size).custom_minimum_size = Vector2(300, 0)
	var mutation_row := _row(_hacks)
	_mutation_option = _option(mutation_row)
	for i in MUTATIONS.NAMES.size():
		_mutation_option.add_item(MUTATIONS.NAMES[i], i)
	_button(mutation_row, "DAR MUTACIÓN", func(): DevMode.give_mutation(_mutation_option.get_selected_id()), small_size).custom_minimum_size = Vector2(300, 0)
	var powerup_row := _row(_hacks)
	_powerup_option = _option(powerup_row)
	for i in POWERUPS.NAMES.size():
		_powerup_option.add_item(POWERUPS.NAMES[i], i)
	_button(powerup_row, "ACTIVAR", func(): close_menu(); DevMode.give_powerup.call_deferred(_powerup_option.get_selected_id()), small_size).custom_minimum_size = Vector2(300, 0)
	_button(_hacks, "VOLVER", func(): _show_panel(_main), small_size)


func _panel(parent: Node, title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	parent.add_child(box)
	var label := _label(title, title_size, accent_color)
	box.add_child(label)
	return box


func _label(text: String, size: int, color: Color = text_color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	parent.add_child(row)
	return row


func _button(parent: Node, text: String, action: Callable, size: int = button_size) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = false
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", size)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", accent_color)
	button.add_theme_stylebox_override("normal", _style(Color(0.1, 0.03, 0.04, 0.85), Color(0.3, 0.08, 0.08)))
	button.add_theme_stylebox_override("hover", _style(Color(0.3, 0.04, 0.04, 0.95), accent_color))
	button.add_theme_stylebox_override("focus", _style(Color(0.3, 0.04, 0.04, 0.0), accent_color))
	button.add_theme_stylebox_override("pressed", _style(Color(0.18, 0.02, 0.02, 1.0), accent_color))
	button.pressed.connect(func(): Sfx.play(&"AbrirInventario"); action.call())
	parent.add_child(button)
	return button


func _check(parent: Node, text: String, setter: Callable) -> CheckButton:
	var check := CheckButton.new()
	check.text = text
	check.add_theme_font_size_override("font_size", small_size)
	check.add_theme_color_override("font_color", text_color)
	check.add_theme_color_override("font_hover_color", Color.WHITE)
	check.toggled.connect(func(value: bool): setter.call(value))
	parent.add_child(check)
	return check


func _option(parent: Node) -> OptionButton:
	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(410, 0)
	option.add_theme_font_size_override("font_size", small_size)
	option.get_popup().add_theme_font_size_override("font_size", 28)
	parent.add_child(option)
	return option


func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(3)
	box.content_margin_left = 28
	box.content_margin_right = 28
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


func _start_rebind(action: String) -> void:
	_waiting_action = action
	var button: Button = _bind_buttons[action]
	button.text = "PRESIONA..."
	button.add_theme_color_override("font_color", accent_color)


func _finish_rebind() -> void:
	_waiting_action = ""
	_refresh_bindings()


func _refresh_bindings() -> void:
	for action in _bind_buttons.keys():
		var button: Button = _bind_buttons[action]
		button.text = Controls.binding_text(action)
		button.add_theme_color_override("font_color", text_color)


func _refresh_hacks() -> void:
	if _god_check == null:
		return
	_god_check.set_pressed_no_signal(DevMode.god_mode)
	_ammo_check.set_pressed_no_signal(DevMode.infinite_ammo)
	_credits_check.set_pressed_no_signal(DevMode.infinite_credits)
	var director := get_tree().get_first_node_in_group("wave_director")
	if director != null:
		_wave_spin.value = maxi(int(director.wave) + 1, 1)
	_weapons = DevMode.weapon_pool()
	_weapon_option.clear()
	for i in _weapons.size():
		_weapon_option.add_item(_weapons[i].display_name, i)


func _give_weapon() -> void:
	var index := _weapon_option.get_selected_id()
	if index >= 0 and index < _weapons.size():
		DevMode.give_weapon(_weapons[index])


func _quit_to_menu() -> void:
	_open = false
	get_tree().paused = false
	HitStop.clear()
	get_tree().change_scene_to_file(menu_scene)
