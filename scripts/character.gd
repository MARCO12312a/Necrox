extends CharacterBody2D

enum State { Normal, Dashing, Knockback }

signal dash_started
signal dash_ended
signal dash_available

@export var velocidad: float = 700
@export var starting_items: Array[ItemData] = []
@export var unarmed_scene: PackedScene

@export_group("Movimiento")
@export var acceleration: float = 14000.0
@export var friction: float = 14000.0

@export_group("Dash")
@export var dash_speed: float = 1200
@export var roll_distance: float = 560.0
@export var dash_duration: float = 0.55
@export var dash_cooldown: float = 0.0
@export var dash_deceleration_curve: Curve
@export var roll_iframes: float = 0.35
@export var roll_recovery: float = 0.0
@export var hide_weapon_while_rolling: bool = true
@export var sync_roll_to_dash: bool = true
@export var roll_z_index: int = 10

@export_group("Animación")
@export var run_anim_threshold: float = 20.0
@export var lock_facing_while_attacking: bool = false
@export var backpedal_enabled: bool = true
@export var backpedal_threshold: float = -0.3

@export_group("Squash & Stretch")
@export var squash_enabled: bool = true
@export var squash_return_time: float = 0.18
@export var roll_start_scale: Vector2 = Vector2(0.8, 1.2)
@export var roll_end_scale: Vector2 = Vector2(1.2, 0.85)
@export var hit_scale: Vector2 = Vector2(1.25, 0.8)
@export var attack_scale: Vector2 = Vector2(1.08, 0.94)

@export_group("Mano (Gungeon)")
@export var gungeon_hand: bool = true
@export var hand_side_offset: float = 45.0
@export var hand_side_deadzone: float = 12.0
@export var flip_weapon_on_left: bool = true
@export var hand_bob: float = 6.0

@export_group("Combate")
@export var combat_linger: float = 3.0
@export var combat_radius: float = 220.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var weapon_slot: Node2D = $WeaponSlot
@onready var hurtbox: Hurtbox = $HurtBox
@onready var health: Health = $Health
@onready var inventory: Inventory = $Inventory

@export_group("Sonido")
@export var footstep_sound: SfxPlayer
@export var footstep_frames: PackedInt32Array = [1, 4]

var current_weapon_node: WeaponBase = null
var equipped_item: ItemData = null
var current_state: State = State.Normal
var last_move_direction: Vector2 = Vector2.DOWN
var dash_direction: Vector2 = Vector2.ZERO
var dash_timer: float = 0.0
var cooldown_timer: float = 0.0
var can_dash: bool = true
var can_move: bool = true
var knockback_velocity: Vector2 = Vector2.ZERO
var knockback_friction: float = 900
var blink_tween: Tween = null
var _combat_timer: float = 0.0
var _sprite_base_scale: Vector2 = Vector2.ONE
var _squash_tween: Tween = null
var _base_z_index: int = 0
var _flash_material: ShaderMaterial = null
var move_speed_multiplier: float = 1.0
var fire_rate_multiplier: float = 1.0
var reload_speed_multiplier: float = 1.0
var bullet_bounces: int = 0
var reserve_multiplier: float = 1.0
var _unarmed_equipped: bool = false
var _hand_base: Vector2 = Vector2.ZERO
var _hand_side: float = 1.0
var _roll_speed: float = 0.0
var _recover_timer: float = 0.0
var _slow_amount: float = 0.0
var _slow_timer: float = 0.0
var _equipped_stack: ItemStack = null

var locked_direction_name: String = "down"
var locked_flip_h: bool = false
var locked_z_index: int = 1


