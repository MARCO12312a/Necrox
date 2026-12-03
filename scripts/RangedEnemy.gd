extends EnemyBase

@export_group("Disparo")
@export var projectile_scene: PackedScene
@export var muzzle: Node2D
@export var aim_line: Line2D
@export var shoot_sound: SfxPlayer
@export var preferred_distance: float = 800.0
@export var min_distance: float = 500.0
@export var max_shoot_distance: float = 1400.0
@export var retreat_speed_ratio: float = 0.9
@export var strafe_speed_ratio: float = 0.5
@export var strafe_switch_time: Vector2 = Vector2(1.0, 2.5)
@export var telegraph_duration: float = 0.5
@export var burst_count: int = 3
@export var burst_interval: float = 0.12
@export var spread_degrees: float = 6.0
@export var lead_accuracy: float = 0.8
@export var attack_recovery: float = 0.4
@export var attack_cooldown: float = 2.0
@export var projectile_speed: float = 650.0
@export var damage_amount: int = 1
@export var knockback_force: float = 250.0
@export var uses_attack_token: bool = true
@export var aim_error: float = 20.0
@export var burst_strafe_ratio: float = 0.35

@export_group("Cobertura")
@export var use_cover: bool = true
@export var cover_search_radius: float = 520.0
@export var cover_refresh_time: float = 1.2
@export var reposition_refresh_time: float = 0.9

@export_group("Mano")
@export var hand: Node2D
@export var hand_offset: float = 55.0
@export var hand_height: float = 20.0
@export var hand_deadzone: float = 12.0
@export var hand_bob: float = 5.0
@export var recoil_distance: float = 14.0
@export var recoil_time: float = 0.1

@export_group("Armas")
@export var guns: Array[EnemyGun] = []
@export var gun_sprite: Sprite2D
@export var newest_gun_bias: float = 2.0

@export_group("Cargador")
@export var magazine_size: int = 6
@export var reload_time: float = 1.4
@export var reload_spins: int = 2
@export var reload_sound: SfxPlayer

var _shots_left: int = 0
var _strafe_sign: float = 1.0
var _strafe_timer: float = 0.0
var _pellets: int = 1
var _pellet_spread: float = 0.0
var current_gun: EnemyGun = null
var _magazine: int = 0
var _reloading: bool = false
var _hand_side: float = 1.0
var _recoil: float = 0.0
var _spin: float = 0.0
var _spin_tween: Tween = null
var _cover_point: Vector2 = Vector2.INF
var _cover_timer: float = 0.0
var _vantage_point: Vector2 = Vector2.INF
var _vantage_timer: float = 0.0
var _aim_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	super._ready()
	_equip_gun(_pick_gun())
	_magazine = magazine_size
	if aim_line != null:
		aim_line.visible = false
		aim_line.top_level = true
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0


func _think(delta: float) -> void:
	match mode:
		Mode.MOVE:
			_move(delta)
		Mode.TELEGRAPH:
			_aim(delta)
		Mode.ACTION:
			_fire_burst(delta)
		Mode.RECOVER:
			var cover := _cover() if _reloading and use_cover and not EnemyDirector.hunting else Vector2.INF
			if cover != Vector2.INF:
				_cover_timer -= delta
				steer_towards(cover, velocidad * 1.1, delta, 30.0)
			else:
				stop_moving(delta)
			mode_timer -= delta
			if mode_timer <= 0.0:
				_end_attack()


func _on_interrupted() -> void:
	_hide_aim_line()
	_shots_left = 0
	if _reloading:
		_reloading = false
		_spin = 0.0


