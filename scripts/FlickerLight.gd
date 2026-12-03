extends PointLight2D

@export var base_energy: float = 1.0
@export var flicker_amount: float = 0.08
@export var flicker_speed: float = 9.0
@export var radius_flicker: float = 0.02

var _time: float = 0.0
var _base_scale: float = 1.0
var _original_scale: float = 1.0
var _noise: FastNoiseLite = FastNoiseLite.new()


func _ready() -> void:
	_base_scale = texture_scale
	_original_scale = texture_scale
	_noise.seed = randi()
	_noise.frequency = 1.0


func set_radius_scale(factor: float, duration: float = 0.0) -> void:
	var target := _original_scale * factor
	if duration <= 0.0:
		_base_scale = target
		return
	create_tween().tween_method(func(value: float): _base_scale = value, _base_scale, target, duration)


func _process(delta: float) -> void:
	_time += delta * flicker_speed
	var n := _noise.get_noise_1d(_time)
	energy = base_energy * (1.0 + n * flicker_amount * 2.0)
	texture_scale = _base_scale * (1.0 + n * radius_flicker)
