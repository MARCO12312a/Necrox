extends Node

signal changed

const SAVE_PATH := "user://controles.cfg"
const ACTIONS := [
	["w", "Arriba"],
	["s", "Abajo"],
	["a", "Izquierda"],
	["d", "Derecha"],
	["dodge", "Rodar"],
	["attack", "Disparar"],
	["special_attack", "Ataque especial"],
	["reload", "Recargar"],
	["interact", "Interactuar"],
	["inventory", "Inventario"],
]

var _defaults: Dictionary = {}


func _ready() -> void:
	for entry in ACTIONS:
		var action: String = entry[0]
		if InputMap.has_action(action):
			_defaults[action] = InputMap.action_get_events(action).duplicate()
	load_controls()


func action_label(action: String) -> String:
	for entry in ACTIONS:
		if entry[0] == action:
			return entry[1]
	return action


func binding_text(action: String) -> String:
	if not InputMap.has_action(action):
		return "-"
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return "-"
	return event_text(events[0])


func event_text(event: InputEvent) -> String:
	if event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		var text := OS.get_keycode_string(code)
		match text:
			"Space":
				return "ESPACIO"
			"Escape":
				return "ESC"
			"Shift":
				return "SHIFT"
			"Ctrl":
				return "CTRL"
			"Tab":
				return "TAB"
			"Enter":
				return "ENTER"
		return text.to_upper()
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				return "CLIC IZQ"
			MOUSE_BUTTON_RIGHT:
				return "CLIC DER"
			MOUSE_BUTTON_MIDDLE:
				return "CLIC MEDIO"
			MOUSE_BUTTON_XBUTTON1:
				return "MOUSE 4"
			MOUSE_BUTTON_XBUTTON2:
				return "MOUSE 5"
		return "MOUSE %d" % (event as InputEventMouseButton).button_index
	return event.as_text()


func is_bindable(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and (event as InputEventKey).physical_keycode != KEY_ESCAPE
	if event is InputEventMouseButton:
		var button := (event as InputEventMouseButton).button_index
		return event.pressed and button != MOUSE_BUTTON_WHEEL_UP and button != MOUSE_BUTTON_WHEEL_DOWN
	return false


func rebind(action: String, event: InputEvent) -> void:
	if not InputMap.has_action(action) or not is_bindable(event):
		return
	var clean := _clean_event(event)
	for entry in ACTIONS:
		var other: String = entry[0]
		if other != action and InputMap.has_action(other):
			for existing in InputMap.action_get_events(other):
				if _same(existing, clean):
					InputMap.action_erase_event(other, existing)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, clean)
	save_controls()
	changed.emit()


func reset_defaults() -> void:
	for action in _defaults.keys():
		InputMap.action_erase_events(action)
		for event in _defaults[action]:
			InputMap.action_add_event(action, event)
	save_controls()
	changed.emit()


func save_controls() -> void:
	var config := ConfigFile.new()
	for entry in ACTIONS:
		var action: String = entry[0]
		if not InputMap.has_action(action):
			continue
		var data: Array = []
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				data.append({"tipo": "tecla", "codigo": (event as InputEventKey).physical_keycode})
			elif event is InputEventMouseButton:
				data.append({"tipo": "mouse", "codigo": (event as InputEventMouseButton).button_index})
		config.set_value("controles", action, data)
	config.save(SAVE_PATH)


func load_controls() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	for entry in ACTIONS:
		var action: String = entry[0]
		if not InputMap.has_action(action) or not config.has_section_key("controles", action):
			continue
		var data: Array = config.get_value("controles", action, [])
		if data.is_empty():
			continue
		InputMap.action_erase_events(action)
		for item in data:
			var event := _event_from(item)
			if event != null:
				InputMap.action_add_event(action, event)
	changed.emit()


func _event_from(item: Dictionary) -> InputEvent:
	match String(item.get("tipo", "")):
		"tecla":
			var key := InputEventKey.new()
			key.physical_keycode = int(item.get("codigo", 0))
			return key
		"mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = int(item.get("codigo", 1))
			return mouse
	return null


func _clean_event(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		var key := InputEventKey.new()
		key.physical_keycode = (event as InputEventKey).physical_keycode
		return key
	var mouse := InputEventMouseButton.new()
	mouse.button_index = (event as InputEventMouseButton).button_index
	return mouse


func _same(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return (a as InputEventKey).physical_keycode == (b as InputEventKey).physical_keycode
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false
