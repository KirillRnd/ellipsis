extends SceneTree
## tools/godot.cmd --headless --fixed-fps 30 --path godot --script res://tests/sea_r26_input.gd
## На море только события клавиатуры и мыши. Этапы до посадки — через
## открытые переходы модели. Аргумент -- --capture сохраняет этапы ввода
## в user://qa/violet. Аргумент -- captures оставляет старые пути в build/.

const World := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Passage := preload("res://scripts/chapter/r26/SeaPassage.gd")
const Sound := preload("res://scripts/chapter/r26/VioletSound.gd")
const InputTest := preload("res://tests/chapter_trial_input.gd")
var world := World.new()
var state := {"results": {}}
var snd := Sound.new(state)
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
	state.results.song = "11" if world.has_fact("result:L2:g") else "12"
	snd.enter(world.screen, "violet", "street" if world.screen == "vout" else "arena")
	trial.setup(self, world)
	helm = InputTest.Driver.new(trial)


func _close() -> void:
	helm.release()
	trial.queue_free()
	await process_frame
	await process_frame


func _capture(id: String) -> void:
	var args := OS.get_cmdline_user_args()
	if captured.has(id) or DisplayServer.get_name()=="headless":
		return
	if "--capture" not in args and "captures" not in args:
		return
	captured[id] = true
	var image := root.get_texture().get_image()
	if not _check(image != null and not image.is_empty(), "capture " + id):
		return
	var path := ProjectSettings.globalize_path("res://../build/sea-r26-%s.jpg" % id)
	if "--capture" in args:
		DirAccess.make_dir_recursive_absolute("user://qa/violet")
		path = "user://qa/violet/sea-%s.jpg" % id
	if image.get_width()>1280:
		image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	var jpg := image.save_jpg_to_buffer(.74)
	if jpg.size()>200*1024:
		image.resize(992,558,Image.INTERPOLATE_BILINEAR)
		jpg = image.save_jpg_to_buffer(.69)
	if not _check(jpg.size()>0 and jpg.size()<=200*1024,"JPEG size "+id): return
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not _check(file!=null, "open JPEG "+id): return
	file.store_buffer(jpg)
	_check(file.get_error()==OK,"JPEG "+id)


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
	var turned := false
	var boosted := false
	var dented := false
	var top_speed := trial.player.movement_speed()
	var fast_frames := 0
	var damaged_frames := 0
	for frame in 1300:
		await process_frame
		if not trial._active:
			break
		if not turned and trial.board.lean<=-.15 and trial.player.position.x>380:
			turned = true
			_capture("helm-left")
			helm.key(KEY_SPACE,true)
		if trial.player.velocity.x < -top_speed*1.35:
			fast_frames += 1
			if fast_frames>=2 and not boosted:
				boosted = true
				_capture("boost")
				helm.key(KEY_SPACE,false)
		if trial.board.misses==1 and trial.board.feedback.left(&"player")>0:
			damaged_frames += 1
			if damaged_frames>=2 and not dented:
				dented = true
				_check(trial.hud.health == 20 and trial.hud.hurt_left > 0.0, "удар гасит одну из трёх секций")
				_capture("first-breach")
	helm.key(KEY_SPACE,false)
	helm.key(KEY_A, false)
	await process_frame
	_capture("holes")
	_check(turned and boosted and notes.has("jump"),"румпель влево, затем рывок под парусом")
	_check(dented,"пробоина видна в момент контакта, до поражения")
	_check(notifications == ["fallen"] and trial.board.misses == 3 and notes.count("hit") == 3, "три пробоины")
	_check(world.battle == "active" and world.defeat(), "только глава меняет состояние мира")
	await _close()
	_check(world.restore_state(world.save_state()), "загрузка после поражения")
	_open()
	await process_frame
	_check(notifications.is_empty() and not trial.hud.defeat.is_empty(), "повторное открытие без второго поражения")
	helm.click(Vector2(1102,43), MOUSE_BUTTON_LEFT)
	await process_frame
	_check(notifications.is_empty() and not trial._closed, "за экраном поражения нет невидимого выхода")
	helm.click(trial.hud.RETRY.get_center(), MOUSE_BUTTON_LEFT)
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
			_check(trial.menu_action()=="Отступить", "отступить можно через меню")
			trial.take_menu_action()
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
	_check(trial.hud.reefs == 7 and trial.hud.passed == 0 and trial.hud.health == 30
			and trial.hud.hurt_left == 0.0 and trial.hud.objective.is_empty(), "чистые приборы на старте и при повторе")
	_check(not trial.hud.queue.visible and not trial.hud.slots[0].visible and trial.hud.slots[1].visible
			and not trial.hud.slots[2].visible, "на воде из инструментов виден только залп")
	_check(b._jets.size() == stage * 2, "число сносов")
	for row in b.channel.size():
		_check(b._harbour_gate(row)==(stage==1 and row==0),"башни только при выходе из гавани")
		_check(b._has_marker(row,1),"фиолетовый справа на каждой гряде")
		_check(b._has_marker(row,-1)!=(stage==3 and row==6),"пустое место слева только у маяка")
	_check(is_zero_approx(b.sunset), "на игровом участке ветер без золотой дорожки")
	_check(root.get_node("Audio").current_music_cue_id() == Sound.OPEN_SEA, "боевая музыка моря")
	notifications.clear()
	notes.clear()
	var signals := 0
	var last := -3.0
	var gust := false
	var fading := false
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
		if trial.hud.briefing_left > 0.0 and trial.hud.briefing_left < trial.hud.FADE:
			fading = true
		if not gust and b._surge() and absf(b.drift)>95:
			gust = true
			_check(is_equal_approx(trial.hud.current,b.drift) and is_equal_approx(trial.hud.helm,b.lean),
					"стрелка и румпель показывают текущие снос и поворот")
			_capture("gust-%d" % stage)
		if notes.count("fire") != signals:
			_check(b.beat - last >= 0.90, "ритм волн при кликах и удержании")
			last = b.beat
			signals = notes.count("fire")
		if b.beat >= 10.1:
			_capture("drift-%d" % stage)
		if b.beat >= 25.65:
			_capture("last-row-%d" % stage)
		if b.beat >= 26.4:
			_capture("coast-%d" % stage)
	helm.release()
	_check(fading and trial.hud.briefing_left == 0.0 and trial.hud.feedback_left == 0.0,
			"вступление плавно скрылось, свет вех не дублируется текстом")
	_check(trial.hud.passed == 7, "последняя гряда отмечена перед высадкой")
	_check(gust, "сильный снос перед грядой")
	print("%s, lit %d/7, hits %d, waves %d" % [world.screen, b._lit.size(), b.misses, signals])
	_check(signals >= 24 and notes.count("receiver") == 7 and b._lit.size() == 7, "волны доходят до каждой из семи гряд")
	_check(not world.has_fact("result:L2"), "исход до маяка ещё открыт")
	return _check(notifications == ["won"] and b.index == 7 and world.win_arena(), "все семь гряд пройдены")


func _passenger(singing: bool) -> bool:
	var route := "L2/G1 >port L2/G2 >song L2/G3 L2/G4" if singing else ">z16 L2/K1 >song >z17 L2/S2 >song"
	if not _walk(route + " >d02/entry >vout"):
		return false
	_open()
	_check(not trial.waiting_for_input and not trial.hud.visible, "переход без румпеля и пробоин")
	_check(trial.board._harbour_gate(0) and not trial.board._harbour_gate(1),"перед выходом две башни")
	_check(not trial.board._has_marker(1,-1) and trial.board._has_marker(1,1),"у маяка остался один бакен")
	_check(root.get_node("Audio").current_music_cue_id() == (&"violet.singing" if singing else &""), "песня или только шум моря")
	var heard := false
	for i in 750:
		await process_frame
		if trial.board.beat >= 1.1:
			_capture("song-gate" if singing else "grey-gate")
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
