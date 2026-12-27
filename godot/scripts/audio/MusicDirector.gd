class_name MusicDirector
extends Node

# A bed, a solo and their outgoing tails. Extra decks are only needed when
# changing rooms again before the previous transition has completed.
const MAX_DECKS := 6
const RELEASE := 0.52

@export var catalog: MusicCatalog

var _cue_index := {}
var _track_a: AudioStreamPlayer
var _track_b: AudioStreamPlayer
var _tracks_connected := false
var _active_player: AudioStreamPlayer
var _motif: AudioStreamPlayer
var _current_cue_id: StringName
var _decks: Array[AudioStreamPlayer] = []
var _fades: Dictionary[AudioStreamPlayer, Tween] = {}
var _ends: Dictionary[AudioStreamPlayer, float] = {}
var _motif_id: StringName
var _repeat_motif := false


func _ready() -> void:
	_ensure_tracks()
	rebuild_catalog()


func _exit_tree() -> void:
	stop_music(0.0)
	_cue_index.clear()
	catalog = null


func rebuild_catalog() -> void:
	_cue_index = catalog.build_index() if catalog != null else {}


func has_cue(cue_id: StringName) -> bool:
	return _cue_index.has(cue_id)


func play_cue(cue_id: StringName, fade_override: float = -1.0) -> bool:
	if _cue_index.is_empty() and catalog != null:
		rebuild_catalog()
	var cue: MusicCue = _cue_index.get(cue_id)
	if cue == null or cue.stream == null or not _ensure_tracks():
		return false
	if (
		_current_cue_id == cue_id
		and is_instance_valid(_active_player)
		and _active_player.playing
		and not cue.restart_if_playing
	):
		return true

	var fade := cue.fade_seconds if fade_override < 0.0 else fade_override
	_motif = null
	_motif_id = &""
	_current_cue_id = cue_id
	_active_player = _start(cue, _get_start_position(cue))
	_mix_to(_active_player, cue.volume_db, fade)
	return true


## Phrases run on their own playhead. The bed stays on its clock, even
## through a loop boundary underneath the phrase.
func play_motif(cue_id: StringName, seconds := -1.0, repeat := false) -> void:
	var cue: MusicCue = _cue_index.get(cue_id)
	if cue == null or cue.stream == null or _active_player == null or _motif_id == cue_id:
		return
	var start := _get_start_position(cue)
	var end := start + seconds if seconds > 0 else cue.end_position_seconds
	if end <= start: return
	_motif_id = cue_id
	_repeat_motif = repeat and seconds < 0 and end - start > 2.0 * RELEASE
	_motif = _start(cue, start)
	_ends[_motif] = end
	_mix_to(_motif, cue.volume_db, cue.fade_seconds)


func end_motif(only: StringName = &"") -> void:
	if _motif == null or (only != &"" and only != _motif_id): return
	var remaining := _ends[_motif] - _motif.get_playback_position()
	_motif = null
	_motif_id = &""
	var bed: MusicCue = _cue_index[_current_cue_id]
	_mix_to(_active_player, bed.volume_db, clampf(remaining, 0.0, RELEASE))


func _process(_delta: float) -> void:
	if _active_player == null: return
	if _motif != null and _motif.get_playback_position() >= _ends[_motif] - RELEASE:
		if _repeat_motif:
			# One conversation owns its own loop. The room keeps its clock
			# even across a long pause on the question list.
			var solo: MusicCue = _cue_index[_motif_id]
			var tail := clampf(_ends[_motif] - _motif.get_playback_position(),0.0,RELEASE)
			_motif = _start(solo, _get_start_position(solo) + RELEASE - tail)
			_mix_to(_motif,solo.volume_db,tail)
		else:
			end_motif()
	var cue: MusicCue = _cue_index.get(_current_cue_id)
	if cue == null or cue.end_position_seconds <= 0.0: return
	var left := cue.end_position_seconds - _active_player.get_playback_position()
	if left > cue.loop_crossfade_seconds: return
	if not cue.loop_enabled:
		stop_music(maxf(0.0, left))
		return
	# Compensate for the portion of the overlap already played between
	# frames. Starting at the loop point every time would shift the beat.
	var position := _loop_start(cue) + cue.loop_crossfade_seconds - left
	var previous := _active_player
	_active_player = _start(cue, position)
	if _motif == null:
		_mix_to(_active_player, cue.volume_db, maxf(0.0, left))
	else:
		_fade(previous, 0.0, maxf(0.0, left), true)


func _loop_start(cue: MusicCue) -> float:
	return cue.loop_start_seconds if cue.loop_start_seconds >= 0.0 else _get_start_position(cue)


func _free_deck() -> AudioStreamPlayer:
	var quietest: AudioStreamPlayer
	for player in _decks:
		if player == _active_player or player == _motif: continue
		if not player.playing or player.volume_linear < .0001: return player
		if quietest == null or player.volume_linear < quietest.volume_linear:
			quietest = player
	if _decks.size() >= MAX_DECKS: return quietest
	var player := AudioStreamPlayer.new()
	add_child(player)
	_connect_deck(player)
	return player


