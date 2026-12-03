class_name ItemData
extends Resource

@export var id: StringName
@export var display_name: String
@export var icon: Texture2D
@export var max_stack: int = 99
@export var weapon_scene: PackedScene


func is_weapon() -> bool:
	return weapon_scene != null


func get_stack_limit() -> int:
	if is_weapon():
		return 1
	return maxi(max_stack, 1)