func _move(delta: float) -> void:
	var distance := distance_to_player()
	var sees := _clear_shot()
	_cover_timer -= delta
	_vantage_timer -= delta
	if distance < min_distance and not EnemyDirector.hunting:
		if has_token():
			release_token()
		_retreat(delta)
		return
	if not sees or distance > max_shoot_distance:
		if has_token():
			release_token()
		var spot := _vantage()
		steer_towards(spot, velocidad, delta, 40.0)
		return
	if use_cover and not EnemyDirector.hunting and (_reloading or attack_cooldown_timer > 0.7):
		var cover := _cover()
		if cover != Vector2.INF:
			steer_towards(cover, velocidad, delta, 30.0)
			return
	if attack_cooldown_timer <= 0.0 and _magazine <= 0 and not _reloading:
		_start_reload()
		return
	if attack_cooldown_timer <= 0.0 and not _reloading and (not uses_attack_token or request_token()):
		_aim_offset = Vector2.from_angle(randf() * TAU) * randf_range(0.0, aim_error)
		start_telegraph(telegraph_duration)
		return
	_hold_position(delta)


func _clear_shot() -> bool:
	if player == null:
		return false
	var origin := muzzle.global_position if muzzle != null else global_position
	var query := PhysicsRayQueryParameters2D.create(origin, Fx.body_center(player), sight_mask, [get_rid()])
	if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		return false
	return has_line_of_sight(player.global_position)


