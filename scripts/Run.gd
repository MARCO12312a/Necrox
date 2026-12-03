extends Node

signal credits_changed(total: int)
signal enemy_killed(enemy: Node2D, reward: int, heavy: bool)
signal streak_changed(kills: int, level: int)
signal streak_level_up(level: int, title: String, multiplier: float)
signal streak_ended(kills: int, broken: bool)

const RECORD_PATH := "user://record.cfg"

@export var hit_reward: int = 10
@export var kill_reward: int = 60
@export var heavy_kill_reward: int = 100
@export var hit_popup_color: Color = Color(1.0, 0.95, 0.8)
@export var kill_popup_color: Color = Color(1.0, 0.82, 0.25)
@export_group("Racha")
@export var streak_window: float = 2.5
@export var streak_thresholds: PackedInt32Array = PackedInt32Array([5, 12, 25, 40])
@export var streak_multipliers: PackedFloat32Array = PackedFloat32Array([2.0, 3.0, 4.0, 5.0])
@export var streak_titles: PackedStringArray = PackedStringArray(["MASACRE", "MATADERO", "BAÑO DE SANGRE", "NECROX"])

var credits: int = 0
var total_earned: int = 0
var kills: int = 0
var wave: int = 0
var power_multiplier: float = 1.0
var curse_multiplier: float = 1.0
var streak_kills: int = 0
var streak_level: int = 0
var streak_left: float = 0.0
var best_streak: int = 0
var credit_multiplier: float:
	get:
		return power_multiplier * curse_multiplier * streak_multiplier()
var instakill: bool = false
var nuke_active: bool = false
var best_wave: int = 0
var best_kills: int = 0


func _ready() -> void:
	_load_record()


func reset() -> void:
	credits = 0
	total_earned = 0
	kills = 0
	wave = 0
	power_multiplier = 1.0
	curse_multiplier = 1.0
	streak_kills = 0
	streak_level = 0
	streak_left = 0.0
	best_streak = 0
	instakill = false
	nuke_active = false
	credits_changed.emit(credits)


func add_credits(amount: int, world_position: Vector2 = Vector2.INF, big: bool = false) -> int:
	var gained := int(round(float(amount) * credit_multiplier))
	if gained <= 0:
		return 0
	credits += gained
	total_earned += gained
	credits_changed.emit(credits)
	if world_position != Vector2.INF:
		Fx.popup("+%d" % gained, world_position, kill_popup_color if big else hit_popup_color, big)
	return gained


func spend(amount: int) -> bool:
	if DevMode.infinite_credits:
		credits = maxi(credits, 999999)
		credits_changed.emit(credits)
		return true
	if amount > credits:
		return false
	credits -= amount
	credits_changed.emit(credits)
	return true


func register_hit(world_position: Vector2) -> void:
	add_credits(hit_reward, world_position + Vector2(randf_range(-30.0, 30.0), -40.0), false)


func register_kill(enemy: Node2D, heavy: bool) -> void:
	kills += 1
	var reward := heavy_kill_reward if heavy else kill_reward
	var gained := 0
	if not nuke_active:
		gained = add_credits(reward, Fx.body_center(enemy) + Vector2(0.0, -90.0), true)
		if gained > 0:
			Sfx.play(&"Moneda", enemy.global_position)
	enemy_killed.emit(enemy, gained, heavy)
	if not nuke_active:
		_add_streak_kill()


func streak_multiplier() -> float:
	if streak_level <= 0 or streak_multipliers.is_empty():
		return 1.0
	return streak_multipliers[mini(streak_level, streak_multipliers.size()) - 1]


func streak_ratio() -> float:
	return clampf(streak_left / maxf(streak_window, 0.01), 0.0, 1.0)


func break_streak() -> void:
	if streak_kills > 0:
		_end_streak(true)


func _add_streak_kill() -> void:
	streak_kills += 1
	streak_left = streak_window
	best_streak = maxi(best_streak, streak_kills)
	var level := 0
	for i in streak_thresholds.size():
		if streak_kills >= streak_thresholds[i]:
			level = i + 1
	if level > streak_level:
		streak_level = level
		var title := streak_titles[level - 1] if level - 1 < streak_titles.size() else ""
		streak_level_up.emit(level, title, streak_multiplier())
	streak_changed.emit(streak_kills, streak_level)


func _end_streak(broken: bool) -> void:
	var kills_done := streak_kills
	streak_kills = 0
	streak_level = 0
	streak_left = 0.0
	streak_ended.emit(kills_done, broken)
	streak_changed.emit(0, 0)


func _process(delta: float) -> void:
	if streak_kills <= 0:
		return
	streak_left -= delta
	if streak_left <= 0.0:
		_end_streak(false)


func is_new_record() -> bool:
	return wave > best_wave or (wave == best_wave and kills > best_kills)


func save_record() -> bool:
	if not is_new_record():
		return false
	best_wave = wave
	best_kills = kills
	var config := ConfigFile.new()
	config.set_value("record", "wave", best_wave)
	config.set_value("record", "kills", best_kills)
	config.save(RECORD_PATH)
	return true


func _load_record() -> void:
	var config := ConfigFile.new()
	if config.load(RECORD_PATH) != OK:
		return
	best_wave = int(config.get_value("record", "wave", 0))
	best_kills = int(config.get_value("record", "kills", 0))
