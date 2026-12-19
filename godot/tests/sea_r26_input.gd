extends SceneTree
## tools/godot.cmd --headless --fixed-fps 30 --path godot --script res://tests/sea_r26_input.gd
## На море только события клавиатуры и мыши. Этапы до посадки — через
## открытые переходы модели. Аргумент -- captures требует окна 1280×720.

const World := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Passage := preload("res://scripts/chapter/r26/SeaPassage.gd")
const Sound := preload("res://scripts/chapter/ChapterSound.gd")
const InputTest := preload("res://tests/chapter_trial_input.gd")
var world := World.new()
var snd := Sound.new()
var trial: Passage
var helm: InputTest.Driver
var notifications := []
var notes := []
var failures := 0
var checks := 0
var captured := {}


func _initialize() -> void:
	root.get_node("Progress").persistence_enabled = false
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		printerr("FAIL %s: %s" % [world.screen, label])
		failures += 1
	return ok


func _walk(route: String) -> bool:
	for command in route.split(" ", false):
		var ok := world.go(command.substr(1)) if command.begins_with(">") else world.resolve(command)
		if not _check(ok, command):
			return false
	return true


func _open() -> void:
	notifications.clear()
	notes.clear()
	trial = Passage.new()
	root.add_child(trial)
	trial.won.connect(func(): notifications.append("won"))
	trial.fallen.connect(func(): notifications.append("fallen"))
	trial.retried.connect(func(): notifications.append("retried"))
	trial.withdrew.connect(func(): notifications.append("withdrew"))
	trial.sound.connect(func(key): notes.append(key))
	trial.setup(self, world)
	helm = InputTest.Driver.new(trial)


func _close() -> void:
	helm.release()
	trial.queue_free()
	await process_frame
	await process_frame


func _capture(id: String) -> void:
	if not "captures" in OS.get_cmdline_user_args() or captured.has(id):
		return
	captured[id] = true
	var image := root.get_texture().get_image()
	if not _check(image != null and image.get_size() == Vector2i(1280,720), "capture " + id):
		return
	var path := ProjectSettings.globalize_path("res://../build/sea-r26-%s.jpg" % id)
	_check(image.save_jpg(path, 0.72) == OK, "JPEG " + id)


func _run() -> void:
	root.get_node("SceneUI").hide()
	root.get_node("Settings").set_menu_button_visible(false)
	root.get_node("Settings").set_process_input(false)
	root.add_child(snd)
	if await _voyage() != true:
		_check(false, "морской путь прерван")
	snd.stop_all()
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	print("sea_r26_input: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _voyage() -> bool:
	if not world.load_data() or not _walk(">ferry S1.1/J1 S1.1/O1 S1.1/O2 S1.1/O3 >shore >vh >port >song"):
		return false
	var pier := world.save_state()
	if not _walk("L2/S1 L2/O1 >d02/entry >d02/A1"):
		return false
	_open()
	_check("float" in trial.flags, "пробка с причала на воде")
	helm.key(KEY_A, true)
	for frame in 1300:
		await process_frame
		if not trial._active:
			break
	helm.key(KEY_A, false)
	await process_frame
	_capture("holes")
	_check(notifications == ["fallen"] and trial.board.misses == 3 and notes.count("hit") == 3, "три пробоины")
	_check(world.battle == "active" and world.defeat(), "только глава меняет состояние мира")
	await _close()
	_check(world.restore_state(world.save_state()), "загрузка после поражения")
	_open()
	await process_frame
	_check(notifications.is_empty() and not trial.hud.defeat.is_empty(), "повторное открытие без второго поражения")
	helm.key(KEY_R, true)
	await process_frame
	helm.key(KEY_R, false)
	await process_frame
	if not _check(notifications == ["retried"] and world.retry(), "повтор дневного участка"):
		return false
	for i in range(1, 4):
		if not await _steer(i):
			return false
		await _close()
		if i == 3:
			break
		if not world.go("d02/A%d" % (i + 1)):
			return false
		_open()
		if i == 1:
			helm.key(KEY_ESCAPE, true)
			await process_frame
			_check(notifications == ["withdrew"] and world.retreat(), "отступить к румпелю")
			await _close()
			if not _walk(">song >d02/entry >d02/A1"):
				return false
			_check(world.battle == "clear" and world.go("d02/A2"), "дневной участок сохранён")
			_open()
	_check(world.go("beacon") and world.has_fact("result:L2:o"), "№13 на высадке")
	for singing in [false, true]:
		if not world.restore_state(pier) or not await _passenger(singing):
			return false
	return true


func _steer(stage: int) -> bool:
	var b = trial.board
	await process_frame
	_capture("entry-%d" % stage)
	_check(trial.waiting_for_input and b.channel.size() == 7 and b.misses == 0, "старт с целым корпусом")
	_check(b._jets.size() == stage * 2, "число сносов")
	_check(root.get_node("Audio").current_music_cue_id() == Sound.OPEN_SEA, "боевая музыка моря")
	notifications.clear()
	notes.clear()
	var signals := 0
	var last := -3.0
	for tick in 2300:
		if not notifications.is_empty():
			break
		if b.index < b.channel.size():
			helm.move(Vector2(b.channel[b.index], b.WATERLINE))
			if tick == 6:
				helm.mouse(trial.player.position, MOUSE_BUTTON_LEFT, true)
			if tick in [8, 10]:
				helm.click(trial.player.position, MOUSE_BUTTON_LEFT)
			if tick == 12:
				helm.mouse(trial.player.position, MOUSE_BUTTON_LEFT, true)
		await process_frame
		if notes.count("fire") != signals:
			_check(b.beat - last >= 0.90, "ритм волн при кликах и удержании")
			last = b.beat
			signals = notes.count("fire")
		if b.beat >= 10.1:
			_capture("drift-%d" % stage)
		if b.beat >= 26.4:
			_capture("coast-%d" % stage)
	helm.release()
	print("%s, lit %d/7, hits %d, waves %d" % [world.screen, b._lit.size(), b.misses, signals])
	_check(signals >= 24 and notes.count("receiver") == 7 and b._lit.size() == 7, "семь пар вех")
	_check(not world.has_fact("result:L2"), "исход до маяка ещё открыт")
	return _check(notifications == ["won"] and b.index == 7 and world.win_arena(), "все семь гряд пройдены")


func _passenger(singing: bool) -> bool:
	var route := "L2/G1 >port L2/G2 >song L2/G3 L2/G4" if singing else ">z16 L2/K1 >song >z17 L2/S2 >song"
	if not _walk(route + " >d02/entry >vout"):
		return false
	_open()
	_check(not trial.waiting_for_input and not trial.hud.visible, "переход без румпеля и пробоин")
	_check(root.get_node("Audio").current_music_cue_id() == Sound.VIOLET, "спокойное море сохраняет музыку причала")
	var heard := false
	for i in 750:
		await process_frame
		if trial.board.beat >= 3.7:
			_capture("answer" if singing else "lights")
		if trial.board.beat >= 7.3:
			_capture("sing" if singing else "turn")
		heard = heard or root.get_node("Audio")._last_played_at.has(&"dialogue.voice.tiu")
		if not notifications.is_empty():
			break
	_check(heard == singing and trial.board._aligned_lights != singing, "песня или створ")
	_check("receiver" in notes and "hit" not in notes, "дальний огонь")
	_check(notifications == ["won"] and world.go("beacon"), "выход к Плавучему маяку без ввода")
	_check(world.has_fact("result:L2:g" if singing else "result:L2:s"), "исход сохранён")
	await _close()
	return true
