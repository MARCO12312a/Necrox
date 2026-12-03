extends Area2D
@export var damage_amount: int=2
@export var knockback_force: float=500
@export var self_knockback_force: float=80
@export var hitstop_duration:float=0.06
@export var hitstop_scale:float=0.05
@export var shake_trauma:float=0.3
@export var stun_duration: float=0.3

@onready var shape: CollisionShape2D = $CollisionShape2D
var attacker: Node = null
var active: bool = false

func _ready() -> void:
	monitoring=false
	monitorable=false

func _physics_process(_delta: float) -> void:
	if not active:
		return
	var space_state:= get_world_2d().direct_space_state
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape=shape.shape
	query.transform=shape.global_transform
	query.collision_mask=collision_mask
	query.collide_with_areas=true
	query.collide_with_bodies=false
	for result in space_state.intersect_shape(query,8):
		var collider=result["collider"]
		if not collider.has_method("take_hit_from"):
			continue
		if collider.has_method("is_invicible") and collider.is_invincible():
			continue
		collider.take_hit_from(self)
func deactivate() -> void:
	active=false


func activate():
	active=true
