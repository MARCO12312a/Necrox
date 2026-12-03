class_name WeaponBase
extends Node2D

var attacker: Node2D = null


func set_attacker(character: Node2D) -> void:
	attacker = character


func try_attack() -> bool:
	return false


func try_special_attack() -> bool:
	return false


func release_special_attack() -> bool:
	return false


func is_swinging() -> bool:
	return false


func is_automatic() -> bool:
	return false


func shows_weapon_pose() -> bool:
	return true


func uses_ammo() -> bool:
	return false


func create_ammo_state() -> AmmoState:
	return null


func bind_ammo(_state: AmmoState) -> void:
	pass


func try_reload() -> bool:
	return false


func is_reloading() -> bool:
	return false


func reload_progress() -> float:
	return 0.0


func get_magazine() -> int:
	return 0


func get_magazine_size() -> int:
	return 0


func get_reserve() -> int:
	return -1


func get_weapon_name() -> String:
	return ""