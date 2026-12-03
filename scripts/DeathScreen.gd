extends CanvasLayer

@export var background: ColorRect
@export var panel: Control
@export var title_label: Label
@export var stats_label: Label
@export var record_label: Label
@export var retry_button: Button
@export var menu_button: Button
@export_file("*.tscn") var menu_scene: String = "res://scenes/TitleScreen.tscn"
@export var slowmo_time: float = 1.6
@export var slowmo_scale: float = 0.2
@export var show_delay: float = 1.4
@export var background_alpha: float = 0.78

var _shown: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if retry_button != null:
		retry_button.pressed.connect(_on_retry)
	if menu_button != null:
		menu_button.pressed.connect(_on_menu)
	_bind_player.call_deferred()


func _bind_player() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var health := player.get_node_or_null("Health") as Health
	if health != null:
		health.died.connect(_on_player_died)


func _on_player_died() -> void:
	if _shown:
		return
	_shown = true
	var record := Run.save_record()
	HitStop.slow_motion(slowmo_time, slowmo_scale)
	CameraShake.add_trauma(0.6)
	get_tree().call_group("postfx", "set_dead")
	Music.death()
	await get_tree().create_timer(show_delay, true, false, true).timeout
	if title_label != null:
		title_label.text = "CAÍSTE EN LA OLEADA %d" % maxi(Run.wave, 1)
	if stats_label != null:
		stats_label.text = "BAJAS  %d\nCRÉDITOS GANADOS  %d\nMEJOR RACHA  %d" % [Run.kills, Run.total_earned, Run.best_streak]
	if record_label != null:
		record_label.text = "NUEVO RÉCORD" if record else "RÉCORD  OLEADA %d  -  %d BAJAS" % [Run.best_wave, Run.best_kills]
	visible = true
	if background != null:
		background.color.a = 0.0
	if panel != null:
		panel.modulate.a = 0.0
		panel.position.y += 40.0
	var tween := create_tween()
	tween.set_ignore_time_scale(true)
	if background != null:
		tween.tween_property(background, "color:a", background_alpha, 0.6)
	if panel != null:
		tween.parallel().tween_property(panel, "modulate:a", 1.0, 0.5).set_delay(0.2)
		tween.parallel().tween_property(panel, "position:y", panel.position.y - 40.0, 0.5).set_delay(0.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): get_tree().paused = true)
	if retry_button != null:
		retry_button.grab_focus.call_deferred()


func _on_retry() -> void:
	get_tree().paused = false
	HitStop.clear()
	get_tree().reload_current_scene()


func _on_menu() -> void:
	get_tree().paused = false
	HitStop.clear()
	get_tree().change_scene_to_file(menu_scene)
