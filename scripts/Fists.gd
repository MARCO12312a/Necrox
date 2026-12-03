extends WeaponBase

enum State { IDLE, PUNCHING, CHARGING, HEAVY }

@export_flags_2d_physics var hit_mask: int = 0
@export var fx_sprite: AnimatedSprite2D
@export var fist_sprite: Node2D

@export_group("Puños")
@export var punch_damage: int = 1
@export var punch_knockback: float = 250.0
@export var punch_stun: float = 0.15
@export var punch_range: float = 40.0
@export var punch_arc_degrees: float = 90.0
@export var punch_windup: float = 0.04
@export var punch_recovery: float = 0.16
@export var combo_steps: int = 2
@export var combo_reset_time: float = 0.4
@export var input_buffer_time: float = 0.1
@export var punch_reach: float = 10.0
@export var fist_side_offset: float = 6.0
@export var self_knockback_force: float = 60.0
@export var hitstop_duration: float = 0.04
@export var hitstop_scale: float = 0.1
@export var shake_trauma: float = 0.15

@export_group("Gancho")
@export var hook_enabled: bool = true
@export var hook_angle_degrees: float = 70.0
@export var hook_follow_through: float = 0.6
@export var hook_swing_time: float = 0.1
@export var hook_rotates_fist: bool = true

@export_group("Golpe cargado")
@export var charge_action: StringName = &"special_attack"
@export var charge_time: float = 1.0
@export var max_hold_time: float = 2.0
@export var charge_move_ratio: float = 0.35
@export var charge_pullback: float = 6.0
@export var heavy_min_damage: int = 2
@export var heavy_max_damage: int = 6
@export var heavy_min_knockback: float = 500.0
@export var heavy_max_knockback: float = 1400.0
@export var heavy_stun: float = 0.5
@export var heavy_range: float = 52.0
@export var heavy_arc_degrees: float = 100.0
@export var heavy_windup: float = 0.06
@export var heavy_recovery: float = 0.35
@export var heavy_reach: float = 18.0
@export var heavy_lunge_force: float = 350.0
@export var heavy_hitstop_duration: float = 0.12
@export var heavy_shake_trauma: float = 0.5

@export_group("Destello de carga")
@export var flash_color: Color = Color(1.0, 0.9, 0.2)
@export var flash_max: float = 0.7
@export var flash_min_speed: float = 8.0
@export var flash_max_speed: float = 30.0

@export_group("Efectos")
@export var whiff_animation: StringName = &"whiff"
@export var hit_animation: StringName = &"hit"
@export var charged_whiff_animation: StringName = &"charge_whiff"
@export var charged_hit_animation: StringName = &"charge_hit"
@export var whiff_offset: float = 24.0
@export var mirror_alternate_fx: bool = true

var state: State = State.IDLE
var _timer: float = 0.0
var _strike_windup: float = 0.0
var _strike_total: float = 0.0
var _impact_done: bool = false
var _attack_dir: Vector2 = Vector2.RIGHT
var _combo_index: int = 0
var _since_last_punch: float = INF
var _buffered: bool = false
var _charge: float = 0.0
var _hold: float = 0.0
var _flash_phase: float = 0.0
var _fx_follow: bool = false
var _fist_tween: Tween = null
var _fist_rest: Vector2 = Vector2.ZERO
var _fist_rest_rotation: float = 0.0


func _ready() -> void:
	if fist_sprite != null:
		_fist_rest = fist_sprite.position
		_fist_rest_rotation = fist_sprite.rotation
	if fx_sprite != null:
		fx_sprite.top_level = true
		fx_sprite.visible = false
		fx_sprite.animation_finished.connect(_on_fx_finished)


func _exit_tree() -> void:
	_end_charge_effects()


func _process(_delta: float) -> void:
	if state == State.IDLE or state == State.CHARGING:
		rotation = _aim_direction().angle()
	if fx_sprite != null and fx_sprite.visible and _fx_follow:
		fx_sprite.global_position = global_position + _attack_dir * whiff_offset


func _physics_process(delta: float) -> void:
	if state == State.IDLE:
		_since_last_punch += delta
	elif state == State.CHARGING:
		_process_charge(delta)
	else:
		_process_strike(delta)


func try_attack() -> bool:
	if state == State.IDLE:
		_start_punch()
		return true
	if state == State.PUNCHING and _strike_total - _timer <= input_buffer_time:
		_buffered = true
	return false


