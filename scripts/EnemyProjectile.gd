class_name EnemyProjectile
extends Node2D

@export var speed: float = 650.0
@export var damage: int = 1
@export var knockback_force: float = 250.0
@export var lifetime: float = 4.0
@export_flags_2d_physics var hit_mask: int = 9

var source: Node2D = null
var _exclude: Array[RID] = []


func _ready() -> void:
	add_to_group("enemy_projectiles")
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	var direction := Vector2.RIGHT.rotated(global_rotation)
	var from := global_position
	var to := from + direction * speed * delta
	for attempt in 4:
		var query := PhysicsRayQueryParameters2D.create(from, to, hit_mask, _exclude)
		query.collide_with_areas = true
		query.collide_with_bodies = true
		query.hit_from_inside = true
		var result := get_world_2d().direct_space_state.intersect_ray(query)
		if result.is_empty():
			break
		var target := result["collider"] as Hurtbox
		if target == null:
			Fx.wall_impact(result["position"], result["normal"], direction, false)
			queue_free()
			return
		if target.is_invincible():
			_exclude.append(result["rid"])
			continue
		var hit := HitInfo.new()
		hit.damage = damage
		hit.knockback_force = knockback_force
		hit.direction = direction
		hit.source = source if is_instance_valid(source) else null
		target.receive_hit(hit)
		queue_free()
		return
	global_position = to