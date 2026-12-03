class_name Bullet
extends Area2D

@export var speed: float = 500
@export var damage_amount: int = 1
@export var knockback_force: float = 100
@export var hitstop_duration: float = 0.03
@export var hitstop_scale: float = 0.1
@export var shake_trauma: float = 0.1
@export var lifetime: float = 2.0

@export_group("Comportamiento")
@export var pierce: int = 0
@export var max_distance: float = 0.0
@export var drag: float = 0.0
@export var stop_speed: float = 60.0
@export var wall_bounces: int = 0
@export var wall_bounce_damping: float = 0.6
@export var spin_speed: float = 0.0
@export var wall_fx: bool = true

@export_group("Explosión")
@export var explode_radius: float = 0.0
@export var explode_damage: int = 0
@export var explode_knockback: float = 600.0
@export var explode_on_enemy: bool = true
@export var explode_on_wall: bool = true
@export var explode_on_expire: bool = true
@export_flags_2d_physics var explode_mask: int = 16
@export var explosion_sound: StringName = &"ExplosionCohete"

@export_group("Humo")
@export var smoke_interval: float = 0.0

@export_group("Llama")
@export var flame: bool = false
@export var flame_start_size: float = 20.0
@export var flame_end_size: float = 70.0

var attacker: Node2D = null
var bounces_left: int = 0

var _hit: Array[RID] = []
var _travelled: float = 0.0
var _age: float = 0.0
var _smoke_timer: float = 0.0
var _done: bool = false
var _visual: Node2D = null


func _ready() -> void:
	monitoring = false
	monitorable = false
	_visual = get_node_or_null("Sprite2D") as Node2D
	if flame:
		var unshaded := CanvasItemMaterial.new()
		unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		unshaded.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = unshaded


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	if _age >= lifetime:
		_expire()
		return
	if drag > 0.0:
		speed = move_toward(speed, 0.0, drag * delta)
		if speed <= stop_speed:
			_expire()
			return
	if spin_speed != 0.0 and _visual != null:
		_visual.rotation += spin_speed * delta
	if smoke_interval > 0.0:
		_smoke_timer -= delta
		if _smoke_timer <= 0.0:
			_smoke_timer = smoke_interval
			Fx.smoke(global_position - Vector2.RIGHT.rotated(rotation) * 20.0, -Vector2.RIGHT.rotated(rotation) * 80.0)
	if flame:
		queue_redraw()
	var direction := Vector2.RIGHT.rotated(rotation)
	var step := speed * delta
	var from := global_position
	var to := from + direction * step
	var query := PhysicsRayQueryParameters2D.create(from, to, collision_mask, _hit)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.hit_from_inside = true
	var result := get_world_2d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		global_position = to
		_travelled += step
		if max_distance > 0.0 and _travelled >= max_distance:
			_expire()
		return
	var target := result["collider"] as Hurtbox
	if target == null:
		_hit_wall(result, direction)
		return
	_hit.append(result["rid"])
	_hit_target(target, direction)
	if explode_radius > 0.0 and explode_on_enemy:
		global_position = result["position"]
		_explode()
		return
	if pierce > 0:
		pierce -= 1
		global_position = result["position"]
		return
	_finish()


func _hit_target(target: Hurtbox, direction: Vector2) -> void:
	if damage_amount <= 0:
		return
	var hit := HitInfo.new()
	hit.damage = damage_amount
	hit.knockback_force = knockback_force
	hit.direction = direction
	hit.source = attacker
	if target.receive_hit(hit):
		if hitstop_duration > 0.0:
			HitStop.trigger(hitstop_duration, hitstop_scale)
		if shake_trauma > 0.0:
			CameraShake.add_trauma(shake_trauma)


func _hit_wall(result: Dictionary, direction: Vector2) -> void:
	var normal: Vector2 = result["normal"]
	if normal == Vector2.ZERO:
		normal = -direction
	if wall_fx and not flame:
		Fx.wall_impact(result["position"], normal, direction, true)
	if explode_radius > 0.0 and explode_on_wall and wall_bounces <= 0 and bounces_left <= 0:
		global_position = result["position"] + normal * 6.0
		_explode()
		return
	if wall_bounces > 0 or bounces_left > 0:
		if wall_bounces > 0:
			wall_bounces -= 1
			speed *= wall_bounce_damping
		else:
			bounces_left -= 1
		rotation = direction.bounce(normal).angle()
		global_position = result["position"] + normal * 4.0
		_hit.clear()
		return
	_finish()


func _expire() -> void:
	if explode_radius > 0.0 and explode_on_expire:
		_explode()
		return
	_finish()


func _explode() -> void:
	if _done:
		return
	_done = true
	Fx.explosion(global_position, explode_radius, explosion_sound)
	CameraShake.add_trauma(0.35 + explode_radius / 1000.0)
	for hurtbox in AttackQuery.hurtboxes_in_arc(get_world_2d(), global_position, Vector2.RIGHT, explode_radius, 360.0, explode_mask):
		var hit := HitInfo.new()
		hit.damage = explode_damage
		hit.knockback_force = explode_knockback
		var away := hurtbox.global_position - global_position
		hit.direction = away.normalized() if away.length_squared() > 1.0 else Vector2.from_angle(randf() * TAU)
		hit.source = attacker
		hurtbox.receive_hit(hit)
	HitStop.trigger(0.05, 0.1)
	queue_free()


func _finish() -> void:
	_done = true
	queue_free()


func _draw() -> void:
	if not flame:
		return
	var t := clampf(_age / maxf(lifetime, 0.01), 0.0, 1.0)
	var size := lerpf(flame_start_size, flame_end_size, t)
	var cells := maxi(int(size / 10.0), 1)
	var base := Color(3.0, 2.2, 0.7, 1.0).lerp(Color(1.6, 0.35, 0.1, 0.0), t)
	var seed := get_instance_id()
	for y in range(-cells, cells + 1):
		for x in range(-cells, cells + 1):
			var d := sqrt(float(x * x + y * y)) / float(cells)
			var noise := float(absi(hash(Vector3i(x, y, seed + int(_age * 20.0)))) % 100) / 100.0
			if d > 0.75 + 0.35 * noise:
				continue
			var c := base.lerp(Color(1.4, 0.3, 0.08, base.a * 0.6), d)
			draw_rect(Rect2(Vector2(x, y) * 10.0 - Vector2(5, 5), Vector2(10, 10)), c)
