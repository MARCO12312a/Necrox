extends Node

signal wave_started(number: int, total_enemies: int)
signal wave_cleared(number: int)
signal break_started(number: int, duration: float)
signal curse_started(curse: int, title: String, description: String)
signal curse_ended(curse: int)

enum Curse { NONE = -1, BLACKOUT, BLOOD_BAGS, SWARM, FRENZY }

const CURSE_TITLES := ["APAGÓN", "BOLSAS DE SANGRE", "ENJAMBRE", "FRENESÍ"]
const CURSE_DESCRIPTIONS := ["TODO SE VUELVE NEGRO", "LOS ENEMIGOS EXPLOTAN AL MORIR", "EL DOBLE DE ENEMIGOS CON LA MITAD DE VIDA", "LOS ENEMIGOS VAN MÁS RÁPIDO"]

@export var arena: Node
@export_group("Enemigos")
@export var enemy_scenes: Array[PackedScene] = []
@export var unlock_waves: PackedInt32Array = PackedInt32Array([1, 4, 7])
@export var spawn_weights: PackedFloat32Array = PackedFloat32Array([1.0, 0.6, 0.45])
@export_group("Ritmo")
@export var auto_start: bool = true
@export var first_wave_delay: float = 2.0
@export var base_enemies: int = 5
@export var enemies_per_wave: int = 2
@export var max_alive: int = 10
@export var max_alive_start: int = 4
@export var max_alive_growth: float = 0.75
@export var spawn_interval: Vector2 = Vector2(0.5, 1.1)
@export var spawn_interval_start: Vector2 = Vector2(1.0, 1.8)
@export var ramp_waves: int = 10
@export var break_time: float = 10.0
@export_group("Dificultad")
@export var health_growth: float = 0.07
@export var projectile_speed_growth: float = 0.025
@export var projectile_speed_cap: float = 0.6
@export_group("Cacería")
@export var hunt_threshold: int = 3
@export var hunt_delay: float = 15.0
@export var relocate_delay: float = 20.0
@export var relocate_offscreen_time: float = 6.0

@export_group("Recompensas")
@export var heal_per_wave: int = 1
@export var last_kill_slowmo_time: float = 0.9
@export var last_kill_slowmo_scale: float = 0.25
@export_group("Oleadas malditas")
@export var curse_every: int = 5
@export var curse_credit_multiplier: float = 1.5
@export var curse_weights: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
@export var blackout_color: Color = Color(0.13, 0.1, 0.13)
@export var blackout_light_scale: float = 0.6
@export var swarm_count_multiplier: float = 2.0
@export var swarm_health_multiplier: float = 0.5
@export var frenzy_speed_multiplier: float = 1.4
@export var penumbra: CanvasModulate
@export var player_light: PointLight2D
@export var curse_sound: AudioStreamPlayer

@export_group("Sonidos")
@export var kill_sound: SfxPlayer
@export var wave_start_sound: AudioStreamPlayer
@export var wave_clear_sound: AudioStreamPlayer

var wave: int = 0
var in_wave: bool = false
var break_left: float = 0.0
var _to_spawn: int = 0
var _alive: int = 0
var _spawn_timer: float = 0.0
var _running: bool = false
var _tracked: Dictionary = {}
var _reviving: Dictionary = {}
var _hunt_timer: float = 0.0
var _offscreen: Dictionary = {}
var curse: int = Curse.NONE
var _penumbra_color: Color = Color.WHITE
var _light_scale: float = 1.0


func _ready() -> void:
	add_to_group("wave_director")
	Run.reset()
	Run.enemy_killed.connect(_on_enemy_killed)
	if arena == null:
		arena = get_parent()
	if penumbra != null:
		_penumbra_color = penumbra.color
	_bind_player.call_deferred()
	if auto_start:
		start()


func start() -> void:
	_running = true
	in_wave = false
	break_left = first_wave_delay


func stop() -> void:
	_running = false


func health_multiplier(number: int = wave) -> float:
	return 1.0 + health_growth * float(maxi(number - 1, 0))


func projectile_speed_multiplier(number: int = wave) -> float:
	return 1.0 + minf(projectile_speed_growth * float(maxi(number - 1, 0)), projectile_speed_cap)


func remaining_enemies() -> Array[Node2D]:
	var result: Array[Node2D] = []
	for enemy in _tracked.keys():
		if is_instance_valid(enemy) and enemy.get("is_dead") != true:
			result.append(enemy)
	return result


