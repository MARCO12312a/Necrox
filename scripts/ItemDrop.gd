class_name ItemDrop
extends Node2D

@export var magnet_radius: float = 100
@export var pickup_radius: float = 30
@export var magnet_speed: float = 260.0
@export var pickup_delay: float = 0.4
@export var friction: float = 600.0

var item: ItemData
var amount: int = 1

var _velocity: Vector2 = Vector2.ZERO
var _age: float = 0.0
var _player: Node2D = null


static func spawn(parent: Node, p_item: ItemData, p_amount: int, at: Vector2) -> ItemDrop:
	var drop := ItemDrop.new()
	drop.item = p_item
	drop.amount = p_amount
	drop.position = at
	drop._velocity = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(60.0, 120.0)
	parent.add_child.call_deferred(drop)
	return drop


func _ready() -> void:
	if item.icon != null:
		var sprite := Sprite2D.new()
		sprite.texture = item.icon
		add_child(sprite)
	else:
		queue_redraw()


func _draw() -> void:
	if item != null and item.icon == null:
		draw_circle(Vector2.ZERO, 4.0, Color.WHITE)


func _physics_process(delta: float) -> void:
	_age += delta
	_velocity = _velocity.move_toward(Vector2.ZERO, friction * delta)
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player != null and _age >= pickup_delay:
		var to_player := _player.global_position - global_position
		var distance := to_player.length()
		if distance <= pickup_radius:
			_try_pickup()
			return
		if distance <= magnet_radius:
			_velocity = to_player.normalized() * magnet_speed
	global_position += _velocity * delta


func _try_pickup() -> void:
	amount = _player.inventory.add_item(item, amount)
	if amount <= 0:
		queue_free()