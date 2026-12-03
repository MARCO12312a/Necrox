extends EnemyBase

enum Personality { RANDOM, BASIC, COMBO, CHARGER, FEINTER, DODGER, BERSERKER }

@export_group("Ataque")
@export var attack_range: float = 48.0
@export var keep_distance: float = 36.0
@export var back_off_speed_ratio: float = 0.5
@export var attack_arc_degrees: float = 120.0
@export var telegraph_duration: float = 0.4
@export var attack_recovery: float = 0.25
@export var attack_cooldown: float = 1.0
@export var damage_amount: int = 1
@export var knockback_force: float = 300.0
@export var chase_speed_ratio: float = 1.15
@export_flags_2d_physics var attack_mask: int = 0
@export var anim_attack: StringName = &"attack"
@export var attack_hit_frame: int = 4

@export_group("Castigo")
@export var punish_detect_distance: float = 280.0
@export var punish_telegraph: float = 0.16
@export var punish_cooldown: float = 3.0
@export var flank_check_width: float = 90.0
@export var flank_angle_degrees: float = 55.0

@export_group("Personalidad")
@export var variant: Personality = Personality.RANDOM
@export var random_weights: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0])
@export var tint_combo: Color = Color(1.0, 0.82, 0.66)
@export var tint_charger: Color = Color(0.8, 0.68, 0.68)
@export var tint_feinter: Color = Color(0.8, 0.76, 1.0)
@export var tint_dodger: Color = Color(0.76, 1.0, 0.8)
@export var rage_color: Color = Color(1.0, 0.32, 0.28)

@export_group("Combo")
@export var combo_hits: int = 3
@export var combo_quick_telegraph: float = 0.26
@export var combo_light_knockback_ratio: float = 0.3
@export var combo_final_telegraph: float = 0.5
@export var combo_step_speed: float = 650.0
@export var combo_final_damage_bonus: int = 1
@export var combo_final_knockback: float = 750.0
@export var combo_final_recovery: float = 0.7

@export_group("Embestida")
@export var charge_min_distance: float = 200.0
@export var charge_max_distance: float = 620.0
@export var charge_windup: float = 0.75
@export var charge_speed: float = 1900.0
@export var charge_distance: float = 720.0
@export var charge_hit_radius: float = 110.0
@export var charge_damage: int = 1
@export var charge_knockback: float = 900.0
@export var charge_stun_miss: float = 0.9
@export var charge_stun_wall: float = 1.4
@export var charge_cooldown: float = 2.5
@export var charger_scale: float = 1.15
@export var charger_speed_ratio: float = 0.85

@export_group("Finta")
@export var feint_chance: float = 0.6
@export var feint_fake_time: float = 0.25
@export var feint_pause: float = 0.3
@export var feint_wait_max: float = 0.9
@export var feint_strike_telegraph: float = 0.14
@export var feint_back_speed: float = 180.0
@export var feint_reach_bonus: float = 50.0
@export var feint_lunge_speed: float = 750.0

@export_group("Esquivo")
@export var dodger_dodge_chance: float = 0.85
@export var dodger_dodge_cooldown: float = 0.6
@export var zigzag_amplitude: float = 0.8
@export var zigzag_frequency: float = 5.0
@export var dodger_speed_ratio: float = 1.25
@export var dodger_scale: float = 0.9

@export_group("Rabia")
@export var rage_threshold: float = 0.4
@export var rage_speed_ratio: float = 1.6
@export var rage_cooldown_ratio: float = 0.45
@export var rage_telegraph_ratio: float = 0.65

var personality: Personality = Personality.BASIC
var _combo_step: int = 0
var _charge_pending: bool = false
var _charge_dir: Vector2 = Vector2.ZERO
var _charge_left: float = 0.0
var _charge_hit: bool = false
var _feint_state: int = 0
var _feint_timer: float = 0.0
var _saw_roll: bool = false
var _feint_strike: bool = false
var _enraged: bool = false
var _time: float = 0.0
var _tint: Color = Color.WHITE
var _roll_near: bool = false
var _punish_timer: float = 0.0
var _flank_sign: float = 0.0


func _ready() -> void:
	super._ready()
	personality = variant if variant != Personality.RANDOM else _roll_variant()
	match personality:
		Personality.COMBO:
			_tint = tint_combo
		Personality.CHARGER:
			_tint = tint_charger
			velocidad *= charger_speed_ratio
			super_armor_while_attacking = true
			_scale_visual(charger_scale)
		Personality.FEINTER:
			_tint = tint_feinter
		Personality.DODGER:
			_tint = tint_dodger
			dodge_chance = dodger_dodge_chance
			dodge_cooldown = dodger_dodge_cooldown
			dodges_projectiles = true
			dodges_melee = true
			velocidad *= dodger_speed_ratio
			_scale_visual(dodger_scale)
	sprite.self_modulate = _tint


