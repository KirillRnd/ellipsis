extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/prologue_flight_smoke.gd
## No slots. Exercise the flight, both brakes and the real Violet input layer.
const Flight := preload("res://scripts/adventure/PrologueFlight.gd")
const PrologueSky := preload("res://scripts/adventure/PrologueSky.gd")
const VIOLET := "res://scenes/Violet.tscn"
var progress: ProgressState
var failures := 0
var checks := 0
var bay_camera: Vector4


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _frames(n := 5) -> void:
	for i in n: await process_frame


func _station_sky() -> void:
	var sky := PrologueSky.new()
	root.add_child(sky)
	_check(PrologueSky.ORBIT.get_width()==2*PrologueSky.ORBIT.get_height(), "полная развёртка второго фокуса")
	sky.look_from("voyage_camp")
	_check(sky._lens.get_shader_parameter("descent")==null, "стоянка не загружает детальный сектор")
	var views := [sky._lens.get_shader_parameter("camera")]
	_check("winch" not in PrologueSky.DETAIL, "лебёдка остаётся на общей палубе")
	for pair in [["home","table"], ["ship","solo"]]:
		sky.look_from("voyage_" + pair[0])
		var start: Vector4 = sky._lens.get_shader_parameter("camera")
		if start not in views: views.append(start)
		sky.look_from("voyage_" + pair[1])
		_check(sky.visible and sky._lens.get_shader_parameter("camera")==start, "общий ракурс "+pair[1])
	_check(views.size()==3, "три направления с одной стоянки")
	sky._process(1.0)
	var moved: Vector4 = sky._lens.get_shader_parameter("camera")
	sky.look_from("voyage_home")
	sky.look_from("voyage_ship")
	_check(moved not in views and sky._lens.get_shader_parameter("camera")==moved, "движение неба не сбрасывается при переходе")
	sky.queue_free()


func _fly(from_phase: int, axis: StringName) -> void:
	var ship := Flight.new()
	root.add_child(ship)
	var events := []
	ship.phase_changed.connect(func(p: int): events.append(p))
	ship.landed.connect(func(): events.append("landed"))
	ship.start(from_phase)
	var descent := ship._horizon._lens.get_shader_parameter("descent") as Texture2D
	_check(descent != null and descent.get_width()/60.0 >= 4.0*PrologueSky.ORBIT.get_width()/360.0,
			"детальный сектор снижения при запуске из фазы %d" % from_phase)
	_check(ship.phase==from_phase, "5.2, восстановление фазы %d" % from_phase)
	_check(ship._horizon.visible and ship._horizon._clock==ship.elapsed, "восстановление неба из фазы %d" % from_phase)
	if axis!=&"": Input.action_press(axis)
	# Use the regular process loop first, then advance the same clock in fixed
	# increments without waiting 26 seconds per route in a windowed run.
	await _frames(3)
	var at := ship.elapsed
	var paused_camera: Vector4 = ship._horizon._lens.get_shader_parameter("camera")
	ship.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames()
	_check(at==ship.elapsed, "пауза")
	_check(ship._horizon._clock==at and ship._horizon._lens.get_shader_parameter("camera")==paused_camera, "пауза останавливает и небо")
	ship.process_mode = Node.PROCESS_MODE_INHERIT
	var approached := false
	for i in 840:
		if not ship.is_processing(): break
		ship._process(1.0/30)
		if i==23 and not axis.is_empty():
			_check(ship.ship_x<640 if axis==&"move_left" else ship.ship_x>640, "руль "+axis)
		if not approached and ship.elapsed>=18.8:
			var lens: Vector4 = ship._horizon._lens.get_shader_parameter("camera")
			# The nose is already within about one degree of the landing disc.
			var target := .5 + PrologueSky.VIOLET_YAW / 360.0
			approached = ship._horizon.visible and absf(lens.x-target)<.004 and lens.w>1.0
			if not approached: break
	if axis!=&"": Input.action_release(axis)
	_check(approached and not ship._horizon.visible and ship._back.visible and
			ship._back.self_modulate.a==1.0, "после приближения к Фиолетовому видна бухта")
	bay_camera = ship._back.material.get_shader_parameter("camera")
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
	var coast = current_scene.view._landscape
	_check(coast.visible and coast.material.get_shader_parameter("camera")==bay_camera,
			"при посадке сохраняется направление взгляда на Эллипс")
	_check(coast.material.get_shader_parameter("panorama") != PrologueSky.ORBIT,
			"с берега видна поверхность соседних дисков")
	_check(current_scene.speech.visible and current_scene.speech._partner.is_empty(), "монолог после крушения")
	for i in 8:
		if not current_scene.speech.visible: break
		await _click(Vector2(619, 552))
	_check(not current_scene.speech.visible, "осмотреться после монолога")
	_check(progress.session_location().scene_id==&"crash", "автосохранение на Ф–00")
	_check(not current_scene.world.has_fact("visited:bank"), "сначала мелководье")
	var targets := {"wreck":Vector2(452,333), "tideline":Vector2(310,252)}
	_check(current_scene.view.target_at(Vector2(1112,555))=="", "свободная дорога от корабля")
	for id in targets:
		_check(current_scene.view.target_at(targets[id])==id, "осмотр "+id)
		await _click(targets[id])
		_check(not current_scene.note.is_empty(),"ответ "+id)
	await _click(Vector2(691,411), MOUSE_BUTTON_RIGHT)
	await _click(Vector2(832,540))
	await _frames(32)
	_check(current_scene.waves.contacts==0,"обломки не срабатывают от Ф")
	await _load("crash")
	_check(not current_scene.speech.visible, "монолог не повторяется после загрузки")
	_check(current_scene.view.target_at(Vector2(432,345))=="wreck", "единый корпус при старом сохранении "+brake)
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
	_station_sky()
	await _fly(0,&"")
	await _fly(1,&"move_left")
	await _fly(2,&"move_right")
	await _shore("turn")
	await _shore("rip")
	progress.reset_for_new_game(false)
	await _load("bank")
	_check(not current_scene.view.exits.has("crash") and not current_scene.world.go("crash"),
			"прежний вход на набережную без перелёта")
	unload_current_scene()
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	# Flush the real-time mixer after the last shore transition at fixed fps.
	for i in 16:
		OS.delay_msec(10)
		await process_frame
	print("5.2 / Ф–00: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
