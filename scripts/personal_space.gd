extends Area2D
@export var push_strength: float = 400.0

func get_separation_velocity():
	var push: Vector2 = Vector2.ZERO
	var my_owner: Node = get_parent()
	var my_radius: float = ($CollisionShape2D.shape as CircleShape2D).radius

	for area in get_overlapping_areas():
		var other_owner: Node = area.get_parent()
		if other_owner == my_owner:
			continue
		var other_radius: float = (area.get_node("CollisionShape2D").shape as CircleShape2D).radius

		var away: Vector2 = my_owner.global_position - other_owner.global_position
		var distance: float = away.length()
		if distance < 0.001:
			away = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
			distance = 0.001

		var combined_radius: float = my_radius + other_radius
		var overlap_amount = clamp(combined_radius - distance, 0.0, combined_radius)
		if overlap_amount > 0.0:
			push += away.normalized() * (overlap_amount / combined_radius) * push_strength
	return push