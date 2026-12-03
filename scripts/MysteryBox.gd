extends StaticBody2D

enum State { IDLE, OPENING, ROLLING, OFFERING, CLOSING }

@export var price: int = 950
@export var weapons: Array[ItemData] = []
@export var weights: PackedFloat32Array = PackedFloat32Array()
@export var interact_radius: float = 300.0
@export var roll_time: float = 3.0
@export var offer_time: float = 8.0
@export var cycle_start: float = 0.06
@export var cycle_end: float = 0.32
@export var display_height: float = 150.0
@export var icon_size: float = 120.0
@export var lid_open_offset: Vector2 = Vector2(0, -50)
@export var lid_open_scale: float = 0.35
@export var light_energy: float = 1.2
@export var prompt_color: Color = Color(1.0, 0.86, 0.4)
@export var error_color: Color = Color(1.0, 0.3, 0.25)

@export_group("Nodos")
@export var lid: Node2D
@export var display: Sprite2D
@export var display_name: Label
@export var prompt: Label
@export var glow: PointLight2D
@export var roll_sound: SfxPlayer
@export var open_sound: SfxPlayer
@export var reveal_sound: SfxPlayer
@export var error_sound: SfxPlayer
@export var grab_sound: SfxPlayer

var state: State = State.IDLE
var _timer: float = 0.0
var _cycle_timer: float = 0.0
var _shown: ItemData = null
var _result: ItemData = null
var _error_timer: float = 0.0
var _player: Node2D = null
var _time: float = 0.0
var _display_base: Vector2 = Vector2.ZERO
var _lid_base: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("mystery_box")
	if lid != null:
		_lid_base = lid.position
	if display != null:
		_display_base = display.position
		display.visible = false
	if display_name != null:
		display_name.visible = false
	if prompt != null:
		prompt.visible = false


func _process(delta: float) -> void:
	_time += delta
	_error_timer = maxf(_error_timer - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var near := _player != null and _player.global_position.distance_to(global_position) <= interact_radius
	match state:
		State.ROLLING:
			_process_roll(delta)
		State.OFFERING:
			_process_offer(delta)
	if glow != null:
		var target := light_energy if state == State.IDLE else light_energy * (1.6 + 0.4 * sin(_time * 18.0))
		glow.energy = lerpf(glow.energy, target, minf(delta * 10.0, 1.0))
	_update_prompt(near)
	if near and _can_interact() and Input.is_action_just_pressed("interact"):
		_interact()


func _can_interact() -> bool:
	if _player == null:
		return false
	if "inventory" in _player and _player.inventory != null and _player.inventory.is_open:
		return false
	var health := _player.get_node_or_null("Health") as Health
	return health == null or not health.is_dead


func _interact() -> void:
	match state:
		State.IDLE:
			if weapons.is_empty():
				return
			if not Run.spend(price):
				_error_timer = 1.0
				if error_sound != null:
					error_sound.play_varied()
				return
			_open()
		State.OFFERING:
			_give()


func _open() -> void:
	state = State.OPENING
	_result = _pick()
	if open_sound != null:
		open_sound.play_varied()
	var tween := create_tween()
	if lid != null:
		tween.tween_property(lid, "position", _lid_base + lid_open_offset, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(lid, "scale:y", lid_open_scale, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_start_roll)


func _start_roll() -> void:
	state = State.ROLLING
	_timer = roll_time
	_cycle_timer = 0.0
	if display != null:
		display.visible = true
		display.position = _display_base
	CameraShake.add_trauma(0.15)


func _process_roll(delta: float) -> void:
	_timer -= delta
	var progress := 1.0 - clampf(_timer / roll_time, 0.0, 1.0)
	if display != null:
		display.position = _display_base.lerp(_display_base + Vector2(0.0, -display_height), ease(progress, 0.3))
	_cycle_timer -= delta
	if _cycle_timer <= 0.0 and _timer > 0.0:
		_cycle_timer = lerpf(cycle_start, cycle_end, progress * progress)
		_show(_random_other(_shown))
		if roll_sound != null:
			roll_sound.play_varied()
	if _timer <= 0.0:
		_show(_result)
		state = State.OFFERING
		_timer = offer_time
		if reveal_sound != null:
			reveal_sound.play_varied()
		Fx.flash_light(display.global_position if display != null else global_position, Color(1.0, 0.85, 0.4), 2.0, 420.0, 0.4)


func _process_offer(delta: float) -> void:
	_timer -= delta
	if display != null:
		display.position = _display_base + Vector2(0.0, -display_height + sin(_time * 3.0) * 10.0)
		display.visible = _timer > 2.0 or fmod(_time * 8.0, 1.0) < 0.6
	if _timer <= 0.0:
		_close()


func _give() -> void:
	if _result == null or _player == null or not "inventory" in _player:
		_close()
		return
	var inventory: Inventory = _player.inventory
	var index := inventory.first_free_usable()
	if index < 0:
		index = inventory.first_weapon_slot_for_swap()
	inventory.slots[index] = ItemStack.new(_result, 1)
	inventory.changed.emit()
	if inventory.selected_index != index:
		inventory.select(index)
	if grab_sound != null:
		grab_sound.play_varied()
	_close()


func _close() -> void:
	state = State.CLOSING
	_result = null
	if display != null:
		display.visible = false
	if display_name != null:
		display_name.visible = false
	var tween := create_tween()
	if lid != null:
		tween.tween_property(lid, "position", _lid_base, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(lid, "scale:y", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func(): state = State.IDLE)


func _pick() -> ItemData:
	var pool: Array[ItemData] = []
	var w := PackedFloat32Array()
	for i in weapons.size():
		if weapons[i] != null:
			pool.append(weapons[i])
			w.append(weights[i] if i < weights.size() else 1.0)
	if pool.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return pool[rng.rand_weighted(w)]


func _random_other(current: ItemData) -> ItemData:
	if weapons.size() <= 1:
		return weapons[0] if not weapons.is_empty() else null
	var choice: ItemData = weapons[randi() % weapons.size()]
	var tries := 0
	while choice == current and tries < 6:
		choice = weapons[randi() % weapons.size()]
		tries += 1
	return choice


func _show(item: ItemData) -> void:
	_shown = item
	if item == null:
		return
	if display != null:
		display.texture = item.icon
		if item.icon != null:
			var largest := maxf(item.icon.get_width(), item.icon.get_height())
			display.scale = Vector2.ONE * (icon_size / maxf(largest, 1.0))
	if display_name != null:
		display_name.text = item.display_name.to_upper()
		display_name.visible = true


func _update_prompt(near: bool) -> void:
	if prompt == null:
		return
	var text := ""
	var color := prompt_color
	if _error_timer > 0.0:
		text = "CRÉDITOS INSUFICIENTES"
		color = error_color
	elif near and state == State.IDLE:
		text = "[E] CAJA MISTERIOSA   %d" % price
		color = prompt_color if Run.credits >= price else error_color
	elif near and state == State.OFFERING and _result != null:
		text = "[E] TOMAR  %s" % _result.display_name.to_upper()
		color = Color.WHITE
	prompt.visible = text != ""
	prompt.text = text
	prompt.modulate = color
	prompt.position.x = -prompt.size.x * 0.5
