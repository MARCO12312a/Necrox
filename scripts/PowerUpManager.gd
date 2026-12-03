extends Node

signal activated(kind: int, duration: float)
signal expired(kind: int)

enum Kind { INSTAKILL, MAX_AMMO, NUKE, CARNICERIA, DOUBLE_CREDITS }

const NAMES := ["INSTAKILL", "MUNICIÓN MÁXIMA", "BOMBA NUCLEAR", "CARNICERÍA", "CRÉDITOS DOBLES"]

@export var icons: Texture2D
@export var colors: Array[Color] = [Color(0.95, 0.95, 1.0), Color(1.0, 0.8, 0.3), Color(1.0, 0.9, 0.2), Color(1.0, 0.15, 0.12), Color(0.4, 1.0, 0.4)]
@export var weights: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 0.6, 0.8, 1.0])
@export var drop_chance: float = 0.04
@export var max_per_wave: int = 2
@export var pickup_life: float = 20.0
@export var instakill_time: float = 20.0
@export var double_credits_time: float = 20.0
@export var carniceria_time: float = 15.0
@export var carniceria_fire_rate: float = 2.0
@export var carniceria_refund: int = 3
@export var nuke_reward: int = 400
@export var nuke_kill_interval: float = 0.04
@export var pickup_sound: AudioStreamPlayer
@export var nuke_sound: AudioStreamPlayer
@export var carniceria_sound: AudioStreamPlayer

var active: Dictionary = {}
var durations: Dictionary = {}
var _dropped: int = 0


func _ready() -> void:
	add_to_group("powerups")
	Run.enemy_killed.connect(_on_enemy_killed)
	_bind_director.call_deferred()


func _bind_director() -> void:
	var director := get_tree().get_first_node_in_group("wave_director")
	if director != null:
		director.wave_started.connect(func(_n: int, _t: int): _dropped = 0)


func time_left(kind: int) -> float:
	return active.get(kind, 0.0)


func duration_of(kind: int) -> float:
	return durations.get(kind, 1.0)


func is_active(kind: int) -> bool:
	return active.has(kind)


func _process(delta: float) -> void:
	for kind in active.keys():
		active[kind] -= delta
		if active[kind] <= 0.0:
			active.erase(kind)
			_end(kind)


func _on_enemy_killed(enemy: Node2D, _reward: int, _heavy: bool) -> void:
	if is_active(Kind.CARNICERIA):
		_refund_ammo()
	if Run.nuke_active or _dropped >= max_per_wave or randf() >= drop_chance:
		return
	_dropped += 1
	spawn_pickup(_roll_kind(), Fx.feet_position(enemy))


func spawn_pickup(kind: int, point: Vector2) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var pickup := Node2D.new()
	pickup.set_script(preload("res://scripts/PowerUp.gd"))
	pickup.set("kind", kind)
	pickup.set("manager", self)
	pickup.set("icons", icons)
	pickup.set("color", colors[kind] if kind < colors.size() else Color.WHITE)
	pickup.set("life", pickup_life)
	scene.add_child(pickup)
	pickup.global_position = point


func activate(kind: int) -> void:
	var color: Color = colors[kind] if kind < colors.size() else Color.WHITE
	get_tree().call_group("game_hud", "announce", NAMES[kind], "", color)
	if pickup_sound != null:
		pickup_sound.play()
	match kind:
		Kind.INSTAKILL:
			Run.instakill = true
			_start_timer(kind, instakill_time)
		Kind.DOUBLE_CREDITS:
			Run.power_multiplier = 2.0
			_start_timer(kind, double_credits_time)
		Kind.MAX_AMMO:
			_max_ammo()
		Kind.NUKE:
			_nuke()
		Kind.CARNICERIA:
			_set_fire_rate(carniceria_fire_rate)
			get_tree().call_group("postfx", "set_blood", true)
			CameraShake.add_trauma(0.5)
			if carniceria_sound != null:
				carniceria_sound.play()
			_start_timer(kind, carniceria_time)
	activated.emit(kind, durations.get(kind, 0.0))


func _start_timer(kind: int, duration: float) -> void:
	active[kind] = duration
	durations[kind] = duration


func _end(kind: int) -> void:
	match kind:
		Kind.INSTAKILL:
			Run.instakill = false
		Kind.DOUBLE_CREDITS:
			Run.power_multiplier = 1.0
		Kind.CARNICERIA:
			_set_fire_rate(1.0)
			get_tree().call_group("postfx", "set_blood", false)
	expired.emit(kind)


func _roll_kind() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.rand_weighted(weights)


func _player() -> Node:
	return get_tree().get_first_node_in_group("player")


func _set_fire_rate(value: float) -> void:
	var player := _player()
	if player != null and "fire_rate_multiplier" in player:
		player.fire_rate_multiplier = value


func _max_ammo() -> void:
	var player := _player()
	if player == null or not "inventory" in player:
		return
	var inventory: Inventory = player.inventory
	for i in inventory.slot_count():
		var stack := inventory.get_slot(i)
		if stack == null or stack.item == null or stack.item.weapon_scene == null:
			continue
		var weapon := stack.item.weapon_scene.instantiate()
		if weapon is WeaponBase:
			weapon.set_attacker(player)
		if weapon is WeaponBase and weapon.uses_ammo():
			var full: AmmoState = weapon.create_ammo_state()
			if stack.ammo == null:
				stack.ammo = full
			else:
				stack.ammo.magazine = full.magazine
				stack.ammo.reserve = full.reserve
		weapon.free()


func _refund_ammo() -> void:
	var player := _player()
	if player == null or not player.has_method("get_weapon"):
		return
	var weapon: WeaponBase = player.get_weapon()
	if weapon == null or not weapon.uses_ammo() or not "ammo" in weapon or weapon.ammo == null:
		return
	weapon.ammo.magazine = mini(weapon.get_magazine_size(), weapon.ammo.magazine + carniceria_refund)


func _nuke() -> void:
	if nuke_sound != null:
		nuke_sound.play()
	get_tree().call_group("postfx", "nuke_flash")
	CameraShake.add_trauma(1.0)
	var targets: Array[Node] = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		targets.append(enemy)
	var director := get_tree().get_first_node_in_group("wave_director")
	if director != null and director.arena != null and director.arena.get("enemies_root") != null:
		for enemy in director.arena.enemies_root.get_children():
			if not targets.has(enemy):
				targets.append(enemy)
	var player := _player() as Node2D
	if player != null:
		Run.add_credits(nuke_reward, Fx.body_center(player) + Vector2(0, -160), true)
	for enemy in targets:
		if not is_instance_valid(enemy) or not enemy is EnemyBase or enemy.is_dead:
			continue
		var health := enemy.get_node_or_null("Health") as Health
		if health == null or health.is_dead:
			continue
		if enemy.has_method("is_underground") and enemy.is_underground():
			continue
		enemy._last_hit_direction = Vector2.from_angle(randf() * TAU)
		enemy._last_hit_strength = 2.5
		enemy._last_hit_heavy = false
		Run.nuke_active = true
		health.take_damage(health.current_health + 99999)
		Run.nuke_active = false
		await get_tree().create_timer(nuke_kill_interval).timeout