func is_final_stretch() -> bool:
	return in_wave and _to_spawn <= 0 and enemies_left() <= hunt_threshold and enemies_left() > 0


func _update_hunt(delta: float) -> void:
	if not is_final_stretch():
		_hunt_timer = 0.0
		_offscreen.clear()
		if EnemyDirector.hunting:
			EnemyDirector.set_hunt(false)
		return
	_hunt_timer += delta
	if _hunt_timer >= hunt_delay and not EnemyDirector.hunting:
		EnemyDirector.set_hunt(true)
	if _hunt_timer < hunt_delay + relocate_delay:
		return
	var view := get_viewport().get_visible_rect()
	var to_screen := get_viewport().get_canvas_transform()
	for enemy in remaining_enemies():
		if not enemy.visible:
			continue
		var on_screen := view.grow(-40.0).has_point(to_screen * enemy.global_position)
		if on_screen:
			_offscreen.erase(enemy)
			continue
		_offscreen[enemy] = float(_offscreen.get(enemy, 0.0)) + delta
		if _offscreen[enemy] >= relocate_offscreen_time:
			_offscreen.erase(enemy)
			_relocate(enemy)


func _relocate(enemy: Node2D) -> void:
	if arena == null or not arena.has_method("get_spawn_points"):
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var best := Vector2.INF
	var best_distance := INF
	for point in arena.get_spawn_points():
		var distance: float = point.distance_to(player.global_position)
		if distance >= 600.0 and distance < best_distance:
			best = point
			best_distance = distance
	if best == Vector2.INF:
		return
	Fx.spawn_telegraph(best + Vector2(0.0, 60.0), 0.6)
	enemy.global_position = best
	if "knockback_velocity" in enemy:
		enemy.knockback_velocity = Vector2.ZERO


func ramp(number: int = wave) -> float:
	return clampf(float(number - 1) / float(maxi(ramp_waves - 1, 1)), 0.0, 1.0)


func alive_limit(number: int = wave) -> int:
	return mini(max_alive, max_alive_start + int(max_alive_growth * float(maxi(number - 1, 0))))


func enemies_left() -> int:
	return _to_spawn + _alive


func _bind_player() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var health := player.get_node_or_null("Health") as Health
	if health != null:
		health.died.connect(_on_player_died)


func _process(delta: float) -> void:
	if not _running:
		return
	if not in_wave:
		break_left -= delta
		if break_left <= 0.0:
			_start_wave(wave + 1)
		return
	_update_hunt(delta)
	if _to_spawn > 0 and _alive < alive_limit():
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			var interval := spawn_interval_start.lerp(spawn_interval, ramp())
			_spawn_timer = randf_range(interval.x, interval.y)
			_spawn_one()


func _start_wave(number: int) -> void:
	wave = number
	Run.wave = number
	in_wave = true
	_to_spawn = base_enemies + enemies_per_wave * (number - 1)
	_spawn_timer = 0.6
	curse = Curse.NONE
	if curse_every > 0 and number % curse_every == 0:
		_start_curse()
	elif wave_start_sound != null:
		wave_start_sound.play()
	wave_started.emit(number, _to_spawn)
	if curse != Curse.NONE:
		curse_started.emit(curse, CURSE_TITLES[curse], CURSE_DESCRIPTIONS[curse])


func curse_title() -> String:
	return CURSE_TITLES[curse] if curse != Curse.NONE else ""


func _start_curse() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	curse = rng.rand_weighted(curse_weights)
	Run.curse_multiplier = curse_credit_multiplier
	Music.set_curse(true)
	if curse_sound != null:
		curse_sound.play()
	CameraShake.add_trauma(0.4)
	match curse:
		Curse.BLACKOUT:
			if penumbra != null:
				create_tween().tween_property(penumbra, "color", blackout_color, 1.2)
			if player_light != null and player_light.has_method("set_radius_scale"):
				player_light.set_radius_scale(blackout_light_scale, 1.2)
		Curse.SWARM:
			_to_spawn = int(round(_to_spawn * swarm_count_multiplier))