func _roll_variant() -> Personality:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var options := [Personality.COMBO, Personality.CHARGER, Personality.FEINTER, Personality.DODGER, Personality.BERSERKER]
	var weights := random_weights
	if weights.size() < options.size():
		weights = PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0])
	return options[rng.rand_weighted(weights)]


func _scale_visual(factor: float) -> void:
	sprite.scale *= factor
	var shadow := get_node_or_null("Shadow") as Node2D
	if shadow != null:
		shadow.scale *= factor


func _think(delta: float) -> void:
	_time += delta
	_punish_timer = maxf(_punish_timer - delta, 0.0)
	if _player_rolling() and _reach_distance() < punish_detect_distance:
		_roll_near = true
	if _enraged:
		sprite.self_modulate = rage_color.lerp(Color.WHITE, 0.25 + 0.25 * sin(_time * 12.0))
	match mode:
		Mode.MOVE:
			_move(delta)
		Mode.TELEGRAPH:
			_process_telegraph(delta)
		Mode.ACTION:
			_process_charge(delta)
		Mode.RECOVER:
			stop_moving(delta)
			mode_timer -= delta
			if mode_timer <= 0.0:
				release_token()
				mode = Mode.MOVE


func _on_interrupted() -> void:
	_combo_step = 0
	_charge_pending = false
	_feint_state = 0
	_feint_strike = false


func _reach_distance() -> float:
	return Fx.body_center(self).distance_to(Fx.body_center(player))


func _chase_point() -> Vector2:
	return player.global_position + (Fx.body_center(player) - player.global_position) - (Fx.body_center(self) - global_position)


func _move(delta: float) -> void:
	var distance := _reach_distance()
	if _roll_near and not _player_rolling():
		_roll_near = false
		if _punish_timer <= 0.0 and distance <= engage_distance * 1.4:
			_punish()
			return
	if personality == Personality.CHARGER and _try_charge(distance):
		return
	var wants_attack := attack_cooldown_timer <= 0.0 and distance <= engage_distance
	if wants_attack and request_token():
		if distance <= attack_range and has_line_of_sight(player.global_position):
			_start_attack()
			return
		_chase(delta, distance)
		return
	if has_token() and not wants_attack:
		release_token()
	if distance < keep_distance * 0.75:
		steer_direction(-direction_to_player(), velocidad * back_off_speed_ratio, delta)
		return
	_approach(get_team_move_target(), velocidad, delta)


func _punish() -> void:
	_punish_timer = punish_cooldown
	request_token()
	_combo_step = 0
	_feint_state = 0
	_feint_strike = true
	velocity = _lunge_velocity(feint_lunge_speed, punish_telegraph)
	start_telegraph(punish_telegraph)
	_begin_attack_anim(punish_telegraph)


func _ally_blocking() -> bool:
	var to_player := _chase_point() - global_position
	var length := to_player.length()
	if length < 1.0:
		return false
	var dir := to_player / length
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not other is Node2D:
			continue
		var rel: Vector2 = (other as Node2D).global_position - global_position
		var along := rel.dot(dir)
		if along <= 0.0 or along >= length:
			continue
		if absf(rel.cross(dir)) < flank_check_width:
			return true
	return false


func _approach(point: Vector2, speed: float, delta: float, arrive: float = 6.0) -> void:
	if personality != Personality.DODGER or global_position.distance_to(point) <= attack_range * 2.0:
		steer_towards(point, speed, delta, arrive)
		return
	var next := _next_path_point(point)
	var dir := (next - global_position).normalized()
	if dir == Vector2.ZERO:
		stop_moving(delta)
		return
	steer_direction(dir.rotated(sin(_time * zigzag_frequency) * zigzag_amplitude), speed, delta)


func _chase(delta: float, distance: float) -> void:
	if distance > keep_distance:
		var target := _chase_point()
		if _ally_blocking():
			if _flank_sign == 0.0:
				_flank_sign = 1.0 if randf() < 0.5 else -1.0
			var from_player := (global_position - player.global_position).rotated(deg_to_rad(flank_angle_degrees) * _flank_sign)
			target = player.global_position + from_player.normalized() * maxf(keep_distance * 1.5, distance * 0.6)
		else:
			_flank_sign = 0.0
		_approach(target, velocidad * chase_speed_ratio, delta, keep_distance)
	elif distance < keep_distance * 0.75:
		steer_direction(-direction_to_player(), velocidad * back_off_speed_ratio, delta)
	else:
		stop_moving(delta)


