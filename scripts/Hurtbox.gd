class_name Hurtbox
extends Area2D

signal hit_incoming(hit: HitInfo)
signal hit_received(hit: HitInfo)
signal invincibility_started
signal invincibility_ended

@export var health: Health
@export var invincibility_time: float = 0.0

var _invincible_timer: float = 0.0
var _blinking: bool = false


func _ready() -> void:
	monitoring = false
	monitorable = true
	if health == null:
		push_error("%s: asigna el nodo Health en el Inspector." % get_path())


func _physics_process(delta: float) -> void:
	if _invincible_timer <= 0.0:
		return
	_invincible_timer -= delta
	if _invincible_timer <= 0.0:
		_invincible_timer = 0.0
		if _blinking:
			_blinking = false
			invincibility_ended.emit()


func is_invincible() -> bool:
	return _invincible_timer > 0.0


func grant_invincibility(seconds: float) -> void:
	_invincible_timer = maxf(_invincible_timer, seconds)


func receive_hit(hit: HitInfo) -> bool:
	if health == null or health.is_dead or is_invincible():
		return false
	hit_incoming.emit(hit)
	health.take_damage(hit.damage)
	if invincibility_time > 0.0:
		grant_invincibility(invincibility_time)
		if not _blinking:
			_blinking = true
			invincibility_started.emit()
	hit_received.emit(hit)
	return true