extends SceneTree

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	var saved_progress := progress.serialize()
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
