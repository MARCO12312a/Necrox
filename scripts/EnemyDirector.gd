extends Node

@export_group("Turnos de ataque")
@export var min_attackers: int = 1
@export var max_attackers: int = 3
@export var calm_time_range: Vector2 = Vector2(2.0, 4.0)
@export var pressure_time_range: Vector2 = Vector2(2.5, 5.0)
@export var escape_bonus_attackers: int = 1
@export var token_timeout: float = 2.5
@export var token_timeout_penalty: float = 1.0

@export_group("Rodear")
@export var slot_refresh_time: float = 0.25

@export_group("Cortar el paso")
@export var circling_turn_rate: float = 1.2
@export var escape_min_speed: float = 250.0
@export var circling_detect_time: float = 0.8
@export var flee_detect_time: float = 1.2
@export var min_intercept_time: float = 0.2
@export var max_intercept_time: float = 2.0
@export var intercept_refresh_time: float = 0.2
@export var interceptor_stickiness: float = 1.25
@export var intercept_relock_distance: float = 250.0
@export var max_interceptors: int = 2
@export var second_interceptor_spacing: float = 350.0

@export_group("Amenazas")
@export var melee_threat_radius: float = 400.0
@export var melee_threat_arc_degrees: float = 140.0
@export var max_dodgers_per_attack: int = 1
@export var projectile_reaction_time: float = 0.35
@export var projectile_threat_width: float = 110.0

@export_group("Tácticas")
@export var tactics_enabled: bool = true
@export var tactic_time_range: Vector2 = Vector2(5.0, 8.0)
@export var weight_surround: float = 1.0
@export var weight_pincer: float = 1.0
@export var weight_blindside: float = 1.0
@export var weight_rush: float = 0.6
@export var rush_duration: float = 2.5
@export var rush_cooldown: float = 12.0
@export var rush_ring_scale: float = 0.6
@export var pincer_spread_degrees: float = 25.0
@export var pincer_min_separation_degrees: float = 100.0
@export var blindside_spread_degrees: float = 70.0
@export var blindside_fallback_time: float = 1.5

@export_group("Anti-camping")
@export var camp_window: float = 3.0
@export var camp_radius: float = 450.0
@export var camp_ramp_time: float = 2.0
@export var camp_ring_scale: float = 0.55
@export var camp_bonus_attackers: int = 2
@export var camp_rush_level: float = 1.0

enum Tactic { SURROUND, PINCER, BLINDSIDE, RUSH }

var tactic: Tactic = Tactic.SURROUND
var hunting: bool = false
var camp_level: float = 0.0
var _tactic_timer: float = 0.0
var _rush_cooldown_timer: float = 0.0
var _history: Array[Vector2] = []
var _history_timer: float = 0.0
var _blindside_wait: float = 0.0
var _second_interceptor: Node2D = null
var _second_point: Vector2 = Vector2.ZERO
var _slot_signature: String = ""
var _slot_shift: int = 0

var player: Node2D = null
var _enemies: Array[Node2D] = []
var _tokens: Dictionary = {}
var _token_penalty: Dictionary = {}
var _slot_angles: Dictionary = {}
var _slot_timer: float = 0.0
var _pressure: bool = false
var _phase_timer: float = 0.0
var _player_velocity: Vector2 = Vector2.ZERO
var _last_player_position: Vector2 = Vector2.ZERO
var _has_last_position: bool = false
var _turn_rate: float = 0.0
var _circling_time: float = 0.0
var _flee_time: float = 0.0
var _interceptor: Node2D = null
var _intercept_point: Vector2 = Vector2.ZERO
var _intercept_timer: float = 0.0
var _intercept_arrival_ms: int = 0
var _was_swinging: bool = false
var _evaluated_projectiles: Dictionary = {}


func register(enemy: Node2D) -> void:
	if not _enemies.has(enemy):
		_enemies.append(enemy)
		_slot_timer = 0.0


