class_name AttackQuery
extends RefCounted

const MAX_RESULTS := 32


static func hurtboxes_in_arc(world: World2D, origin: Vector2, direction: Vector2, radius: float, arc_degrees: float, mask: int) -> Array[Hurtbox]:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var candidates := _query(world, shape, Transform2D(0.0, origin), mask)

	var dir := direction.normalized()
	var half_arc := deg_to_rad(arc_degrees) * 0.5
	var result: Array[Hurtbox] = []
	for hurtbox in candidates:
		var to_target := hurtbox.global_position - origin
		if to_target.length_squared() < 0.0001 or absf(dir.angle_to(to_target)) <= half_arc:
			result.append(hurtbox)
	return result


static func hurtboxes_in_box(world: World2D, origin: Vector2, direction: Vector2, length: float, width: float, mask: int) -> Array[Hurtbox]:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(length, width)
	var dir := direction.normalized()
	var xform := Transform2D(dir.angle(), origin + dir * length * 0.5)
	return _query(world, shape, xform, mask)


static func _query(world: World2D, shape: Shape2D, xform: Transform2D, mask: int) -> Array[Hurtbox]:
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.transform = xform
	params.collision_mask = mask
	params.collide_with_areas = true
	params.collide_with_bodies = false

	var found: Array[Hurtbox] = []
	for hit in world.direct_space_state.intersect_shape(params, MAX_RESULTS):
		var hurtbox := hit["collider"] as Hurtbox
		if hurtbox != null and not found.has(hurtbox):
			found.append(hurtbox)
	return found