extends EnemyBase

enum Phase { UNDERGROUND, EMERGING, UP, AIMING, FIRING, BURROWING }
enum Pattern { BURST, FAN, RING }

@export_group("Madriguera")
@export var min_emerge_distance: float = 350.0
@export var max_emerge_distance: float = 700.0
@export var min_relocation_distance: float = 250.0
@export var min_spacing_to_enemies: float = 200.0
@export var require_line_of_sight: bool = true
@export var underground_time: Vector2 = Vector2(0.8, 1.6)
@export var wait_after_emerge: float = 0.25
@export var wait_before_burrow: float = 0.35
@export var max_wait_for_turn: float = 1.5
@export var volleys_per_emerge: int = 1
@export var burrow_when_hit: bool = false
@export var start_underground: bool = true
@export var ahead_chance: float = 0.5
@export var blindside_chance: float = 0.3
@export var ahead_spread_degrees: float = 35.0
@export var vulnerable_while_emerging: bool = true
@export var max_surface_time: float = 4.0
@export var emerge_warning: float = 0.75
@export var flank_chance: float = 0.45
@export var behind_chance: float = 0.45
@export var relax_after_attempts: int = 3

@export_group("Animaciones")
@export var emerge_animation: StringName = &"emerge"
@export var burrow_animation: StringName = &"burrow"
@export var idle_animation: StringName = &"idle"
@export var shoot_animation: StringName = &"shoot"
@export var suffix_down: String = "_down"
@export var suffix_side: String = "_side"
@export var suffix_up: String = "_up"
@export var side_faces_right: bool = true
@export var muzzle_down: Vector2 = Vector2(0, -20)
@export var muzzle_side: Vector2 = Vector2(200, -30)
@export var muzzle_up: Vector2 = Vector2(0, -60)
@export var shoot_anim_extra_time: float = 0.15
@export var fallback_anim_time: float = 0.4
@export var fallback_pop: bool = true

@export_group("Disparo")
@export var projectile_scene: PackedScene
@export var muzzle: Node2D
@export var pattern: Pattern = Pattern.BURST
@export var aim_time: float = 0.3
@export var projectile_speed: float = 650.0
@export var damage_amount: int = 1
@export var knockback_force: float = 250.0
@export var lead_accuracy: float = 0.6
@export var uses_attack_token: bool = true
@export_subgroup("Ráfaga")
@export var burst_count: int = 3
@export var burst_interval: float = 0.12
@export var burst_spread_degrees: float = 6.0
@export_subgroup("Abanico")
@export var fan_count: int = 5
@export var fan_angle_degrees: float = 60.0
@export_subgroup("Anillo")
@export var ring_count: int = 12
@export var ring_aimed: bool = true

@export_group("Sonidos")
@export var shoot_sound: SfxPlayer
@export var emerge_sound: SfxPlayer
@export var burrow_sound: SfxPlayer

var phase: Phase = Phase.UP
var _phase_timer: float = 0.0
var _volleys_left: int = 0
var _shots_left: int = 0
var _turn_wait: float = 0.0
var _pending_burrow: bool = false
var _last_emerge: Vector2 = Vector2.INF
var _body_layer: int = 0
var _hurtbox_layer: int = 0
var _sprite_scale: Vector2 = Vector2.ONE
var _surface_time: float = 0.0
var _pending_point: Vector2 = Vector2.INF
var _failed_attempts: int = 0
var _pop_tween: Tween = null
var _shoot_anim_timer: float = 0.0
var _shoot_anim_speed: float = 1.0


func _ready() -> void:
	super._ready()
	_body_layer = collision_layer
	_hurtbox_layer = hurtbox.collision_layer
	_sprite_scale = sprite.scale
	if start_underground:
		_go_underground()
	else:
		_volleys_left = volleys_per_emerge
		_enter_up(wait_after_emerge)


func is_underground() -> bool:
	return phase == Phase.UNDERGROUND


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_dead or phase == Phase.UNDERGROUND or phase == Phase.BURROWING or phase == Phase.EMERGING:
		_surface_time = 0.0
		return
	_surface_time += delta
	if _surface_time >= max_surface_time:
		_surface_time = 0.0
		mode = Mode.MOVE
		mode_timer = 0.0
		knockback_velocity = Vector2.ZERO
		_start_burrow()


