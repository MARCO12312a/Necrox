extends WeaponBase

@export var current_weapon: RangedWeaponData

@export var recoil_distance: float = 14.0
@export var recoil_time: float = 0.1

@onready var weapon_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var reload_sound: SfxPlayer = get_node_or_null("SonidoRecarga") as SfxPlayer
@onready var empty_sound: SfxPlayer = get_node_or_null("SonidoVacio") as SfxPlayer
@onready var shoot_sound: SfxPlayer = get_node_or_null("SonidoDisparo") as SfxPlayer

var cooldown_timer: float = 0.0
var _base_position: Vector2 = Vector2.ZERO
var _recoil_tween: Tween = null
var ammo: AmmoState = null
var _reloading: bool = false
var _reload_timer: float = 0.0


func _ready() -> void:
	_base_position = position
	_apply_visuals()


func _apply_visuals() -> void:
	if current_weapon == null:
		return
	if current_weapon.sprite != null and weapon_sprite != null:
		var frames := SpriteFrames.new()
		frames.add_frame(&"default", current_weapon.sprite)
		weapon_sprite.sprite_frames = frames
		weapon_sprite.play(&"default")
		weapon_sprite.centered = false
		weapon_sprite.scale = Vector2.ONE * current_weapon.sprite_scale
		weapon_sprite.offset = -current_weapon.grip
	if shoot_sound != null and current_weapon.shoot_sound != null:
		shoot_sound.stream = current_weapon.shoot_sound
		shoot_sound.pitch_scale = current_weapon.shoot_pitch
		shoot_sound.set("_base_pitch", current_weapon.shoot_pitch)


func _process(_delta: float) -> void:
	var to_mouse := get_global_mouse_position() - global_position
	rotation = to_mouse.angle()
	weapon_sprite.flip_v = to_mouse.x < 0.0 and scale.y > 0.0


func _physics_process(delta: float) -> void:
	if cooldown_timer > 0.0:
		cooldown_timer -= delta
	if _reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()


func try_attack() -> bool:
	if cooldown_timer > 0.0 or _reloading:
		return false
	_ensure_ammo()
	if uses_ammo() and ammo.magazine <= 0:
		if not try_reload():
			if empty_sound != null:
				empty_sound.play_varied()
			cooldown_timer = 0.3
		return false
	if current_weapon.burst_count > 1:
		_fire_burst()
	else:
		_fire()
		if uses_ammo():
			if not DevMode.infinite_ammo:
				ammo.magazine -= 1
	var rate := 1.0
	if attacker != null and "fire_rate_multiplier" in attacker:
		rate = maxf(attacker.fire_rate_multiplier, 0.05)
	cooldown_timer = current_weapon.fire_rate / rate
	return true


func uses_ammo() -> bool:
	return current_weapon != null and current_weapon.magazine_size > 0


func create_ammo_state() -> AmmoState:
	var reserve := current_weapon.max_reserve
	if reserve > 0 and attacker != null and "reserve_multiplier" in attacker:
		reserve = int(round(reserve * attacker.reserve_multiplier))
	return AmmoState.new(current_weapon.magazine_size, reserve)


func bind_ammo(state: AmmoState) -> void:
	ammo = state


func _ensure_ammo() -> void:
	if ammo == null and uses_ammo():
		ammo = create_ammo_state()


func try_reload() -> bool:
	_ensure_ammo()
	if not uses_ammo() or _reloading:
		return false
	if ammo.magazine >= current_weapon.magazine_size or ammo.reserve == 0:
		return false
	_reloading = true
	_reload_timer = _reload_duration()
	if reload_sound != null:
		reload_sound.play_varied()
	return true


func _reload_duration() -> float:
	var multiplier := 1.0
	if attacker != null and "reload_speed_multiplier" in attacker:
		multiplier = maxf(attacker.reload_speed_multiplier, 0.05)
	return current_weapon.reload_time / multiplier


func _finish_reload() -> void:
	_reloading = false
	var needed := current_weapon.magazine_size - ammo.magazine
	if ammo.is_infinite():
		ammo.magazine = current_weapon.magazine_size
		return
	var taken := mini(needed, ammo.reserve)
	ammo.magazine += taken
	ammo.reserve -= taken


func is_reloading() -> bool:
	return _reloading


func reload_progress() -> float:
	if not _reloading:
		return 0.0
	return clampf(1.0 - _reload_timer / maxf(_reload_duration(), 0.01), 0.0, 1.0)


func get_magazine() -> int:
	return ammo.magazine if ammo != null else 0


func get_magazine_size() -> int:
	return current_weapon.magazine_size if current_weapon != null else 0


func get_reserve() -> int:
	return ammo.reserve if ammo != null else -1


func get_weapon_name() -> String:
	return current_weapon.weapon_name if current_weapon != null else ""


func is_automatic() -> bool:
	return current_weapon.automatic


func _fire_burst() -> void:
	var shots := current_weapon.burst_count
	for i in shots:
		if not is_inside_tree() or (uses_ammo() and ammo.magazine <= 0):
			return
		_fire()
		if uses_ammo():
			if not DevMode.infinite_ammo:
				ammo.magazine -= 1
		if i < shots - 1:
			await get_tree().create_timer(current_weapon.burst_interval).timeout


func _fire() -> void:
	var w := current_weapon
	var aim := rotation + deg_to_rad(randf_range(-w.spread_degrees, w.spread_degrees))
	var direction := Vector2.RIGHT.rotated(aim)
	var muzzle := to_global(Vector2(w.muzzle_offset, -w.muzzle_rise))
	var count := maxi(w.pellets, 1)
	for i in count:
		var fire_angle := aim
		if count > 1:
			var t := float(i) / float(count - 1) - 0.5
			fire_angle += deg_to_rad(w.pellet_spread_degrees * t + randf_range(-w.pellet_spread_degrees, w.pellet_spread_degrees) * 0.15)
		var bullet := w.bullet_scene.instantiate() as Bullet
		bullet.speed = w.proyectile_speed * (1.0 + randf_range(-w.speed_variation, w.speed_variation))
		bullet.damage_amount = w.damage_amount
		bullet.knockback_force = w.knockback_force
		bullet.hitstop_duration = w.hitstop_duration
		bullet.hitstop_scale = w.hitstop_scale
		bullet.shake_trauma = w.shake_trauma
		bullet.attacker = attacker
		if attacker != null and "bullet_bounces" in attacker:
			bullet.bounces_left = attacker.bullet_bounces
		get_tree().current_scene.add_child(bullet)
		bullet.global_position = muzzle
		bullet.rotation = fire_angle
	if w.muzzle_fx:
		var ground_y: float = Fx.feet_position(attacker).y if attacker != null else muzzle.y + 100.0
		Fx.muzzle_flash(muzzle, direction, ground_y, true, w.eject_casing)
	if shoot_sound != null:
		shoot_sound.play_varied()
	if w.move_slow > 0.0 and attacker != null and attacker.has_method("apply_move_slow"):
		attacker.apply_move_slow(w.move_slow, w.move_slow_time)
	_kick()


func _kick() -> void:
	if recoil_distance <= 0.0:
		return
	if _recoil_tween != null and _recoil_tween.is_valid():
		_recoil_tween.kill()
	position = _base_position - Vector2.RIGHT.rotated(rotation) * recoil_distance
	_recoil_tween = create_tween()
	_recoil_tween.tween_property(self, "position", _base_position, recoil_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)