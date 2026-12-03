extends Control

@export var credits_label: Label
@export var wave_label: Label
@export var banner_label: Label
@export var sub_label: Label
@export var countdown_label: Label
@export var streak_label: Label
@export var streak_title_label: Label
@export var streak_colors: Array[Color] = [Color(1.0, 0.75, 0.3), Color(1.0, 0.45, 0.2), Color(1.0, 0.15, 0.12), Color(0.85, 0.0, 0.2)]
@export var streak_bar_size: Vector2 = Vector2(180, 8)
@export var streak_sound: AudioStreamPlayer
@export var streak_lost_sound: AudioStreamPlayer
@export var count_speed: float = 8.0
@export var banner_hold: float = 1.6
@export var credit_color: Color = Color(1.0, 0.84, 0.3)
@export var gain_color: Color = Color(1.0, 1.0, 0.75)
@export var powerup_icon_scale: float = 5.0
@export var powerup_origin: Vector2 = Vector2(48, 230)
@export var mutation_icon_scale: float = 4.0
@export var mutation_margin: Vector2 = Vector2(48, 48)

var _shown_credits: float = 0.0
var _target_credits: int = 0
var _director: Node = null
var _banner_tween: Tween = null
var _pulse: float = 0.0
var _streak_tween: Tween = null
var _streak_shake: float = 0.0
var _streak_title_base: Vector2 = Vector2.ZERO
var _lost_timer: float = 0.0


func _ready() -> void:
	add_to_group("game_hud")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Run.credits_changed.connect(_on_credits_changed)
	Run.streak_level_up.connect(_on_streak_level_up)
	Run.streak_ended.connect(_on_streak_ended)
	if streak_title_label != null:
		_streak_title_base = streak_title_label.position
		streak_title_label.modulate.a = 0.0
	_target_credits = Run.credits
	_shown_credits = Run.credits
	if banner_label != null:
		banner_label.modulate.a = 0.0
	if sub_label != null:
		sub_label.modulate.a = 0.0
	_bind_director.call_deferred()


func _bind_director() -> void:
	_director = get_tree().get_first_node_in_group("wave_director")
	if _director == null:
		if wave_label != null:
			wave_label.visible = false
		return
	_director.wave_started.connect(_on_wave_started)
	_director.wave_cleared.connect(_on_wave_cleared)


func _process(delta: float) -> void:
	_shown_credits = lerpf(_shown_credits, float(_target_credits), minf(count_speed * delta, 1.0))
	if absf(_shown_credits - _target_credits) < 1.0:
		_shown_credits = _target_credits
	_pulse = maxf(_pulse - delta * 4.0, 0.0)
	_update_streak(delta)
	queue_redraw()
	if credits_label != null:
		credits_label.text = str(int(round(_shown_credits)))
		credits_label.modulate = credit_color.lerp(gain_color, _pulse)
		credits_label.pivot_offset = Vector2(0.0, credits_label.size.y * 0.5)
		credits_label.scale = Vector2.ONE * (1.0 + 0.2 * _pulse)
	if _director != null:
		if wave_label != null:
			var cursed: String = _director.curse_title() if _director.in_wave else ""
			wave_label.text = "OLEADA %d" % maxi(_director.wave, 1) if cursed == "" else "OLEADA %d\n%s" % [_director.wave, cursed]
			wave_label.modulate = Color.WHITE if cursed == "" else Color(0.85, 0.4, 1.0)
		if countdown_label != null:
			var waiting: bool = not _director.in_wave and _director.wave > 0 and _director.break_left > 0.0
			countdown_label.visible = waiting
			if waiting:
				countdown_label.text = "SIGUIENTE OLEADA EN %d" % int(ceil(_director.break_left))


func announce(text: String, sub: String = "", color: Color = Color.WHITE) -> void:
	_show_banner(text, sub, color)


func _update_streak(delta: float) -> void:
	_lost_timer = maxf(_lost_timer - delta, 0.0)
	if streak_label != null:
		if Run.streak_level > 0:
			streak_label.visible = true
			streak_label.text = "x%d   %d" % [int(Run.streak_multiplier()), Run.streak_kills]
			streak_label.modulate = _streak_color(Run.streak_level)
		elif _lost_timer > 0.0:
			streak_label.visible = true
			streak_label.text = "RACHA PERDIDA"
			streak_label.modulate = Color(0.7, 0.7, 0.7, minf(_lost_timer, 1.0))
		elif Run.streak_kills >= 2:
			streak_label.visible = true
			streak_label.text = "%d" % Run.streak_kills
			streak_label.modulate = Color(1, 1, 1, 0.7)
		else:
			streak_label.visible = false
	if streak_title_label != null and _streak_shake > 0.0:
		_streak_shake = maxf(_streak_shake - delta * 1.6, 0.0)
		var amount := 14.0 * _streak_shake
		streak_title_label.position = _streak_title_base + Vector2(randf_range(-amount, amount), randf_range(-amount, amount)).round()


func _streak_color(level: int) -> Color:
	if streak_colors.is_empty():
		return Color.WHITE
	return streak_colors[clampi(level - 1, 0, streak_colors.size() - 1)]


