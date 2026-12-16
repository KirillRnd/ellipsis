extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/chapter_speech_smoke.gd
## Проверяются именно реплики и условия, испытания и анимация здесь не запускаются.
const Model := preload("res://scripts/chapter/ChapterState.gd")
const Speech := preload("res://scripts/chapter/ChapterSpeech.gd")
const Sound := preload("res://scripts/chapter/ChapterSound.gd")

var adventure: Adventure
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
	adventure = preload("res://scenes/Adventure.tscn").instantiate()
	root.add_child(adventure)
	var inventory: Array[ResonatorInstance] = []
	adventure.configure_playable_scene({"id": "chapter", "external_background": true}, inventory)
	speech = Speech.new()
	root.add_child(speech)
	speech.setup(data, model, adventure)
	speech.ending_requested.connect(func(): events.append("end"))
	var bus := AudioServer.get_bus_index(&"Music")
	var count := AudioServer.get_bus_effect_count(bus)
	for id in ["bank", "ferry", "shore", "port", "camp", "siege", "hub", "varn", "recogn", "return"]:
		var room: Dictionary = data.rooms[id]
		sound.enter(id, room.disc, room.kind)
		_check(root.get_node("Audio").current_music_cue_id() == sound._music_for(id, room.disc, room.kind), "музыка " + id)
	for key in Sound.ACCENTS.keys() + Sound.EVENTS.keys(): sound.cue(key)
	for who in Speech.FACES:
		var texture := speech._face(who)
		_check(texture != null and texture.get_size().x > 0, "портрет " + who)
		if texture is AtlasTexture:
			_check(Rect2(Vector2.ZERO, texture.atlas.get_size()).encloses(texture.region), "область " + who)
	for d in data.dialogs.values():
		_voices(d.lines)
		for c in d.choices: _voices(c.lines + c.after)
	model.move("ferry")
	_check(speech.start_room("ferry") and speech._speaker == "Незнакомец", "Рахн ещё не представлен")
	await process_frame
	_check(AudioServer.get_bus_effect_count(bus) == count + 1, "приглушение")
	_check(not speech.start("ferry.01"), "ввод заблокирован")
	_check(speech._overlay == adventure.presentation_overlay() and adventure.is_playable_dialogue_active() and adventure._input_suspended, "штатный разговор Adventure")
	_check(speech._overlay._left.size == Vector2(462, 440) and speech._overlay._right.visible, "постановка пролога")
	_check(speech._overlay._voice_event == &"dialogue.voice.rahn", "голос Рахна")
	_key(KEY_SPACE)
	_check(speech._overlay._dialogue.visible_characters == -1, "первая команда раскрывает фразу")
	_key(KEY_ENTER)
	_check(speech._speaker == "Бесцветный", "вторая команда меняет говорящего")
	_finish_lines()
	_check(speech._options.is_empty() and not speech.visible, "без ручных записей")
	_check("ferry-journal/0" in model.s.spoken and model.has("Журнал"), "запись в Журнал")
	_check(not speech.start_room("ferry"), "знакомство не повторяется")
	_scenes()
	_outcomes()
	_conditions()
	_checkpoint()
	_responses()
	_decisions()
	_close()
	var missing := []
	for id in data.dialogs:
		if not reached.has(id): missing.append(id)
	_check(missing.is_empty(), "пропущены " + str(missing))
	speech.free()
	adventure.free()
	_check(AudioServer.get_bus_effect_count(bus) == count, "нет эффекта после выхода")
	sound.stop_all()
	sound.free()
	# MusicDirector has two fading tracks. Let the mixer drain both before
	# shutting down the headless audio driver.
	for i in 30:
		OS.delay_msec(10)
		await process_frame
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
	model.s.cleared.append("sea")
	speech.start_room("port")
	_at("vh")
	model.s.results.lev = "07"
	speech.start("vh.02")
	_at("town")
	model.s.bag.append("Распоряжение для караула")
	speech.start("town.06", "", "use", "Распоряжение для караула")
	_at("court")
	model.s.results.court = "18"
	speech.start("court.01")
	_at("war")
	model.s.bag.append("Бронзовая накладка")
	speech.start("war.01", "", "use", "Бронзовая накладка")
	_at("cat")
	model.s.results.cat = "31"
	model.s.bag.append("Мерка")
	speech.start("cat.01", "", "use", "Мерка")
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
		if n == "23": _check("1 мин" in speech._overlay._dialogue.text and "{" not in speech._overlay._dialogue.text, "время заезда")
		_close()
		if speech.flow._later(n): _check("after/" + n in model.s.spoken, "отложенный итог " + n)