func _start_attack() -> void:
	_feint_strike = false
	if personality == Personality.FEINTER and randf() < feint_chance:
		_feint_state = 1
		_saw_roll = false
		start_telegraph(feint_fake_time)
		_begin_attack_anim(feint_fake_time * 1.8)
		return
	_combo_step = 0
	start_telegraph(telegraph_duration)
	_begin_attack_anim(telegraph_duration)


func _process_telegraph(delta: float) -> void:
	if _feint_strike or _combo_step > 0:
		if _reach_distance() <= keep_distance:
			velocity = Vector2.ZERO
		else:
			velocity = velocity.move_toward(Vector2.ZERO, acceleration * 0.3 * delta)
	else:
		stop_moving(delta)
	if _feint_state == 1:
		mode_timer -= delta
		if mode_timer <= 0.0:
			cancel_telegraph()
			_feint_state = 2
			_feint_timer = feint_wait_max
			velocity = -direction_to_player() * feint_back_speed
			play_anim(anim_idle)
		return
	if _feint_state == 2:
		_feint_timer -= delta
		var rolling := _player_rolling()
		if rolling:
			_saw_roll = true
		var waited := feint_wait_max - _feint_timer
		var go := (_saw_roll and not rolling) or (not _saw_roll and waited >= feint_pause) or _feint_timer <= 0.0
		if go:
			_feint_state = 0
			_feint_strike = true
			velocity = _lunge_velocity(feint_lunge_speed, feint_strike_telegraph)
			start_telegraph(feint_strike_telegraph)
			_begin_attack_anim(feint_strike_telegraph)
		return
	mode_timer -= delta
	if mode_timer > 0.0:
		return
	cancel_telegraph()
	if _charge_pending:
		_start_charge()
	else:
		_strike()


func _lunge_velocity(max_speed: float, time: float) -> Vector2:
	var gap := maxf(_reach_distance() - keep_distance, 0.0)
	return _aim_direction() * minf(max_speed, gap / maxf(time, 0.05) * 1.2)


func _aim_direction() -> Vector2:
	var to_target := Fx.body_center(player) - Fx.body_center(self)
	return to_target.normalized() if to_target.length_squared() > 0.0001 else direction_to_player()


func _hurtboxes_in_reach(dir: Vector2, reach: float, arc_degrees: float) -> Array[Hurtbox]:
	var origin := Fx.body_center(self)
	var half := deg_to_rad(arc_degrees) * 0.5
	var result: Array[Hurtbox] = []
	for hurtbox in AttackQuery.hurtboxes_in_arc(get_world_2d(), origin, dir, reach, 360.0, attack_mask):
		var shape := hurtbox.get_node_or_null("CollisionShape2D") as Node2D
		var center := shape.global_position if shape != null else hurtbox.global_position
		var to_target := center - origin
		if arc_degrees >= 360.0 or to_target.length_squared() < 1.0 or absf(dir.angle_to(to_target)) <= half:
			result.append(hurtbox)
	return result


func _player_rolling() -> bool:
	return player != null and player.get("current_state") == 1


func _begin_attack_anim(duration: float) -> void:
	if not has_anim(anim_attack):
		return
	var frames := sprite.sprite_frames
	var fps := frames.get_animation_speed(anim_attack)
	var hit_frame := clampi(attack_hit_frame, 0, frames.get_frame_count(anim_attack) - 1)
	sprite.play(anim_attack)
	sprite.frame = 0
	sprite.frame_progress = 0.0
	if hit_frame > 0 and fps > 0.0 and duration > 0.0:
		sprite.speed_scale = (_frames_units(0, hit_frame) / fps) / duration
	else:
		sprite.speed_scale = 1.0


func _continue_attack_anim(recovery: float) -> void:
	if not has_anim(anim_attack):
		return
	var frames := sprite.sprite_frames
	var fps := frames.get_animation_speed(anim_attack)
	var count := frames.get_frame_count(anim_attack)
	var hit_frame := clampi(attack_hit_frame, 0, count - 1)
	if sprite.animation != anim_attack:
		sprite.play(anim_attack)
	sprite.frame = hit_frame
	sprite.frame_progress = 0.0
	if fps > 0.0 and recovery > 0.0:
		sprite.speed_scale = (_frames_units(hit_frame, count) / fps) / recovery


func _frames_units(from_frame: int, to_frame: int) -> float:
	var units := 0.0
	for i in range(from_frame, to_frame):
		units += sprite.sprite_frames.get_frame_duration(anim_attack, i)
	return units


