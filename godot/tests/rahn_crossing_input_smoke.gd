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

func _mouse(scene: RahnCrossing, button: MouseButton, point: Vector2, pressed: bool = true) -> void:
	_drain(scene)
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button
	event.pressed = pressed
	scene.adventure._handle_playable_input(event)
	_drain(scene)

func _drain(scene: RahnCrossing) -> void:
	var count := 0
	while scene.adventure.is_playable_dialogue_active() and count < 200:
		scene.adventure.presentation_overlay().advance()
		count += 1

func _click(scene: RahnCrossing, id: StringName) -> void:
	var item := scene.adventure.item_by_id(id)
	var point := Vector2.INF
	for y in range(2, int(item.current_rect().size.y), 3):
		for x in range(2, int(item.current_rect().size.x), 3):
			var candidate := item.to_global(Vector2(x, y))
			if scene.adventure._top_item_at(candidate) == item:
				point = candidate
				break
		if point != Vector2.INF:
			break
	_check(point != Vector2.INF, "reachable mouse target " + String(id))
	if point != Vector2.INF:
		_mouse(scene, MOUSE_BUTTON_LEFT, point)
		_mouse(scene, MOUSE_BUTTON_LEFT, point, false)

func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	for path in ["golden", "gray", "other"]:
		progress.restore({})
		progress.unlock_map()
		progress.unlock_blueprint()
		progress.set_story_flag(&"prologue.completed")
		progress.set_snapshot(&"player.resonators", {"equipped": [
			{"instance_id": "violet-first", "color_index": 0},
			{"instance_id": "violet-second", "color_index": 0},
			{"instance_id": "violet-third", "color_index": 0}]})
		var scene: RahnCrossing = SCENE.instantiate()
		root.add_child(scene)
		await process_frame
		scene.set_process(false)
		scene.adventure.set_process(false)
		scene.adventure.resonance_field().set_process(false)
		_drain(scene)
		# We stopped the frame loop above. Give Adventure its first released
		# frame after speech before testing the next, independent click.
		scene.adventure._process(1.0 / 60.0)
		if path == "golden":
			_mouse(scene, MOUSE_BUTTON_RIGHT, Vector2(352, 330))
			_mouse(scene, MOUSE_BUTTON_RIGHT, Vector2(512, 330))
			_check(scene.adventure.resonance_field().queue_entries().size() == 2, "two permanent Violet instances placed by RMB")
			_mouse(scene, MOUSE_BUTTON_LEFT, Vector2(700, 600))
			for tick in range(360):
				scene.adventure.resonance_field()._process(1.0 / 60.0)
				if scene.route == "golden":
					print("Actual FF contact at tick ", tick)
					break
			_mouse(scene, MOUSE_BUTTON_LEFT, Vector2(700, 600), false)
		elif path == "gray":
			var key := InputEventKey.new()
			key.keycode = KEY_E
			key.physical_keycode = KEY_E
			key.pressed = true
			scene.adventure._handle_playable_input(key)
			_click(scene, &"clutch")
			scene.adventure._handle_playable_input(key)
		else:
			_click(scene, &"haul")
			_click(scene, &"deck")
		_check(scene.route == path, path + " route through existing input dispatcher")
		scene._process(6.0)
		_drain(scene)
		if path == "gray":
			_click(scene, &"stops")
		elif path == "other":
			_click(scene, &"haul")
			var before := scene.adventure.item_by_id(&"rahn").position
			scene._process(2.0)
			_check(scene.adventure.item_by_id(&"rahn").position.is_equal_approx(before), "Rahn keeps deck-local anchor while deck moves")
			scene._process(2.0)
			_click(scene, &"far_landing")
		scene._process(4.0)
		_drain(scene)
		_check(scene.outcome == path, path + " input reaches final outcome")
		var settings := root.get_node("Settings") as SettingsMenu
		var music := root.get_node("Audio/MusicDirector") as MusicDirector
		var player := music._active_player
		settings.open_blueprint()
		_check(paused and music._active_player == player, "document pauses play without replacing music")
		settings.close_document()
		_check(not paused and music._active_player == player, "document close keeps current stream")
		_click(scene, &"road")
		_check(scene.stage == "departed" and progress.session_location().destination_id == &"violet_arrival", "road opens map with Violet arrival")
		_check(settings._chapter_map_annotations.visible, "map has three independent totals and crossing marker")
		settings.close_document()
		scene.queue_free()
		await process_frame
	root.get_node("Audio").stop_music(0.0)
	root.get_node("Audio").stop_all_sfx()
	await create_timer(0.3).timeout
	print("RAHN INPUT: %d checks; %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
