extends SceneTree

var failed := false

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	progress.set_progress_value(&"prologue.layout_version", PrologueFourRooms.PROLOGUE_LAYOUT_VERSION)
	progress.set_progress_value(&"prologue.room", 9)
	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids":["prologue-cyan-babylon","prologue-green-celtic","prologue-yellow-helios"]})
	var game := load("res://scenes/PrologueFourRooms.tscn").instantiate() as PrologueFourRooms
	game.perform_scene_transition = false
	root.add_child(game)
	for i in range(6): await process_frame
	game._place_selected(Vector2(440,390),0.0)
	game._place_selected(Vector2(600,390),0.0)
	game._place_selected(Vector2(780,410),0.0) # East, away from the central target.
	game._place_selected(Vector2(440,390),0.0)
	game._arena_short_launches = 1
	game._arena_resonances[&"zg"] = true
	for state in game._enemy_source_states:
		state["node"].take_damage(999) # Isolated predicate fixture, not gameplay evidence.
	game._evaluate_arena_completion()
	check(not game._arena_exit_open, "cascade is still required")
	game._arena_cascade_steps = 1
	game._evaluate_arena_completion()
	check(game._arena_exit_open, "all remaining conditions open gate with Yellow aimed away")
	for fragment in PrologueFourRoomCatalog.trio_order_story()["trio"]["remaining_context"]["fragments"]:
		check(fragment["key"] != "direction", "remaining tasks omit Yellow aiming")
	game.queue_free()
	await process_frame
	# Frame count alone can finish before the headless audio mixer releases playback.
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	await create_timer(0.5).timeout
	print("trio_no_aim_smoke: ", "FAIL" if failed else "PASS", " (predicate fixture)")
	quit(1 if failed else 0)
