extends Node

var _stops: Array[Vector2] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func trigger(duration: float = 0.06, time_scale: float = 0.05) -> void:
	_add(duration, time_scale)


func slow_motion(duration: float, time_scale: float) -> void:
	_add(duration, time_scale)


func clear() -> void:
	_stops.clear()
	Engine.time_scale = 1.0


func _add(duration: float, time_scale: float) -> void:
	_stops.append(Vector2(float(Time.get_ticks_msec()) + duration * 1000.0, time_scale))
	_apply()


func _process(_delta: float) -> void:
	_apply()


func _apply() -> void:
	var now := float(Time.get_ticks_msec())
	var scale := 1.0
	var i := 0
	while i < _stops.size():
		if _stops[i].x <= now:
			_stops.remove_at(i)
			continue
		scale = minf(scale, _stops[i].y)
		i += 1
	Engine.time_scale = scale
