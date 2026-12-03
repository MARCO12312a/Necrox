extends Node2D

@export var start_wave: int = 3
@export var idle_time: float = 3.0
@export var warn_time: float = 1.0
@export var up_time: float = 1.0
@export var enemy_damage: int = 3
@export var player_damage: int = 1
@export var pixel: float = 10.0
@export var avoid_margin: float = 170.0

enum State { IDLE, WARN, UP }

var state: State = State.IDLE
var _timer: float = 0.0
var _sprite: Sprite2D = null
var _hit_ids: Dictionary = {}
var _tex_off: Texture2D = preload("res://assets/png/decor/pinchos_off.png")
var _tex_warn: Texture2D = preload("res://assets/png/decor/pinchos_aviso.png")
var _tex_on: Texture2D = preload("res://assets/png/decor/pinchos_on.png")


func _ready() -> void:
	add_to_group("peligros")
	z_index = -8
	_sprite = Sprite2D.new()
	_sprite.texture = _tex_off
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(pixel, pixel)
	add_child(_sprite)
	_timer = randf_range(0.5, idle_time + warn_time)


func size() -> Vector2:
	return Vector2(_tex_off.get_width(), _tex_off.get_height()) * pixel


func hazard_push(point: Vector2) -> Vector2:
	if state == State.IDLE and not (_timer < 0.5 and Run.wave >= start_wave):
		return Vector2.ZERO
	var half := size() * 0.5
	var closest := Vector2(clampf(point.x, global_position.x - half.x, global_position.x + half.x), clampf(point.y, global_position.y - half.y, global_position.y + half.y))
	var away := point - closest
	var distance := away.length()
	if distance < 0.01:
		return (point - global_position).normalized() * 2.0
	if distance < avoid_margin:
		return away / distance * (1.0 - distance / avoid_margin)
	return Vector2.ZERO


func _process(delta: float) -> void:
	if Run.wave < start_wave:
		state = State.IDLE
		_sprite.texture = _tex_off
		_sprite.position = Vector2.ZERO
		return
	_timer -= delta
	match state:
		State.IDLE:
			if _timer <= 0.0:
				state = State.WARN
				_timer = warn_time
				_sprite.texture = _tex_warn
				Sfx.play(&"Pinchos", global_position, 0.6)
		State.WARN:
			_sprite.position = Vector2(randf_range(-1.0, 1.0), 0.0) * pixel * 0.5
			if _timer <= 0.0:
				state = State.UP
				_timer = up_time
				_sprite.position = Vector2.ZERO
				_sprite.texture = _tex_on
				_hit_ids.clear()
				Sfx.play(&"Pinchos", global_position, 1.1)
				CameraShake.add_trauma(0.05)
		State.UP:
			_stab()
			if _timer <= 0.0:
				state = State.IDLE
				_timer = idle_time
				_sprite.texture = _tex_off


func _victims() -> Array[Node2D]:
	var list: Array[Node2D] = []
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		list.append(player)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node2D and enemy.get("is_dead") != true and (enemy as Node2D).visible:
			list.append(enemy)
	return list


func _stab() -> void:
	var half := size() * 0.5
	for victim in _victims():
		var box := victim.get_node_or_null("HurtBox") as Hurtbox
		if box == null or _hit_ids.has(box.get_instance_id()):
			continue
		var feet := Fx.feet_position(victim)
		if absf(feet.x - global_position.x) > half.x or absf(feet.y - global_position.y) > half.y:
			continue
		_hit_ids[box.get_instance_id()] = true
		var is_player := victim.is_in_group("player")
		var hit := HitInfo.new()
		hit.damage = player_damage if is_player else enemy_damage
		hit.knockback_force = 200.0
		hit.direction = Vector2.UP
		box.receive_hit(hit)
		if not is_player:
			Fx.blood_spray(feet + Vector2(0, -20), feet.y, Vector2.UP, 1.2)
