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
	var death_game := fixture(11, &"prologue.legacy.presentation", {})
	await frames()
	var boss := death_game._astarim_boss
	boss.combat_running = true
	boss.take_damage(boss.max_hit_points)
	check(not is_instance_valid(death_game._legacy_pickup), "pickup absent at death animation start (fixture)")
	await create_timer(0.5).timeout
	check(is_instance_valid(death_game._legacy_pickup) and is_instance_valid(death_game._astarim_boss), "pickup appears during death before final defeated event (fixture)")
	check(boss._body.frame >= 2 and boss._defeat_time_left > 0.0, "midpoint is death animation frame, not final delay (fixture)")
	check(death_game._legacy_pickup.z_index == 0 and boss.z_index == 1 and death_game.player.z_index == 1, "floor below pickup below both actor visuals")
	var pickup_id := death_game._legacy_pickup.get_instance_id()
	await create_timer(1.3).timeout
	check(death_game._legacy_phase == &"loss" and death_game._legacy_pickup.get_instance_id() == pickup_id, "same pickup survives final death transition")
	await dispose(death_game)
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
	check(game._legacy_phase == &"pickup_pending" and not game.violet_legacy_acquired, "old loss end enables pickup without grant")
	check(game.current_room == 11 and is_instance_valid(game._legacy_pickup) and not is_instance_valid(game._astarim_boss), "pending keeps arena without living boss")
	var saved := progress.serialize()
	await dispose(game)
	progress.restore(saved, false)
	game = load("res://scenes/PrologueFourRooms.tscn").instantiate() as PrologueFourRooms
	game.perform_scene_transition = false
	root.add_child(game)
	await frames()
	check(game._legacy_phase == &"pickup_pending" and not game.violet_legacy_acquired and is_instance_valid(game._legacy_pickup), "pending reload recreates one pickup without grant")
	game.player.global_position = game._legacy_death_position
	game._legacy_pickup_armed = false
	game._update_legacy_pickup()
	check(not game.violet_legacy_acquired, "overlap at enable must leave and reenter")
	game.player.global_position += Vector2(100,0)
	game._update_legacy_pickup()
	game.player.global_position = game._legacy_death_position
	game._update_legacy_pickup()
	await frames()
	check(game._legacy_phase == &"received" and game.violet_legacy_acquired and not is_instance_valid(game._legacy_pickup), "physical entry grants and removes pickup")
	check(progress.snapshot(&"player.resonators")["equipped"].size() == 3, "exact three Violet instances")
	saved = progress.serialize()
	await dispose(game)
	progress.restore(saved, false)
	game = load("res://scenes/PrologueFourRooms.tscn").instantiate() as PrologueFourRooms
	game.perform_scene_transition = false
	root.add_child(game)
	await frames()
	check(game._legacy_phase == &"received" and not is_instance_valid(game._legacy_pickup) and progress.snapshot(&"player.resonators")["equipped"].size() == 3, "collected reload never respawns or grants again")
	await dispose(game)
	game = fixture(11, &"prologue.legacy.presentation", {"story_revision":6,"phase":"pickup_pending","death_position":[370,280],"player_position":[370,280],"pickup_armed":false})
	await frames()
	check(game._legacy_death_position == Vector2(370,280) and game._legacy_pickup.global_position == Vector2(370,280), "pending restores actual saved death location")
	check(game.player.global_position == Vector2(370,280), "pending restores saved player position for overlap guard")
	check(not game.violet_legacy_acquired and not game._legacy_pickup_armed, "loading while overlapping cannot collect automatically")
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
