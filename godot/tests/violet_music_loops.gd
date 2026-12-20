extends SceneTree
## Run in real time, without --fixed-fps. Only the internal music bus is read.
## Jump to each seam, then let Godot decode and mix the whole overlap.
const Score := preload("res://scripts/chapter/r26/VioletSound.gd")
var music: MusicDirector
var tap := AudioEffectCapture.new()
var checks := 0
var failures := 0


func _initialize() -> void:
	root.get_node("Progress").persistence_enabled = false
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _measure(label: String) -> void:
	var buffer := tap.get_buffer(tap.get_frames_available())
	var peak := 0.0
	var silent := 0
	var longest := 0
	for frame in buffer:
		var amp := maxf(absf(frame.x), absf(frame.y))
		peak = maxf(peak, amp)
		silent = silent + 1 if amp < 0.0001 else 0
		longest = maxi(longest, silent)
	var ms := longest * 1000.0 / AudioServer.get_mix_rate()
	print("%s peak %.1f dB, longest silence %.2f ms" % [label, linear_to_db(peak), ms])
	_check(buffer.size() > 0.5 * AudioServer.get_mix_rate(), label + " capture")
	_check(peak > 0.001 and peak < 1.0, label + " level")
	_check(ms < 20.0, label + " gap")


func _loop(id: StringName) -> void:
	var cue := Score.section(id)
	music.register_runtime_cue(cue)
	_check(cue.loop_start_seconds >= 0.0 and cue.loop_start_seconds + cue.loop_crossfade_seconds < cue.end_position_seconds
		and cue.end_position_seconds <= cue.stream.get_length(), str(id) + " bounds")
	music.play_cue(id, 0)
	var first := music._active_player
	await create_timer(.11).timeout
	_check(absf(first.get_playback_position() - cue.start_position_seconds) < .35, str(id) + " entry")
	first.seek(cue.end_position_seconds - cue.loop_crossfade_seconds - .32)
	await create_timer(.16).timeout
	tap.clear_buffer()
	await create_timer(cue.loop_crossfade_seconds + .45).timeout
	var second := music._active_player
	_check(first != second and not first.playing and second.playing, str(id) + " overlap released")
	_check(absf(second.get_playback_position() - cue.loop_start_seconds - cue.loop_crossfade_seconds - .29) < .24,
		str(id) + " return at %.3f" % second.get_playback_position())
	_measure(str(id))


func _interrupt() -> void:
	# Leave the workshop, change your mind, then trigger and dismiss
	# a dialogue before either of the preceding fades is finished.
	music.play_cue(&"violet.workshop", 0.0)
	await create_timer(.15).timeout
	tap.clear_buffer()
	for id in [&"violet.harbour", &"violet.workshop"]:
		music.play_cue(id)
		await create_timer(.18).timeout
	music.play_motif(&"violet.astarim")
	await create_timer(.16).timeout
	music.end_motif()
	await create_timer(.78).timeout
	_measure("rapid return")
	_check(music._decks.filter(func(p): return p.playing).size() == 1, "no lingering decks")
	# A very short remaining loop must not revive the bed over a long solo.
	var bed := music._active_player
	var cue: MusicCue = music._cue_index[music.get_current_cue_id()]
	bed.seek(cue.end_position_seconds - cue.loop_crossfade_seconds - .75)
	music.play_motif(&"violet.astarim")
	var solo := music._motif
	await create_timer(1.0).timeout
	_check(music._active_player != bed and music._motif == solo and music._active_player.volume_db < -60.0,
		"loop under solo")
	solo.seek(141.55)
	await create_timer(.8).timeout
	_check(music._motif == null and not solo.playing and music._active_player.playing
		and absf(music._active_player.volume_db - cue.volume_db) < .02, "return after solo")
	music.play_cue(&"violet.ferry", 0.0)
	await create_timer(.1).timeout
	music.play_motif(&"violet.rahn")
	await create_timer(.6).timeout
	var rahn := music._motif
	rahn.seek(55.25)
	await create_timer(.45).timeout
	music.play_cue(&"violet.harbour", 1.0)
	await create_timer(.44).timeout
	_check(not rahn.playing, "no battle section even during a second fade")
	await create_timer(.72).timeout
	_check(music._motif == null and music._decks.all(func(p): return not p.playing or p == music._active_player),
		"only the harbour remains")


func _phrase(id: StringName, bed_id: StringName) -> void:
	music.play_cue(bed_id, 0)
	var bed := music._active_player
	await create_timer(.2).timeout
	tap.clear_buffer()
	music.play_motif(id)
	var solo := music._motif
	var cue: MusicCue = music._cue_index[id]
	await create_timer(.6).timeout
	_check(absf(solo.get_playback_position() - cue.start_position_seconds - .6) < .24, str(id) + " entry")
	_measure(str(id) + " in")
	solo.seek(cue.end_position_seconds - .9)
	await create_timer(.16).timeout
	tap.clear_buffer()
	await create_timer(.94).timeout
	_measure(str(id) + " out")
	_check(not solo.playing and bed.playing and bed == music._active_player and music._motif == null, str(id) + " released")


func _run() -> void:
	music = root.get_node("Audio/MusicDirector")
	var bus := AudioServer.get_bus_index("Music")
	tap.buffer_length = 4.0
	var slot := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus, tap)
	for id in Score.PHRASES:
		var cue := Score.section(id)
		_check(cue.start_position_seconds < cue.end_position_seconds and cue.end_position_seconds <= cue.stream.get_length()
			and not cue.loop_enabled, str(id) + " phrase")
		music.register_runtime_cue(cue)
	for id in Score.BEDS:
		await _loop(id)
	for id in Score.PHRASES:
		var bed := &"violet.harbour"
		match id:
			&"violet.rahn": bed = &"violet.ferry"
			&"violet.answer": bed = &"violet.pier"
			&"violet.astarim": bed = &"violet.workshop"
			&"violet.reunion", &"violet.first_blue": bed = &"violet.beacon"
		await _phrase(id, bed)
	await _interrupt()
	music.stop_music(0.0)
	AudioServer.remove_bus_effect(bus, slot)
	await create_timer(.2).timeout
	print("violet_music_loops: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
