class_name Recipe
extends Resource

@export var result: ItemData
@export var result_amount: int = 1
@export var ingredients: Array[RecipeIngredient] = []
@export var station: StringName = &""


func get_requirements() -> Dictionary:
	var needs := {}
	for ingredient in ingredients:
		if ingredient == null or ingredient.item == null or ingredient.amount <= 0:
			continue
		var id := ingredient.item.id
		if needs.has(id):
			needs[id].amount += ingredient.amount
		else:
			needs[id] = {"item": ingredient.item, "amount": ingredient.amount}
	return needs