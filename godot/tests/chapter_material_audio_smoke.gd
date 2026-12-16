extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/chapter_material_audio_smoke.gd
const Chapter := preload("res://scenes/Chapter.tscn")
const Prologue := preload("res://scenes/PrologueFourRooms.tscn")
const Sound := preload("res://scripts/chapter/ChapterSound.gd")
const Materials := preload("res://scripts/audio/MaterialAudio.gd")
const Trial := preload("res://scripts/chapter/ChapterTrial.gd")
const TrialInput := preload("res://tests/chapter_trial_input.gd")
var checks := 0
var failures := 0
var audio: AudioRuntime


func _initialize() -> void:
	root.get_node("Progress").persistence_enabled = false
	audio = root.get_node("Audio")
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1


func _samples() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json"))
	for item in data.inventory:
		_check(Materials.CUTS.has(Sound.ITEMS.get(item, "")), "No material for " + item)
	for point in Sound.HAND:
		var room: Dictionary = data.rooms[point.get_slice(".", 0)]
		_check(room.items.any(func(x): return x.id == point and x.has("do"))
			and Materials.CUTS.has(Sound.HAND[point]), "Unknown hand action " + point)
	for key in Materials.CUTS:
		var event := audio._materials.event(key)
		var layer: SoundLayer = event.layers[0]
		var clip := layer.stream as AudioStreamWAV
		_check(clip != null and clip.stereo and clip.get_length() > .06, "Decoded " + key)
		_check(layer.bus == (&"SFX_Waves" if key in Materials.PULSES else &"SFX_Player")
			and AudioServer.get_bus_index(layer.bus) >= 0, "Routed " + key)
		var samples := clip.data
		_check(samples.decode_s32(0) == 0 and samples.decode_s32(samples.size()-4) == 0, "Edges " + key)
		var peak := 0
		for i in range(0, samples.size(), 2):
			peak = maxi(peak, absi(samples.decode_s16(i)))
		var db := linear_to_db(peak / 32768.0) + layer.volume_db
		_check(db > -40.0 and db < -1.0, "Peak %.2f dB for %s" % [db, key])
		_check(audio._materials.event(key) == event, "Reused " + key)


func _prologue() -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.reset_for_new_game(false)
	progress.set_progress_value(&"prologue.room", PrologueFourRooms.ROOM_ADVENTURE_CYAN)
	progress.set_progress_value(&"prologue.layout_version", PrologueFourRooms.PROLOGUE_LAYOUT_VERSION)
	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids":["prologue-cyan-babylon","",""], "edge_item_ids":["","",""]})
	var scene := Prologue.instantiate() as PrologueFourRooms
	scene.perform_scene_transition = false
	root.add_child(scene)
	for i in 4: await process_frame
	for i in 48:
		if not scene.adventure.is_playable_dialogue_active(): break
		scene.adventure.presentation_overlay().advance()
		await process_frame
	var field := scene.adventure.resonance_field()
	var target := scene.adventure.item_by_id(&"cyan_target")
	_check(target != null and not scene.adventure.is_playable_dialogue_active(), "First lesson ready")
	# Mixer cooldowns run in real time even when the game clock is accelerated.
	OS.delay_msec(130)
	var before := audio._next_play_id
	_check(not field.fire_volley() and audio._next_play_id == before, "Empty field remains silent")
	var origin := target.center_position() - Vector2(114, 0)
	scene.adventure.place_selected_resonator(origin)
	_check(audio._next_play_id == before + 1 and audio._active_plays[before].event_id == &"resonator.place.player",
		"Exactly one instrument sound on the first lesson")
	var old_receiver: int = audio._last_played_at[&"material.receiver"]
	scene.adventure._advance_volley_input(true)
	_check(audio._next_play_id == before + 2 and audio._active_plays[before+1].event_id == &"wave.launch.purple",
		"One launch from the first lesson")
	scene.adventure._advance_volley_input(false)
	for i in 28:
		if target.state == &"activated": break
		await process_frame
	_check(target.state == &"activated" and audio._last_played_at[&"material.receiver"] > old_receiver,
		"Prologue target and chapter receiver respond to the same contact")
	scene.queue_free()
	await process_frame


