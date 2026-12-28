extends SceneTree

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	var saved_progress := progress.serialize()
	var visits := []
	var story := {&"chapter1.r26": {"world": {"facts": visits}}}
	var previous := ProgressState._story_percent(13, {&"prologue.voyage":{}})
	for mark in ["visited:ferry","visited:shore","visited:vh","visited:d02/entry","visited:beacon",
			"visited:camp","visited:town","visited:hub","step:S2.2/J1","cross:E","cross:W","cross:N",
			"flag:ready","fight:o","result:S1.3","visited:d09/entry","clear:d09/B1"]:
		visits.append(mark)
		var percent := ProgressState._story_percent(17, story)
		_expect(percent>previous and percent<100, "продвижение по сюжету "+mark)
		previous=percent
		if mark=="visited:beacon": _expect(percent==42, "впереди ещё два диска")
	_expect(ProgressState._story_percent(22,story)==100, "до титров")
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	_expect(not progress.is_blueprint_unlocked(), "new progression starts without Blueprint access")
	_expect(not progress.is_map_unlocked(), "new progression starts without Astyrim map access")

	progress.unlock_blueprint()
	progress.mark_tutorial_completed(&"prologue.yellow_arena")
	progress.set_story_flag(&"prologue.met_astyrim")
	progress.set_progress_value(&"prologue.room", 9)
	progress.set_snapshot(&"prologue.world", {"story_items": {"training_cyan": true}})
	progress.set_session_location(&"old_sluice", &"old_sluice_room_05_two_resonators", &"5.5")
	var snapshot := progress.serialize()
	progress.reset_for_new_game(false)
	progress.restore(snapshot, false)

	_expect(progress.is_blueprint_unlocked(), "Blueprint access survives progression serialization")
	_expect(not progress.is_map_unlocked(), "locked map remains locked after progression serialization")
	_expect(progress.is_tutorial_completed(&"prologue.yellow_arena"), "tutorial completion survives progression serialization")
	_expect(progress.story_flag(&"prologue.met_astyrim"), "story flags survive progression serialization")
	_expect(int(progress.progress_value(&"prologue.room", -1)) == 9, "room progression survives serialization")
	_expect(bool(progress.snapshot(&"prologue.world").get("story_items", {}).get("training_cyan", false)), "world snapshots survive serialization")
	var location := progress.session_location()
	_expect(location["destination_id"] == &"old_sluice" and location["entry_point"] == &"old_sluice_room_05_two_resonators" and location["scene_id"] == &"5.5", "session destination and checkpoint survive serialization")
	var temp_save := "user://progress_state_smoke.cfg"
	progress.persistence_enabled = true
	_expect(progress.save_to_disk(temp_save) == OK, "progression writes a dedicated save file")
	progress.reset_for_new_game(false)
	_expect(progress.load_from_disk(temp_save) == OK and int(progress.progress_value(&"prologue.room", -1)) == 9 and progress.session_location()["scene_id"] == &"5.5", "progression and session checkpoint restore from the dedicated save file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_save))

	var saved_directory := progress.save_directory
	var saved_active_slot := progress.active_slot
	var slot_test_directory := "user://progress_slot_smoke"
	progress.save_directory = slot_test_directory
	progress.active_slot = 0
	progress.reset_for_new_game(false)
	_expect(progress.create_slot(2) == OK, "a new game can be created in a selected profile")
	progress.set_progress_value(&"prologue.room", 7)
	progress.set_completion_units(11)
	var timed_state := progress.serialize()
	timed_state["play_time_seconds"] = 3661.0
	progress.restore(timed_state, false)
	var before_commit := ConfigFile.new()
	_expect(before_commit.load(progress.slot_save_path(2)) == OK and int(before_commit.get_value("save", "progress_values", {}).get(&"prologue.room", -1)) != 7, "scene changes stay in memory until a scene boundary")
	_expect(progress.commit_scene() == OK, "scene completion commits the active profile")
	progress.set_story_flag(&"save.backup_probe")
	_expect(progress.commit_scene() == OK and FileAccess.file_exists(ProjectSettings.globalize_path(progress.slot_save_path(2)) + ".bak"), "repeated scene saves keep one previous backup")
	var metadata := progress.slot_metadata(2)
	_expect(bool(metadata["exists"]) and int(metadata["completion_percent"]) == 50, "profile metadata exposes the rounded completion percentage")
	_expect(ProgressState.format_play_time(float(metadata["play_time_seconds"])) == "01:01:01", "profile metadata exposes formatted play time")
	progress.deactivate_slot(false)
	_expect(progress.activate_slot(2) == OK and int(progress.progress_value(&"prologue.room", -1)) == 7, "a selected profile restores its own progression")
	_expect(progress.delete_slot(2) == OK and not bool(progress.slot_metadata(2)["exists"]), "a profile can be deleted independently")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_test_directory))
	progress.save_directory = saved_directory
	progress.active_slot = saved_active_slot

	progress.restore(saved_progress, false)
	progress.persistence_enabled = true
	if _failures.is_empty():
		print("progress_state_smoke: PASS")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
