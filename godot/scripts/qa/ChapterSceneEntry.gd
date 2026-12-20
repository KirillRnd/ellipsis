extends "res://scripts/qa/DirectSceneEntry.gd"
## Через тот же канал запросов можно переходить между прологом и главой.
## События ввода, захват JPEG, журнал запросов и профили остаются общими.

const CHAPTER_SCENE := "res://scenes/Chapter.tscn"
const CHAPTER_ENTRY := "chapter_direct_entry"
const Violet := preload("res://scripts/developer/VioletPresets.gd")
const VIOLET_ENTRY := CHAPTER_ENTRY + ":r26:"
var _chapter
var _room_ids: Array = []


func _goto(scene_id: String, preset: String) -> String:
	if scene_id == "lab":
		_release_inputs()
		await _discard_game()
		preparation = "developer_lab"
		progress.deactivate_slot(false)
		if change_scene_to_file("res://scenes/DeveloperRoom.tscn") != OK: return "laboratory could not be loaded"
		await _frames(8)
		if preset == "interactive":
			await _key_event(KEY_F6,true)
			await _key_event(KEY_F6,false)
			await _frames(3)
		return ""
	if scene_id in IDS or scene_id.begins_with("voyage:"):
		return await super._goto(scene_id, preset)
	if scene_id.begins_with("r26:"):
		if preset not in ["entry", "interactive"]:
			return "preset must be entry or interactive"
		var state := Violet.snapshot(scene_id, 0, preset)
		if state.is_empty(): return "unknown r26 scene ID: " + scene_id
		_release_inputs()
		await _discard_game()
		Violet.prepare(progress, state)
		preparation = VIOLET_ENTRY + preset
		return await _open_chapter(Violet.screen(scene_id), preset == "interactive")
	if _room_ids.is_empty():
		_room_ids = _read("res://chapter/data.json").get("rooms", {}).keys()
	if scene_id not in _room_ids:
		return "unknown scene ID: " + scene_id
	if preset not in ["entry", "interactive"]:
		return "preset must be entry or interactive"
	_release_inputs()
	await _discard_game()
	progress.reset_for_new_game(false)
	progress.unlock_map()
	progress.unlock_blueprint()
	preparation = CHAPTER_ENTRY + ":" + preset
	return await _open_chapter(scene_id, preset == "interactive")


func _open_chapter(scene_id: String, interactive: bool) -> String:
	var violet := preparation.begins_with(VIOLET_ENTRY)
	var path := Violet.SCENE if violet else CHAPTER_SCENE
	var scene := load(path) as PackedScene
	if scene == null:
		return "cannot load " + path
	_chapter = scene.instantiate()
	_chapter.qa_room = "" if violet else scene_id
	_chapter.qa_interactive = interactive
	root.add_child(_chapter)
	await _frames(8)
	if not is_instance_valid(_chapter) or _chapter.model == null:
		return "chapter did not initialize"
	if not scene_id.is_empty() and _chapter.model.s.room != scene_id:
		return "wrong chapter room: " + str(_chapter.model.s.room)
	return ""


func _discard_game() -> void:
	await super._discard_game()
	if current_scene != null:
		unload_current_scene()
		await _frames(3)
		var preview = root.get_node("ScenePreview")
		if preview.active: preview._restore()
	if is_instance_valid(_chapter):
		_chapter.queue_free()
		_chapter = null
		await _frames(4)


func _checkpoint(name: String) -> String:
	if not is_instance_valid(_chapter):
		return super._checkpoint(name)
	if not _valid_name(name):
		return "invalid checkpoint name"
	var path := directory.path_join("checkpoints").path_join(name + ".bin")
	if FileAccess.file_exists(path):
		return "checkpoint exists; choose a new name"
	_chapter.save_game()
	if progress.commit_scene() != OK:
		return "cannot save chapter progress"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "cannot write checkpoint"
	file.store_var({
		"version": VERSION, "kind": "durable_game_save_resume",
		"progress": progress.serialize(), "language": settings.current_language,
		"preparation": preparation,
	})
	file.close()
	return ""


func _instantiate_game() -> void:
	# При restore родитель уже восстановил Progress и preparation из checkpoint.
	# Пустой qa_room включает обычную загрузку и не подменяет место сохранения.
	if preparation.begins_with(CHAPTER_ENTRY):
		await _open_chapter("", false)
	else:
		await super._instantiate_game()
		if preparation.begins_with(VOYAGE_ENTRY) and not scene_changed.is_connected(_voyage_landed):
			scene_changed.connect(_voyage_landed, CONNECT_ONE_SHOT)


func _voyage_landed() -> void:
	if not preparation.begins_with(VOYAGE_ENTRY) or current_scene == null: return
	if current_scene.scene_file_path == Violet.SCENE:
		_chapter = current_scene
		preparation = VIOLET_ENTRY + "landing"


func _restore(name: String) -> String:
	var reason := await super._restore(name)
	if reason.is_empty() and preparation.begins_with(CHAPTER_ENTRY):
		if not is_instance_valid(_chapter) or _chapter.model == null:
			return "chapter checkpoint could not be loaded"
	if reason.is_empty() and preparation.begins_with(VOYAGE_ENTRY) and not is_instance_valid(game):
		return "voyage checkpoint could not be loaded"
	return reason