func _think(delta: float) -> void:
	velocity = Vector2.ZERO
	_shoot_anim_timer = maxf(_shoot_anim_timer - delta, 0.0)
	if _pending_burrow and (phase == Phase.UP or phase == Phase.AIMING or phase == Phase.FIRING):
		_pending_burrow = false
		_start_burrow()
		return
	_phase_timer -= delta
	match phase:
		Phase.UNDERGROUND:
			if _phase_timer <= 0.0:
				_try_emerge()
		Phase.EMERGING:
			if _phase_timer <= 0.0:
				_set_vulnerable(true)
				_enter_up(wait_after_emerge)
		Phase.UP:
			_process_up(delta)
		Phase.AIMING:
			if _phase_timer <= 0.0:
				cancel_telegraph()
				phase = Phase.FIRING
				mode = Mode.ACTION
				_shots_left = maxi(burst_count, 1) if pattern == Pattern.BURST else 1
				_phase_timer = 0.0
				_start_shoot_anim()
		Phase.FIRING:
			if _phase_timer <= 0.0:
				_fire_step()
				_shots_left -= 1
				if _shots_left > 0:
					_phase_timer = burst_interval
				else:
					_volleys_left -= 1
					if uses_attack_token:
						release_token()
					mode = Mode.MOVE
					_enter_up(wait_before_burrow if _volleys_left <= 0 else wait_after_emerge)
		Phase.BURROWING:
			if _phase_timer <= 0.0:
				_go_underground()


func _process_up(delta: float) -> void:
	if _phase_timer > 0.0:
		return
	if _volleys_left <= 0:
		_start_burrow()
		return
	if not uses_attack_token or request_token():
		phase = Phase.AIMING
		start_telegraph(aim_time)
		_phase_timer = aim_time
		return
	_turn_wait += delta
	if _turn_wait >= max_wait_for_turn:
		_start_burrow()


func _on_interrupted() -> void:
	if burrow_when_hit and phase != Phase.BURROWING and phase != Phase.UNDERGROUND and phase != Phase.EMERGING:
		_pending_burrow = true
	if phase == Phase.AIMING or phase == Phase.FIRING:
		_enter_up(0.0)


func _enter_up(wait: float) -> void:
	phase = Phase.UP
	mode = Mode.MOVE
	_phase_timer = wait
	_turn_wait = 0.0


func _start_burrow() -> void:
	cancel_telegraph()
	release_token()
	mode = Mode.MOVE
	phase = Phase.BURROWING
	_phase_timer = _play_transition(burrow_animation, false)
	if burrow_sound != null:
		burrow_sound.play_varied()


func _go_underground() -> void:
	phase = Phase.UNDERGROUND
	mode = Mode.MOVE
	cancel_telegraph()
	release_token()
	visible = false
	_set_vulnerable(false)
	collision_layer = 0
	if is_in_group("enemies"):
		remove_from_group("enemies")
	EnemyDirector.unregister(self)
	_pending_burrow = false
	_phase_timer = randf_range(underground_time.x, underground_time.y)


func _try_emerge() -> void:
	if player == null:
		_phase_timer = 0.2
		return
	if _pending_point == Vector2.INF:
		var found := _find_emerge_point()
		if found == Vector2.INF:
			_failed_attempts += 1
			_phase_timer = 0.2
			return
		_failed_attempts = 0
		_pending_point = found
		Fx.spawn_telegraph(found + (Fx.feet_position(self) - global_position), emerge_warning)
		Sfx.play(&"GolpeMadera", found, 0.6)
		_phase_timer = emerge_warning
		return
	var point := _pending_point
	_pending_point = Vector2.INF
	if _blocked_at(point):
		_phase_timer = 0.1
		return
	global_position = point
	_last_emerge = point
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	collision_layer = _body_layer
	add_to_group("enemies")
	EnemyDirector.register(self)
	visible = true
	_set_vulnerable(vulnerable_while_emerging)
	_volleys_left = maxi(volleys_per_emerge, 1)
	phase = Phase.EMERGING
	_phase_timer = _play_transition(emerge_animation, true)
	if emerge_sound != null:
		emerge_sound.play_varied()