func unregister(enemy: Node2D) -> void:
	_enemies.erase(enemy)
	_tokens.erase(enemy.get_instance_id())
	_token_penalty.erase(enemy.get_instance_id())
	_slot_angles.erase(enemy.get_instance_id())
	if _interceptor == enemy:
		_interceptor = null
	if _second_interceptor == enemy:
		_second_interceptor = null


func request_attack_token(enemy: Node2D) -> bool:
	var id := enemy.get_instance_id()
	if _tokens.has(id):
		return true
	if _token_penalty.has(id) and Time.get_ticks_msec() < _token_penalty[id]:
		return false
	if _tokens.size() >= current_max_attackers():
		return false
	if tactic == Tactic.PINCER and not _pincer_allows(enemy):
		return false
	if tactic == Tactic.BLINDSIDE and not _blindside_allows(enemy):
		return false
	_tokens[id] = 0.0
	_blindside_wait = 0.0
	if _interceptor == enemy:
		_interceptor = null
	if _second_interceptor == enemy:
		_second_interceptor = null
	return true


func release_attack_token(enemy: Node2D) -> void:
	_tokens.erase(enemy.get_instance_id())


func has_attack_token(enemy: Node2D) -> bool:
	return _tokens.has(enemy.get_instance_id())


func attackers_count() -> int:
	return _tokens.size()


func set_hunt(value: bool) -> void:
	if hunting == value:
		return
	hunting = value
	if value:
		_set_tactic(Tactic.RUSH, 9999.0)
	else:
		_set_tactic(Tactic.SURROUND)


func current_max_attackers() -> int:
	if tactic == Tactic.RUSH or hunting:
		return 99
	var amount := max_attackers if _pressure else min_attackers
	if tactic == Tactic.PINCER:
		amount = maxi(amount, 2)
	if is_player_escaping():
		amount += escape_bonus_attackers
	amount += roundi(camp_level * camp_bonus_attackers)
	if _enemies.size() <= 3:
		amount += 4 - _enemies.size()
	return maxi(amount, 0)


func ring_scale() -> float:
	var value := lerpf(1.0, camp_ring_scale, camp_level)
	if tactic == Tactic.RUSH or hunting:
		value = minf(value, rush_ring_scale)
	return value


func get_player_aim() -> Vector2:
	if player == null:
		return Vector2.DOWN
	var aim := player.get_global_mouse_position() - player.global_position
	if aim.length_squared() < 1.0:
		aim = _player_velocity
	return aim.normalized() if aim.length_squared() > 0.0001 else Vector2.DOWN


func tactic_name() -> String:
	return Tactic.keys()[tactic]


func force_tactic(value: Tactic, duration: float = -1.0) -> void:
	_set_tactic(value, duration)


func _pincer_allows(enemy: Node2D) -> bool:
	var mine := (enemy.global_position - player.global_position).angle()
	var limit := deg_to_rad(pincer_min_separation_degrees)
	for id in _tokens.keys():
		var other := instance_from_id(id) as Node2D
		if other == null:
			continue
		var theirs := (other.global_position - player.global_position).angle()
		if absf(angle_difference(mine, theirs)) < limit:
			return false
	return true


func _blindside_allows(enemy: Node2D) -> bool:
	if _blindside_wait >= blindside_fallback_time:
		return true
	var to_enemy := enemy.global_position - player.global_position
	return absf(get_player_aim().angle_to(to_enemy)) > PI * 0.5


func is_pressure_phase() -> bool:
	return _pressure


func is_player_circling() -> bool:
	return _circling_time >= circling_detect_time


func is_player_fleeing() -> bool:
	return _flee_time >= flee_detect_time


func is_player_escaping() -> bool:
	return is_player_circling() or is_player_fleeing()


func is_interceptor(enemy: Node2D) -> bool:
	return (_interceptor == enemy or _second_interceptor == enemy) and is_player_escaping()


func get_intercept_point(enemy: Node2D = null) -> Vector2:
	if enemy != null and enemy == _second_interceptor:
		return _second_point
	return _intercept_point


