class_name Inventory
extends Node

signal changed
signal selected_changed(index: int)
signal open_changed(is_open: bool)
signal crafted(recipe: Recipe)

@export var hotbar_size: int = 10
@export var backpack_size: int = 10
@export var usable_hotbar: int = 2
@export var fist_slot: bool = true

var slots: Array[ItemStack] = []
var selected_index: int = 0
var held: ItemStack = null
var is_open: bool = false


func _ready() -> void:
	slots.resize(hotbar_size + backpack_size)


func slot_count() -> int:
	return slots.size()


func get_slot(index: int) -> ItemStack:
	if index < 0 or index >= slots.size():
		return null
	return slots[index]


func add_capacity(extra: int) -> void:
	if extra <= 0:
		return
	slots.resize(slots.size() + extra)
	changed.emit()


func add_item(item: ItemData, amount: int = 1) -> int:
	var open_slots: Array[ItemStack] = []
	var map: Array[int] = []
	for i in slots.size():
		if accepts_items(i):
			open_slots.append(slots[i])
			map.append(i)
	var remaining := _add_to(open_slots, item, amount)
	for k in map.size():
		slots[map[k]] = open_slots[k]
	if remaining != amount:
		changed.emit()
	return remaining


func usable_count() -> int:
	return clampi(usable_hotbar + (1 if fist_slot else 0), 1, hotbar_size)


func fist_index() -> int:
	return usable_count() - 1 if fist_slot else -1


func is_fist_slot(index: int) -> bool:
	return fist_slot and index == fist_index()


func is_locked(index: int) -> bool:
	return index >= usable_count() and index < hotbar_size


func accepts_items(index: int) -> bool:
	return not is_locked(index) and not is_fist_slot(index)


func first_weapon_slot_for_swap() -> int:
	return selected_index if accepts_items(selected_index) else 0


func first_free_usable() -> int:
	for i in usable_count():
		if accepts_items(i) and slots[i] == null:
			return i
	return -1


func count(item: ItemData) -> int:
	return _count_in(slots, item)


func remove_item(item: ItemData, amount: int = 1) -> bool:
	if count(item) < amount:
		return false
	_remove_from(slots, item, amount)
	changed.emit()
	return true


func can_craft(recipe: Recipe) -> bool:
	if recipe == null or recipe.result == null:
		return false
	var needs := recipe.get_requirements()
	for id in needs:
		if count(needs[id].item) < needs[id].amount:
			return false
	var simulated: Array[ItemStack] = []
	for stack in slots:
		simulated.append(null if stack == null else ItemStack.new(stack.item, stack.amount))
	for id in needs:
		_remove_from(simulated, needs[id].item, needs[id].amount)
	return _add_to(simulated, recipe.result, recipe.result_amount) == 0


func craft(recipe: Recipe) -> bool:
	if not can_craft(recipe):
		return false
	var needs := recipe.get_requirements()
	for id in needs:
		_remove_from(slots, needs[id].item, needs[id].amount)
	_add_to(slots, recipe.result, recipe.result_amount)
	crafted.emit(recipe)
	changed.emit()
	return true


static func _add_to(target: Array[ItemStack], item: ItemData, amount: int) -> int:
	var remaining := amount
	var limit := item.get_stack_limit()
	for stack in target:
		if remaining <= 0:
			break
		if stack != null and stack.item.id == item.id and stack.amount < limit:
			var moved := mini(remaining, limit - stack.amount)
			stack.amount += moved
			remaining -= moved
	for i in target.size():
		if remaining <= 0:
			break
		if target[i] == null:
			var moved := mini(remaining, limit)
			target[i] = ItemStack.new(item, moved)
			remaining -= moved
	return remaining


static func _count_in(target: Array[ItemStack], item: ItemData) -> int:
	var total := 0
	for stack in target:
		if stack != null and stack.item.id == item.id:
			total += stack.amount
	return total


static func _remove_from(target: Array[ItemStack], item: ItemData, amount: int) -> void:
	var remaining := amount
	for i in range(target.size() - 1, -1, -1):
		if remaining <= 0:
			break
		var stack := target[i]
		if stack == null or stack.item.id != item.id:
			continue
		var taken := mini(remaining, stack.amount)
		stack.amount -= taken
		remaining -= taken
		if stack.amount <= 0:
			target[i] = null


func select(index: int) -> void:
	var wrapped := posmod(index, usable_count())
	if wrapped == selected_index:
		return
	selected_index = wrapped
	selected_changed.emit(selected_index)


func get_selected_item() -> ItemData:
	var stack := get_slot(selected_index)
	if stack == null:
		return null
	return stack.item


func set_open(value: bool) -> void:
	if is_open == value:
		return
	is_open = value
	Sfx.play(&"AbrirInventario" if value else &"CerrarInventario")
	open_changed.emit(is_open)


func click_slot(index: int, button: int) -> void:
	if index < 0 or index >= slots.size() or not accepts_items(index):
		return
	if button == MOUSE_BUTTON_LEFT:
		_left_click(index)
	elif button == MOUSE_BUTTON_RIGHT:
		_right_click(index)
	changed.emit()


func _left_click(index: int) -> void:
	var slot := slots[index]
	if held == null:
		held = slot
		slots[index] = null
	elif slot == null:
		slots[index] = held
		held = null
	elif slot.item.id == held.item.id and slot.amount < slot.item.get_stack_limit():
		var moved := mini(held.amount, slot.item.get_stack_limit() - slot.amount)
		slot.amount += moved
		held.amount -= moved
		if held.amount <= 0:
			held = null
	else:
		slots[index] = held
		held = slot


func _right_click(index: int) -> void:
	var slot := slots[index]
	if held == null:
		if slot == null:
			return
		var half := ceili(slot.amount / 2.0)
		held = ItemStack.new(slot.item, half)
		slot.amount -= half
		if slot.amount <= 0:
			slots[index] = null
	elif slot == null:
		slots[index] = ItemStack.new(held.item, 1)
		held.amount -= 1
		if held.amount <= 0:
			held = null
	elif slot.item.id == held.item.id and slot.amount < slot.item.get_stack_limit():
		slot.amount += 1
		held.amount -= 1
		if held.amount <= 0:
			held = null


func return_held() -> ItemStack:
	if held == null:
		return null
	var item := held.item
	var amount := held.amount
	held = null
	var leftover := add_item(item, amount)
	changed.emit()
	if leftover > 0:
		return ItemStack.new(item, leftover)
	return null