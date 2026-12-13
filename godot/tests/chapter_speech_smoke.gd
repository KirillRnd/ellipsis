extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/chapter_speech_smoke.gd
## Проверяются именно реплики и условия, испытания и анимация здесь не запускаются.
const Model := preload("res://scripts/chapter/ChapterState.gd")
const Speech := preload("res://scripts/chapter/ChapterSpeech.gd")
const Sound := preload("res://scripts/chapter/ChapterSound.gd")

var model: Model
var speech: Speech
var sound: Sound
var data: Dictionary
var events := []
var reached := {}
var checks := 0
var failures := 0


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress: progress.persistence_enabled = false
	call_deferred("_run")


func _run() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json"))
	model = Model.new(data)
	sound = Sound.new()
	root.add_child(sound)
	speech = Speech.new()
	root.add_child(speech)
	speech.setup(data, model)
	speech.travel_requested.connect(func(dest): events.append(dest))
	speech.boss_requested.connect(func(): events.append("boss"))
	speech.ending_requested.connect(func(): events.append("end"))
	speech.journal_requested.connect(func(): events.append("book"))
	var bus := AudioServer.get_bus_index(&"Music")
	var count := AudioServer.get_bus_effect_count(bus)
	for id in ["bank", "ferry", "shore", "port", "camp", "siege", "hub", "varn", "recogn", "return"]:
		var room: Dictionary = data.rooms[id]
		sound.enter(id, room.disc, room.kind)
		_check(root.get_node("Audio").current_music_cue_id() == sound._music_for(id, room.disc, room.kind), "музыка " + id)
	for key in Sound.ACCENTS.keys() + Sound.EVENTS.keys(): sound.cue(key)
	for who in Speech.FACES:
		var path: String = Speech.FACES[who][0]
		var texture := load(path) as Texture2D
		_check(texture != null and Rect2(Vector2.ZERO, texture.get_size()).encloses(Speech.FACES[who][1]), "портрет " + who)
	for d in data.dialogs.values():
		_voices(d.lines)
		for c in d.choices: _voices(c.lines + c.after)
	model.move("ferry")
	_check(speech.start_room("ferry") and speech._speaker == "Незнакомец", "Рахн ещё не представлен")
	await process_frame
	_check(AudioServer.get_bus_effect_count(bus) == count + 1, "приглушение")
	_check(not speech.start("ferry.01"), "ввод заблокирован")
	_key(KEY_SPACE)
	_check(speech._text.visible_characters == -1, "первая команда раскрывает фразу")
	_key(KEY_ENTER)
	_check(speech._speaker == "Бесцветный", "вторая команда меняет говорящего")
	_finish_lines()
	_check(speech._options.size() == 3, "два ответа у Журнала")
	_key(KEY_1)
	_finish_lines()
	_check(events == ["book"] and model.has("Журнал"), "запись в Журнал")
	_check(not speech.start_room("ferry"), "знакомство не повторяется")
	_scenes()
	_outcomes()
	_conditions()
	_checkpoint()
	_responses()
	_close()
	var missing := []
	for id in data.dialogs:
		if not reached.has(id): missing.append(id)
	_check(missing.is_empty(), "пропущены " + str(missing))
	speech.free()
	_check(AudioServer.get_bus_effect_count(bus) == count, "нет эффекта после выхода")
	sound.stop_all()
	sound.free()
	# MusicDirector has two fading tracks. Let the mixer drain both before
	# shutting down the headless audio driver.
	await create_timer(.72).timeout
	_check(root.get_node("Audio").get_active_voice_count() == 0, "освобождены звуки")
	print("chapter_speech_smoke: %d checks, %d dialogs, %d failures" % [checks, reached.size(), failures])
	quit(1 if failures else 0)


func _check(value: bool, tag: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("chapter_speech_smoke: " + tag)


func _voices(lines: Array) -> void:
	for row in lines:
		var actor: String = row[0]
		if actor == "Титр": continue
		var voice: StringName = Speech.VOICES.get(actor, &"")
		var profile: Dictionary = InterludeOverlay.VOICE_PROFILES.get(voice, {})
		_check(not profile.is_empty() and root.get_node("Audio").has_event(profile.event), "голос " + actor)


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	root.push_input(key)


func _click_answer(i: int) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = speech._choice_rect(i).get_center()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse, true)


