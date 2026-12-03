class_name ItemStack
extends RefCounted

var item: ItemData
var amount: int
var ammo: AmmoState = null


func _init(p_item: ItemData = null, p_amount: int = 0) -> void:
	item = p_item
	amount = p_amount