class_name SfxPlayer
extends AudioStreamPlayer2D

@export var pitch_variation: float = 0.08
@export var volume_variation_db: float = 1.5

var _base_pitch: float = 1.0
var _base_volume: float = 0.0


func _ready() -> void:
	_base_pitch = pitch_scale
	_base_volume = volume_db


func play_varied() -> void:
	if stream == null:
		return
	pitch_scale = _base_pitch * randf_range(1.0 - pitch_variation, 1.0 + pitch_variation)
	volume_db = _base_volume - randf_range(0.0, volume_variation_db)
	play()
