extends Node

@export var sprite_path: NodePath
@export var shadow_path: NodePath
@export var gravity: float=900.0
@export var max_height_for_shadow_effect: float= 80
@export var shadow_min_scale: float=0.4
@export var shadow_min_alpha: float=0.3



@onready var sprite: Node2D= get_node(sprite_path)
@onready var shadow: Node2D= get_node(shadow_path)

var z_position: float=0
var z_velocity: float=0
var is_airborne: bool=false
var shadow_base_scale: Vector2
signal landed


func _ready() -> void:
	shadow_base_scale=shadow.scale



func _process(delta: float) -> void:
	if is_airborne:
		z_velocity-=gravity*delta
		z_position+=z_velocity*delta
		if z_position<=0:
			z_position=0
			is_airborne=false
			z_velocity=0
			landed.emit()
	update_visuals()

func update_visuals():
	sprite.position.y=-z_position
	var height_ratio: float=clamp(z_position/max_height_for_shadow_effect,0.0,1.0)
	shadow.scale=shadow_base_scale*lerp(1.0,shadow_min_scale,height_ratio)
	shadow.modulate.a=lerp(1.0,shadow_min_alpha,height_ratio)

func launch(initial_velocity: float):
	is_airborne=true
	z_velocity=initial_velocity
