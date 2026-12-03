extends Node

signal mutation_added(id: int)

enum Mutation { THICK_BLOOD, FAST_HANDS, RICOCHET, FIRE_TRAIL, VAMPIRE, DEEP_POCKETS }

const NAMES := ["SANGRE ESPESA", "MANOS RÁPIDAS", "REBOTE", "ESTELA ARDIENTE", "VAMPIRO", "BOLSILLOS HONDOS"]
const DESCRIPTIONS := [
	"+1 de vida máxima y te cura 1",
	"Recargas un 50% más rápido",
	"Tus balas rebotan una vez en las paredes",
	"Tu roll deja fuego que quema a los enemigos",
	"Cada 15 bajas recuperas 1 de vida",
	"+50% de munición de reserva",
]

@export var icons: Texture2D
@export var max_mutations: int = 4
@export var base_price: int = 1500
@export var price_step: int = 1000
@export var options_count: int = 3
@export var reload_bonus: float = 1.5
@export var ricochet_bounces: int = 1
@export var reserve_bonus: float = 1.5
@export var vampire_kills: int = 15
@export var fire_spacing: float = 70.0
@export var fire_scene_script: Script = preload("res://scripts/FirePatch.gd")
@export var fire_sound: AudioStreamPlayer

var owned: Array[int] = []
var _vampire_count: int = 0
var _player: Node2D = null
var _last_fire: Vector2 = Vector2.INF


func _ready() -> void:
	add_to_group("mutations")
	Run.enemy_killed.connect(_on_enemy_killed)


func price() -> int:
	return base_price + price_step * owned.size()


func is_full() -> bool:
	return owned.size() >= max_mutations


func has(id: int) -> bool:
	return owned.has(id)


func roll_options() -> Array[int]:
	var pool: Array[int] = []
	for id in NAMES.size():
		if not owned.has(id):
			pool.append(id)
	pool.shuffle()
	var result: Array[int] = []
	for i in mini(options_count, pool.size()):
		result.append(pool[i])
	return result


func add(id: int) -> void:
	if owned.has(id):
		return
	owned.append(id)
	var player := _get_player()
	match id:
		Mutation.THICK_BLOOD:
			if player != null:
				var health := player.get_node_or_null("Health") as Health
				if health != null:
					health.max_health += 1
					health.heal(1)
		Mutation.FAST_HANDS:
			if player != null and "reload_speed_multiplier" in player:
				player.reload_speed_multiplier = reload_bonus
		Mutation.RICOCHET:
			if player != null and "bullet_bounces" in player:
				player.bullet_bounces = ricochet_bounces
		Mutation.DEEP_POCKETS:
			if player != null and "reserve_multiplier" in player:
				player.reserve_multiplier = reserve_bonus
				_boost_reserves(player)
	mutation_added.emit(id)


func _boost_reserves(player: Node) -> void:
	if not "inventory" in player:
		return
	var inventory: Inventory = player.inventory
	for i in inventory.slot_count():
		var stack := inventory.get_slot(i)
		if stack != null and stack.ammo != null and stack.ammo.reserve > 0:
			stack.ammo.reserve = int(round(stack.ammo.reserve * reserve_bonus))


func _get_player() -> Node2D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	return _player


func _on_enemy_killed(_enemy: Node2D, _reward: int, _heavy: bool) -> void:
	if not owned.has(Mutation.VAMPIRE):
		return
	_vampire_count += 1
	if _vampire_count < vampire_kills:
		return
	_vampire_count = 0
	var player := _get_player()
	if player == null:
		return
	var health := player.get_node_or_null("Health") as Health
	if health != null and health.current_health < health.max_health:
		health.heal(1)
		Fx.popup("+1 VIDA", Fx.body_center(player) + Vector2(0, -150), Color(0.5, 1.0, 0.5), true)


func _physics_process(_delta: float) -> void:
	if not owned.has(Mutation.FIRE_TRAIL):
		return
	var player := _get_player()
	if player == null or player.get("current_state") != 1:
		_last_fire = Vector2.INF
		return
	var feet := Fx.feet_position(player)
	if _last_fire == Vector2.INF or feet.distance_to(_last_fire) >= fire_spacing:
		_last_fire = feet
		_spawn_fire(feet, player)


func _spawn_fire(point: Vector2, player: Node2D) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var fire := Node2D.new()
	fire.set_script(fire_scene_script)
	fire.set("source", player)
	scene.add_child(fire)
	fire.global_position = point
	if fire_sound != null and not fire_sound.playing:
		fire_sound.play()