func _strike() -> void:
	var dir := _aim_direction()
	var final_hit := personality == Personality.COMBO and _combo_step >= combo_hits - 1
	var damage := damage_amount + (combo_final_damage_bonus if final_hit else 0)
	var force := knockback_force
	if personality == Personality.COMBO:
		force = combo_final_knockback if final_hit else knockback_force * combo_light_knockback_ratio
	var reach := attack_range + (feint_reach_bonus if _feint_strike else 0.0)
	_feint_strike = false
	for target in _hurtboxes_in_reach(dir, reach, attack_arc_degrees):
		var hit := HitInfo.new()
		hit.damage = damage
		hit.knockback_force = force
		hit.direction = (target.global_position - global_position).normalized()
		hit.source = self
		target.receive_hit(hit)
	if final_hit:
		CameraShake.add_trauma(0.15)
	if personality == Personality.COMBO and _combo_step < combo_hits - 1:
		_combo_step += 1
		var next_time := combo_final_telegraph if _combo_step == combo_hits - 1 else combo_quick_telegraph
		_continue_attack_anim(next_time)
		mode = Mode.TELEGRAPH
		start_telegraph(next_time)
		velocity = _lunge_velocity(combo_step_speed * (1.4 if _combo_step == combo_hits - 1 else 1.0), next_time)
		_begin_attack_anim.call_deferred(next_time)
		return
	var recovery := combo_final_recovery if final_hit else attack_recovery
	_combo_step = 0
	_continue_attack_anim(recovery)
	mode = Mode.RECOVER
	mode_timer = recovery
	attack_cooldown_timer = attack_cooldown


func _try_charge(distance: float) -> bool:
	if attack_cooldown_timer > 0.0 or distance < charge_min_distance or distance > charge_max_distance:
		return false
	if not has_line_of_sight(player.global_position) or not request_token():
		return false
	_charge_pending = true
	start_telegraph(charge_windup)
	play_anim(anim_idle)
	var base := sprite.scale
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(base.x * 1.15, base.y * 0.8), charge_windup * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "scale", base, 0.08)
	return true


func _start_charge() -> void:
	_charge_pending = false
	mode = Mode.ACTION
	_charge_dir = _aim_direction()
	_charge_left = charge_distance
	_charge_hit = false
	if has_anim(anim_walk):
		play_anim(anim_walk, _charge_dir.y < -absf(_charge_dir.x) * 0.5, 3.0)
	CameraShake.add_trauma(0.1)


func _process_charge(delta: float) -> void:
	if get_slide_collision_count() > 0 and _charge_left < charge_distance - charge_speed * delta * 1.5:
		_end_charge(true)
		return
	velocity = _charge_dir * charge_speed
	_charge_left -= charge_speed * delta
	if not _charge_hit:
		for target in _hurtboxes_in_reach(_charge_dir, charge_hit_radius, 360.0):
			var hit := HitInfo.new()
			hit.damage = charge_damage
			hit.knockback_force = charge_knockback
			hit.direction = _charge_dir
			hit.source = self
			if target.receive_hit(hit):
				_charge_hit = true
				CameraShake.add_trauma(0.25)
	if _charge_left <= 0.0:
		_end_charge(false)


func _end_charge(hit_wall: bool) -> void:
	release_token()
	attack_cooldown_timer = charge_cooldown
	mode = Mode.STUNNED
	mode_timer = charge_stun_wall if hit_wall else charge_stun_miss
	knockback_velocity = -_charge_dir * 350.0 if hit_wall else _charge_dir * 300.0
	if hit_wall:
		CameraShake.add_trauma(0.3)
		HitStop.trigger(0.04, 0.1)
	var tween := create_tween()
	for i in 4:
		tween.tween_property(sprite, "rotation", 0.18 if i % 2 == 0 else -0.18, mode_timer / 8.0)
		tween.tween_property(sprite, "rotation", 0.0, mode_timer / 8.0)


func _on_health_changed(new_health: int) -> void:
	super._on_health_changed(new_health)
	if personality != Personality.BERSERKER or _enraged or new_health <= 0:
		return
	if float(new_health) <= float(health.max_health) * rage_threshold:
		_enrage()


func _enrage() -> void:
	_enraged = true
	velocidad *= rage_speed_ratio
	attack_cooldown *= rage_cooldown_ratio
	telegraph_duration *= rage_telegraph_ratio
	attack_recovery *= rage_telegraph_ratio
	CameraShake.add_trauma(0.2)
	Fx.popup("!", Fx.body_center(self) + Vector2(0, -120), rage_color, true)
	var base := sprite.scale
	var tween := create_tween()
	tween.tween_property(sprite, "scale", base * 1.25, 0.08)
	tween.tween_property(sprite, "scale", base, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_revived() -> void:
	_tint = _tint * revive_tint
	sprite.self_modulate = _tint
	_combo_step = 0
	_charge_pending = false
	_feint_state = 0
	_feint_strike = false
