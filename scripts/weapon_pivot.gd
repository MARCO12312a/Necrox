extends WeaponBase

enum State { AIMING, SWINGING, THRUSTING }

@export var current_weapon: MeleeWeaponData
@export_flags_2d_physics var hit_mask: int = 0

@onready var weapon_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var trail_sprite: AnimatedSprite2D = $TrailSprite

@export_group("Trail")
@export var swing_trail_offset: Vector2 =Vector2(24,0)
@export var thrust_trail_offset: Vector2=Vector2(32,0)
@export var invert_swing_trail: bool = false

var state: State = State.AIMING
var swing_side: int = 0
var special_cooldown_timer: float = 0.0

var _attack_time: float = 0.0
var _attack_total: float = 0.0
var _impact_times: Array[float] = []
var _next_impact: int = 0
var _attack_dir: Vector2 = Vector2.RIGHT
var _buffered_attack: bool = false
var _visual_tween: Tween = null


func _ready() -> void:
	weapon_sprite.scale = current_weapon.base_scale
	trail_sprite.visible = false
	trail_sprite.top_level = true
	trail_sprite.animation_finished.connect(_on_trail_finished)


func _process(_delta: float) -> void:
	if state == State.AIMING:
		rotation = _aim_direction().angle()
	if trail_sprite.visible:
		trail_sprite.global_position = global_position


func _physics_process(delta: float) -> void:
	if special_cooldown_timer > 0.0:
		special_cooldown_timer -= delta
	if state == State.AIMING:
		return

	_attack_time += delta
	while _next_impact < _impact_times.size() and _attack_time >= _impact_times[_next_impact]:
		_next_impact += 1
		_resolve_impact()
	if _attack_time >= _attack_total:
		_finish_attack()


func try_attack() -> bool:
	if state == State.AIMING:
		_start_swing()
		return true
	if state == State.SWINGING and _attack_total - _attack_time <= current_weapon.input_buffer_time:
		_buffered_attack = true
	return false


func try_special_attack() -> bool:
	if state != State.AIMING or special_cooldown_timer > 0.0:
		return false
	_start_thrust()
	return true


func is_swinging() -> bool:
	return state != State.AIMING


func is_automatic() -> bool:
	return true


func _start_swing() -> void:
	var w := current_weapon
	state = State.SWINGING
	_attack_dir = _aim_direction()
	var windup := w.windup_duration
	var strike := w.strike_duration
	_begin_timeline(windup + strike + w.still_duration, [windup + strike * 0.5])

	var base_angle := _attack_dir.angle()
	var half_arc := deg_to_rad(w.swing_arc_degrees) * 0.5
	var side := 1.0 if swing_side == 0 else -1.0
	var end_angle := base_angle + half_arc * side
	var windup_angle := base_angle - (half_arc + deg_to_rad(w.windup_degrees)) * side
	swing_side = 1 - swing_side

	rotation = base_angle
	_restart_visual_tween()
	_visual_tween.tween_property(self, "rotation", windup_angle, windup).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_visual_tween.tween_callback(_play_trail.bind(&"swing", (side < 0.0) != invert_swing_trail,swing_trail_offset))
	_visual_tween.tween_property(self, "rotation", end_angle, strike).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_visual_tween.parallel().tween_property(weapon_sprite, "scale", w.base_scale * w.swing_scale, strike * 0.5)
	_visual_tween.tween_property(weapon_sprite, "scale", w.base_scale, strike * 1.5)


func _start_thrust() -> void:
	var w := current_weapon
	state = State.THRUSTING
	special_cooldown_timer = w.thrust_cooldown
	_attack_dir = _aim_direction()
	rotation = _attack_dir.angle()

	var out_time := w.thrust_duration
	var back_time := w.thrust_duration * 1.3
	var impacts: Array[float] = []
	for i in w.thrust_hits:
		impacts.append(out_time * 0.5 + i * w.thrust_hit_interval)
	_begin_timeline(out_time + back_time, impacts)

	attacker.apply_self_knockback(_attack_dir, w.lunge_force)
	attacker.grant_invincibility(out_time + back_time)

	weapon_sprite.position = Vector2.ZERO
	_restart_visual_tween()
	_visual_tween.tween_callback(_play_trail.bind(&"thrust", false,thrust_trail_offset))
	_visual_tween.tween_property(weapon_sprite, "position", Vector2.RIGHT * w.thrust_distance, out_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_visual_tween.tween_property(weapon_sprite, "position", Vector2.ZERO, back_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _begin_timeline(total: float, impacts: Array[float]) -> void:
	_attack_time = 0.0
	_attack_total = total
	_impact_times = impacts
	_next_impact = 0
	_buffered_attack = false


func _resolve_impact() -> void:
	var w := current_weapon
	var thrusting := state == State.THRUSTING
	var targets: Array[Hurtbox]
	if thrusting:
		targets = AttackQuery.hurtboxes_in_box(get_world_2d(), global_position, _attack_dir, w.thrust_length, w.thrust_width, hit_mask)
	else:
		targets = AttackQuery.hurtboxes_in_arc(get_world_2d(), global_position, _attack_dir, w.attack_range, w.swing_arc_degrees, hit_mask)

	var landed := false
	for target in targets:
		var hit := HitInfo.new()
		hit.damage = w.thrust_damage if thrusting else w.swing_damage
		hit.knockback_force = w.thrust_knockback_force if thrusting else w.knockback_force
		hit.stun_duration = w.stun_duration
		hit.source = attacker
		hit.direction = _attack_dir if thrusting else _direction_to(target)
		if target.receive_hit(hit):
			landed = true

	if landed:
		_on_hit_landed()


func _on_hit_landed() -> void:
	var w := current_weapon
	HitStop.trigger(w.hitstop_duration, w.hitstop_scale)
	CameraShake.add_trauma(w.shake_trauma)
	if state == State.SWINGING:
		attacker.apply_self_knockback(-_attack_dir, w.self_knockback_force)
	var punch := create_tween()
	punch.tween_property(weapon_sprite, "scale", w.base_scale * (w.swing_scale + 0.4), 0.03).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	punch.tween_property(weapon_sprite, "scale", w.base_scale, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _finish_attack() -> void:
	state = State.AIMING
	weapon_sprite.position = Vector2.ZERO
	if _buffered_attack:
		_start_swing()


func _aim_direction() -> Vector2:
	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length_squared() < 0.0001:
		return Vector2.RIGHT.rotated(rotation)
	return to_mouse.normalized()


func _direction_to(target: Node2D) -> Vector2:
	var to_target := target.global_position - global_position
	if to_target.length_squared() < 0.0001:
		return _attack_dir
	return to_target.normalized()


func _restart_visual_tween() -> void:
	if _visual_tween != null and _visual_tween.is_valid():
		_visual_tween.kill()
	_visual_tween = create_tween()


func _play_trail(animation_name: StringName, mirrored: bool, trail_offset:Vector2) -> void:
	if trail_sprite.sprite_frames == null or not trail_sprite.sprite_frames.has_animation(animation_name):
		return
	trail_sprite.global_position = global_position
	trail_sprite.global_rotation = _attack_dir.angle()
	trail_sprite.centered=true
	trail_sprite.offset=trail_offset
	trail_sprite.flip_v = mirrored
	trail_sprite.visible = true
	trail_sprite.stop()
	trail_sprite.play(animation_name)


func _on_trail_finished() -> void:
	trail_sprite.visible = false