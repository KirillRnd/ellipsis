extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/violet_speech_smoke.gd
## Через настоящий InterludeOverlay по всем веткам разговоров. Соседние
## задачи передают события r26, как при срабатывании механизмов в сцене.

const State := preload("res://scripts/chapter/ChapterState.gd")
const Story := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Speech := preload("res://scripts/chapter/r26/VioletSpeech.gd")

var world := Story.new()
var model: State
var talk: Speech
var adventure: Adventure
var checks := 0
var failures := 0
var left := ""
var seen := {}


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress: progress.persistence_enabled = false
	call_deferred("_run")


func _run() -> void:
	if not world.load_data():
		quit(1)
		return
	model = State.new(JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json")))
	adventure = preload("res://scenes/Adventure.tscn").instantiate()
	root.add_child(adventure)
	var inventory: Array[ResonatorInstance] = []
	adventure.configure_playable_scene({"id": "chapter", "external_background": true}, inventory)
	_create()
	for test in ["_speakers", "_workshop", "_ledger", "_song", "_return_trip", "_landing"]:
		if call(test) != true:
			_check(false, "прервано " + test)
			break
	for key in world.data.dialogue:
		if world.data.dialogue[key].has("ask"):
			_check(seen.has(key), "доступна тема " + key)
	talk.free()
	adventure.free()
	await process_frame
	print("violet_speech_smoke: %d checks, %d topics, %d failures" % [checks, seen.size(), failures])
	quit(1 if failures else 0)


func _create() -> void:
	talk = Speech.new()
	root.add_child(talk)
	talk.bind_world(world)
	talk.setup(model.data, model, adventure)
	talk.leave_to.connect(func(id): left = id)


func _check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [%s] %s" % [world.screen, what])
	return ok


func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = k
	talk._input(e)


func _finish() -> void:
	for i in 100:
		if not talk.visible or not talk._options.is_empty(): return
		_key(KEY_ENTER)
	_check(false, "застряли в репликах")


func _select(key: String) -> bool:
	_check(not talk._overlay._counter.visible, "во время выбора видны только ответы")
	_check(talk._options.any(func(row): return row.key=="" and row.text=="Закончить разговор"), "выход из беседы с " + key)
	for i in talk._options.size():
		if talk._options[i].key == key:
			var event := InputEventMouseButton.new()
			event.pressed = true
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = talk._choice_rect(i).get_center()
			talk._input(event)
			if not _check(talk._current.get("mark") == key, "выбрали мышью " + key): return false
			var progress := "%d / %d" % [talk._overlay._message_index + 1, talk._overlay._messages.size()]
			_check(talk._overlay._counter.visible and talk._overlay._counter.text == progress, "после ответа вернулся счётчик реплик")
			seen[key] = true
			_finish()
			return true
	return _check(false, "нет " + key + " в " + str(talk._options))


func _resume() -> void:
	var state := world.save_state()
	var saved: Dictionary = model.s.duplicate(true)
	var speaker := talk._speaker
	var next := talk._index
	var items: Array = talk._options.duplicate(true)
	talk._overlay.finish()
	talk.free()
	_check(world.restore_state(state), "факты после загрузки")
	model.s = saved
	_create()
	_check(talk.start_room(world.screen) and talk._index == next and talk._speaker == speaker
		and talk._options == items, "возобновление реплики или списка")


func _go(path: String) -> bool:
	for cmd in path.split(" ", false):
		if not _check(not talk.visible, "свободное управление " + cmd): return false
		if cmd.begins_with(">"):
			if not _check(world.go(cmd.substr(1)), cmd): return false
			model.s.room = world.screen
			talk.start_room(world.screen)
		elif cmd.begins_with("o"):
			if not _check(talk.start(cmd), "НПС " + cmd): return false
		elif cmd == "!":
			if not _check(world.win_arena(), cmd): return false
		else:
			if not _check(world.resolve(cmd.trim_prefix("~"), cmd.begins_with("~")), cmd): return false
			talk.after_event(cmd.trim_prefix("~"))
		_finish()
	return true


func _new() -> void:
	world.new_game()
	model.restore({})
	left = ""


func _speakers() -> bool:
	for rows in talk.routes.script_lines.values():
		for pair in rows:
			var who: String = pair[0]
			_check(talk._face(who) != null and not talk._voice(who).is_empty(), who)
	_new()
	_check(_go(">ferry"), "у парома")
	_check(talk.start("o001") and talk._speaker == "Незнакомец", "до представления Рахна")
	_check(not str(talk._current.lines).to_lower().contains("журнал"), "при знакомстве нет выдачи")
	_check(talk._overlay == adventure.presentation_overlay() and adventure._input_suspended, "штатный Adventure")
	_check(talk._overlay._voice_event == &"dialogue.voice.rahn", "профиль Рахна")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_check(not world.has_fact("flag:journal"), "до передачи журнала")
	_resume()
	_finish()
	_check(not world.has_fact("flag:journal"), "до помощи Журнал остаётся у Рахна")
	_check(_go("o001 o001"), "обсуждаем берег")
	_check(left == "" and "S1.1/G1" in world.available_events() and "S1.1/S1" in world.available_events(), "оба ремонта доступны")
	_check(talk.start("o001") and left == "", "третий разговор ещё не окончен")
	_resume()
	_finish()
	_check(left == "shore" and world.has_fact("result:S1.1:o"), "согласие идти берегом")
	if not _go(">shore"): return false
	_check(world.go("vh") and talk.start_room("vh"), "вводная за столом")
	for who in ["Ирвель", "Варн", "Крон", "Бесцветный"]:
		_check(talk._speaker == who and talk._options.is_empty(), "вводная " + who)
		_key(KEY_ENTER)
		_key(KEY_ENTER)
	_check(not talk.visible and not talk.start_room("vh"), "свободный стол")
	return true


func _workshop() -> bool:
	for n in range(3):
		_new()
		var ferry: String = ["S1.1/G1", "S1.1/S1", "o001 o001 o001"][n]
		if not _go(">ferry o001 " + ferry): return false
		_check(not world.has_fact("item:Журнал"),"вручение на другом берегу")
		if not world.go("shore"): return false
		model.s.room = world.screen
		if not talk.start_room("shore"): return false
		var lines: Array = talk._current.lines
		_check(lines.has(talk.routes.script_lines["gift/"+Story.PATHS[n]][0]), "благодарность за выбранный способ")
		_check(lines.has(talk.routes.dialogs["ferry-journal"].lines[2]), "вручение Журнала")
		_resume()
		if n==1: _key(KEY_ESCAPE)
		else: _finish()
		_check(world.has_fact("flag:journal") and not talk.start_room("shore"), "без повторного вручения")
		if not _go(">vh"): return false
		if not _check(talk.start("o009"), "Ирвель"): return false
		var prefix := "[%s 1] " % ["Золотой", "Серый", "Другой"][n]
		for row in talk._options:
			if row.key.begins_with("counsel/"):
				_check(row.text.begins_with(prefix), "первый совет " + prefix)
			else:
				_check(not row.text.begins_with("["), "обычная тема без метки " + row.key)
		_key(KEY_ESCAPE)
		_check(world.reward(1) == "", "Esc не выбирает Путь")
		var path: String = Story.PATHS[n]
		if not talk.start("o009") or not _select("counsel/" + path): return false
		_check(world.reward(1) == path, "выбран Путь")
		_check(talk._options.any(func(row): return row.key=="song/"+path and row.text.begins_with(prefix)), "второй совет " + prefix)
		if not _select("song/" + path): return false
		_key(KEY_ESCAPE)
		var primary: String = ["o009", "o010", "o011"][n]
		var first: String = ["I", "V", "K"][n]
		if not talk.start(primary): return false
		_resume()
		if not _select("S2.1/" + first + "4"): return false
		_check(talk._partner == talk.routes.name_for(primary), "вставка не меняет собеседника")
		_key(KEY_ESCAPE)
		if not talk.start("o010"): return false
		_check(not talk._options.any(func(item): return item.key.ends_with("4")), "имя известно всему столу")
		_key(KEY_ESCAPE)
		if not talk.start(primary) or not _select("S2.1/" + first + "5"): return false
		_key(KEY_ESCAPE)
		for id in ["o009", "o010", "o011"]:
			if not talk.start(id): return false
			for key in world.topics(Speech.VioletFlow.HOSTS[id]):
				if not _select(key): return false
			_key(KEY_ESCAPE)
		_check(world.has_fact("flag:bench") and world.has_fact("flag:wait") and world.has_fact("flag:knock"), "верстак, уговор и обещание")
	return _go(">z11 0.1/M1 >vh >z01 pickup/o015 P1/K1 P1/K2 P1/F1 P1/K3 P1/F2 P1/R1 >vh")


func _ledger() -> bool:
	if not _go(">port o025 o029 >lev o030 L1/P1 o030 >stores o034 >z13 L1/K11 >stores >lev L1/P6"): return false
	if not _go(">stores >breakwater o045 L1/P7 >stores >lev >z14 L1/P8 L1/P9 >lev >stores"): return false
	if not world.resolve("L1/09") or not talk.after_event("L1/09"): return false
	_resume()
	for i in 12:
		if not talk.visible or talk._current.get("mark") != "L1/09": break
		_key(KEY_ENTER)
	if not _check(talk._current.get("mark") == "alone/L1/o", "после сделки остаётся Бесцветный"): return false
	_resume()
	_check(talk._partner.is_empty() and not talk._overlay._right.visible, "после загрузки купца нет в монологе")
	_key(KEY_ESCAPE)
	_check(talk.routes.heard("alone/L1/o") and not talk.after_event("L1/09"), "пропуск не повторяет сделку или монолог")
	if not _go(">port"): return false
	return _check(world.has_fact("result:L1:o") and talk.routes.heard("cart/o"), "тележка с оплаченной долей")


func _song() -> bool:
	# Ответ грузчиков, запев старика и разговор у лодки в шести порядках.
	for order in ["abc", "acb", "bac", "bca", "cab", "cba"]:
		_new()
		if not _go(">ferry o001 S1.1/G1 >shore >vh >port"): return false
		for action in order:
			var place := "port" if action == "a" else "song"
			if world.screen != place and not _go(">" + place): return false
			if not _go({"a":"o027", "b":"o067", "c":"o068"}[action]): return false
		if world.screen == "port" and not _go(">song"): return false
		if not order.ends_with("c"):
			if not _check(not talk.visible, "не подсказываем без обеих строк"): return false
			if not _go("o068"): return false
		_resume()
		if not _select("L2/G3"): return false
		if not _go("L2/G4"): return false
		_check(world.has_fact("result:L2:g"), "глаза вспыхнули разом " + order)
	return true


func _return_trip() -> bool:
	if not _go(">d02/entry >vout"): return false
	if not world.go("beacon"): return false
	model.s.room = world.screen
	if not talk.start_room(world.screen): return false
	_resume()
	_check(talk._current.get("mark") == "alone/L2/g" and talk._partner.is_empty(), "второй корабль после загрузки")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_check(talk._current.get("mark") == "0.2/P1" and talk._partner == "Рахн", "после монолога встречаем Рахна")
	_resume()
	_finish()
	_check(not talk.start_room(world.screen), "у маяка нет повторной встречи")
	if not _go("o084 0.2/K1 >z18 ~0.2/K2 >beacon 0.2/B1 0.2/R1"): return false
	_check(talk.routes.heard("0.2/K2"), "реакция на пролом")
	_check(world.travel("vh") and not talk.start_room("vh") and not talk.start("o010"), "Варн ушёл")
	_check(talk.start("o011"), "снова у Крона")
	_check(_select("S2.1/K2") and talk._partner == "Крон", "без вставки Варна")
	_key(KEY_ESCAPE)
	return true


func _landing() -> bool:
	if not world.load_data(Story.DATA, true): return false
	_new()
	model.s.room = world.screen
	if not talk.start_room(world.screen): return false
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_resume()
	_check(talk._index == 1 and talk._partner.is_empty() and talk._overlay._voice_event == &"dialogue.voice.colorless", "у корабля продолжается вторая реплика")
	_finish()
	if not _go(">bank >crash"): return false
	return _check(talk.routes.heard("alone/crash") and not talk.start_room(world.screen), "возврат на берег без повтора")