func get_player_velocity() -> Vector2:
	return _player_velocity


func get_surround_point(enemy: Node2D) -> Vector2:
	if player == null:
		return enemy.global_position
	var radius: float = enemy.get("surround_radius") if "surround_radius" in enemy else 100.0
	var id := enemy.get_instance_id()
	var angle: float = _slot_angles[id] if _slot_angles.has(id) else (enemy.global_position - player.global_position).angle()
	return clamp_to_navigation(enemy, player.global_position + Vector2.from_angle(angle) * radius * ring_scale())


func predict_player_position(time: float) -> Vector2:
	if player == null:
		return Vector2.ZERO
	var position := player.global_position
	var velocity := _player_velocity
	var steps := maxi(ceili(time / 0.05), 1)
	var dt := time / steps
	for i in steps:
		velocity = velocity.rotated(_turn_rate * dt)
		position += velocity * dt
	return position


func has_navigation(world: World2D) -> bool:
	var map := world.navigation_map
	return NavigationServer2D.map_get_iteration_id(map) > 0 and not NavigationServer2D.map_get_regions(map).is_empty()


func clamp_to_navigation(enemy: Node2D, point: Vector2) -> Vector2:
	var world := enemy.get_world_2d()
	if not has_navigation(world):
		return point
	return NavigationServer2D.map_get_closest_point(world.navigation_map, point)


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D
		_has_last_position = false
		if player == null:
			return
	_enemies = _enemies.filter(func(e): return is_instance_valid(e))
	_track_player(delta)
	_update_camping(delta)
	_update_tactic(delta)
	_update_pressure(delta)
	_update_tokens(delta)
	_slot_timer -= delta
	if _slot_timer <= 0.0:
		_slot_timer = slot_refresh_time
		_refresh_slots()
	_intercept_timer -= delta
	if _intercept_timer <= 0.0:
		_intercept_timer = intercept_refresh_time
		_refresh_interceptor()
	_check_melee_threat()
	_check_projectile_threats()


func _track_player(delta: float) -> void:
	var position := player.global_position
	if not _has_last_position or delta <= 0.0:
		_last_player_position = position
		_has_last_position = true
		return
	var raw := (position - _last_player_position) / delta
	_last_player_position = position
	var previous := _player_velocity
	_player_velocity = _player_velocity.lerp(raw, 1.0 - exp(-12.0 * delta))
	var speed := _player_velocity.length()
	if speed > escape_min_speed and previous.length() > escape_min_speed:
		var turn := previous.angle_to(_player_velocity) / delta
		_turn_rate = lerpf(_turn_rate, turn, 1.0 - exp(-4.0 * delta))
	else:
		_turn_rate = lerpf(_turn_rate, 0.0, 1.0 - exp(-4.0 * delta))
	if speed > escape_min_speed and absf(_turn_rate) >= circling_turn_rate:
		_circling_time = minf(_circling_time + delta, circling_detect_time * 1.5)
	else:
		_circling_time = maxf(_circling_time - delta * 2.0, 0.0)
	var away := _away_from_enemies()
	if speed > escape_min_speed and away != Vector2.ZERO and _player_velocity.normalized().dot(away) > 0.7 and absf(_turn_rate) < circling_turn_rate:
		_flee_time = minf(_flee_time + delta, flee_detect_time * 1.5)
	else:
		_flee_time = maxf(_flee_time - delta * 2.0, 0.0)


func _away_from_enemies() -> Vector2:
	if _enemies.is_empty():
		return Vector2.ZERO
	var center := Vector2.ZERO
	for enemy in _enemies:
		center += enemy.global_position
	center /= _enemies.size()
	var away := player.global_position - center
	return away.normalized() if away.length_squared() > 1.0 else Vector2.ZERO


func _update_pressure(delta: float) -> void:
	_phase_timer -= delta
	if _phase_timer > 0.0:
		return
	_pressure = not _pressure
	var range_vec := pressure_time_range if _pressure else calm_time_range
	_phase_timer = randf_range(range_vec.x, range_vec.y)


