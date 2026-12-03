class_name LootDrop
extends Resource

@export var item: ItemData
@export var min_amount: int = 1
@export var max_amount: int = 1
@export_range(0.0, 1.0) var chance: float = 1.0


func roll_amount() -> int:
	if randf() > chance:
		return 0
	return randi_range(min_amount, max_amount)