func _run() -> void:
	var sound := Sound.new()
	root.add_child(sound)
	_samples()
	var host = Chapter.instantiate()
	host.qa_room = "zoom-01"
	host.qa_interactive = true
	root.add_child(host)
	await process_frame
	var track := audio.current_music_cue_id()
	_check(not audio._last_played_at.has(&"material.pin"), "No sound on room entry")
	host.act("zoom-01.01", "take")
	_check(audio._last_played_at.has(&"material.pin"), "Copper pin")
	host.act("zoom-01.02", "do")
	_check(audio._last_played_at.has(&"material.wood"), "Wooden reel")
	for step in 16:
		if not host.speech.visible: break
		host.speech.advance()
		await process_frame
	_check(not host.speech.visible, "Bench conversation finished before firing")
	host.act("zoom-01.03", "use", "Шплинт из мягкой меди")
	_check(audio._last_played_at.has(&"material.blocked") and not host.model.did("fixed"), "Blocked slider")
	_check(audio.current_music_cue_id() == track, "Music continues across interactions")
	var before := audio._next_play_id
	host.place(Vector2(247, 230))
	_check(audio._next_play_id == before + 1, "One placement sound at the bench")
	host.waves.restore(host.model.room(), host.model.s, host.canvas.frame_rect)
	_check(audio._next_play_id == before + 1, "Restoring the queue is silent")
	host.tool("fire")
	_check(audio._next_play_id == before + 2, "One launch sound at the bench")
	for i in 45: await process_frame
	_check(host.model.did("glass"), "Glass release: " + host.note)
	_check(audio._last_played_at.has(&"material.receiver"), "Single receiver")
	_check(not audio._last_played_at.has(&"wave.launch.blue"), "No launch sound on impact")
	host.queue_free()
	await process_frame
	host = Chapter.instantiate()
	host.qa_room = "ferry"
	host.qa_interactive = true
	root.add_child(host)
	await process_frame
	var contacts: Array[String] = []
	host.waves.receiver_touched.connect(func(id, kind): contacts.append(id + "/" + kind))
	host.place(Vector2(595, 588))
	host.tool("fire")
	for i in 45: await process_frame
	_check(contacts == ["ferry.02/partial"] and audio._last_played_at.has(&"material.partial")
		and host.model.s.results.is_empty(), "Partial response without a story decision")
	host.place(Vector2(739, 588))
	host.tool("fire")
	for i in 45: await process_frame
	_check(contacts == ["ferry.02/partial", "ferry.02/pair"]
		and audio._last_played_at.has(&"material.pair"), "Pair on the second volley")
	host.queue_free()
	await process_frame
	_check(audio._get_active_play_ids(Materials.CONTACT).is_empty()
		and audio._get_active_play_ids(Materials.RECEIVER).is_empty(), "No material tails after unload")
	for room in ["sea", "sluice", "race"]:
		var trial := Trial.new()
		root.add_child(trial)
		var events: Array[String] = []
		trial.sound.connect(sound.cue)
		trial.sound.connect(func(key): events.append(key))
		trial.begin(room, TrialInput.DEFAULT.duplicate(true))
		await process_frame
		var driver := TrialInput.Driver.new(trial)
		var won := await driver.play()
		_check(won, "Completed " + room)
		match room:
			"sea": _check(events.count("receiver") == 1 and "cloth" in events, "Buoy and open water")
			"sluice": _check(events.count("latch") == 3, "Three sluice gates")
			"race": _check(events.count("receiver") == 2 and "pin" in events, "Two signal markers")
		driver.release()
		trial.queue_free()
		await process_frame
	await _prologue()
	sound.stop_all()
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for i in 20:
		OS.delay_msec(10)
		await process_frame
	print("chapter_material_audio_smoke: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
