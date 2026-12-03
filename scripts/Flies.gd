extends Node2D

@export var count: int = 6
@export var radius: float = 70.0
@export var height: float = 60.0
@export var worms: int = 0
@export var worm_area: Vector2 = Vector2(90.0, 30.0)
@export var lifetime: float = 0.0
@export var pixel: float = 10.0
@export var fly_color: Color = Color(0.06, 0.04, 0.05)
@export var worm_color: Color = Color(0.92, 0.86, 0.72)

var _time: float = 0.0
var _seeds: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	z_index = 3
	_time = randf() * 50.0
	for i in maxi(count, worms):
		_seeds.append(randf() * 100.0)


func _process(delta: float) -> void:
	_time += delta
	if lifetime > 0.0:
		lifetime -= delta
		if lifetime < 1.0:
			modulate.a = maxf(lifetime, 0.0)
		if lifetime <= 0.0:
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	var half := pixel
	for i in count:
		var s := _seeds[i]
		var t := _time * (2.2 + fmod(s, 1.3))
		var p := Vector2(sin(t + s) * radius + sin(t * 2.7 + s * 3.0) * radius * 0.35, -height + cos(t * 1.3 + s) * radius * 0.45 + sin(t * 3.1) * 12.0)
		draw_rect(Rect2(Vector2(snappedf(p.x, half), snappedf(p.y, half)), Vector2(half, half)), fly_color)
	for i in worms:
		var s := _seeds[i]
		var base := Vector2(fmod(s * 37.0, worm_area.x * 2.0) - worm_area.x, fmod(s * 13.0, worm_area.y * 2.0) - worm_area.y)
		var wiggle := sin(_time * 4.0 + s) * pixel
		draw_rect(Rect2(Vector2(snappedf(base.x + wiggle * 0.5, half), snappedf(base.y, half)), Vector2(pixel, half)), worm_color)
		draw_rect(Rect2(Vector2(snappedf(base.x + pixel + wiggle, half), snappedf(base.y - half * (1.0 if sin(_time * 5.0 + s) > 0.0 else 0.0), half)), Vector2(half, half)), worm_color)