func _update_tokens(delta: float) -> void:
	for id in _tokens.keys():
		var enemy := instance_from_id(id) as Node2D
		if enemy == null or not _enemies.has(enemy):
			_tokens.erase(id)
			continue
		var attacking: bool = enemy.has_method("is_attacking") and enemy.is_attacking()
		if attacking:
			_tokens[id] = 0.0
			continue
		_tokens[id] += delta
		if _tokens[id] > token_timeout:
			_tokens.erase(id)
			_token_penalty[id] = Time.get_ticks_msec() + int(token_timeout_penalty * 1000.0)


func _update_camping(delta: float) -> void:
	_history_timer -= delta
	if _history_timer <= 0.0:
		_history_timer = 0.2
		_history.append(player.global_position)
		var max_samples := maxi(int(camp_window / 0.2), 2)
		while _history.size() > max_samples:
			_history.pop_front()
	var camping := false
	if _history.size() >= int(camp_window / 0.2) and not _enemies.is_empty():
		var center := Vector2.ZERO
		for point in _history:
			center += point
		center /= _history.size()
		var spread := 0.0
		for point in _history:
			spread = maxf(spread, point.distance_to(center))
		camping = spread < camp_radius
	if camping:
		camp_level = minf(camp_level + delta / maxf(camp_ramp_time, 0.01), 1.0)
	else:
		camp_level = maxf(camp_level - delta * 1.5 / maxf(camp_ramp_time, 0.01), 0.0)
	if camp_level >= camp_rush_level and tactic != Tactic.RUSH and _rush_cooldown_timer <= 0.0 and _enemies.size() >= 2:
		_set_tactic(Tactic.RUSH, rush_duration)


func is_player_camping() -> bool:
	return camp_level > 0.5


func _update_tactic(delta: float) -> void:
	_rush_cooldown_timer = maxf(_rush_cooldown_timer - delta, 0.0)
	if tactic == Tactic.BLINDSIDE and _tokens.is_empty():
		_blindside_wait += delta
	_tactic_timer -= delta
	if _tactic_timer > 0.0:
		return
	if not tactics_enabled:
		if tactic != Tactic.SURROUND:
			if tactic == Tactic.RUSH:
				_rush_cooldown_timer = rush_cooldown
			_set_tactic(Tactic.SURROUND)
		return
	if tactic == Tactic.RUSH:
		_rush_cooldown_timer = rush_cooldown
		_pressure = false
		_phase_timer = randf_range(calm_time_range.x, calm_time_range.y)
		_set_tactic(Tactic.SURROUND)
		return
	_set_tactic(_pick_tactic())


func _pick_tactic() -> Tactic:
	var options: Array = []
	var weights: Array[float] = []
	var count := _enemies.size()
	for candidate in [Tactic.SURROUND, Tactic.PINCER, Tactic.BLINDSIDE, Tactic.RUSH]:
		if candidate == tactic and count > 1:
			continue
		var weight := 0.0
		match candidate:
			Tactic.SURROUND:
				weight = weight_surround
			Tactic.PINCER:
				weight = weight_pincer if count >= 2 else 0.0
			Tactic.BLINDSIDE:
				weight = weight_blindside if count >= 2 else 0.0
			Tactic.RUSH:
				weight = weight_rush if count >= 3 and _rush_cooldown_timer <= 0.0 else 0.0
		if weight > 0.0:
			options.append(candidate)
			weights.append(weight)
	if options.is_empty():
		return Tactic.SURROUND
	var total := 0.0
	for w in weights:
		total += w
	var roll := randf() * total
	for i in options.size():
		roll -= weights[i]
		if roll <= 0.0:
			return options[i]
	return options.back()


func _set_tactic(value: Tactic, duration: float = -1.0) -> void:
	tactic = value
	_tactic_timer = duration if duration > 0.0 else randf_range(tactic_time_range.x, tactic_time_range.y)
	_blindside_wait = 0.0
	_slot_timer = 0.0