func _find_emerge_point() -> Vector2:
	var origin := player.global_position
	var max_distance := lerpf(max_emerge_distance, maxf(min_emerge_distance * 1.15, min_emerge_distance + 1.0), EnemyDirector.camp_level)
	var min_distance := min_emerge_distance
	var relaxed := _failed_attempts >= relax_after_attempts
	if relaxed:
		min_distance = 250.0
		max_distance = maxf(max_distance, 1100.0)
	var aim := EnemyDirector.get_player_aim().angle()
	for attempt in 20:
		var angle := randf() * TAU
		var roll := randf()
		if attempt < 14:
			if roll < behind_chance:
				angle = aim + PI + deg_to_rad(randf_range(-40.0, 40.0))
			elif roll < behind_chance + flank_chance:
				angle = aim + PI * 0.5 * (1.0 if randf() < 0.5 else -1.0) + deg_to_rad(randf_range(-25.0, 25.0))
		var candidate := origin + Vector2.from_angle(angle) * randf_range(min_distance, max_distance)
		candidate = EnemyDirector.clamp_to_navigation(self, candidate)
		var distance := candidate.distance_to(origin)
		if distance < min_distance * 0.95 or distance > max_distance * 1.05:
			continue
		if _last_emerge != Vector2.INF and candidate.distance_to(_last_emerge) < min_relocation_distance:
			continue
		if _blocked_at(candidate) or _crowded_at(candidate):
			continue
		if require_line_of_sight and not relaxed and not _clear_line(candidate, origin):
			continue
		return candidate
	return Vector2.INF


func _blocked_at(point: Vector2) -> bool:
	var shape_node: CollisionShape2D = null
	for child in get_children():
		if child is CollisionShape2D and child.shape != null:
			shape_node = child
			break
	if shape_node == null:
		return false
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape_node.shape
	params.transform = Transform2D(0.0, point + shape_node.position)
	params.collision_mask = collision_mask
	params.collide_with_bodies = true
	params.collide_with_areas = false
	params.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_shape(params, 1).is_empty()


func _crowded_at(point: Vector2) -> bool:
	for other in get_tree().get_nodes_in_group("enemies"):
		if other != self and other is Node2D and other.global_position.distance_to(point) < min_spacing_to_enemies:
			return true
	return false


func _clear_line(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, sight_mask, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _set_vulnerable(value: bool) -> void:
	hurtbox.collision_layer = _hurtbox_layer if value else 0


func _play_transition(animation_name: StringName, emerging: bool) -> float:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(animation_name):
		sprite.scale = _sprite_scale
		sprite.play(animation_name)
		return _animation_length(animation_name)
	if fallback_pop:
		if _pop_tween != null and _pop_tween.is_valid():
			_pop_tween.kill()
		var from := Vector2(_sprite_scale.x, 0.0) if emerging else _sprite_scale
		var to := _sprite_scale if emerging else Vector2(_sprite_scale.x, 0.0)
		sprite.scale = from
		_pop_tween = create_tween()
		_pop_tween.tween_property(sprite, "scale", to, fallback_anim_time).set_trans(Tween.TRANS_BACK if emerging else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if emerging else Tween.EASE_IN)
	return fallback_anim_time


func _animation_length(animation_name: StringName) -> float:
	var frames := sprite.sprite_frames
	var fps := frames.get_animation_speed(animation_name)
	var units := 0.0
	for i in frames.get_frame_count(animation_name):
		units += frames.get_frame_duration(animation_name, i)
	if fps <= 0.0 or units <= 0.0:
		return fallback_anim_time
	return units / fps / maxf(absf(sprite.speed_scale), 0.01)


func _die_without_animation() -> void:
	cancel_telegraph()
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(_sprite_scale.x * 1.2, 0.0), fallback_anim_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "modulate:a", 0.0, fallback_anim_time)
	tween.tween_callback(queue_free)


func _start_shoot_anim() -> void:
	var shots := maxi(burst_count, 1) if pattern == Pattern.BURST else 1
	var duration := (shots - 1) * burst_interval + shoot_anim_extra_time
	_shoot_anim_timer = duration + wait_before_burrow + 0.1
	var animation_name := _directional(shoot_animation, _facing_suffix())
	var length := anim_length(animation_name)
	_shoot_anim_speed = length / duration if length > 0.0 and duration > 0.0 else 1.0
	if has_anim(animation_name):
		sprite.play(animation_name)
		sprite.frame = 0
		sprite.frame_progress = 0.0