func _conditions() -> void:
	_at("hub")
	speech.start_room("hub")
	_finish_lines()
	_check(not speech.flow._available("B01/0") and not model.has("Второй Синий Резонатор"), "прибор на столе")
	_key(KEY_ESCAPE)
	_check(not speech.visible and not adventure.is_playable_dialogue_active() and not adventure._input_suspended, "Esc возвращает управление Adventure")
	model.act("hub.02", "do")
	model.act("hub.03", "take")
	speech.start("hub.03", "", "take")
	_finish_lines()
	_check(model.has("Второй Синий Резонатор") and speech._options[0].key == "B01/1", "второй прибор при пропуске первого")
	_at("camp")
	model.act("camp.01", "do")
	speech.start("camp.01")
	_finish_lines()
	_check(speech._options.all(func(row): return row.key not in ["flag-reunion/3", "flag-reunion/4"]), "предметы с флага не выдаются в беседе")
	_key(KEY_1)
	_finish_lines()
	_key(KEY_1)
	_finish_lines()
	_check(not model.has("Запечатанное письмо") and not model.has("Первый Синий Резонатор"), "после вопросов вещи остаются на месте")
	_close()
	_touch("camp.03", "take", "", "flag-reunion/4")
	_touch("camp.02", "take", "", "flag-reunion/3")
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
	_check(not model.has("Ткань с вышитым знаком") and not model.has("Восковая лепёшка"), "оба рассказа без автосбора")
	_at("varn")
	_check(speech.start_room("varn"), "голос Варна до боя")
	_check(speech._overlay._voice_event == &"dialogue.voice.hollow_armor", "голос из пустого доспеха")
	_finish_lines()
	_check(speech._overlay._right.visible and speech._options[0].key == "B18/1", "Варн за перегородкой")
	_key(KEY_1)
	_finish_lines()
	_key(KEY_1)
	_finish_lines()
	_check(model.s.room == "varn" and events.is_empty(), "беседа не запускает сражение")
	_check(not speech.start_room("varn"), "повторный вход без долгого разговора")
	_at("varn")
	model.s.spoken.append("vh-varn/0")
	speech.start_room("varn")
	_finish_lines()
	_check(speech._options[0].key == "B18/0", "вспомнили разговор за столом")
	_at("race")
	model.s.spoken.append("B24")
	model.complete_trial("race", 63.7)
	_check(speech.start_room("race") and speech._current.mark == "B24/1", "остановка счётчика")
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
	_check(not speech.start("exit.01", "", "look"), "стекло фонаря можно осмотреть без разговора")
	_check(speech.address("exit.01", "Крон"), "Крон снова предлагает отправиться")
	_finish_lines()
	_key(KEY_2)
	_finish_lines()
	_check(events == ["end"], "отправление")