func _start(cue: MusicCue, position: float) -> AudioStreamPlayer:
	var player := _free_deck()
	_stop_player(player)
	if cue.end_position_seconds > 0.0:
		_ends[player] = cue.end_position_seconds
	player.stream = cue.stream
	player.bus = cue.bus
	player.volume_linear = 0.0
	player.play(position)
	return player


func _mix_to(target: AudioStreamPlayer, db: float, seconds: float) -> void:
	for player in _decks:
		if player == target:
			_fade(player, db_to_linear(db), seconds, false)
		elif player.playing:
			_fade(player, 0.0, seconds, player != _active_player)


func _fade(player: AudioStreamPlayer, gain: float, seconds: float, release: bool) -> void:
	_cancel_fade(player)
	# Another room change can interrupt an outgoing fade. Never extend
	# that tail past its cut, e.g. into the drums at 00:56 in Crimson Steppe.
	if release and _ends.has(player):
		seconds = minf(seconds, _ends[player] - player.get_playback_position())
	var initial := player.volume_linear
	if seconds <= 0.0 or is_equal_approx(initial, gain):
		player.volume_linear = gain
		if release: _stop_player(player)
		return
	# Interpolate power, not dB. At the midpoint two equally loud
	# tracks contribute -3 dB each. A new transition uses the live gains.
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fades[player] = tween
	tween.tween_method(func(power: float): player.volume_linear = sqrt(maxf(0.0, power)),
		initial * initial, gain * gain, seconds)
	tween.tween_callback(func():
		_fades.erase(player)
		if release: _stop_player(player)
	)


func _cancel_fade(player: AudioStreamPlayer) -> void:
	if _fades.has(player):
		_fades[player].kill()
		_fades.erase(player)


func set_state(state: StringName) -> bool:
	if not is_instance_valid(_active_player) or _active_player.stream == null:
		return false
	if not _active_player.stream is AudioStreamInteractive:
		return false
	if not _active_player.playing:
		_active_player.play()
	var playback := _active_player.get_stream_playback() as AudioStreamPlaybackInteractive
	if playback == null:
		return false
	playback.switch_to_clip_by_name(state)
	return true


func stop_music(fade_seconds: float = 0.5) -> void:
	if not _ensure_tracks():
		return
	_motif = null
	_motif_id = &""
	_active_player = null
	_current_cue_id = &""
	for player in _decks:
		if player.playing and fade_seconds > 0.0:
			_fade(player, 0.0, fade_seconds, true)
		else:
			_stop_player(player)


func get_current_cue_id() -> StringName:
	return _current_cue_id


func register_runtime_cue(cue: MusicCue) -> void:
	_cue_index[cue.cue_id] = cue


func playback_snapshot() -> Dictionary:
	if not is_instance_valid(_active_player) or _active_player.stream == null:
		return {}
	return {"cue": String(_current_cue_id), "cursor_seconds": _active_player.get_playback_position(),
		"consumed": not _active_player.has_stream_playback()}


func restore_playback(snapshot: Dictionary, fade_seconds: float = 0.4) -> bool:
	var cue_id := StringName(snapshot.get("cue", ""))
	if bool(snapshot.get("consumed", false)):
		stop_music(0.0)
		return true
	if not play_cue(cue_id, fade_seconds):
		return false
	_active_player.seek(maxf(0.0, float(snapshot.get("cursor_seconds", 0.0))))
	return true


func _ensure_tracks() -> bool:
	if not is_instance_valid(_track_a):
		_track_a = get_node_or_null("TrackA") as AudioStreamPlayer
	if not is_instance_valid(_track_b):
		_track_b = get_node_or_null("TrackB") as AudioStreamPlayer
	if _track_a == null or _track_b == null:
		return false
	if not _tracks_connected:
		_connect_deck(_track_a)
		_connect_deck(_track_b)
		_tracks_connected = true
	return true


func _connect_deck(player: AudioStreamPlayer) -> void:
	_decks.append(player)
	player.finished.connect(_on_track_finished.bind(player))


func _get_start_position(cue: MusicCue) -> float:
	var stream_length := cue.stream.get_length()
	if stream_length <= 0.0:
		return maxf(0.0, cue.start_position_seconds)
	return clampf(cue.start_position_seconds, 0.0, maxf(0.0, stream_length - 0.01))


func _on_track_finished(player: AudioStreamPlayer) -> void:
	if player == _motif:
		end_motif()
		return
	if player != _active_player: return
	var cue: MusicCue = _cue_index.get(_current_cue_id)
	if cue != null and cue.loop_enabled and cue.stream != null:
		player.play(_loop_start(cue))


func _stop_player(player: AudioStreamPlayer) -> void:
	if not is_instance_valid(player): return
	_cancel_fade(player)
	_ends.erase(player)
	player.stop()
	player.stream = null