func _refresh_slots() -> void:
	var ring: Array[Node2D] = []
	for enemy in _enemies:
		if not has_attack_token(enemy) and not is_interceptor(enemy):
			ring.append(enemy)
	if ring.is_empty():
		return
	var center := player.global_position
	ring.sort_custom(func(a, b): return (a.global_position - center).angle() < (b.global_position - center).angle())
	var count := ring.size()
	var targets: Array[float] = []
	var aim_angle := get_player_aim().angle()
	match tactic:
		Tactic.PINCER:
			var left := ceili(count / 2.0)
			var right := count - left
			targets.append_array(_spread_angles(aim_angle + PI * 0.5, left, deg_to_rad(pincer_spread_degrees)))
			targets.append_array(_spread_angles(aim_angle - PI * 0.5, right, deg_to_rad(pincer_spread_degrees)))
		Tactic.BLINDSIDE:
			targets.append_array(_spread_angles(aim_angle + PI, count, deg_to_rad(blindside_spread_degrees)))
		_:
			var step := TAU / count
			var offset := Vector2.ZERO
			for i in count:
				offset += Vector2.from_angle((ring[i].global_position - center).angle() - i * step)
			var base := offset.angle()
			for i in count:
				targets.append(base + i * step)
	_assign_slots(ring, targets, center)


func _spread_angles(middle: float, amount: int, half_width: float) -> Array[float]:
	var result: Array[float] = []
	for i in amount:
		var t := 0.5 if amount == 1 else float(i) / float(amount - 1)
		result.append(middle + lerpf(-half_width, half_width, t))
	return result


func _assign_slots(ring: Array[Node2D], targets: Array[float], center: Vector2) -> void:
	var count := ring.size()
	var sorted_targets := targets.duplicate()
	sorted_targets.sort_custom(func(a, b): return wrapf(a, -PI, PI) < wrapf(b, -PI, PI))
	var best_shift := 0
	var best_cost := INF
	var costs: Array[float] = []
	for shift in count:
		var cost := 0.0
		for i in count:
			var current := (ring[i].global_position - center).angle()
			cost += absf(angle_difference(current, sorted_targets[(i + shift) % count]))
		costs.append(cost)
		if cost < best_cost:
			best_cost = cost
			best_shift = shift
	var signature := "%d:%d" % [tactic, count]
	if signature == _slot_signature and _slot_shift < count and costs[_slot_shift] <= best_cost * 1.35:
		best_shift = _slot_shift
	_slot_signature = signature
	_slot_shift = best_shift
	for i in count:
		_slot_angles[ring[i].get_instance_id()] = sorted_targets[(i + best_shift) % count]


func _refresh_interceptor() -> void:
	if not is_player_escaping():
		_interceptor = null
		_second_interceptor = null
		return
	if _interceptor != null and _enemies.has(_interceptor) and not has_attack_token(_interceptor):
		var remaining := (_intercept_arrival_ms - Time.get_ticks_msec()) / 1000.0
		if remaining > 0.0 and predict_player_position(remaining).distance_to(_intercept_point) < intercept_relock_distance:
			return
	var best: Node2D = null
	var best_score := INF
	var best_point := Vector2.ZERO
	var best_time := 0.0
	var current_score := INF
	var current_point := Vector2.ZERO
	var current_time := 0.0
	for enemy in _enemies:
		if has_attack_token(enemy):
			continue
		if "can_intercept" in enemy and not enemy.can_intercept:
			continue
		var speed: float = enemy.get("velocidad") if "velocidad" in enemy else 100.0
		var priority: float = enemy.get("intercept_priority") if "intercept_priority" in enemy else 1.0
		var t := min_intercept_time
		var point := predict_player_position(t)
		while t < max_intercept_time:
			point = predict_player_position(t)
			if enemy.global_position.distance_to(point) / maxf(speed, 1.0) <= t:
				break
			t += 0.1
		var score := t / maxf(priority, 0.01)
		if enemy == _interceptor:
			current_score = score
			current_point = point
			current_time = t
		if score < best_score:
			best_score = score
			best = enemy
			best_point = point
			best_time = t
	if _interceptor != null and _enemies.has(_interceptor) and current_score <= best_score * interceptor_stickiness:
		best = _interceptor
		best_point = current_point
		best_time = current_time
	_interceptor = best
	if best != null:
		_intercept_point = clamp_to_navigation(best, best_point)
		_intercept_arrival_ms = Time.get_ticks_msec() + int(best_time * 1000.0)
	_refresh_second_interceptor()


