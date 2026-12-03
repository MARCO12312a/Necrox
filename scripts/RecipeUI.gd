class_name RecipeUI
extends Control

signal pressed(entry: RecipeUI, button: int)

@export var icon_rect: TextureRect
@export var name_label: Label
@export var amount_label: Label
@export var ingredients_parent: Container
@export var ingredient_scene: PackedScene
@export var unavailable_modulate: Color = Color(1, 1, 1, 0.4)
@export var missing_modulate: Color = Color(1, 0.45, 0.45, 1)

var recipe: Recipe = null
var _ingredient_views: Array[SlotUI] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ignore_mouse_on_children(self)


func setup(value: Recipe) -> void:
	recipe = value
	if icon_rect != null:
		icon_rect.texture = recipe.result.icon
	if name_label != null:
		name_label.text = recipe.result.display_name
	if amount_label != null:
		amount_label.text = str(recipe.result_amount) if recipe.result_amount > 1 else ""
	var lines: Array[String] = [recipe.result.display_name]
	var needs := recipe.get_requirements()
	for id in needs:
		var need: Dictionary = needs[id]
		lines.append("%s x%d" % [need.item.display_name, need.amount])
		if ingredients_parent != null and ingredient_scene != null:
			var view := ingredient_scene.instantiate() as SlotUI
			ingredients_parent.add_child(view)
			view.set_key_text("")
			view.show_stack(ItemStack.new(need.item, need.amount))
			_ignore_mouse_on_children(view)
			view.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_ingredient_views.append(view)
	tooltip_text = "\n".join(lines)


func update_state(inventory: Inventory) -> void:
	modulate = Color.WHITE if inventory.can_craft(recipe) else unavailable_modulate
	var needs := recipe.get_requirements()
	var i := 0
	for id in needs:
		if i >= _ingredient_views.size():
			break
		var need: Dictionary = needs[id]
		_ingredient_views[i].modulate = Color.WHITE if inventory.count(need.item) >= need.amount else missing_modulate
		i += 1


func _ignore_mouse_on_children(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse_on_children(child)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			pressed.emit(self, event.button_index)
			accept_event()