extends StaticBody2D

@export var interact_radius: float = 300.0
@export var prompt: Label
@export var glow: PointLight2D
@export var picker: Node
@export var buy_sound: SfxPlayer
@export var error_sound: SfxPlayer
@export var prompt_color: Color = Color(1.0, 0.45, 0.4)
@export var error_color: Color = Color(1.0, 0.3, 0.25)
@export var light_energy: float = 1.3

var _player: Node2D = null
var _manager: Node = null
var _error_timer: float = 0.0
var _time: float = 0.0
var _busy: bool = false


func _ready() -> void:
	if prompt != null:
		prompt.visible = false


func _process(delta: float) -> void:
	_time += delta
	_error_timer = maxf(_error_timer - delta, 0.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _manager == null or not is_instance_valid(_manager):
		_manager = get_tree().get_first_node_in_group("mutations")
	if glow != null:
		glow.energy = light_energy * (0.85 + 0.15 * sin(_time * 7.0) + 0.08 * sin(_time * 23.0))
	var near := _player != null and Fx.feet_position(_player).distance_to(global_position) <= interact_radius
	_update_prompt(near)
	if near and not _busy and _can_interact() and Input.is_action_just_pressed("interact"):
		_interact()


func _can_interact() -> bool:
	if _manager == null or _player == null:
		return false
	if "inventory" in _player and _player.inventory != null and _player.inventory.is_open:
		return false
	var health := _player.get_node_or_null("Health") as Health
	return health == null or not health.is_dead


func _interact() -> void:
	if _manager.is_full():
		return
	var options: Array[int] = _manager.roll_options()
	if options.is_empty():
		return
	if not Run.spend(_manager.price()):
		_error_timer = 1.0
		if error_sound != null:
			error_sound.play_varied()
		return
	if buy_sound != null:
		buy_sound.play_varied()
	CameraShake.add_trauma(0.25)
	Fx.flash_light(global_position + Vector2(0, -60), Color(1.0, 0.15, 0.1), 3.0, 600.0, 0.6)
	if picker == null or not picker.has_method("open"):
		_manager.add(options[0])
		return
	_busy = true
	picker.open(options, _manager)
	await picker.closed
	_busy = false


func _update_prompt(near: bool) -> void:
	if prompt == null:
		return
	var text := ""
	var color := prompt_color
	if _error_timer > 0.0:
		text = "CRÉDITOS INSUFICIENTES"
		color = error_color
	elif near and not _busy and _manager != null:
		if _manager.is_full():
			text = "MUTACIONES AGOTADAS"
			color = Color(0.7, 0.7, 0.7)
		else:
			text = "[E] ALTAR DE MUTACIÓN   %d" % _manager.price()
			color = prompt_color if Run.credits >= _manager.price() else error_color
	prompt.visible = text != ""
	prompt.text = text
	prompt.modulate = color
	prompt.position.x = -prompt.size.x * 0.5