func _finish_lines() -> void:
	var guard := 0
	while speech.visible and speech._options.is_empty() and guard < 100:
		speech.advance()
		guard += 1
	_check(guard < 100, "конец реплики")


func _close() -> void:
	speech.skip()
	for key in model.s.spoken:
		var id: String = key.get_slice("/", 0)
		if data.dialogs.has(id): reached[id] = true


func _at(room: String) -> void:
	_close()
	model.restore({})
	model.s.room = room
	model.s.seen.append(room)
	events.clear()


func _scenes() -> void:
	for id in data.rooms:
		_at(id)
		speech.start_room(id)
		_close()
		for x in data.rooms[id].items:
			for verb in ["look", "do"]:
				_at(id)
				model.s.cleared.append(id)
				if id == "secret": model.s.done.append("slab")
				if id == "sluice": model.s.done.append("sluiceOpen")
				if id == "fight": model.s.done.append("rescue")
				if id == "gates": model.s.bag.append("Запечатанное письмо")
				if id == "lev": model.s.bag.append("Выцветшая нить")
				if id == "varn": model.s.cleared.clear()
				model.act(x.id, verb)
				if model.error.is_empty():
					speech.start(x.id, "", verb)
					_close()
	_at("port")
	model.s.done.append("landed")
	speech.start_room("port")
	_at("vh")
	model.s.results.lev = "07"
	speech.start("vh.02")
	_at("town")
	model.s.bag.append("Распоряжение для караула")
	speech.start("town.06")
	_at("court")
	model.s.results.court = "18"
	speech.start("court.01")
	_at("war")
	model.s.bag.append("Бронзовая накладка")
	speech.start("war.01")
	_at("cat")
	model.s.results.cat = "31"
	model.s.bag.append("Мерка")
	speech.start("cat.01")
	_at("varn")
	model.s.cleared.append("varn")
	speech.start_room("varn")
	_at("vault")
	model.s.done.append("ties")
	speech.start("vault.02")


func _outcomes() -> void:
	for n in data.goals:
		var goal: Dictionary = data.goals[n]
		_at(goal.room)
		_check(not speech.start(goal.target, n), "чужой исход " + n)
		model.s.results[goal.start] = n
		_check(speech.start(goal.target, n), "реплики при выборе " + n)
		_close()
		_check(not speech.start(goal.target, n), "повтор исхода " + n)
		model.s.room = goal.witness
		model.s.race_time = 64.55
		speech.start_room(goal.witness)
		if n == "23": _check("1 мин" in speech._text.text and "{" not in speech._text.text, "время заезда")
		_close()
		if speech.flow._later(n): _check("after/" + n in model.s.spoken, "отложенный итог " + n)


func _conditions() -> void:
	_at("hub")
	speech.start_room("hub")
	_finish_lines()
	_key(KEY_1)
	_finish_lines()
	_check(model.has("Второй Синий Резонатор") and speech._options[0].key == "B01/1", "второй прибор при пропуске первого")
	_key(KEY_ESCAPE)
	_check(not speech.visible, "Esc")
	_at("camp")
	model.act("camp.01", "do")
	speech.start("camp.01")
	_finish_lines()
	_key(KEY_4)
	_check(model.has("Запечатанное письмо"), "письмо от Рахна")
	_close()
	model.move("gates")
	speech.start("gates.06")
	_finish_lines()
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(model.s.results.get("camp") == "15" and not model.has("Запечатанное письмо"), "передача письма")
	_close()
	_check(not speech.start("gates.01"), "после передачи старые вопросы скрыты")
	_at("war")
	model.act("war.01", "do")
	speech.start("war.01")
	_finish_lines()
	_key(KEY_1)
	_finish_lines()
	_key(KEY_1)
	_check(model.has("Ткань с вышитым знаком") and model.has("Восковая лепёшка"), "оба рассказа")
	_at("varn")
	_check(not speech.flow._available("B18/0"), "стук без обещания")
	model.s.spoken.append("vh-varn/0")
	_check(speech.flow._available("B18/0"), "обещание Варна")
	speech.start("varn.01")
	_finish_lines()
	_key(KEY_4)
	_finish_lines()
	_check(events == ["boss"], "вход к Варну")
	_at("fight")
	_check(not speech.start("fight.01"), "Крон ещё не вмешался")
	_check(not speech.flow._available("B27/0"), "Крон не обещал")
	model.s.spoken.append("vh-cron/0")
	_check(speech.flow._available("B27/0"), "обещание Крона")
	_at("return")
	_check(not speech.flow._available("B28/1"), "незакрытая запись Варна")
	model.s.spoken.append("after/B19/0")
	_check(speech.flow._available("B28/1"), "Тиу закрыл вторую строку")
	_at("exit")
	speech.start_room("exit")
	_finish_lines()
	_key(KEY_1)
	_finish_lines()
	_check(events.is_empty() and not speech.visible, "остаться у фонаря")
	speech.start("exit.01", "", "look")
	_finish_lines()
	_key(KEY_2)
	_finish_lines()
	_check(events == ["end"], "отправление")


