extends Control

@export var slot_scene: PackedScene
@export var slots_parent: Control
@export var lock_texture: Texture2D
@export var fist_texture: Texture2D = preload("res://assets/png/hotbars/puno.png")

@export_group("Dock")
@export var max_magnification: float = 1.5
@export var spread: float = 1.0
@export var focus_speed: float = 12.0
@export var size_step: float = 0.0
@export var push_neighbors: bool = false
@export_range(0.0, 1.0) var grow_anchor_y: float = 1.0

@export_group("Fuera de combate")
@export var idle_scale: float = 0.85
@export var idle_drop: float = 12.0
@export var idle_alpha: float = 0.45
@export var fade_speed: float = 6.0
@export var interaction_linger: float=2
@export var wake_on_item_change:bool =false


var _inventory: Inventory = null
var _player: Node = null
var _slots: Array[SlotUI] = []
var _base_size: Vector2 = Vector2.ZERO
var _focus: float = 0.0
var _activity: float = 0.0
var _base_scale: Vector2 = Vector2.ONE
var _applied_drop: float = 0.0
var _interaction_timer:float=0

func _ready() -> void:
	_base_scale = scale
	if slots_parent == null:
		slots_parent = self
	_connect_to_player.call_deferred()


func _connect_to_player() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		push_error("HotbarUI: no hay ningún nodo en el grupo player.")
		return
	_inventory = _player.inventory
	for i in _inventory.hotbar_size:
		var slot := slot_scene.instantiate() as SlotUI
		slot.index = i
		slot.size_flags_vertical = Control.SIZE_SHRINK_END
		slots_parent.add_child(slot)
		slot.set_key_text(str((i + 1) % 10))
		slot.pressed.connect(_on_slot_pressed)
		_slots.append(slot)
	if not _slots.is_empty():
		_base_size = _slots[0].custom_minimum_size
		if _base_size == Vector2.ZERO:
			_base_size = _slots[0].get_combined_minimum_size()
	_focus = float(_inventory.selected_index)
	_inventory.changed.connect(_on_inventory_changed)
	_inventory.selected_changed.connect(_on_selected_changed)
	_refresh()


func _process(delta: float) -> void:
	if _inventory == null:
		return
	_update_dock(delta)
	_update_activity(delta)


func _update_dock(delta: float) -> void:
	if _base_size.x <= 0.0 or _base_size.y <= 0.0:
		return
	var target := _mouse_focus() if _inventory.is_open else -1.0
	if target < 0.0:
		target = float(_inventory.selected_index)
	_focus = lerpf(_focus, target, 1.0 - exp(-focus_speed * delta))
	for slot in _slots:
		var distance := absf(slot.index - _focus)
		var weight := exp(-(distance * distance) / (2.0 * spread * spread))
		var target_size := _base_size * (1.0 + (max_magnification - 1.0) * weight)
		if size_step > 0.0:
			target_size = target_size.snapped(Vector2(size_step, size_step))
		if push_neighbors:
			slot.custom_minimum_size = target_size
			slot.scale = Vector2.ONE
		else:
			slot.custom_minimum_size = _base_size
			slot.pivot_offset = Vector2(slot.size.x * 0.5, slot.size.y * grow_anchor_y)
			slot.scale = target_size / _base_size
		slot.z_index = roundi(weight * 10.0)


func _mouse_focus() -> float:
	if not Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
		return -1.0
	var mouse_x := slots_parent.get_local_mouse_position().x
	var nearest := -1.0
	var nearest_distance := INF
	for slot in _slots:
		var left := slot.position.x
		var right := left + slot.size.x
		var center_x := (left + right) * 0.5
		if mouse_x >= left and mouse_x <= right:
			return slot.index + (mouse_x - center_x) / slot.size.x
		var distance := absf(mouse_x - center_x)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = slot.index
	return nearest


func _update_activity(delta: float) -> void:
	_interaction_timer=maxf(_interaction_timer-delta,0.0)
	var active: bool = _inventory.is_open or _player.is_in_combat() or _interaction_timer > 0.0
	_activity = lerpf(_activity, 1.0 if active else 0.0, 1.0 - exp(-fade_speed * delta))
	pivot_offset = Vector2(size.x * 0.5, size.y)
	scale = _base_scale * lerpf(idle_scale, 1.0, _activity)
	modulate.a = lerpf(idle_alpha, 1.0, _activity)
	var drop := idle_drop * (1.0 - _activity)
	position.y += drop - _applied_drop
	_applied_drop = drop


func _on_slot_pressed(slot: SlotUI, button: int) -> void:
	if _inventory.is_open:
		_inventory.click_slot(slot.index, button)


func _on_selected_changed(_index: int) -> void:
	wake()
	_refresh()


func _on_inventory_changed() -> void:
	if wake_on_item_change:
		wake()
	_refresh()


func wake() -> void:
	_interaction_timer = interaction_linger

func _refresh() -> void:
	for slot in _slots:
		slot.show_stack(_inventory.get_slot(slot.index))
		slot.set_selected(slot.index == _inventory.selected_index)
		slot.set_locked(_inventory.is_locked(slot.index), lock_texture)
		slot.set_fist(_inventory.is_fist_slot(slot.index), fist_texture)