func try_special_attack() -> bool:
	if state != State.IDLE:
		return false
	state = State.CHARGING
	_charge = 0.0
	_hold = 0.0
	_flash_phase = 0.0
	if attacker != null and "move_speed_multiplier" in attacker:
		attacker.move_speed_multiplier = charge_move_ratio
	if attacker != null and attacker.has_method("mark_combat"):
		attacker.mark_combat()
	return false


func release_special_attack() -> bool:
	if state != State.CHARGING:
		return false
	_start_heavy()
	return true


func is_swinging() -> bool:
	return state == State.PUNCHING or state == State.HEAVY


func is_automatic() -> bool:
	return true


func is_charging() -> bool:
	return state == State.CHARGING


func get_charge_ratio() -> float:
	if charge_time <= 0.0:
		return 1.0
	return clampf(_charge / charge_time, 0.0, 1.0)


func _start_punch() -> void:
	if _since_last_punch > combo_reset_time:
		_combo_index = 0
	state = State.PUNCHING
	_attack_dir = _aim_direction()
	rotation = _attack_dir.angle()
	_begin_strike(punch_windup, punch_windup + punch_recovery)
	var side := 1.0 if _combo_index % 2 == 0 else -1.0
	if hook_enabled:
		_animate_hook(side, punch_windup + punch_recovery)
	else:
		_animate_fist(punch_reach, side * fist_side_offset, punch_windup, punch_recovery)


func _start_heavy() -> void:
	_end_charge_effects()
	state = State.HEAVY
	_attack_dir = _aim_direction()
	rotation = _attack_dir.angle()
	_begin_strike(heavy_windup, heavy_windup + heavy_recovery)
	if attacker != null and heavy_lunge_force > 0.0:
		attacker.apply_self_knockback(_attack_dir, heavy_lunge_force)
	_animate_fist(heavy_reach, 0.0, heavy_windup, heavy_recovery)


func _begin_strike(windup: float, total: float) -> void:
	_timer = 0.0
	_strike_windup = windup
	_strike_total = total
	_impact_done = false
	_buffered = false


func _process_charge(delta: float) -> void:
	if not Input.is_action_pressed(charge_action):
		_release_by_itself()
		return
	_hold += delta
	_charge = minf(_hold, charge_time)
	var t := get_charge_ratio()
	_flash_phase += delta * lerpf(flash_min_speed, flash_max_speed, t)
	var pulse := 0.5 + 0.5 * sin(_flash_phase)
	_set_flash(flash_max * pulse * lerpf(0.4, 1.0, t))
	if fist_sprite != null:
		fist_sprite.position = _fist_rest + Vector2(-charge_pullback * t, 0.0)
	if _hold >= max_hold_time:
		_release_by_itself()


func _release_by_itself() -> void:
	if attacker != null and attacker.has_method("can_use_weapon") and not attacker.can_use_weapon():
		_cancel_charge()
		return
	_start_heavy()
	if attacker != null and attacker.has_method("notify_attack_started"):
		attacker.notify_attack_started()


func _process_strike(delta: float) -> void:
	_timer += delta
	if not _impact_done and _timer >= _strike_windup:
		_impact_done = true
		_resolve_impact()
	if _timer >= _strike_total:
		_finish_strike()


func _finish_strike() -> void:
	var was_punch := state == State.PUNCHING
	state = State.IDLE
	_since_last_punch = 0.0
	if was_punch and _buffered:
		_start_punch()


