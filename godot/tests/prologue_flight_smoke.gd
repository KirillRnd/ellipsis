extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/prologue_flight_smoke.gd
## No slots. Exercise the flight, both brakes and the real Violet input layer.
const Flight := preload("res://scripts/adventure/PrologueFlight.gd")
const VIOLET := "res://scenes/Violet.tscn"
var progress: ProgressState
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _frames(n := 5) -> void:
	for i in n: await process_frame


func _fly(from_phase: int, axis: StringName) -> void:
	var ship := Flight.new()
	root.add_child(ship)
	var events := []
	ship.phase_changed.connect(func(p: int): events.append(p))
	ship.landed.connect(func(): events.append("landed"))
	ship.start(from_phase)
	_check(ship.phase==from_phase, "5.2, восстановление фазы %d" % from_phase)
	if axis!=&"": Input.action_press(axis)
	# Use the regular process loop first, then advance the same clock in fixed
	# increments without waiting 26 seconds per route in a windowed run.
	await _frames(3)
	var at := ship.elapsed
	ship.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames()
	_check(at==ship.elapsed, "пауза")
	ship.process_mode = Node.PROCESS_MODE_INHERIT
	for i in 840:
		if not ship.is_processing(): break
		ship._process(1.0/30)
		if i==23 and not axis.is_empty():
			_check(ship.ship_x<640 if axis==&"move_left" else ship.ship_x>640, "руль "+axis)
	if axis!=&"": Input.action_release(axis)
	var expected := []
	for began in range(from_phase+1,3): expected.append(began)
	expected.append("landed")
	_check(events==expected and not ship.is_processing(), "посадка из фазы %d" % from_phase)
	_check(absf(ship.ship_x-854.0)<8.0, "посадка при любом курсе")
	ship.queue_free()
	await process_frame


func _click(p: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var at: Vector2 = current_scene.art_space.to_global(p).round()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)
	await _frames()


func _load(room: String) -> void:
	_check(change_scene_to_file(VIOLET)==OK, "сцена Фиолетового диска")
	await scene_changed
	await _frames()
	_check(current_scene.active_id==room and not current_scene._load_failed, "загрузка "+room)


func _shore(brake: String) -> void:
	progress.reset_for_new_game(false)
	progress.unlock_blueprint()
	progress.unlock_map()
	progress.set_story_flag(&"prologue.completed")
	progress.set_story_flag(&"voyage.crash")
	progress.set_snapshot(&"prologue.voyage",{"done":{brake:true}})
	await _load("crash")
	_check(progress.session_location().scene_id==&"crash", "автосохранение на Ф–00")
	_check(not current_scene.world.has_fact("visited:bank"), "сначала мелководье")
	var targets := {
		"launch_glass":Vector2(710,315), "sail":Vector2(235,552),
		"wreck":Vector2(452,333), "bundles":Vector2(1112,555),
	}
	if brake=="turn": targets.crank = Vector2(273,309)
	else: targets.broken_stop = Vector2(312,344)
	for id in targets:
		_check(current_scene.view.target_at(targets[id])==id, "осмотр "+id)
		await _click(targets[id])
		_check(not current_scene.note.is_empty(),"ответ "+id)
	await _click(Vector2(691,411), MOUSE_BUTTON_RIGHT)
	await _click(Vector2(832,540))
	await _frames(32)
	_check(current_scene.waves.contacts>0 and current_scene.note.contains("Мигнуло"),"отблеск от Ф")
	await _load("crash")
	_check(current_scene.view.broken_stop==(brake=="rip"), "после загрузки "+brake)
	await _click(Vector2(1118,282))
	_check(current_scene.active_id=="bank" and current_scene.step("S1.1/P1"), "до набережной")
	await _load("bank")
	await _click(Vector2(487,660))
	_check(current_scene.active_id=="crash", "с набережной к кораблю")
	await _click(Vector2(1118,282))
	await _click(Vector2(479,504))
	_check(current_scene.active_id=="ferry" and not current_scene.world.go("crash"),"до встречи с Рахном")


func _run() -> void:
	progress = root.get_node("Progress")
	progress.persistence_enabled = false
	InputMap.load_from_project_settings()
	await _fly(0,&"")
	await _fly(1,&"move_left")
	await _fly(2,&"move_right")
	await _shore("turn")
	await _shore("rip")
	progress.reset_for_new_game(false)
	await _load("bank")
	_check(not current_scene.view.exits.has("crash") and not current_scene.world.go("crash"),
			"прежний вход на набережную без перелёта")
	print("5.2 / Ф–00: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
