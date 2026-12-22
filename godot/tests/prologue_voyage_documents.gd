extends "res://tests/prologue_voyage_route.gd"
## --headless --path godot --fixed-fps 30 --script res://tests/prologue_voyage_documents.gd

func _run() -> void:
	progress = root.get_node("Progress")
	progress.persistence_enabled = false
	menu = root.get_node("Settings")
	Presets.prepare(progress, Presets.snapshot("voyage:third"))
	await _start_scene()
	await _confirm_lesson("pry")
	_check(game.adventure._crossbar_available and game._equipped_resonators().size() == 2, "return with Crossbar and two Violets")
	await _pry()
	await _hit("third")
	await _third_fitting()
	await _close()
	if not failures:
		var legacy := Presets.snapshot("voyage:legacy")
		legacy.done.loss = true
		legacy.done.bundle = true
		Presets.prepare(progress, legacy)
		await _start_scene()
		await _check_lament_loop()
		await _fit()
		await _read()
		_check(game.done.has("replace"), "all three inherited Violets replace the training set")
		_check(game.at == "solo" and not menu._document_open and not menu.is_map_unlocked(), "sail before course")
		await _hit("rope")
		await _fire("bow",2,true)
		var saved := progress.snapshot(Presets.KEY)
		_check(saved.at == "solo" and saved.done.has("solo") and not saved.done.has("course"), "save the filled sail")
		await _close()
		Presets.prepare(progress,saved)
		await _start_scene()
		_check(game.talk.snapshot().get("kind") == "map", "resume without another shot")
		await _read()
		var chart := progress.snapshot(Presets.KEY)
		await _close()
		Presets.prepare(progress,chart)
		await _start_scene()
		_check(game._audio.current_music_cue_id() == &"voyage.setting_sail", "the Map still belongs to the deck")
		await _preserve(&"map")
		_check(menu._document_sheet.texture == Presets.Places.Notes.sheet(), "the original studies survive the handover")
		_check(menu._first_map_required and menu._map_target_required, "selection remains mandatory")
		await _click(menu._document_host.map.disc_center(&"violet", menu._document_rendered_rect()))
		_check(game.at == "flight" and not paused, "choosing Violet launches immediately")
		await _close()
	if not failures: await _previous_departures()
	await _finish_audio()
	print("prologue_voyage_documents: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)

func _check_lament_loop() -> void:
	var director: MusicDirector = game._audio.get_node("MusicDirector")
	if not _check(paused and menu._open_document_id == &"blueprint" and director.get_current_cue_id() == &"voyage.loss",
			"the Blueprint keeps the lament"): return
	var first := director._active_player
	first.seek(45.2)
	for frame in 15:
		if director._active_player != first: break
		OS.delay_msec(10)
		await process_frame
	var position := director._active_player.get_playback_position()
	_check(director._active_player != first and position >= 7 and position < 10, "loop in the quiet section while fitting")

func _previous_departures() -> void:
	# Two variants written when players used the Map before the mooring.
	var old := Presets.snapshot("voyage:solo")
	old.at = "duel"
	old.dialogue = {"kind":"map", "index":2}
	Presets.prepare(progress,old)
	await _start_scene()
	_check(game.at == "solo" and not game.talk.active() and not menu._document_open, "early map postponed on old saves")
	await _close()
	old = Presets.snapshot("voyage:solo")
	old.done.course = true
	Presets.prepare(progress,old)
	await _start_scene()
	await _hit("rope")
	await _fire("bow",2,true)
	_check(game.at == "flight" and not menu._document_open, "keep a course chosen in an old save")
	await _close()

func _preserve(id: StringName) -> void:
	for key in [KEY_N, KEY_P, KEY_ESCAPE]:
		await _key(key)
		_check(paused and menu._document_open and menu._open_document_id == id, "mandatory document stays open")

func _third_fitting() -> void:
	if not _check(menu._blueprint_required_instance_ids.size() == 3, "all training devices required"): return
	var context := (root.get_node("SceneUI") as SceneUiRuntime)._context_label
	_check("Астарим" not in context.text and "Astarim" not in context.text, "still training")
	await _preserve(&"blueprint")
	if not _check(menu._blueprint_card_entries.size() == 1, "one device in the tray"): return
	var pins := menu._blueprint_vertex_positions()
	var before := menu.blueprint_vertex_ids()
	await _drop(menu._blueprint_card_entries[0].rect.get_center(), pins[0], 1)
	_check(menu.blueprint_vertex_ids() == before and not menu._blueprint_lesson_complete(), "keep the first instrument")
	_check("свободную" in context.text or "free vertex" in context.text, "explain the rejected drop")
	await _drop(pins[0], pins[1], 3)
	_check(menu.blueprint_vertex_ids() == [before[1], before[0], &""], "swapping remains possible")
	await _fit()
	_check(progress.is_tutorial_completed(&"prologue.voyage.trio"), "queue explained only after fitting the third Violet")
	_check(not paused and game._equipped_resonators().size() == 3, "free slot completes the lesson")

func _drop(start: Vector2, finish: Vector2, choices: int) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = start if down else finish
		event.global_position = event.position
		root.push_input(event, true)
		await process_frame
		if down: _check(menu._blueprint_diagram._targets.size() == choices, "only valid vertices glow")