func _end_curse() -> void:
	if curse == Curse.NONE:
		return
	var ended := curse
	Run.curse_multiplier = 1.0
	Music.set_curse(false)
	if ended == Curse.BLACKOUT:
		if penumbra != null:
			create_tween().tween_property(penumbra, "color", _penumbra_color, 1.5)
		if player_light != null and player_light.has_method("set_radius_scale"):
			player_light.set_radius_scale(1.0, 1.5)
	curse = Curse.NONE
	curse_ended.emit(ended)


func _spawn_one() -> void:
	var scene := _pick_scene()
	if scene == null or arena == null or not arena.has_method("spawn_enemy"):
		return
	_to_spawn -= 1
	_alive += 1
	var enemy: Node2D = await arena.spawn_enemy(scene, arena.pick_spawn_point(), _configure)
	if enemy == null:
		_alive -= 1
		_check_clear()
		return
	_tracked[enemy] = true
	enemy.tree_exiting.connect(_on_enemy_exiting.bind(enemy))


func _configure(enemy: Node2D) -> void:
	var health := enemy.get_node_or_null("Health") as Health
	var health_scale := health_multiplier()
	if curse == Curse.SWARM:
		health_scale *= swarm_health_multiplier
	if health != null:
		health.max_health = maxi(1, roundi(health.max_health * health_scale))
	if curse == Curse.FRENZY and "velocidad" in enemy:
		enemy.velocidad *= frenzy_speed_multiplier
	if curse == Curse.BLOOD_BAGS:
		enemy.set_meta("explode_on_death", true)
	var speed_multiplier := projectile_speed_multiplier()
	if "projectile_speed" in enemy:
		enemy.projectile_speed *= speed_multiplier
	enemy.set_meta("projectile_speed_multiplier", speed_multiplier)
	enemy.set_meta("wave", wave)


func _pick_scene() -> PackedScene:
	var options: Array[PackedScene] = []
	var weights := PackedFloat32Array()
	for i in enemy_scenes.size():
		var unlock := unlock_waves[i] if i < unlock_waves.size() else 1
		if wave >= unlock and enemy_scenes[i] != null:
			options.append(enemy_scenes[i])
			weights.append(spawn_weights[i] if i < spawn_weights.size() else 1.0)
	if options.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return options[rng.rand_weighted(weights)]


func _on_enemy_killed(enemy: Node2D, _reward: int, _heavy: bool) -> void:
	if kill_sound != null and is_instance_valid(enemy):
		kill_sound.global_position = enemy.global_position
		kill_sound.play_varied()
	if not _tracked.has(enemy):
		return
	_tracked.erase(enemy)
	_alive -= 1
	if in_wave and _to_spawn <= 0 and _alive <= 0:
		HitStop.slow_motion(last_kill_slowmo_time, last_kill_slowmo_scale)
	_check_clear()


func _on_enemy_exiting(enemy: Node2D) -> void:
	if not is_inside_tree() or not _tracked.has(enemy):
		return
	_tracked.erase(enemy)
	_alive -= 1
	_check_clear()


func hold_revive(enemy: Node2D) -> void:
	_reviving[enemy] = true


func release_revive(enemy: Node2D, revived: bool) -> void:
	_reviving.erase(enemy)
	if revived and is_instance_valid(enemy):
		_tracked[enemy] = true
		_alive += 1
		if not in_wave:
			in_wave = true
			_to_spawn = 0
	else:
		_check_clear()


func _check_clear() -> void:
	for key in _reviving.keys():
		if not is_instance_valid(key):
			_reviving.erase(key)
	if not is_inside_tree() or not in_wave or _to_spawn > 0 or _alive > 0 or not _reviving.is_empty():
		return
	in_wave = false
	_end_curse()
	EnemyDirector.set_hunt(false)
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		var health := player.get_node_or_null("Health") as Health
		if health != null:
			health.heal(heal_per_wave)
	if wave_clear_sound != null:
		wave_clear_sound.play()
	wave_cleared.emit(wave)
	break_left = break_time
	break_started.emit(wave + 1, break_time)


func dev_jump_to(number: int) -> void:
	for enemy in _tracked.keys():
		if is_instance_valid(enemy):
			enemy.queue_free()
	for enemy in _reviving.keys():
		if is_instance_valid(enemy):
			enemy.queue_free()
	_tracked.clear()
	_reviving.clear()
	_alive = 0
	_to_spawn = 0
	_end_curse()
	in_wave = false
	wave = maxi(number - 1, 0)
	Run.wave = wave
	break_left = 0.5
	_running = true


func _on_player_died() -> void:
	_running = false
