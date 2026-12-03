extends Node2D

@export var texture: Texture2D
@export var flame_points: PackedVector2Array = PackedVector2Array()
@export var flame_size: int = 2
@export var light_color: Color = Color(1.0, 0.55, 0.22)
@export var light_energy: float = 1.0
@export var light_radius: float = 420.0
@export var light_shadows: bool = false
@export var embers: bool = true
@export var pixel: float = 10.0
@export var sort_offset: float = 0.0

const FLAME_COLORS := [Color(4.0, 3.2, 1.6), Color(3.2, 1.6, 0.4), Color(2.2, 0.7, 0.15)]

var _time: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()
var _sprite: Sprite2D = null
var _embers: Array[Vector3] = []
var _ember_timer: float = 0.0


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 6.0
	_time = randf() * 100.0
	if texture != null:
		_sprite = Sprite2D.new()
		_sprite.texture = texture
		_sprite.centered = false
		_sprite.offset = Vector2(-texture.get_width() / 2.0, -texture.get_height() - sort_offset / pixel)
		_sprite.scale = Vector2(pixel, pixel)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)
		move_child(_sprite, 0)
	var light := PointLight2D.new()
	light.texture = preload("res://assets/png/fx/luz_suave.tres")
	light.color = light_color
	light.texture_scale = light_radius / 128.0
	light.shadow_enabled = light_shadows
	light.shadow_filter = PointLight2D.SHADOW_FILTER_PCF5
	light.shadow_filter_smooth = 1.5
	light.position = _flame_world(flame_points[0]) if not flame_points.is_empty() else Vector2.ZERO
	light.set_script(preload("res://scripts/FlickerLight.gd"))
	light.set("base_energy", light_energy)
	light.set("flicker_amount", 0.14)
	add_child(light)


func _flame_world(point: Vector2) -> Vector2:
	if texture == null:
		return point * pixel - Vector2(0.0, sort_offset)
	return (point - Vector2(texture.get_width() / 2.0, texture.get_height())) * pixel - Vector2(0.0, sort_offset)


func _process(delta: float) -> void:
	_time += delta
	if embers:
		_ember_timer -= delta
		if _ember_timer <= 0.0 and not flame_points.is_empty():
			_ember_timer = randf_range(0.15, 0.5)
			var base := _flame_world(flame_points[randi() % flame_points.size()])
			_embers.append(Vector3(base.x + randf_range(-pixel, pixel), base.y - pixel * 2.0, randf_range(0.6, 1.4)))
		for i in range(_embers.size() - 1, -1, -1):
			var e := _embers[i]
			e.y -= delta * 90.0
			e.x += sin(_time * 5.0 + float(i)) * delta * 30.0
			e.z -= delta
			if e.z <= 0.0:
				_embers.remove_at(i)
			else:
				_embers[i] = e
	queue_redraw()


func _draw() -> void:
	for i in flame_points.size():
		var base := _flame_world(flame_points[i])
		var n := _noise.get_noise_2d(_time, float(i) * 13.0)
		var height := flame_size + 1 + int(round((n + 1.0) * 1.2))
		var sway := int(round(_noise.get_noise_2d(_time * 0.7, float(i) * 7.0 + 50.0) * 1.4))
		for row in height:
			var t := float(row) / float(maxi(height - 1, 1))
			var width := maxi(1, int(round(float(flame_size) * (1.0 - t * 0.7))))
			var color: Color = FLAME_COLORS[0] if t < 0.35 else (FLAME_COLORS[1] if t < 0.7 else FLAME_COLORS[2])
			var x_off := sway if row >= height / 2 else 0
			var y := base.y - pixel * float(row + 1)
			var x0 := base.x - pixel * float(width) / 2.0 + pixel * float(x_off)
			draw_rect(Rect2(Vector2(snappedf(x0, pixel), snappedf(y, pixel)), Vector2(pixel * width, pixel)), color)
	for e in _embers:
		draw_rect(Rect2(Vector2(snappedf(e.x, pixel), snappedf(e.y, pixel)), Vector2(pixel * 0.6, pixel * 0.6)), Color(3.0, 1.4, 0.4, clampf(e.z, 0.0, 1.0)))