func _touch(id: String, verb: String, item: String, reaction: String) -> void:
	model.act(id, verb, item)
	_check(model.error.is_empty(), id + " — " + model.error)
	_check(speech.start(id, "", verb, item), "реакция " + reaction)
	_close()
	_check(reaction in model.s.spoken, "пометка " + reaction)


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
	_check(not speech.visible and model.s.bag.count("Журнал") == 1, "Журнал без кнопки")
	for i in 2:
		model.act("ferry.01", "do")
		_check(speech.start("ferry.01"), "разговор об обходе")
		_finish_lines()
		if i == 0: _check(speech.proposals("ferry.01").is_empty(), "рано уходить")
	_check(speech.proposals("ferry.01") == ["05"], "разрешено идти пешком")
	_key(KEY_DOWN)
	_reload()
	_check(speech._selected == 1 and speech._options[1].key == "", "восстановлен выбранный ответ")
	_click_answer(1)
	_check(not speech.visible and model.s.room == "ferry" and model.s.results.is_empty(), "можно пока остаться")
	model.act("ferry.01", "do")
	_check(speech.start("ferry.01") and not speech._options.is_empty(), "уход можно отложить")
	_click_answer(0)
	_reload()
	_finish_lines()
	_check(model.s.room == "shore" and model.s.results.get("ferry") == "05", "пешком")
	_check("story03-farewell" in model.s.spoken and not model.s.has("speech"), "прощание после восстановления")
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
	for key in ["B02/1", "B02/2", "B02/3", "B02/4", "B09/0", "B09/1", "B19/0", "B22/1", "B04/2", "B21/3", "flag-reunion/3", "flag-reunion/4", "ferry-journal/0", "ferry-journal/1"]:
		var snapshot := model.s.duplicate(true)
		speech.flow.answer(key)
		_check(model.s == snapshot, "нет скрытого действия " + key)
	speech.start("hub.02")
	_finish_lines()
	_click_answer(1)
	_finish_lines()
	_check("B17" in model.s.spoken, "Тиу о Варне")
	_close()
	model.s.room = "zoom-06"
	for i in [1,2,3]:
		_touch("zoom-06.0" + str(i), "take", "", "B02/" + str(i))
	model.s.room = "river"
	model.s.done.append("calibrated")
	_touch("river.06", "use", "Латунный язычок", "B04/2")
	_check(model.did("gauge") and not speech.flow._available("B07/1"), "запомнен язычок")
	_at("zoom-08")
	_touch("zoom-08.01", "take", "", "B09/0")
	model.s.bag.append("Ткань с вышитым знаком")
	_touch("zoom-08.04", "use", "Ткань с вышитым знаком", "B09/1")
	_check(not model.has("Слепок второго клейма"), "слепок не изготовлен разговором")
	_at("line")
	model.act("line.05", "look")
	speech.start("line.05", "", "look")
	_finish_lines()
	_check(not model.did("race_start") and not speech.visible, "осмотр не запускает гонку")
	_touch("line.05", "do", "", "B22/1")
	_check(model.did("race_start") and events.is_empty(), "пуск только с поля")
	_at("sluice")
	model.s.cleared.append("sluice")
	model.s.done.append("sluiceOpen")
	speech.start("sluice.03")
	_finish_lines()
	_check(not speech.visible and not model.s.results.has("river"), "затворы только с пульта")
	_at("cat")
	model.act("cat.01", "do")
	speech.flow.answer("B13/0")
	_check(not model.has("Мерка") and not model.has("Деревянная пята"), "вопрос не подбирает мерку")
	model.act("cat.03", "take")
	model.s.results.cat = "31"
	speech.start("cat.01")
	_check(model.has("Мерка"), "мерка остаётся при герое")
	_touch("cat.01", "use", "Мерка", "B16")
	_check(not model.has("Мерка"), "отдал мерку")


func _decisions() -> void:
	_at("stores")
	_check(speech.address("stores.05", "Разносчик"), "на пристани можно обратиться к разносчику")
	_check(speech._current.get("again") == "port-first/0", "на пристани вопрос о зерне без сцены с тележкой")
	_check(speech._speaker == "Бесцветный" and speech._partner == "Разносчик", "перед ответом разносчика прозвучал вопрос")
	_finish_lines()
	_check(not speech.visible and not speech.flow.heard("port-first/0"), "осмотр пристани оставляет тему в порту")
	for n in ["08", "09", "11", "12", "14", "15", "17", "18", "19", "28", "29"]:
		var goal: Dictionary = data.goals[n]
		_at(goal.room)
		model.s.bag.append_array(["Запечатанное письмо", "Дело", "Печать", "Бронзовая накладка"])
		model.s.saw.append("stores.01")
		model.s.done.append_array(["weigh", "lev.02", "lev.05", "song.01", "port.03", "song.07", "stores.04", "float", "court.01", "court.02", "war.01", "war.02", "war.03"])
		_check(n in speech.proposals(goal.target), "разрешённый исход " + n)
		_check(speech.start(goal.target), "начало беседы " + n)
		_finish_lines()
		var i := speech._options.find_custom(func(row): return row.number == n)
		_check(i >= 0 and not model.s.results.has(goal.start), "выбор отложен " + n)
		if i < 0: continue
		_check(speech._options[i].text != model.choice(n).label, "свои слова " + n)
		_click_answer(i)
		_finish_lines()
		_check(model.s.results.get(goal.start) == n and speech.proposals(goal.target).is_empty(), "выбор собеседника " + n)
