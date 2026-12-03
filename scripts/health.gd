class_name Health
extends Node

signal health_changed(new_health: int)
signal died()

@export var max_health: int = 3
@export var invulnerable: bool = false

var current_health: int = max_health
var is_dead: bool = false


func _ready() -> void:
	current_health = max_health


func heal(amount: int) -> void:
	if is_dead or amount <= 0:
		return
	var before := current_health
	current_health = clampi(current_health + amount, 0, max_health)
	if current_health != before:
		health_changed.emit(current_health)


func take_damage(amount: int) -> void:
	if is_dead or invulnerable:
		return
	current_health = clampi(current_health - amount, 0, max_health)
	health_changed.emit(current_health)
	if current_health <= 0:
		is_dead = true
		died.emit()