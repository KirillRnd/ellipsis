extends "res://tests/rahn_crossing_input_smoke.gd"

func _reload(scene: RahnCrossing) -> RahnCrossing:
	var progress := root.get_node("Progress") as ProgressState
	scene._store()
	var previous := progress.snapshot(RahnCrossing.SNAPSHOT)
	scene.queue_free()
	await process_frame
	_check(progress.deactivate_slot(false) == OK, "deactivate isolated test slot")
	_check(progress.activate_slot(1) == OK, "reload isolated save file")
	var loaded: RahnCrossing = SCENE.instantiate()
	loaded.set_process(false)
	root.add_child(loaded)
	loaded.set_process(false)
	await process_frame
	loaded.set_process(false)
	_check(loaded.stage == previous.stage and loaded.outcome == previous.outcome, "disk preserves stage and outcome")
	_check(is_equal_approx(loaded.platform_progress, previous.platform_progress), "disk preserves deck position")
	_check(is_equal_approx(loaded.motion_progress, previous.motion_progress), "disk preserves motion fraction")
	_check(loaded._music_snapshot.get("consumed", false) == previous.music.get("consumed", false), "disk preserves consumed music")
	return loaded

func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	# This test is run only by the isolated-profile check runner.
	_check(progress.create_slot(1) == OK, "create isolated slot")
	progress.unlock_map()
	progress.unlock_blueprint()
	var prologue: PrologueFourRooms = load("res://scenes/PrologueFourRooms.tscn").instantiate()
	root.add_child(prologue)
	current_scene = prologue
	await process_frame
	prologue.permanent_resonators = [ResonatorInstance.new(&"first", 0), ResonatorInstance.new(&"second", 0), ResonatorInstance.new(&"third", 0)]
	# chapter_handoff.gd covers selecting the disc on the real map.
	prologue._first_map_phase = &"selection_accepted"
	prologue._first_map_destination = &"rahn_crossing"
	prologue._finish_prologue()
	for frame in range(5): await process_frame
	if current_scene == null or current_scene.scene_file_path != "res://scenes/Chapter.tscn":
		push_error("Prologue did not transfer to Chapter")
		quit(1)
		return
	_check(current_scene.active_id == "bank", "Violet arrival starts on the near bank")
	_check(progress.snapshot(&"player.resonators").equipped.size() == 3, "Violet trio survives chapter handoff")
	# The original standalone crossing is a separate save compatibility fixture.
	if change_scene_to_packed(SCENE) != OK:
		quit(1)
		return
	await scene_changed
	var scene := current_scene as RahnCrossing
	_check(scene.adventure._equipped_resonators.size() == 3, "standalone crossing reads inherited trio")
	scene.set_process(false)
	scene = await _reload(scene)
	current_scene = scene
	_click(scene, &"haul")
	_click(scene, &"deck")
	scene._process(1.4)
	_drain(scene)
	_click(scene, &"haul")
	scene._process(2.0)
	scene = await _reload(scene)
	current_scene = scene
	_check(scene.actors_attached and scene.adventure.item_by_id(&"rahn").get_parent() == scene._deck, "disk restores both actors on moving deck")
	scene._process(2.0)
	_click(scene, &"far_landing")
	scene._process(1.5)
	_drain(scene)
	scene = await _reload(scene)
	current_scene = scene
	_check(ChapterOneJournal.path_totals(progress)[&"other"] == 1, "disk preserves one journal outcome")
	_click(scene, &"road")
	root.get_node("Settings").close_document()
	scene = await _reload(scene)
	current_scene = scene
	await process_frame
	_check(progress.session_location().destination_id == &"violet_arrival", "disk preserves arrival marker")
	root.get_node("Settings").close_document()
	scene.queue_free()
	root.get_node("Audio").stop_music(0.0)
	root.get_node("Audio").stop_all_sfx()
	await create_timer(0.3).timeout
	print("RAHN SAVE / CHAPTER HANDOFF: %d checks; %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