func _update_animation() -> void:
	if phase == Phase.UNDERGROUND:
		return
	if phase == Phase.EMERGING and has_anim(emerge_animation):
		return
	if phase == Phase.BURROWING and has_anim(burrow_animation):
		return
	var suffix := _facing_suffix()
	var to_player := player.global_position - global_position
	var flip := suffix == suffix_side and ((to_player.x < 0.0) == side_faces_right)
	sprite.flip_h = flip
	_place_muzzle(suffix, flip)
	if _hurt_timer > 0.0 and has_anim(anim_hurt):
		play_anim(anim_hurt)
		return
	if phase == Phase.FIRING or _shoot_anim_timer > 0.0:
		var shoot_name := _directional(shoot_animation, suffix)
		if has_anim(shoot_name):
			if sprite.animation != shoot_name:
				var progress := sprite.frame
				sprite.play(shoot_name)
				sprite.frame = mini(progress, sprite.sprite_frames.get_frame_count(shoot_name) - 1)
			sprite.speed_scale = _shoot_anim_speed
			return
	play_anim(_directional(idle_animation, suffix))


func _facing_suffix() -> String:
	if player == null:
		return suffix_down
	var to_player := player.global_position - global_position
	if absf(to_player.x) >= absf(to_player.y):
		return suffix_side
	return suffix_up if to_player.y < 0.0 else suffix_down


func _directional(base_name: StringName, suffix: String) -> StringName:
	var directional := StringName(String(base_name) + suffix)
	return directional if has_anim(directional) else base_name


func _place_muzzle(suffix: String, flip: bool) -> void:
	if muzzle == null:
		return
	var point := muzzle_down
	if suffix == suffix_side:
		point = Vector2(-muzzle_side.x if flip else muzzle_side.x, muzzle_side.y)
	elif suffix == suffix_up:
		point = muzzle_up
	muzzle.position = point


func _fire_step() -> void:
	var origin := muzzle.global_position if muzzle != null else global_position
	var aim := (_predicted_target(origin) - origin).normalized()
	if aim == Vector2.ZERO:
		aim = direction_to_player()
	match pattern:
		Pattern.BURST:
			_spawn_projectile(origin, aim.rotated(deg_to_rad(randf_range(-burst_spread_degrees, burst_spread_degrees) * 0.5)))
		Pattern.FAN:
			var count := maxi(fan_count, 1)
			for i in count:
				var t := 0.5 if count == 1 else float(i) / float(count - 1)
				_spawn_projectile(origin, aim.rotated(deg_to_rad(lerpf(-fan_angle_degrees * 0.5, fan_angle_degrees * 0.5, t))))
		Pattern.RING:
			var count := maxi(ring_count, 1)
			var start := aim.angle() if ring_aimed else randf() * TAU
			for i in count:
				_spawn_projectile(origin, Vector2.from_angle(start + TAU * i / count))
	Fx.muzzle_flash(origin, aim, Fx.feet_position(self).y, false)
	if shoot_sound != null:
		shoot_sound.play_varied()


func _spawn_projectile(origin: Vector2, direction: Vector2) -> void:
	if projectile_scene == null:
		push_error("BurrowerEnemy: falta Projectile Scene.")
		return
	var projectile := projectile_scene.instantiate() as Node2D
	if "speed" in projectile:
		projectile.speed = projectile_speed
	if "damage" in projectile:
		projectile.damage = damage_amount
	if "knockback_force" in projectile:
		projectile.knockback_force = knockback_force
	if "source" in projectile:
		projectile.source = self
	get_tree().current_scene.add_child(projectile)
	projectile.global_position = origin
	projectile.global_rotation = direction.angle()


func _predicted_target(origin: Vector2) -> Vector2:
	var target := player.global_position
	for i in 2:
		var travel := origin.distance_to(target) / maxf(projectile_speed, 1.0)
		var predicted := EnemyDirector.predict_player_position(travel)
		target = player.global_position.lerp(predicted, clampf(lead_accuracy, 0.0, 1.0))
	return target