func _ready() -> void:
	_hand_base = weapon_slot.position
	_sprite_base_scale = sprite.scale
	_base_z_index = z_index
	health.died.connect(on_character_died)
	hurtbox.invincibility_started.connect(_on_invincibility_started)
	hurtbox.invincibility_ended.connect(_on_invincibility_ended)
	hurtbox.hit_received.connect(_on_hit_received)
	inventory.selected_changed.connect(_on_selected_changed)
	inventory.changed.connect(_refresh_equipped)
	for item in starting_items:
		if item != null:
			inventory.add_item(item)
	_refresh_equipped()
	sprite.frame_changed.connect(_on_sprite_frame_changed)
	_apply_light_mask(self)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key >= KEY_1 and key <= KEY_9:
			_select_hotbar(key - KEY_1)
		elif key == KEY_0:
			_select_hotbar(9)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			inventory.select(inventory.selected_index - 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			inventory.select(inventory.selected_index + 1)


func _process(_delta: float) -> void:
	_update_hand()


func _update_hand() -> void:
	if not gungeon_hand:
		return
	var aim := get_global_mouse_position() - (global_position + _hand_base)
	if aim.x > hand_side_deadzone:
		_hand_side = 1.0
	elif aim.x < -hand_side_deadzone:
		_hand_side = -1.0
	var bob := 0.0
	if hand_bob != 0.0 and String(sprite.animation).contains("_run") and sprite.frame % 2 == 1:
		bob = hand_bob
	weapon_slot.position = Vector2(_hand_base.x + hand_side_offset * _hand_side, _hand_base.y + bob)
	if current_weapon_node != null:
		var flip := flip_weapon_on_left and _hand_side < 0.0
		var height := absf(current_weapon_node.scale.y)
		current_weapon_node.scale.y = -height if flip else height


func _select_hotbar(index: int) -> void:
	if index < inventory.usable_count():
		inventory.select(index)


func _physics_process(delta: float) -> void:
	var direccion := Input.get_vector("a", "d", "w", "s")
	var has_weapon: bool = current_weapon_node != null

	if direccion.length() > 0:
		last_move_direction = direccion.normalized()

	match current_state:
		State.Normal:
			_process_normal_state(delta, direccion)
		State.Dashing:
			_process_dashing_state(delta)
		State.Knockback:
			_process_knockback_state(delta)

	if has_weapon and can_use_weapon():
		if current_weapon_node.is_automatic():
			if Input.is_action_pressed("attack") and current_weapon_node.try_attack():
				notify_attack_started()
		elif Input.is_action_just_pressed("attack") and current_weapon_node.try_attack():
			notify_attack_started()
		if Input.is_action_just_pressed("special_attack") and current_weapon_node.try_special_attack():
			notify_attack_started()
		if Input.is_action_just_released("special_attack") and current_weapon_node.release_special_attack():
			notify_attack_started()
	if has_weapon and can_move and not inventory.is_open and Input.is_action_just_pressed("reload"):
		current_weapon_node.try_reload()

	_update_combat(delta)
	_process_dash_cooldown(delta)
	_slow_timer = maxf(_slow_timer - delta, 0.0)
	move_and_slide()
	_update_animation()


func _update_animation() -> void:
	if current_state == State.Dashing:
		sprite.play(_apply_facing(dash_direction) + "_rolling")
		return
	sprite.speed_scale = 1.0
	var has_weapon: bool = current_weapon_node != null
	var real_velocity := get_real_velocity()
	var moving: bool = real_velocity.length() > run_anim_threshold
	var motion_name: String = "run" if moving else "idle"
	var weapon_suffix: String = "_gun" if has_weapon and current_weapon_node.shows_weapon_pose() else ""
	var direction_name: String
	if lock_facing_while_attacking and has_weapon and current_weapon_node.is_swinging():
		direction_name = locked_direction_name
		sprite.flip_h = locked_flip_h
		weapon_slot.z_index = locked_z_index
	else:
		direction_name = _apply_facing(get_global_mouse_position() - global_position)
		locked_direction_name = direction_name
		locked_flip_h = sprite.flip_h
		locked_z_index = weapon_slot.z_index
	var animation_name := direction_name + "_" + motion_name + weapon_suffix
	var aim := get_global_mouse_position() - global_position
	var backwards: bool = backpedal_enabled and moving and aim.length_squared() > 0.0001 and real_velocity.normalized().dot(aim.normalized()) < backpedal_threshold
	if backwards:
		sprite.play_backwards(animation_name)
	else:
		sprite.play(animation_name)


func squash(amount: Vector2) -> void:
	if not squash_enabled:
		return
	if _squash_tween != null:
		_squash_tween.kill()
	sprite.scale = _sprite_base_scale * amount
	_squash_tween = create_tween()
	_squash_tween.tween_property(sprite, "scale", _sprite_base_scale, squash_return_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func can_use_weapon() -> bool:
	var rolling: bool = current_state == State.Dashing and hide_weapon_while_rolling
	return can_move and not inventory.is_open and not rolling


func set_flash(color: Color, amount: float) -> void:
	if _flash_material == null:
		if amount <= 0.0:
			return
		_flash_material = ShaderMaterial.new()
		_flash_material.shader = preload("res://scripts/flash.gdshader")
		sprite.material = _flash_material
	_flash_material.set_shader_parameter("flash_color", color)
	_flash_material.set_shader_parameter("flash_amount", amount)


func notify_attack_started() -> void:
	mark_combat()
	squash(attack_scale)


func _process_normal_state(delta: float, direccion: Vector2) -> void:
	if not can_move:
		return
	if _recover_timer > 0.0:
		_recover_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
		return
	var slow := 1.0 - (_slow_amount if _slow_timer > 0.0 else 0.0)
	var target_velocity: Vector2 = direccion.normalized() * velocidad * move_speed_multiplier * slow
	if direccion.length() > 0:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)
	if Input.is_action_just_pressed("dodge") and can_dash:
		start_dash(direccion)


func start_dash(direccion: Vector2) -> void:
	dash_direction = direccion.normalized() if direccion.length() > 0 else last_move_direction
	current_state = State.Dashing
	dash_timer = dash_duration
	_roll_speed = _compute_roll_speed()
	can_dash = false
	z_index = roll_z_index
	hurtbox.grant_invincibility(roll_iframes)
	if hide_weapon_while_rolling:
		weapon_slot.visible = false
	var roll_name := _apply_facing(dash_direction) + "_rolling"
	sprite.speed_scale = _roll_speed_scale(roll_name)
	sprite.play(roll_name)
	sprite.frame = 0
	squash(roll_start_scale)
	Sfx.play(&"Rodar", global_position)
	dash_started.emit()


func _process_dashing_state(delta: float) -> void:
	dash_timer -= delta
	var speed_factor: float = 1.0
	if dash_deceleration_curve:
		var progress: float = 1.0 - (dash_timer / dash_duration)
		speed_factor = dash_deceleration_curve.sample(progress)
	velocity = dash_direction * _roll_speed * speed_factor
	if dash_timer <= 0:
		end_dash()


func _compute_roll_speed() -> float:
	if roll_distance <= 0.0 or dash_duration <= 0.0:
		return dash_speed
	var average := 1.0
	if dash_deceleration_curve:
		var total := 0.0
		var samples := 32
		for i in samples:
			total += dash_deceleration_curve.sample((float(i) + 0.5) / float(samples))
		average = maxf(total / float(samples), 0.05)
	return roll_distance / (dash_duration * average)


func apply_move_slow(amount: float, duration: float) -> void:
	_slow_amount = clampf(maxf(amount, _slow_amount if _slow_timer > 0.0 else 0.0), 0.0, 0.95)
	_slow_timer = maxf(_slow_timer, duration)


func end_dash() -> void:
	current_state = State.Normal
	_recover_timer = roll_recovery
	velocity = dash_direction * minf(velocidad, velocity.length())
	cooldown_timer = maxf(dash_cooldown, roll_recovery)
	z_index = _base_z_index
	weapon_slot.visible = true
	sprite.speed_scale = 1.0
	squash(roll_end_scale)
	dash_ended.emit()


func _roll_speed_scale(animation_name: StringName) -> float:
	if not sync_roll_to_dash or not sprite.sprite_frames.has_animation(animation_name):
		return 1.0
	var frames := sprite.sprite_frames
	var fps := frames.get_animation_speed(animation_name)
	var total_units := 0.0
	for i in frames.get_frame_count(animation_name):
		total_units += frames.get_frame_duration(animation_name, i)
	if fps <= 0.0 or total_units <= 0.0 or dash_duration <= 0.0:
		return 1.0
	return (total_units / fps) / dash_duration


func _apply_facing(direction: Vector2) -> String:
	var angle_deg: float = rad_to_deg(direction.angle())
	if angle_deg > 45 and angle_deg < 135:
		sprite.flip_h = false
		weapon_slot.z_index = 1
		return "front"
	if angle_deg < -45 and angle_deg > -135:
		sprite.flip_h = false
		weapon_slot.z_index = -1
		return "back"
	sprite.flip_h = absf(angle_deg) > 45
	if angle_deg >= 0:
		weapon_slot.z_index = 1
		return "down"
	weapon_slot.z_index = -1
	return "up"


func _process_dash_cooldown(delta: float) -> void:
	if can_dash or current_state == State.Dashing:
		return
	cooldown_timer -= delta
	if cooldown_timer <= 0.0:
		cooldown_timer = 0.0
		can_dash = true
		dash_available.emit()


func mark_combat() -> void:
	_combat_timer = combat_linger


func is_in_combat() -> bool:
	return _combat_timer > 0.0


func _update_combat(delta: float) -> void:
	_combat_timer = maxf(_combat_timer - delta, 0.0)
	var radius_sq := combat_radius * combat_radius
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node2D and global_position.distance_squared_to(enemy.global_position) <= radius_sq:
			mark_combat()
			return


func grant_invincibility(seconds: float) -> void:
	hurtbox.grant_invincibility(seconds)


func _on_hit_received(hit: HitInfo) -> void:
	Run.break_streak()
	if health.current_health > 0:
		Sfx.play(&"GolpeJugador", global_position)
	Fx.blood_spray(Fx.body_center(self), Fx.feet_position(self).y, hit.direction, Fx.hit_strength(hit) * 0.7)
	get_tree().call_group("postfx", "flash_damage", float(hit.damage))
	mark_combat()
	squash(hit_scale)
	apply_self_knockback(hit.direction, hit.knockback_force)


func apply_self_knockback(direction: Vector2, force: float) -> void:
	if current_state == State.Dashing:
		return
	knockback_velocity = direction * force
	current_state = State.Knockback


func _process_knockback_state(delta: float) -> void:
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
	velocity = knockback_velocity
	if knockback_velocity.length() < 10:
		current_state = State.Normal


func on_character_died() -> void:
	can_move = false
	Sfx.play(&"MuerteJugador", global_position)


func _on_invincibility_started() -> void:
	blink_tween = create_tween().set_loops()
	blink_tween.tween_property(sprite, "modulate:a", 0.25, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	blink_tween.tween_property(sprite, "modulate:a", 1.0, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_invincibility_ended() -> void:
	if blink_tween != null:
		blink_tween.kill()
		blink_tween = null
	sprite.modulate.a = 1.0


func _on_selected_changed(_index: int) -> void:
	_refresh_equipped()


func _refresh_equipped() -> void:
	var stack := inventory.get_slot(inventory.selected_index)
	var item: ItemData = stack.item if stack != null else null
	if item != null and item.is_weapon():
		if item != equipped_item or stack != _equipped_stack:
			equip_weapon(item.weapon_scene)
			equipped_item = item
		_equipped_stack = stack
		_bind_ammo(stack)
	elif not _unarmed_equipped:
		_equipped_stack = null
		_equip_unarmed()


func _bind_ammo(stack: ItemStack) -> void:
	if current_weapon_node == null or stack == null or not current_weapon_node.uses_ammo():
		return
	if stack.ammo == null:
		stack.ammo = current_weapon_node.create_ammo_state()
	current_weapon_node.bind_ammo(stack.ammo)


func get_weapon() -> WeaponBase:
	return current_weapon_node


func _equip_unarmed() -> void:
	if unarmed_scene == null:
		unequip_weapon()
	else:
		equip_weapon(unarmed_scene)
	_unarmed_equipped = true


func equip_weapon(weapon_scene: PackedScene) -> void:
	equipped_item = null
	_unarmed_equipped = false
	if current_weapon_node:
		current_weapon_node.queue_free()
	current_weapon_node = weapon_scene.instantiate() as WeaponBase
	weapon_slot.add_child(current_weapon_node)
	current_weapon_node.set_attacker(self)
	_apply_light_mask(current_weapon_node)


func unequip_weapon() -> void:
	if current_weapon_node:
		current_weapon_node.queue_free()
	current_weapon_node = null
	equipped_item = null
	_unarmed_equipped = false

func _on_sprite_frame_changed() -> void:
	if footstep_sound == null or current_state != State.Normal:
		return
	if not String(sprite.animation).contains("_run"):
		return
	if sprite.frame in footstep_frames:
		footstep_sound.play_varied()


func _apply_light_mask(node: Node) -> void:
	if node is CanvasItem and not node is Light2D:
		(node as CanvasItem).light_mask = Fx.PLAYER_LIGHT_LAYER
	for child in node.get_children():
		_apply_light_mask(child)
