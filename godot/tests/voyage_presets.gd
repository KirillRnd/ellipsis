extends SceneTree
## --headless --fixed-fps 60 --path godot --script res://tests/voyage_presets.gd
const Presets := preload("res://scripts/developer/VoyagePresets.gd")
const Dialogue := preload("res://scripts/adventure/PrologueVoyageDialogue.gd")

var checks := 0
var failures := 0
var settings: SettingsMenu
var progress: ProgressState


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		push_error("voyage_presets: " + label)
	return value


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _run() -> void:
	settings = root.get_node("Settings")
	progress = root.get_node("Progress")
	progress.persistence_enabled = false
	var language := settings.current_language
	settings.current_language = "ru"
	_presets()
	_topics()
	await _departure()
	settings.current_language = language
	if current_scene != null: unload_current_scene()
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	for i in 16:
		OS.delay_msec(10)
		await process_frame
	print("voyage_presets: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _presets() -> void:
	_check(Presets.snapshot("voyage:missing").is_empty(), "неизвестная сцена")
	var rows := Presets.catalogue()
	_check(rows.size() == 17 and rows[0].id == "voyage:home", "каталог пролога")
	_check(Presets.thumbnail("voyage:winch") == Presets.thumbnail("voyage:ship"), "лебёдка на общем плане палубы")
	_check(Presets.thumbnail("voyage:third") == Presets.thumbnail("voyage:camp"), "извлечение на общем плане лагеря")
	for row in rows:
		_check(Presets.thumbnail(row.id) != null, "миниатюра " + row.id)
		for mode in ["entry", "interactive", "after"]:
			var state := Presets.snapshot(row.id, mode)
			if mode == "after" and row.id == "voyage:flight":
				_check(state.is_empty(), "после перелёта начинается глава")
				continue
			if not _check(not state.is_empty(), row.id + " " + mode): continue
			_check(state.done.has("crossbar") == state.done.has("a3"), "Ковырялка с конца третьего испытания " + row.id)
			_check(not state.done.has("third") or state.done.has("crossbar"), "для помоста нужна Ковырялка " + row.id)
			if row.id == "voyage:third":
				_check(state.at == "camp" and state.done.has_all(["sail","a3","crossbar"]), "помост после уклонения от обломков")
				_check(state.done.has("third") == (mode == "after"), "третий прибор снимается игроком")
				var camp := Presets.Places.new().make("camp", state.done, false)
				_check(not camp.items.any(func(item): return item.id == "range"), "после третьего испытания круг опустел")
				_check(camp.items.any(func(item): return item.id == "third" and item.pry_action == "extract") == (mode != "after"), "Ковырялкой можно снять оставшийся прибор")
			if row.id == "voyage:winch":
				_check(row.kind == "place" and state.at == "ship", "палуба при сборке и после подъёма")
				_check(state.done.has_all(["a2","part","handle","pin"]), "уже пройдено второе испытание, все детали в наличии")
				_check(state.done.has("sail") == (mode == "after"), "подъём паруса только по завершении")
				_check(not state.done.has("third") and Presets.Places.trial_ready(state.done) == (mode == "after"), "поднятый парус открывает проход через обломки")
				_check(state.done.has("taut") == (mode == "after"), "до подъёма паруса нужно покрутить рукоять")
				_check(Presets.Places.carried(state.done).size() == (3 if mode == "entry" else 0), "детали в Сумке или уже на лебёдке")
			if row.id == "voyage:a3":
				_check(state.done.has_all(["sail","first","second"]) and not state.done.has("third"), "третье испытание с двумя Фиолетовыми")
				_check(state.done.has("crossbar") == (mode == "after"), "в круге предстоит подобрать Ковырялку")
			if row.id == "voyage:pair":
				_check(state.done.has_all(["sail","a3","crossbar","third"]), "на совместный залп с полным Чертежом")
			if mode != "after":
				_check("voyage:" + Presets.screen(state.at, state.done) == row.id, "место " + row.id)
			Presets.prepare(progress, state)
			_check(progress.snapshot(Presets.KEY) == state, "снимок " + row.id)
			var lesson := PrologueTutorialCatalog.for_voyage(state.at, state.done)
			if row.id in ["voyage:a3", "voyage:third"]:
				var key := "movement" if state.at == "a3" else ("trio" if state.done.has("third") else "pry")
				_check(lesson.get("id","") == "prologue.voyage." + key, "порядок обучения " + key)
			if not lesson.is_empty():
				_check(progress.is_tutorial_completed(StringName(lesson.id)) == (mode == "interactive"),
						"обучение при входе и свободное управление в режиме действия " + row.id)
			var ids: Array = progress.snapshot(&"blueprint.layout").vertex_instance_ids
			if state.done.has("replace"):
				_check(ids == ["player-violet-tyrian", "player-violet-lissajous", "player-violet-third"], "наследство")
			else:
				for i in 3:
					var have: bool = ["first", "second", "third"][i] in state.done
					_check(ids[i] == ("voyage-f%d" % (i + 1) if have else ""), "вершина %d в %s" % [i, row.id])
	progress.reset_for_new_game(false)


func _topics() -> void:
	var talk := Dialogue.new()
	root.add_child(talk)
	var replies := []
	var completed := []
	talk.finished.connect(func(result): replies.append(result))
	talk.topic_finished.connect(func(i): completed.append(i))
	talk.begin("talk")
	var overlay := talk._overlay
	_check(overlay._answer_count == 2, "нет отплытия до пробы")
	_key(KEY_3)
	_check(talk.active() and replies.is_empty(), "цифра вне списка не принимает решение")
	_key(KEY_1)
	_check(talk.snapshot().page == "request" and overlay._full_dialogue_text == Dialogue.ASK[0], "ученик сам просит его проэкзаменовать")
	for line in 2:
		if overlay.is_typing(): _key(KEY_SPACE)
		_key(KEY_ENTER)
	if not _check(overlay._answer_count == 6, "пять тем и выход"):
		talk.free()
		return
	for topic in 5:
		var choice := overlay.answer_rect(topic)
		_check(overlay._panel.get_global_rect().encloses(choice), "пункт %d внутри панели" % topic)
		_click(choice.get_center())
		if not _check(overlay._messages.size() == 5 and talk.snapshot().topic == topic, "тема %d" % topic): break
		for line in 5:
			var text: String = Dialogue.TOPICS[topic][line][0]
			_check(overlay._full_dialogue_text == text, "Д–01.%d, реплика %d" % [topic + 1, line + 1])
			_check(overlay._voice_event == (&"dialogue.voice.colorless" if line % 2 == 0 else &"dialogue.voice.astarim"), "голос")
			if topic == 2 and line == 2:
				var saved: Dictionary = JSON.parse_string(JSON.stringify(talk.snapshot()))
				talk.skip()
				talk.begin(saved.kind, saved)
				_check(overlay._message_index == line and overlay._full_dialogue_text == text, "возврат к ответу про диски")
				settings.current_language = "en"
				settings.language_changed.emit("en")
				_check(overlay._full_dialogue_text == Dialogue.TOPICS[topic][line][1], "смена языка на реплике")
				settings.current_language = "ru"
				settings.language_changed.emit("ru")
			_key(KEY_SPACE)
			_key(KEY_ENTER)
		_check(talk.active() and overlay._answer_count == 6 and talk.snapshot().selected == topic, "возврат к списку")
	_check(completed == [0, 1, 2, 3, 4], "все темы доступны, прерванный ответ не засчитан дважды")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(talk.snapshot().page == "grade" and overlay._messages.size() == 3, "Астарим поддерживает заблуждение об экзамене")
	for line in 3:
		if overlay.is_typing(): _key(KEY_SPACE)
		_key(KEY_ENTER)
	_check(not talk.active() and replies == ["talk", "talk"], "выход возвращает управление")
	for pair in [["loss", 2], ["legacy", 2], ["map", 3]]:
		talk.begin(pair[0])
		_check(overlay._messages.size() == pair[1] and not overlay._right.visible, "монолог " + pair[0])
		talk.skip()
	talk.free()


func _departure() -> void:
	# На палубе проверяем настоящий залп, автоматический разговор и выбор
	# новой строки, не вызывая oath или обработчик завершения вручную.
	var preview := root.get_node("ScenePreview")
	var before := progress.serialize()
	if not _check(preview.launch({"group": "voyage", "id": "voyage:pair", "mode": "entry"}), "вход в 4.1"): return
	for i in 40:
		await process_frame
		if not preview._busy: break
	if not _check(current_scene != null and current_scene.scene_file_path == Presets.SCENE, "сцена из каталога"): return
	var talk := current_scene.get("talk") as Dialogue
	var world := current_scene as PrologueFourRooms
	var deck := world.adventure
	var volleys := []
	deck.resonance_field().volley_fired.connect(func(fronts): volleys.append(fronts.size()))
	for i in 160:
		await process_frame
		if not deck._input_suspended: break
	if not _check(volleys == [1] and not current_scene.get("done").has("test"), "учитель стреляет первым"): return
	var bow := deck.to_local(deck.item_by_id(&"bow").center_position())
	if not _check(deck.place_selected_resonator(bow + Vector2.UP * 64), "первый Ф у носа"): return
	await create_timer(ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN + .1).timeout
	if not _check(deck.place_selected_resonator(bow + Vector2.DOWN * 64), "второй Ф у носа"): return
	if not _check(deck.resonance_field().fire_volley() and volleys == [1, 3], "совместный залп"): return
	for i in 200:
		await process_frame
		if current_scene.get("done").has("test") and talk.active(): break
	if not _check(current_scene.get("done").has("test") and talk.snapshot().get("page") == "ready", "проба сразу открывает разговор"): return
	_check(deck._input_suspended and talk._overlay._full_dialogue_text.begins_with("Ещё немного"), "реплика в диалоге")
	var mentor := world.adventure.item_by_id(&"astarim")
	if not _check(is_instance_valid(mentor) and not mentor.is_visible_in_tree(), "на палубе нет дубликата Астарима"): return
	for i in 2:
		if talk._overlay.is_typing(): _key(KEY_ENTER)
		_key(KEY_ENTER)
	if not _check(talk.active() and talk._overlay._answer_count == 3, "добавилась строка об отплытии"): return
	_key(KEY_1)
	for i in 2:
		if talk._overlay.is_typing(): _key(KEY_ENTER)
		_key(KEY_ENTER)
	if not _check(talk.snapshot().page == "topics" and talk._overlay._answer_count == 6, "пять вопросов об Эллипсе перед отплытием"): return
	_key(KEY_6)
	if not _check(talk.snapshot().page == "main" and talk._overlay._answer_count == 3, "после вопросов снова можно отплыть"): return
	_key(KEY_2)
	await process_frame
	_check(not talk.active() and not current_scene.get("done").has("oath"), "после отказа сходни на месте")
	mentor = world.adventure.item_by_id(&"astarim")
	_check(mentor.is_visible_in_tree(), "Астарим вернулся на палубу")
	_click(mentor.center_position())
	await process_frame
	_check(talk.snapshot().page == "main", "начало разговора не повторяется")
	_click(talk._overlay.answer_rect(2).get_center())
	await process_frame
	if not _check(talk.snapshot().get("kind") == "oath", "фраза открыла последний разговор"): return
	var lines := talk._overlay._messages
	_check(lines[0].text.ru == Dialogue.DEPART[0] and "отплываем" not in lines[0].text.ru, "выбранная строка произносится без повтора вопроса")
	var ceremony: Array = PrologueFourRoomCatalog.story09_dialogue("prologue.astarim.battle.entry").messages
	_check(lines.slice(-9) == ceremony, "все девять авторских реплик клятвы без изменений")
	# Снимок создаёт сама сцена после реплики. Перезапускаем её через
	# штатное восстановление прогресса, без повторного применения пресета.
	for i in 2:
		if talk._overlay.is_typing(): _key(KEY_ENTER)
		_key(KEY_ENTER)
	for i in 2: await process_frame
	var stored := progress.snapshot(Presets.KEY)
	_check(stored.at == "ship" and stored.done.has("oath") and stored.dialogue == talk.snapshot(), "снимок при клятве")
	_check(stored.dialogue.index == 2 and talk._stone.is_visible_in_tree(), "камень на Карте")
	var encoded := var_to_bytes(progress.serialize())
	progress.restore(bytes_to_var(encoded), false)
	if not _check(reload_current_scene() == OK, "перезагрузка перед поединком"): return
	await scene_changed
	world = current_scene as PrologueFourRooms
	talk = current_scene.get("talk") as Dialogue
	if not _check(talk.snapshot() == stored.dialogue, "восстановление сцены на реплике клятвы"): return
	_check(world._equipped_resonators().size() == 3 and talk._stone.is_visible_in_tree(), "сохранены приборы, Карта и камень")
	for i in range(talk._overlay._message_index, lines.size()):
		if talk._overlay.is_typing(): _key(KEY_ENTER)
		_key(KEY_ENTER)
	for i in 3: await process_frame
	_check(current_scene.get("at") == "duel" and world._arena_active and not talk.active(), "после клятвы А–04")
	_key(KEY_F6)
	for i in 10: await process_frame
	_check(not preview.active and progress.serialize() == before, "возврат из каталога сохранил прежний прогресс")
