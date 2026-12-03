extends Control

@export var slot_scene: PackedScene
@export var backpack_grid: Container
@export var toggle_action: StringName = &"inventory"

var _inventory: Inventory = null
var _player: Node2D = null
var _slots: Array[SlotUI] = []
var _held_view: SlotUI = null


func _ready() -> void:
	visible = false
	if not InputMap.has_action(toggle_action):
		push_error("InventoryUI: crea la acción '%s' en el Input Map." % toggle_action)
	_connect_to_player.call_deferred()


func _connect_to_player() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player == null:
		push_error("InventoryUI: no hay ningún nodo en el grupo player.")
		return
	_inventory = _player.inventory
	_held_view = slot_scene.instantiate() as SlotUI
	_held_view.top_level = true
	_held_view.z_index = 100
	add_child(_held_view)
	_held_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held_view.set_key_text("")
	_held_view.visible = false
	_inventory.changed.connect(_refresh)
	_rebuild()


func _process(_delta: float) -> void:
	if _held_view != null and _held_view.visible:
		_held_view.global_position = get_global_mouse_position() - _held_view.size * 0.5


func _unhandled_input(event: InputEvent) -> void:
	if _inventory == null or not InputMap.has_action(toggle_action):
		return
	if event.is_action_pressed(toggle_action):
		set_open(not visible)
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		set_open(false)
		get_viewport().set_input_as_handled()


func set_open(value: bool) -> void:
	visible = value
	_inventory.set_open(value)
	if not value:
		var leftover := _inventory.return_held()
		if leftover != null:
			ItemDrop.spawn(get_tree().current_scene, leftover.item, leftover.amount, _player.global_position)


func _rebuild() -> void:
	for slot in _slots:
		slot.queue_free()
	_slots.clear()
	for i in range(_inventory.hotbar_size, _inventory.slot_count()):
		var slot := slot_scene.instantiate() as SlotUI
		slot.index = i
		backpack_grid.add_child(slot)
		slot.set_key_text("")
		slot.pressed.connect(_on_slot_pressed)
		_slots.append(slot)
	_refresh()


func _refresh() -> void:
	if _slots.size() != _inventory.slot_count() - _inventory.hotbar_size:
		_rebuild()
		return
	for slot in _slots:
		slot.show_stack(_inventory.get_slot(slot.index))
	_held_view.show_stack(_inventory.held)
	_held_view.visible = _inventory.held != null


func _on_slot_pressed(slot: SlotUI, button: int) -> void:
	_inventory.click_slot(slot.index, button)