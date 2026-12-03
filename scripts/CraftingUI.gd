extends Control

@export var recipes: Array[Recipe] = []
@export var station: StringName = &""
@export var recipe_scene: PackedScene
@export var recipes_parent: Container
@export var hide_unavailable: bool = false
@export var max_batch: int = 99

var _inventory: Inventory = null
var _entries: Array[RecipeUI] = []


func _ready() -> void:
	_connect_to_player.call_deferred()


func _connect_to_player() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		push_error("CraftingUI: no hay ningún nodo en el grupo player.")
		return
	_inventory = player.inventory
	_inventory.changed.connect(_refresh)
	_build()


func _build() -> void:
	for entry in _entries:
		entry.queue_free()
	_entries.clear()
	var parent: Node = recipes_parent if recipes_parent != null else self
	for recipe in recipes:
		if recipe == null or recipe.result == null or recipe.station != station:
			continue
		var entry := recipe_scene.instantiate() as RecipeUI
		parent.add_child(entry)
		entry.setup(recipe)
		entry.pressed.connect(_on_recipe_pressed)
		_entries.append(entry)
	_refresh()


func _refresh() -> void:
	for entry in _entries:
		entry.update_state(_inventory)
		entry.visible = not hide_unavailable or _inventory.can_craft(entry.recipe)


func _on_recipe_pressed(entry: RecipeUI, button: int) -> void:
	if button != MOUSE_BUTTON_LEFT:
		return
	var times := max_batch if Input.is_key_pressed(KEY_SHIFT) else 1
	for i in times:
		if not _inventory.craft(entry.recipe):
			break