func _on_streak_level_up(level: int, title: String, _multiplier: float) -> void:
	if streak_sound != null:
		streak_sound.pitch_scale = 1.0 + 0.12 * float(level - 1)
		streak_sound.play()
	CameraShake.add_trauma(0.2 + 0.1 * level)
	if streak_title_label == null:
		return
	if _streak_tween != null and _streak_tween.is_valid():
		_streak_tween.kill()
	streak_title_label.text = title
	streak_title_label.modulate = _streak_color(level)
	streak_title_label.pivot_offset = streak_title_label.size * 0.5
	streak_title_label.scale = Vector2.ONE * 3.0
	_streak_shake = 1.0
	_streak_tween = create_tween()
	_streak_tween.tween_property(streak_title_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_streak_tween.tween_interval(1.1)
	_streak_tween.tween_property(streak_title_label, "modulate:a", 0.0, 0.35)


func _on_streak_ended(kills: int, broken: bool) -> void:
	if broken and kills >= 3:
		_lost_timer = 1.6
		if streak_lost_sound != null:
			streak_lost_sound.play()


func _draw() -> void:
	if streak_label != null and streak_label.visible and Run.streak_kills > 0:
		var origin := streak_label.position + Vector2(0.0, streak_label.size.y + 4.0)
		draw_rect(Rect2(origin, streak_bar_size), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(origin, Vector2(streak_bar_size.x * Run.streak_ratio(), streak_bar_size.y)), _streak_color(maxi(Run.streak_level, 1)))
	_draw_mutations()
	var manager := get_tree().get_first_node_in_group("powerups")
	if manager == null or manager.icons == null:
		return
	var icons: Texture2D = manager.icons
	var frame := Vector2(float(icons.get_width()) / 5.0, float(icons.get_height()))
	var size := frame * powerup_icon_scale
	var x := powerup_origin.x
	for kind in manager.active.keys():
		var left: float = manager.time_left(kind)
		var total: float = manager.duration_of(kind)
		var blink := left > 3.0 or fmod(left * 4.0, 1.0) < 0.6
		if blink:
			draw_texture_rect_region(icons, Rect2(Vector2(x, powerup_origin.y), size), Rect2(Vector2(kind * frame.x, 0.0), frame))
		var ratio := clampf(left / maxf(total, 0.01), 0.0, 1.0)
		draw_rect(Rect2(Vector2(x, powerup_origin.y + size.y + 8.0), Vector2(size.x, 8.0)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(Vector2(x, powerup_origin.y + size.y + 8.0), Vector2(size.x * ratio, 8.0)), manager.colors[kind])
		x += size.x + 24.0


func _draw_mutations() -> void:
	var mutations := get_tree().get_first_node_in_group("mutations")
	if mutations == null or mutations.icons == null or mutations.owned.is_empty():
		return
	var icons: Texture2D = mutations.icons
	var frame := float(icons.get_height())
	var size := Vector2(frame, frame) * mutation_icon_scale
	var x := mutation_margin.x
	var y := self.size.y - mutation_margin.y - size.y
	for id in mutations.owned:
		draw_rect(Rect2(Vector2(x - 6, y - 6), size + Vector2(12, 12)), Color(0.1, 0.0, 0.02, 0.75))
		draw_texture_rect_region(icons, Rect2(Vector2(x, y), size), Rect2(Vector2(float(id) * frame, 0.0), Vector2(frame, frame)))
		x += size.x + 20.0


func _on_credits_changed(total: int) -> void:
	if total > _target_credits:
		_pulse = 1.0
	_target_credits = total


func _on_wave_started(number: int, _total: int) -> void:
	if _director != null and _director.curse != -1:
		_show_banner("OLEADA %d MALDITA" % number, "%s  -  %s" % [_director.curse_title(), _director.CURSE_DESCRIPTIONS[_director.curse]], Color(0.8, 0.25, 1.0))
		return
	_show_banner("OLEADA %d" % number, "", Color(1.0, 0.25, 0.2))


func _on_wave_cleared(number: int) -> void:
	_show_banner("OLEADA %d SUPERADA" % number, "+1 VIDA", Color(1.0, 0.9, 0.75))


func _show_banner(text: String, sub: String, color: Color) -> void:
	if banner_label == null:
		return
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	banner_label.text = text
	banner_label.modulate = Color(color, 0.0)
	banner_label.pivot_offset = banner_label.size * 0.5
	banner_label.scale = Vector2.ONE * 2.2
	if sub_label != null:
		sub_label.text = sub
		sub_label.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.set_ignore_time_scale(false)
	_banner_tween.tween_property(banner_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.parallel().tween_property(banner_label, "modulate:a", 1.0, 0.12)
	if sub_label != null and sub != "":
		_banner_tween.parallel().tween_property(sub_label, "modulate:a", 1.0, 0.3).set_delay(0.2)
	_banner_tween.tween_interval(banner_hold)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.4)
	if sub_label != null:
		_banner_tween.parallel().tween_property(sub_label, "modulate:a", 0.0, 0.4)