func _status() -> Dictionary:
	var report := super._status()
	if current_scene != null and current_scene != game and current_scene != _chapter:
		var preview = root.get_node("ScenePreview")
		report.scene = preview.selection.get("id","") if preview.active else "lab"
		report.preview = preview.active
		report.paused = paused
		report.document = str(settings._open_document_id)
		if current_scene.scene_file_path in [CHAPTER_SCENE, Violet.SCENE]:
			report.scene = ("r26:" if current_scene.scene_file_path == Violet.SCENE else "") + current_scene.active_id
			report.document = current_scene.overlay
			report.trial = is_instance_valid(current_scene.trial)
		return report
	if not is_instance_valid(_chapter) or _chapter.model == null:
		return report
	var model = _chapter.model
	var s: Dictionary = model.s
	var room: Dictionary = model.room()
	var talking: bool = is_instance_valid(_chapter.speech) and _chapter.speech.visible
	var playing := is_instance_valid(_chapter.trial)
	var document: String = _chapter.overlay
	report.merge({
		"scene": s.room, "room_index": room.get("index", -1), "disc": room.disc, "kind": room.kind,
		"dialogue": talking, "tutorial": false, "overlay": document, "document": document,
		"menu": settings._is_open or document == "menu", "paused": paused,
		"trial": playing, "note": _chapter.note,
		"controls_available": not (paused or talking or settings._is_open) and document.is_empty(),
		"qa_busy": busy, "active_request": active_request, "active_stage": active_stage,
		"window_mode": DisplayServer.window_get_mode(), "process_frames": Engine.get_process_frames(),
		"draw_count": draw_count, "placed_count": _chapter.waves.balls.size(),
		"items": [], "routes": [],
	})
	if preparation.begins_with(VIOLET_ENTRY):
		var world = _chapter.world
		report.scene = "r26:" + str(s.room)
		report.room_index = Violet.IDS.find(s.room)
		report.battle = world.battle
		report.available = world.available_events()
		report.bypasses = world.available_bypasses()
		report.objects = world.visible_objects()
		report.journal = world.journal_entries()
		report.tasks = world.journal_tasks()
		report.map = world.map_destinations()
		report.blueprint = world.blueprint()
		report.facts = world.save_state().facts
		var t: Transform2D = _chapter.art_space.global_transform
		report.stage = {"origin": [t.origin.x, t.origin.y], "scale": [t.x.x, t.y.y]}
	for key in ["bag", "collected", "results", "witnessed", "done", "saw", "seen", "cleared", "amp", "tri", "mixes", "talk"]:
		if s.has(key): report[key] = s[key]
	for point in room.items:
		report.items.append({
			"id": point.id, "center": point.target, "name": point.name,
			"taken": point.group == "2.2" and model.taken(point.name),
		})
	for route in room.routes:
		report.routes.append({"to": route.to, "center": route.pin, "blocked": model.blocked(route.to)})
	if preparation.begins_with(VIOLET_ENTRY):
		for point in report.items + report.routes:
			var coordinates: Vector2 = _chapter.art_space.to_global(Vector2(point.center[0], point.center[1]))
			point.viewport_center = [roundi(coordinates.x), roundi(coordinates.y)]
	var audio := root.get_node_or_null("Audio") as AudioRuntime
	if audio:
		report.music = audio.music_playback_snapshot()
	if playing and is_instance_valid(_chapter.trial.player):
		var player = _chapter.trial.player
		report.player_position = [player.position.x, player.position.y]
		report.player_health = player.hit_points
		report.placed_count = _chapter.trial.field.placed_count()
	return report


func _on_draw() -> void:
	if not is_instance_valid(_chapter):
		super._on_draw()
		return
	draw_count += 1
	if not _measuring:
		return
	var now := Time.get_ticks_usec()
	if _measurement_last_usec > 0:
		_measurement_rows.append({
			"wall_frame_usec": now - _measurement_last_usec,
			"process_usec": Performance.get_monitor(Performance.TIME_PROCESS) * 1000000.0,
		})
	_measurement_last_usec = now


func _measure(name: String, seconds: float) -> String:
	if not is_instance_valid(_chapter):
		return await super._measure(name, seconds)
	if not _valid_name(name) or seconds < 0.5 or seconds > 30.0:
		return "measurement requires name and duration 0.5..30 seconds"
	DirAccess.make_dir_recursive_absolute(directory.path_join("measurements"))
	_measurement_rows.clear()
	_measurement_last_usec = 0
	var initial := _status().duplicate(true)
	_measuring = true
	await create_timer(seconds, true).timeout
	_measuring = false
	var intervals: Array[float] = []
	var elapsed := 0.0
	var slow := {"over_16_667_ms": 0, "over_33_333_ms": 0, "over_50_ms": 0}
	for row in _measurement_rows:
		var us := float(row.wall_frame_usec)
		elapsed += us
		intervals.append(us)
		if us > 16667: slow.over_16_667_ms += 1
		if us > 33333: slow.over_33_333_ms += 1
		if us > 50000: slow.over_50_ms += 1
	if intervals.is_empty():
		return "no rendered frame intervals collected"
	intervals.sort()
	var last := intervals.size() - 1
	_write("measurements/" + name + ".json", {
		"cpu": OS.get_processor_name(), "gpu": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "viewport": _viewport_pixels(),
		"intervals": intervals.size(), "observed_seconds": elapsed / 1000000.0,
		"fps": intervals.size() * 1000000.0 / elapsed, "p50_ms": intervals[int(last * 0.5)] / 1000.0,
		"p95_ms": intervals[int(last * 0.95)] / 1000.0, "p99_ms": intervals[int(last * 0.99)] / 1000.0,
		"max_ms": intervals[-1] / 1000.0, "slow_frames": slow,
		"initial": initial, "final": _status(), "rows": _measurement_rows,
	})
	return ""
