extends "res://tests/rahn_crossing_input_smoke.gd"

func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	progress.restore({})
	var scene: RahnCrossing = SCENE.instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	var overlay := scene.adventure.presentation_overlay()
	_check(overlay.is_active() and overlay._messages.size() == 8, "STORY02 entrance contains eight authored messages")
	_check(overlay._voice_event == &"dialogue.voice.rahn", "Stranger uses existing Rahn voice")
	_check(scene.adventure.item_by_id(&"rahn").definition.label == "Незнакомец", "name is hidden before introduction completes")
	var initial_index := overlay._message_index
	overlay.advance()
	_check(overlay._message_index == initial_index and not overlay._typing_active, "first click reveals current typewriter message")
	overlay.advance()
	_check(overlay._message_index == initial_index + 1, "second click advances message")
	var saved := progress.serialize()
	scene.queue_free()
	await process_frame
	progress.restore(saved)
	scene = SCENE.instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	_check(scene._pending_dialogue == "crossing.enter", "interrupted dialogue resumes without selecting a route")
	_drain(scene)
	_check(scene.seen_dialogues.has("crossing.enter") and scene.adventure.item_by_id(&"rahn").definition.label == "Рахн", "completed introduction learns name once")
	for index in range(4): _click(scene, &"rahn")
	_check(scene.seen_dialogues.has("question.ruler") and scene.seen_dialogues.has("question.road"), "optional questions follow repeat interaction")
	_check(not scene.adventure.is_playable_dialogue_active(), "exhausted inspections return control")
	_click(scene, &"haul")
	_click(scene, &"deck")
	scene._process(1.4)
	_drain(scene)
	_click(scene, &"haul")
	scene._process(4.0)
	_drain(scene)
	_click(scene, &"far_landing")
	scene._process(1.5)
	_check(scene.outcome == "other" and scene._pending_dialogue == "other.after", "outcome saved before after-dialogue; road still locked")
	scene._store(false)
	saved = progress.serialize()
	scene.queue_free()
	await process_frame
	progress.restore(saved)
	scene = SCENE.instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	_check(scene._pending_dialogue == "other.after", "load resumes only unfinished after-dialogue")
	_drain(scene)
	_check(scene.rahn_gone and not scene.adventure.item_by_id(&"rahn").visible, "farewell removes Rahn before road opens")
	_check(scene.adventure.item_by_id(&"road").interaction_enabled, "road opens after farewell")
	_check(ChapterOneJournal.path_totals(progress)[&"other"] == 1, "dialogue reload does not duplicate outcome")
	var music := root.get_node("Audio/MusicDirector") as MusicDirector
	var silent := {"cue": "rahn_i.continuous", "cursor_seconds": 223.96, "consumed": true}
	_check(music.restore_playback(silent), "consumed music restores as silence")
	scene._music_snapshot = silent
	scene._emit(&"crossing.motion_started")
	scene._emit(&"crossing.resolved")
	_check(music._active_player == null, "repeated stage events do not restart consumed track")
	scene.queue_free()
	root.get_node("Audio").stop_music(0.0)
	root.get_node("Audio").stop_all_sfx()
	await create_timer(0.2).timeout
	print("RAHN STORY02 / CONTINUOUS AUDIO: %d checks; %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