func _point_sees_player(point: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(point + (Fx.body_center(self) - global_position), Fx.body_center(player), sight_mask, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _vantage() -> Vector2:
	if _vantage_timer > 0.0 and _vantage_point != Vector2.INF and global_position.distance_to(_vantage_point) > 40.0:
		return _vantage_point
	_vantage_timer = reposition_refresh_time
	var best := player.global_position
	var best_cost := INF
	var base_angle := (global_position - player.global_position).angle()
	for i in 12:
		var angle := base_angle + TAU * float(i) / 12.0
		var point := EnemyDirector.clamp_to_navigation(self, player.global_position + Vector2.from_angle(angle) * preferred_distance)
		if point.distance_to(player.global_position) < min_distance * 0.9:
			continue
		if not _point_sees_player(point):
			continue
		var cost := global_position.distance_to(point)
		if cost < best_cost:
			best_cost = cost
			best = point
	_vantage_point = best
	return best


func _cover() -> Vector2:
	if _cover_timer > 0.0 and _cover_point != Vector2.INF:
		if _point_sees_player(_cover_point):
			_cover_timer = 0.0
		else:
			return _cover_point
	_cover_timer = cover_refresh_time
	_cover_point = Vector2.INF
	var best_cost := INF
	for i in 16:
		var radius := cover_search_radius * (0.35 + 0.65 * float(i % 4) / 3.0)
		var point := EnemyDirector.clamp_to_navigation(self, global_position + Vector2.from_angle(TAU * float(i) / 16.0 + randf() * 0.3) * radius)
		var distance := point.distance_to(player.global_position)
		if distance < min_distance or distance > max_shoot_distance + 200.0:
			continue
		if _point_sees_player(point):
			continue
		var cost := global_position.distance_to(point) + absf(distance - preferred_distance) * 0.5
		if cost < best_cost:
			best_cost = cost
			_cover_point = point
	return _cover_point


func _retreat(delta: float) -> void:
	var away := -direction_to_player()
	var step := away * velocidad * 0.5
	if test_move(global_transform, step):
		var side := away.orthogonal() * _strafe_sign
		if test_move(global_transform, side * velocidad * 0.5):
			_strafe_sign = -_strafe_sign
			side = -side
		steer_direction(side, velocidad * retreat_speed_ratio, delta)
		return
	steer_towards(EnemyDirector.clamp_to_navigation(self, global_position + step), velocidad * retreat_speed_ratio, delta)


func _hold_position(delta: float) -> void:
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_timer = randf_range(strafe_switch_time.x, strafe_switch_time.y)
		_strafe_sign = -_strafe_sign
	var target := get_team_move_target()
	if global_position.distance_to(target) > preferred_distance * 0.35:
		steer_towards(target, velocidad, delta)
		return
	var side := direction_to_player().orthogonal() * _strafe_sign
	if test_move(global_transform, side * velocidad * 0.25):
		_strafe_sign = -_strafe_sign
		side = -side
	steer_direction(side, velocidad * strafe_speed_ratio, delta)


func _aim(delta: float) -> void:
	stop_moving(delta)
	if not _clear_shot():
		cancel_telegraph()
		_hide_aim_line()
		release_token()
		mode = Mode.MOVE
		return
	_show_aim_line(_predicted_target())
	mode_timer -= delta
	if mode_timer <= 0.0:
		cancel_telegraph()
		_hide_aim_line()
		mode = Mode.ACTION
		_shots_left = maxi(burst_count, 1)
		mode_timer = 0.0
		_strafe_sign = 1.0 if randf() < 0.5 else -1.0


func _fire_burst(delta: float) -> void:
	var side := direction_to_player().orthogonal() * _strafe_sign
	if test_move(global_transform, side * 40.0):
		_strafe_sign = -_strafe_sign
		side = -side
	steer_direction(side, velocidad * burst_strafe_ratio, delta)
	mode_timer -= delta
	if mode_timer > 0.0:
		return
	if _clear_shot():
		_shoot()
	_shots_left -= 1
	_magazine -= 1
	if _magazine <= 0:
		_shots_left = 0
		_start_reload()
		return
	if _shots_left <= 0:
		mode = Mode.RECOVER
		mode_timer = attack_recovery
		attack_cooldown_timer = attack_cooldown
	else:
		mode_timer = burst_interval


func _pick_gun() -> EnemyGun:
	var wave: int = int(get_meta("wave", maxi(Run.wave, 1)))
	var options: Array[EnemyGun] = []
	var weights := PackedFloat32Array()
	var newest := 0
	for gun in guns:
		if gun != null and gun.min_wave <= wave:
			newest = maxi(newest, gun.min_wave)
	for gun in guns:
		if gun == null or gun.min_wave > wave:
			continue
		options.append(gun)
		weights.append(gun.weight * (newest_gun_bias if gun.min_wave == newest else 1.0))
	if options.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return options[rng.rand_weighted(weights)]


func _equip_gun(gun: EnemyGun) -> void:
	current_gun = gun
	if gun == null:
		return
	burst_count = gun.burst_count
	burst_interval = gun.burst_interval
	spread_degrees = gun.spread_degrees
	magazine_size = gun.magazine_size
	reload_time = gun.reload_time
	projectile_speed *= gun.projectile_speed_multiplier
	damage_amount = gun.damage
	telegraph_duration = gun.telegraph_duration
	attack_cooldown = gun.attack_cooldown
	_pellets = maxi(gun.pellets, 1)
	_pellet_spread = gun.pellet_spread_degrees
	if gun_sprite != null and gun.sprite != null:
		gun_sprite.texture = gun.sprite
		gun_sprite.centered = false
		gun_sprite.scale = Vector2.ONE * gun.sprite_scale
		gun_sprite.position = -gun.grip * gun.sprite_scale
	if muzzle != null:
		muzzle.position = (gun.muzzle - gun.grip) * gun.sprite_scale
	if shoot_sound != null and gun.shoot_sound != null:
		shoot_sound.stream = gun.shoot_sound
		shoot_sound.pitch_scale = gun.shoot_pitch
		shoot_sound.set("_base_pitch", gun.shoot_pitch)


func _start_reload() -> void:
	_reloading = true
	mode = Mode.RECOVER
	mode_timer = reload_time
	attack_cooldown_timer = maxf(attack_cooldown_timer, attack_cooldown * 0.5)
	if reload_sound != null:
		reload_sound.play_varied()
	if _spin_tween != null and _spin_tween.is_valid():
		_spin_tween.kill()
	_spin = 0.0
	_spin_tween = create_tween()
	_spin_tween.tween_property(self, "_spin", TAU * float(reload_spins), reload_time * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _finish_reload() -> void:
	_reloading = false
	_magazine = magazine_size
	_spin = 0.0


func is_reloading() -> bool:
	return _reloading


func _end_attack() -> void:
	if _reloading:
		_finish_reload()
	if uses_attack_token:
		release_token()
	mode = Mode.MOVE


func _shoot() -> void:
	if projectile_scene == null:
		push_error("RangedEnemy: falta Projectile Scene.")
		return
	var origin := muzzle.global_position if muzzle != null else global_position
	var target := _predicted_target()
	var direction := (target - origin).normalized()
	if direction == Vector2.ZERO:
		direction = direction_to_player()
	direction = direction.rotated(deg_to_rad(randf_range(-spread_degrees, spread_degrees) * 0.5))
	for i in _pellets:
		var angle := direction.angle()
		if _pellets > 1:
			angle += deg_to_rad(_pellet_spread * (float(i) / float(_pellets - 1) - 0.5))
		var projectile := projectile_scene.instantiate() as Node2D
		if "speed" in projectile:
			projectile.speed = projectile_speed * (1.0 if _pellets == 1 else randf_range(0.9, 1.1))
		if "damage" in projectile:
			projectile.damage = damage_amount
		if "knockback_force" in projectile:
			projectile.knockback_force = knockback_force
		if "source" in projectile:
			projectile.source = self
		get_tree().current_scene.add_child(projectile)
		projectile.global_position = origin
		projectile.global_rotation = angle
	_recoil = recoil_distance
	Fx.muzzle_flash(origin, direction, Fx.feet_position(self).y, false)
	if shoot_sound != null:
		shoot_sound.play_varied()


func _predicted_target() -> Vector2:
	var origin := muzzle.global_position if muzzle != null else global_position
	var body := Fx.body_center(player) - player.global_position
	var target := player.global_position
	for i in 2:
		var travel := origin.distance_to(target + body) / maxf(projectile_speed, 1.0)
		var predicted := EnemyDirector.predict_player_position(travel)
		target = player.global_position.lerp(predicted, clampf(lead_accuracy, 0.0, 1.0))
	return target + body + _aim_offset


func _show_aim_line(target: Vector2) -> void:
	if aim_line == null:
		return
	var origin := muzzle.global_position if muzzle != null else global_position
	aim_line.global_position = Vector2.ZERO
	aim_line.points = PackedVector2Array([origin, target])
	aim_line.visible = true


func _hide_aim_line() -> void:
	if aim_line != null:
		aim_line.visible = false


func _process(delta: float) -> void:
	_recoil = move_toward(_recoil, 0.0, recoil_distance / maxf(recoil_time, 0.01) * delta)
	_update_hand()


func _update_hand() -> void:
	if hand == null:
		return
	if is_dead or player == null or not is_instance_valid(player):
		hand.visible = false
		return
	hand.visible = true
	var target := Fx.body_center(player)
	var dx := target.x - global_position.x
	if dx > hand_deadzone:
		_hand_side = 1.0
	elif dx < -hand_deadzone:
		_hand_side = -1.0
	var bob := 0.0
	if hand_bob != 0.0 and String(sprite.animation).begins_with(String(anim_walk)) and sprite.frame % 2 == 1:
		bob = hand_bob
	var base := Vector2(hand_offset * _hand_side, hand_height + bob)
	var aim := (target - (global_position + base)).angle()
	if _reloading:
		aim = (PI * 0.5 if _hand_side > 0.0 else PI * 0.5) + _spin * _hand_side
	hand.position = base - Vector2.from_angle(aim) * _recoil
	hand.rotation = aim
	hand.scale.y = -absf(hand.scale.y) if _hand_side < 0.0 else absf(hand.scale.y)
	hand.z_index = -1 if target.y < global_position.y - absf(dx) * 0.5 else 1


func _update_animation() -> void:
	if player != null and is_instance_valid(player):
		sprite.flip_h = player.global_position.x < global_position.x
	if _hurt_timer > 0.0 and has_anim(anim_hurt):
		play_anim(anim_hurt)
		return
	if mode == Mode.TELEGRAPH or mode == Mode.ACTION or mode == Mode.RECOVER:
		var look := player.global_position - global_position if player != null else Vector2.DOWN
		play_anim(anim_idle, look.y < -absf(look.x) * 0.5)
		return
	super._update_animation()
