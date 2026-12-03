extends CanvasLayer

@export var screen: ColorRect
@export var damage_flash_strength: float = 0.8
@export var damage_flash_time: float = 0.35
@export var aberration_on_hit: float = 1.0
@export var aberration_time: float = 0.25
@export var low_health_threshold: int = 1
@export var heartbeat_bpm: float = 72.0
@export var heartbeat_strength: float = 0.55
@export var blood_texture: Texture2D = preload("res://assets/png/fx/sangre_pantalla.png")
@export var blood_in_time: float = 0.35
@export var blood_dry_time: float = 2.5
@export var nuke_flash_time: float = 0.9

var _material: ShaderMaterial = null
var _damage: float = 0.0
var _aberration: float = 0.0
var _beat: float = 0.0
var _low: bool = false
var _health: Health = null
var _last_ticks: int = 0
var _dead: bool = false
var _blood: float = 0.0
var _blood_target: float = 0.0
var _blood_time: float = 0.0
var _flash: float = 0.0
var _base_saturation: float = 0.92


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("postfx")
	if screen == null:
		screen = get_node_or_null("Pantalla") as ColorRect
	if screen != null and screen.material is ShaderMaterial:
		_material = screen.material.duplicate() as ShaderMaterial
		screen.material = _material
	if _material != null:
		_base_saturation = float(_material.get_shader_parameter("saturation")) if _material.get_shader_parameter("saturation") != null else 0.92
	if _material != null and blood_texture != null:
		_material.set_shader_parameter("blood_tex", blood_texture)
	_last_ticks = Time.get_ticks_usec()
	_bind_player.call_deferred()


func _bind_player() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	_health = player.get_node_or_null("Health") as Health
	if _health == null:
		return
	_health.health_changed.connect(_on_health_changed)
	_on_health_changed(_health.current_health)


func flash_damage(amount: float = 1.0) -> void:
	_damage = clampf(maxf(_damage, damage_flash_strength * clampf(amount, 0.5, 1.5)), 0.0, 1.0)
	_aberration = maxf(_aberration, aberration_on_hit)


func set_blood(on: bool) -> void:
	if on and _blood_target < 1.0:
		_blood_time = 0.0
	_blood_target = 1.0 if on else 0.0


func explosion_pulse(strength: float = 1.0) -> void:
	_aberration = maxf(_aberration, aberration_on_hit * 1.6 * strength)
	_flash = maxf(_flash, 0.35 * strength)


func nuke_flash() -> void:
	_flash = 1.0


func set_dead() -> void:
	_dead = true
	if _material != null:
		var tween := create_tween()
		tween.tween_method(func(v: float): _material.set_shader_parameter("saturation", v), _base_saturation, 0.3, 1.2)


func _on_health_changed(value: int) -> void:
	_low = value > 0 and value <= low_health_threshold


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real := float(now - _last_ticks) / 1000000.0
	_last_ticks = now
	_damage = move_toward(_damage, 0.0, real * damage_flash_strength / maxf(damage_flash_time, 0.01))
	_aberration = move_toward(_aberration, 0.0, real * aberration_on_hit / maxf(aberration_time, 0.01))
	if _dead:
		_damage = 0.85
	var low := 0.0
	if _low and not _dead:
		_beat += real * heartbeat_bpm / 60.0
		var phase := fposmod(_beat, 1.0)
		var pulse := exp(-phase * 14.0)
		if phase > 0.22:
			pulse += 0.65 * exp(-(phase - 0.22) * 14.0)
		low = heartbeat_strength * clampf(pulse, 0.0, 1.0)
	if _blood < _blood_target:
		_blood = minf(_blood + real / maxf(blood_in_time, 0.01), _blood_target)
	elif _blood > _blood_target:
		_blood = maxf(_blood - real / maxf(blood_dry_time, 0.01), _blood_target)
	if _blood > 0.0:
		_blood_time += real
	_flash = maxf(_flash - real / maxf(nuke_flash_time, 0.01), 0.0)
	if _material != null:
		_material.set_shader_parameter("blood", _blood)
		_material.set_shader_parameter("blood_time", _blood_time)
		_material.set_shader_parameter("flash", _flash * _flash)
		_material.set_shader_parameter("damage", _damage)
		_material.set_shader_parameter("aberration", _aberration)
		_material.set_shader_parameter("low_health", low)
