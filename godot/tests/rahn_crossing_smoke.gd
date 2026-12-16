extends SceneTree

const SCENE := preload("res://scenes/RahnCrossing.tscn")
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)

func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	for path in ["golden", "gray", "other"]:
		progress.restore({})
		var scene: RahnCrossing = SCENE.instantiate()
		root.add_child(scene)
		await process_frame
		scene.set_process(false)
		_drain(scene)
		if path == "golden":
			scene.adventure.apply_resonance_to_item(&"drive", &"ff")
		else:
			scene.adventure.apply_item_interaction(&"clutch" if path == "gray" else &"haul", &"pry" if path == "gray" else &"inspect")
			if path == "other":
				_drain(scene)
				scene.adventure.apply_item_interaction(&"deck", &"inspect")
		_check(scene.route == path, path + " physical object chooses route")
		_drain(scene)
		scene._process(0.7)
		scene._store(false)
		var saved := progress.serialize()
		var expected_stage := scene.stage
		var expected_motion := scene.motion_progress
		scene.queue_free()
		await process_frame
		progress.restore(saved)
		scene = SCENE.instantiate()
		root.add_child(scene)
		await process_frame
		scene.set_process(false)
		_check(scene.stage == expected_stage, path + " restored stage")
		_check(absf(scene.motion_progress - expected_motion) < 0.02, path + " restored motion")
		scene._process(6.0)
		_drain(scene)
		if path == "gray":
			_check(scene.stage == "gray_fixing", "gray waits for material stops")
			scene.adventure.apply_item_interaction(&"stops", &"inspect")
		elif path == "other":
			_check(scene.actors_attached, "both actors attached after boarding")
			scene.adventure.apply_item_interaction(&"haul", &"inspect")
			_drain(scene)
			scene._process(4.0)
			_drain(scene)
			_check(scene.stage == "landed" and scene.outcome.is_empty(), "landing requires disembarkation")
			scene.adventure.apply_item_interaction(&"far_landing", &"inspect")
		_drain(scene)
		scene._process(4.0)
		_drain(scene)
		_check(scene.outcome == path and scene.stage == "resolved", path + " resolved after both cross")
		var totals := ChapterOneJournal.path_totals(progress)
		_check(totals[StringName(path)] == 1, path + " single journal record")
		_check(not ChapterOneJournal.resolve(progress, &"rahn_crossing", StringName(path)), path + " duplicate rejected")
		_check(is_equal_approx(scene.platform_progress, 1.0 if path == "other" else 0.5), path + " final deck location")
		scene.queue_free()
		await process_frame
	print("RAHN FOUNDATION: %d checks; %d failures. Golden uses contact injection here; real wave test is separate." % [checks, failures.size()])
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	await create_timer(0.2).timeout
	quit(0 if failures.is_empty() else 1)

func _drain(scene: RahnCrossing) -> void:
	while scene.adventure.is_playable_dialogue_active():
		scene.adventure.presentation_overlay().advance()