func _resolve_impact() -> void:
	var heavy := state == State.HEAVY
	var t := get_charge_ratio()
	var radius := heavy_range if heavy else punch_range
	var arc := heavy_arc_degrees if heavy else punch_arc_degrees
	var targets := AttackQuery.hurtboxes_in_arc(get_world_2d(), global_position, _attack_dir, radius, arc, hit_mask)
	var first_hit: Hurtbox = null
	for target in targets:
		var hit := HitInfo.new()
		hit.source = attacker
		if heavy:
			hit.damage = roundi(lerpf(heavy_min_damage, heavy_max_damage, t))
			hit.knockback_force = lerpf(heavy_min_knockback, heavy_max_knockback, t)
			hit.stun_duration = heavy_stun
			hit.direction = _attack_dir
			hit.heavy = true
		else:
			hit.damage = punch_damage
			hit.knockback_force = punch_knockback
			hit.stun_duration = punch_stun
			hit.direction = _direction_to(target)
		if target.receive_hit(hit) and first_hit == null:
			first_hit = target

	var step := 0 if heavy else _combo_index + 1
	if first_hit != null:
		_play_fx(charged_hit_animation if heavy else hit_animation, step, first_hit.global_position, false)
		if heavy:
			HitStop.trigger(heavy_hitstop_duration, hitstop_scale)
			CameraShake.add_trauma(lerpf(shake_trauma, heavy_shake_trauma, t))
		else:
			HitStop.trigger(hitstop_duration, hitstop_scale)
			CameraShake.add_trauma(shake_trauma)
			if attacker != null and self_knockback_force > 0.0:
				attacker.apply_self_knockback(-_attack_dir, self_knockback_force)
	else:
		_play_fx(charged_whiff_animation if heavy else whiff_animation, step, global_position + _attack_dir * whiff_offset, true)

	if not heavy:
		_combo_index = (_combo_index + 1) % maxi(combo_steps, 1)


func _cancel_charge() -> void:
	_end_charge_effects()
	state = State.IDLE
	if fist_sprite != null:
		fist_sprite.position = _fist_rest
		fist_sprite.rotation = _fist_rest_rotation


func _end_charge_effects() -> void:
	_set_flash(0.0)
	if attacker != null and "move_speed_multiplier" in attacker:
		attacker.move_speed_multiplier = 1.0


func _set_flash(amount: float) -> void:
	if attacker != null and attacker.has_method("set_flash"):
		attacker.set_flash(flash_color, amount)


func _play_fx(base_name: StringName, step: int, at: Vector2, follow: bool) -> void:
	if fx_sprite == null or fx_sprite.sprite_frames == null:
		return
	var animation_name := base_name
	if step > 0:
		var numbered := StringName("%s_%d" % [base_name, step])
		if fx_sprite.sprite_frames.has_animation(numbered):
			animation_name = numbered
	if not fx_sprite.sprite_frames.has_animation(animation_name):
		return
	_fx_follow = follow
	fx_sprite.global_position = at
	fx_sprite.global_rotation = _attack_dir.angle()
	fx_sprite.flip_v = mirror_alternate_fx and step > 0 and step % 2 == 0
	fx_sprite.visible = true
	fx_sprite.stop()
	fx_sprite.play(animation_name)


func _on_fx_finished() -> void:
	fx_sprite.visible = false


func _restart_fist_tween() -> void:
	if _fist_tween != null and _fist_tween.is_valid():
		_fist_tween.kill()
	_fist_tween = create_tween()


func _animate_fist(reach: float, side: float, out_time: float, back_time: float) -> void:
	if fist_sprite == null:
		return
	_restart_fist_tween()
	fist_sprite.position = _fist_rest + Vector2(0.0, side)
	fist_sprite.rotation = _fist_rest_rotation
	_fist_tween.tween_property(fist_sprite, "position", _fist_rest + Vector2(reach, side), maxf(out_time, 0.01)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_fist_tween.tween_property(fist_sprite, "position", _fist_rest, maxf(back_time, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _animate_hook(side: float, total_time: float) -> void:
	if fist_sprite == null:
		return
	_restart_fist_tween()
	var swing := deg_to_rad(hook_angle_degrees)
	var from_angle := swing * side
	var to_angle := -swing * side * hook_follow_through
	var swing_time := clampf(hook_swing_time, 0.01, total_time)
	var back_time := maxf(total_time - swing_time, 0.05)
	_set_hook_pose(0.0, from_angle, to_angle)
	_fist_tween.tween_method(_set_hook_pose.bind(from_angle, to_angle), 0.0, 1.0, swing_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fist_tween.tween_property(fist_sprite, "position", _fist_rest, back_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fist_tween.parallel().tween_property(fist_sprite, "rotation", _fist_rest_rotation, back_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_hook_pose(progress: float, from_angle: float, to_angle: float) -> void:
	var angle := lerpf(from_angle, to_angle, progress)
	var radius := _fist_rest.length() + punch_reach * sin(progress * PI)
	fist_sprite.position = Vector2.from_angle(_fist_rest.angle() + angle) * radius
	fist_sprite.rotation = _fist_rest_rotation + (angle if hook_rotates_fist else 0.0)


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