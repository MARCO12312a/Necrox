extends Node

@export var voices_per_sound: int = 4
@export var min_interval_ms: int = 30

var _last_play: Dictionary = {}
var _voices: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func play(sound: StringName, at: Vector2 = Vector2.INF, pitch: float = 1.0) -> void:
	var template := get_node_or_null(NodePath(String(sound))) as AudioStreamPlayer2D
	if template == null or template.stream == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(sound, -100000)) < min_interval_ms:
		return
	_last_play[sound] = now
	var active: Array = _voices.get(sound, [])
	active = active.filter(func(v: Variant) -> bool: return is_instance_valid(v))
	while active.size() >= voices_per_sound:
		var oldest: Node = active.pop_front()
		oldest.queue_free()
	var voice := AudioStreamPlayer2D.new()
	voice.stream = template.stream
	voice.bus = template.bus
	voice.max_distance = template.max_distance
	voice.attenuation = template.attenuation
	var pitch_range: float = template.get("pitch_variation") if template.get("pitch_variation") != null else 0.0
	var volume_range: float = template.get("volume_variation_db") if template.get("volume_variation_db") != null else 0.0
	voice.pitch_scale = maxf(0.05, template.pitch_scale * pitch * randf_range(1.0 - pitch_range, 1.0 + pitch_range))
	voice.volume_db = template.volume_db - randf_range(0.0, volume_range)
	add_child(voice)
	voice.global_position = at if at != Vector2.INF else _listener_position()
	voice.finished.connect(voice.queue_free)
	voice.play()
	active.append(voice)
	_voices[sound] = active


func _listener_position() -> Vector2:
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		return camera.get_screen_center_position()
	return Vector2.ZERO
