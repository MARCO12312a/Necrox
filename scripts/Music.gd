extends Node

@export var menu_track: AudioStream
@export var game_tracks: Array[AudioStream] = []
@export var curse_track: AudioStream
@export var volume_db: float = -9.0
@export var crossfade_time: float = 2.5
@export var muffled_cutoff: float = 700.0
@export var open_cutoff: float = 20000.0
@export var bus_name: StringName = &"Musica"

var _players: Array[AudioStreamPlayer] = []
var _current: int = 0
var _mode: StringName = &""
var _playlist_index: int = -1
var _filter: AudioEffectLowPassFilter = null
var _filter_tween: Tween = null
var _pitch_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_bus()
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = bus_name
		player.volume_db = -80.0
		add_child(player)
		_players.append(player)
	if menu_track is AudioStreamOggVorbis:
		(menu_track as AudioStreamOggVorbis).loop = true
	if curse_track is AudioStreamOggVorbis:
		(curse_track as AudioStreamOggVorbis).loop = true
	for track in game_tracks:
		if track is AudioStreamOggVorbis:
			(track as AudioStreamOggVorbis).loop = false


func _setup_bus() -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, &"Master")
	for i in AudioServer.get_bus_effect_count(index):
		if AudioServer.get_bus_effect(index, i) is AudioEffectLowPassFilter:
			_filter = AudioServer.get_bus_effect(index, i)
	if _filter == null:
		_filter = AudioEffectLowPassFilter.new()
		_filter.cutoff_hz = open_cutoff
		AudioServer.add_bus_effect(index, _filter)


func play_menu() -> void:
	_mode = &"menu"
	set_muffled(false, 0.0)
	set_pitch(1.0, 0.0)
	_crossfade(menu_track, 1.5)


func play_game() -> void:
	_mode = &"game"
	set_muffled(false, 0.0)
	set_pitch(1.0, 0.0)
	_next_game_track()


func set_curse(active: bool) -> void:
	if _mode == &"menu" or _mode == &"":
		return
	if active and curse_track != null:
		_mode = &"curse"
		_crossfade(curse_track, 1.5)
	elif not active and _mode == &"curse":
		_mode = &"game"
		_next_game_track()


func stop(fade: float = 1.5) -> void:
	_mode = &""
	for player in _players:
		_fade(player, -80.0, fade, true)


func set_muffled(on: bool, duration: float = 0.35) -> void:
	if _filter == null:
		return
	if _filter_tween != null and _filter_tween.is_valid():
		_filter_tween.kill()
	var target := muffled_cutoff if on else open_cutoff
	if duration <= 0.0:
		_filter.cutoff_hz = target
		return
	_filter_tween = create_tween()
	_filter_tween.tween_property(_filter, "cutoff_hz", target, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)


func set_pitch(value: float, duration: float = 1.0) -> void:
	if _pitch_tween != null and _pitch_tween.is_valid():
		_pitch_tween.kill()
	if duration <= 0.0:
		for player in _players:
			player.pitch_scale = value
		return
	_pitch_tween = create_tween().set_parallel()
	for player in _players:
		_pitch_tween.tween_property(player, "pitch_scale", value, duration)


func death() -> void:
	set_muffled(true, 1.2)
	set_pitch(0.6, 2.5)
	for player in _players:
		if player.playing:
			_fade(player, volume_db - 10.0, 2.5, false)


func _process(_delta: float) -> void:
	if _mode != &"game":
		return
	var player := _players[_current]
	if not player.playing or player.stream == null:
		_next_game_track()
		return
	var length := player.stream.get_length()
	if length > 0.0 and player.get_playback_position() >= length - crossfade_time:
		_next_game_track()


func _next_game_track() -> void:
	if game_tracks.is_empty():
		return
	var next := (_playlist_index + 1) % game_tracks.size()
	if _playlist_index < 0:
		next = randi() % game_tracks.size()
	_playlist_index = next
	_crossfade(game_tracks[next], crossfade_time)


func _crossfade(stream: AudioStream, duration: float) -> void:
	if stream == null:
		return
	var old := _players[_current]
	if old.playing and old.stream == stream:
		_fade(old, volume_db, duration, false)
		return
	_current = 1 - _current
	var fresh := _players[_current]
	fresh.stream = stream
	fresh.volume_db = -40.0
	fresh.play()
	_fade(fresh, volume_db, duration, false)
	if old.playing:
		_fade(old, -80.0, duration, true)


func _fade(player: AudioStreamPlayer, target: float, duration: float, stop_after: bool) -> void:
	var tween := create_tween()
	tween.tween_property(player, "volume_db", target, maxf(duration, 0.01))
	if stop_after:
		tween.tween_callback(player.stop)
