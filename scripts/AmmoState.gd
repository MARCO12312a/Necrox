class_name AmmoState
extends RefCounted

var magazine: int = 0
var reserve: int = -1


func _init(p_magazine: int = 0, p_reserve: int = -1) -> void:
	magazine = p_magazine
	reserve = p_reserve


func is_infinite() -> bool:
	return reserve < 0