func _refresh_second_interceptor() -> void:
	_second_interceptor = null
	if max_interceptors < 2 or _interceptor == null or _enemies.size() < 3:
		return
	var best: Node2D = null
	var best_time := INF
	var best_point := Vector2.ZERO
	for enemy in _enemies:
		if enemy == _interceptor or has_attack_token(enemy):
			continue
		if "can_intercept" in enemy and not enemy.can_intercept:
			continue
		var speed: float = enemy.get("velocidad") if "velocidad" in enemy else 100.0
		var t := min_intercept_time
		while t < max_intercept_time * 1.5:
			var point := predict_player_position(t)
			if point.distance_to(_intercept_point) >= second_interceptor_spacing and enemy.global_position.distance_to(point) / maxf(speed, 1.0) <= t:
				if t < best_time:
					best_time = t
					best = enemy
					best_point = point
				break
			t += 0.1
	_second_interceptor = best
	if best != null:
		_second_point = clamp_to_navigation(best, best_point)


func _check_melee_threat() -> void:
	var weapon = player.get("current_weapon_node")
	var swinging: bool = weapon != null and is_instance_valid(weapon) and weapon.has_method("is_swinging") and weapon.is_swinging()
	if swinging and not _was_swinging:
		_broadcast_melee_threat(Vector2.from_angle(weapon.global_rotation))
	_was_swinging = swinging


func _broadcast_melee_threat(attack_direction: Vector2) -> void:
	var half_arc := deg_to_rad(melee_threat_arc_degrees) * 0.5
	var candidates: Array[Node2D] = []
	for enemy in _enemies:
		var to_enemy := enemy.global_position - player.global_position
		if to_enemy.length() > melee_threat_radius:
			continue
		if absf(attack_direction.angle_to(to_enemy)) > half_arc:
			continue
		candidates.append(enemy)
	candidates.sort_custom(func(a, b): return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	var dodged := 0
	for enemy in candidates:
		if dodged >= max_dodgers_per_attack:
			break
		var away := (enemy.global_position - player.global_position).normalized()
		if enemy.has_method("on_threat") and enemy.on_threat(away, false):
			dodged += 1


func _check_projectile_threats() -> void:
	var now := Time.get_ticks_msec()
	for key in _evaluated_projectiles.keys():
		if now - _evaluated_projectiles[key] > 1500:
			_evaluated_projectiles.erase(key)
	for projectile in get_tree().get_nodes_in_group("projectiles"):
		if not projectile is Node2D or projectile.get("attacker") != player:
			continue
		var speed: float = projectile.get("speed") if "speed" in projectile else 0.0
		if speed <= 0.0:
			continue
		var direction := Vector2.RIGHT.rotated(projectile.global_rotation)
		for enemy in _enemies:
			var key := "%d:%d" % [projectile.get_instance_id(), enemy.get_instance_id()]
			if _evaluated_projectiles.has(key):
				continue
			var relative: Vector2 = enemy.global_position - projectile.global_position
			var along := relative.dot(direction)
			if along <= 0.0 or along / speed > projectile_reaction_time:
				continue
			_evaluated_projectiles[key] = now
			var lateral := (relative - direction * along).length()
			if lateral <= projectile_threat_width and enemy.has_method("on_threat"):
				enemy.on_threat(direction, true)