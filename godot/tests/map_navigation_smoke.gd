extends SceneTree

const MAIN_SCENE := preload("res://main.tscn")
var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	check(root.get_node_or_null("Settings") is SettingsMenu, "Settings autoload loads with map navigation support")
	var progress := root.get_node("Progress") as ProgressState
	var saved := progress.serialize()
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	var map := MapDocument.new()
	var locked := map.destination_state(&"old_sluice", progress)
	check(not locked["unlocked"], "Old Sluice destination starts locked")
	progress.set_story_flag(&"prologue.astarim_dead")
	var available := map.available_destinations(progress)
	check(available.size() == 1 and available[0]["id"] == &"old_sluice", "map exposes only the existing 6.3 destination")
	check(available[0]["entry_point"] == &"old_sluice_room_01_red_route" and available[0]["target_scene"] == "res://main.tscn", "destination carries scene and entry point")
	check(available[0]["has_unfinished_content"] and not available[0]["completed"], "open unfinished content is explicit")
	var map_rect := Rect2(8, 8, 1264, 704)
	var blue_center := map.disc_center(&"blue", map_rect)
	check(map.destination_at_point(blue_center, map_rect, progress) == &"old_sluice", "alpha-hit Blue disc selects Old Sluice")
	check(map.destination_at_point(map.disc_center(&"red", map_rect), map_rect, progress).is_empty(), "non-destination discs remain non-navigable")
	progress.set_story_flag(&"old_sluice.completed")
	var completed := map.destination_state(&"old_sluice", progress)
	check(completed["completed"] and not completed["has_unfinished_content"], "completed destination remains available without dominating as unfinished")
	progress.set_session_location(&"old_sluice", &"old_sluice_room_05_two_resonators", &"5.5")

	var session = MAIN_SCENE.instantiate()
	root.add_child(session)
	await process_frame
	var main = session.active_content
	check(main._encounter_index == 4, "GameSession restores the saved Old Sluice checkpoint")
	main.resonance_field.fire_external(0, Vector2(500, 300), &"temporary-map-wave", 0.0, &"player")
	session._on_map_destination_selected(&"old_sluice", map.destination(&"old_sluice"))
	await process_frame
	main = session.active_content
	check(main._encounter_index == 0, "confirmed map selection enters Old Sluice room 5.1")
	check(main.resonance_field.runtime_snapshot().get("waves", []).is_empty(), "map travel resets temporary Resonator waves")
	check(progress.progress_value(&"map.last_destination", &"") == &"old_sluice", "last stable destination ID persists")

	(root.get_node("Audio") as AudioRuntime).stop_music(0.0)
	(root.get_node("Audio") as AudioRuntime).stop_all_sfx()
	# The audio thread releases stopped playbacks on its next mixing cycle.
	await create_timer(0.1).timeout
	session.queue_free()
	progress.restore(saved, false)
	progress.persistence_enabled = true
	for _frame in range(8):
		await process_frame
	if failures.is_empty():
		print("map_navigation_smoke: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
