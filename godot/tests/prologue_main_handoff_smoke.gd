extends SceneTree

const MAIN_SCENE := preload("res://main.tscn")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	var saved_progress := progress.serialize()
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	progress.set_story_flag(&"prologue.completed")
	progress.set_snapshot(&"player.resonators", {"equipped": [
		{"instance_id": &"player-violet-tyrian", "color_index": 0, "visual_variant_id": &"tyrian"},
		{"instance_id": &"player-violet-lissajous", "color_index": 0, "visual_variant_id": &"lissajous"},
		{"instance_id": &"player-violet-third", "color_index": 0, "visual_variant_id": &"violet-sibling-3"},
	]})
	var session = MAIN_SCENE.instantiate()
	root.add_child(session)
	await process_frame
	var main = session.active_content
	main._load_encounter(0, true)
	await process_frame

	_expect(main._equipped_resonators.size() == 3, "main game restores the permanent Violet trio")
	_expect(main._equipped_resonators[0].resonator_instance_id == &"player-violet-tyrian", "physical Violet instance IDs survive the handoff")
	_expect(main._resonator_limit == 3 and main._resonator_available, "post-prologue Old Sluice starts with the full Resonator baseline")
	_expect(main._crossbar_available and main.player.crossbar_enabled and main.player.dash_enabled, "post-prologue Old Sluice retains all learned abilities")
	_expect(not main._tutorial_overlay.is_active(), "old Blue-disc tutorial cards do not repeat after the prologue")

	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	audio.queue_free()
	session.queue_free()
	progress.restore(saved_progress, false)
	progress.persistence_enabled = true
	for _frame in range(12):
		await process_frame
	if _failures.is_empty():
		print("prologue_main_handoff_smoke: PASS")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
