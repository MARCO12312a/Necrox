extends Node

signal toggled(enabled: bool)
signal hacks_changed

var enabled: bool = false
var god_mode: bool = false
var infinite_ammo: bool = false
var infinite_credits: bool = false


func set_enabled(value: bool) -> void:
	enabled = value
	if not value:
		god_mode = false
		infinite_ammo = false
		infinite_credits = false
		_apply_god()
	toggled.emit(enabled)
	hacks_changed.emit()


func set_god_mode(value: bool) -> void:
	god_mode = value and enabled
	_apply_god()
	hacks_changed.emit()


func set_infinite_ammo(value: bool) -> void:
	infinite_ammo = value and enabled
	hacks_changed.emit()


func set_infinite_credits(value: bool) -> void:
	infinite_credits = value and enabled
	if infinite_credits:
		Run.credits = maxi(Run.credits, 999999)
		Run.credits_changed.emit(Run.credits)
	hacks_changed.emit()


func reapply() -> void:
	_apply_god()
	if infinite_credits:
		Run.credits = maxi(Run.credits, 999999)
		Run.credits_changed.emit(Run.credits)


func _apply_god() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var health := player.get_node_or_null("Health") as Health
	if health != null:
		health.invulnerable = god_mode
		if god_mode:
			health.heal(health.max_health)


func kill_all() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.get("is_dead") == true:
			continue
		var health := enemy.get_node_or_null("Health") as Health
		if health != null:
			health.take_damage(health.current_health + 9999)


func jump_to_wave(number: int) -> void:
	var director := get_tree().get_first_node_in_group("wave_director")
	if director != null and director.has_method("dev_jump_to"):
		director.dev_jump_to(maxi(number, 1))


func give_weapon(item: ItemData) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or item == null or not "inventory" in player:
		return
	var inventory: Inventory = player.inventory
	var index := inventory.first_free_usable()
	if index < 0:
		index = inventory.first_weapon_slot_for_swap()
	inventory.slots[index] = ItemStack.new(item, 1)
	inventory.changed.emit()
	inventory.select(index)


func weapon_pool() -> Array[ItemData]:
	var pool: Array[ItemData] = []
	var box := get_tree().get_first_node_in_group("mystery_box")
	if box != null and "weapons" in box:
		for item in box.weapons:
			if item != null and not pool.has(item):
				pool.append(item)
	return pool


func give_mutation(id: int) -> void:
	var manager := get_tree().get_first_node_in_group("mutations")
	if manager != null and not manager.has(id):
		manager.add(id)


func give_powerup(kind: int) -> void:
	var manager := get_tree().get_first_node_in_group("powerups")
	if manager != null:
		manager.activate(kind)