func _reload() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(model.s))
	_check(not JSON.stringify(saved.speech).contains("lines"), "в сохранении только ключи диалогов")
	speech.skip()
	events.clear()
	model.restore(saved)
	_check(speech.start_room(model.s.room), "восстановление диалога в " + model.s.room)


func _checkpoint() -> void:
	_at("bank")
	model.move("ferry")
	speech.start_room("ferry")
	for i in range(12): speech.advance()
	_reload()
	_check(speech._index == 6 and speech._speaker == "Рахн", "восстановлена текущая фраза")
	_finish_lines()
	_key(KEY_DOWN)
	_reload()
	_check(speech._selected == 1 and speech._options[1].key == "ferry-journal/1", "восстановлен выбранный ответ")
	_click_answer(0)
	_reload()
	_finish_lines()
	_check(events == ["book"] and not model.s.has("speech"), "продолжение после реплики и очистка")
	for n in ["", "", "05"]:
		model.act("ferry.01", "do")
		_check(speech.start("ferry.01", n), "разговор об обходе")
		_finish_lines()
	_check(model.s.room == "shore" and model.s.results.ferry == "05", "пешком")
	_at("camp")
	model.act("camp.02", "take")
	model.move("gates")
	speech.start("gates.06")
	_finish_lines()
	_click_answer(0)
	_reload()
	_finish_lines()
	_check(not model.has("Запечатанное письмо") and model.s.results.camp == "14", "одно письмо после загрузки")


func _responses() -> void:
	_at("hub")
	model.s.saw.append("district.01")
	model.act("hub.02", "do")
	for key in ["B02/1", "B02/2", "B02/3"]:
		speech.flow.answer(key)
		_check(model.error.is_empty() and model.s.room == "hub", "стойка Тиу " + key)
	for thing in ["Латунный язычок", "Футляр от стекла", "Короткая цепочка"]:
		_check(model.has(thing), "подарок Тиу " + thing)
	model.s.room = "river"
	model.s.done.append("calibrated")
	speech.flow.answer("B04/2")
	_check(model.did("gauge") and speech.flow._available("B07/0") and not speech.flow._available("B07/1"), "запомнен язычок")
	_at("line")
	model.act("line.05", "look")
	speech.start("line.05", "", "look")
	_finish_lines()
	_key(KEY_ESCAPE)
	_check(not model.did("race_start") and events.is_empty(), "отмена у старта")
	speech.start("line.05", "", "look")
	_click_answer(1)
	_finish_lines()
	_check(model.did("race_start") and events == ["race"], "пуск только по выбору")
	_at("sluice")
	model.s.cleared.append("sluice")
	model.s.done.append("sluiceOpen")
	speech.start("sluice.03")
	_finish_lines()
	_check(speech._options[2].key == "B06/0", "все затворы")
	_click_answer(2)
	_finish_lines()
	_check(model.s.results.get("river") == "26" and not model.did("gauge"), "один исход на Шлюзе")
	_at("cat")
	model.act("cat.01", "do")
	speech.flow.answer("B13/0")
	_check(model.has("Мерка") and model.has("Деревянная пята"), "мерка")
	model.s.results.cat = "31"
	speech.start("cat.01")
	_check(not model.has("Мерка"), "возврат мерки")
