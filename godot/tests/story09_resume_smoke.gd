extends SceneTree

var failed := false
var progress: ProgressState
var settings: SettingsMenu

func check(value: bool, label: String) -> void:
	if not value:
		failed = true
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func frames() -> void:
	for i in range(6): await process_frame

func fixture(room: int, key: StringName, snapshot: Dictionary) -> PrologueFourRooms:
	progress.reset_for_new_game(false)
	progress.set_progress_value(&"prologue.layout_version", PrologueFourRooms.PROLOGUE_LAYOUT_VERSION)
	progress.set_progress_value(&"prologue.room", room)
	progress.set_snapshot(key, snapshot)
	if room >= 12: progress.set_story_flag(&"prologue.astarim_dead")
	if room == 13: progress.set_story_flag(&"prologue.violet_legacy_acquired")
	var game := load("res://scenes/PrologueFourRooms.tscn").instantiate() as PrologueFourRooms
	game.perform_scene_transition = false
	root.add_child(game)
	return game

func dispose(game: PrologueFourRooms) -> void:
	if settings._document_open: settings.close_document()
	game.queue_free()
	await frames()

func run() -> void:
	progress = root.get_node("Progress") as ProgressState
	settings = root.get_node("Settings") as SettingsMenu
	progress.persistence_enabled = false
	var game := fixture(10, &"prologue.order_lesson", {"phase":"reaction","reaction_index":2})
	await frames()
	check(game.adventure.presentation_overlay()._messages[0]["id"] == PrologueFourRoomCatalog.message_id("prologue.order.completion", 3), "old order index resumes accepted mapped line")
	await dispose(game)
	game = fixture(10, &"prologue.order_lesson", {"phase":"reaction","reaction_index":6})
	await frames()
	check(game.current_room == 11 and String(progress.snapshot(&"prologue.order_lesson")["phase"]) == "complete", "old end completes callback once without replay")
	await dispose(game)
	game = fixture(12, &"prologue.legacy.presentation", {"phase":"loss","dialogue_message_index":2})
	await frames()
	check(game._legacy_phase == &"received" and game.violet_legacy_acquired, "old loss end grants through existing callback")
	check(game.permanent_resonators.size() == 3 and progress.snapshot(&"player.resonators")["equipped"].size() == 3, "exact three Violet instances")
	var saved := progress.serialize()
	await dispose(game)
	progress.restore(saved, false)
	game = load("res://scenes/PrologueFourRooms.tscn").instantiate() as PrologueFourRooms
	game.perform_scene_transition = false
	root.add_child(game)
	await frames()
	check(game._legacy_phase == &"received" and progress.snapshot(&"player.resonators")["equipped"].size() == 3, "received reload never grants again")
	await dispose(game)
	game = fixture(13, &"prologue.first_map.presentation", {"phase":"entry","dialogue_message_index":3})
	await frames()
	check(game._first_map_phase == &"map_open" and settings._document_open, "old map end opens controls without replay")
	await dispose(game)
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	audio.queue_free()
	for i in range(12): await process_frame
	print("story09_resume_smoke: ", "FAIL" if failed else "PASS", " (migration fixtures, not gameplay completion)")
	quit(1 if failed else 0)
