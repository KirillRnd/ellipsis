extends SceneTree

var failed := false
func check(value: bool, label: String) -> void:
	if not value:
		failed = true
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	check(progress.create_slot(1) == OK, "isolated announcement fixture slot")
	progress.set_story_flag(&"prologue.completed")
	progress.set_story_flag(&"prologue.announcement_reached")
	progress.set_story_flag(&"prologue.violet_legacy_acquired")
	progress.set_session_location(&"prologue_end", &"announcement", &"prologue_end")
	progress.set_progress_value(&"prologue.layout_version", PrologueFourRooms.PROLOGUE_LAYOUT_VERSION)
	progress.set_progress_value(&"prologue.room", 13)
	progress.set_snapshot(&"prologue.first_map.presentation", {"phase":"complete","destination_id":"rahn_crossing"})
	progress.commit_scene()
	change_scene_to_file("res://scenes/MainMenu.tscn")
	for i in range(6): await process_frame
	current_scene._select_slot(1)
	for i in range(12): await process_frame
	check(current_scene is PrologueFourRooms, "ordinary menu Continue stays in prologue")
	if current_scene is PrologueFourRooms:
		var game := current_scene as PrologueFourRooms
		check(game.completed and is_instance_valid(game._ending_layer), "announcement restored immediately")
		check(not game._scene_dialogue_overlay.is_active() and not (root.get_node("Settings") as SettingsMenu)._document_open, "no replayed map/dialogue")
		check(progress.snapshot(&"player.resonators")["equipped"].size() == 3, "exact retained three Violet instances")
	current_scene.queue_free()
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	audio.queue_free()
	for i in range(12): await process_frame
	print("prologue_announcement_resume_smoke: ", "FAIL" if failed else "PASS", " (save fixture)")
	quit(1 if failed else 0)
