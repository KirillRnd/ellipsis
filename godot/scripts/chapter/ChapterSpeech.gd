extends Control
## События и условия — ChapterSpeechFlow. Здесь только показ реплик,
## псевдоречь, управление и передача управления обратно игровой сцене.

signal finished
signal changed
signal cast_changed
signal ending_requested

const Locals := preload("res://scripts/chapter/LocalPortraits.gd")
const Flow := preload("res://scripts/chapter/ChapterSpeechFlow.gd")
const HERO := "Бесцветный"
const VOICES := {
	"Бесцветный": &"colorless", "Незнакомец": &"rahn", "Рахн": &"rahn",
	"Крон": &"cron", "Варн": &"varn", "Ирвель": &"irvel", "Орум": &"orum",
	"Тиу": &"tiu", "Рыцарь Двух Фонарей": &"golden",
	"Красильщик": &"violet", "Грузчик": &"varn", "Носильщик": &"cron",
	"Гребец": &"irvel", "Гребцы": &"cron", "Старый кормчий": &"astarim",
	"Кормчий": &"violet", "Купец": &"orum", "Разносчик": &"tiu",
	"Начальник дозора": &"golden", "Защитник": &"irvel", "Красный": &"rahn",
	"Писец": &"irvel", "Посыльный": &"tiu", "Стражник": &"cron",
	"Сановник": &"golden", "Чиновник": &"violet", "Хозяин мастерской": &"orum",
	"Хозяйка мастерской": &"tiu", "Хозяйка первого дома": &"violet",
	"Хозяин второго дома": &"irvel", "Каменщик": &"varn", "Проводник": &"tiu"
}
const INTERLUDE := preload("res://scenes/InterludeOverlay.tscn")
const FACES := {
	"Бесцветный": InterludeCatalog.COLORLESS, "Крон": InterludeCatalog.CRON,
	"Незнакомец": InterludeCatalog.RAHN, "Рахн": InterludeCatalog.RAHN,
	"Варн": "warn", "Ирвель": "irvel", "Орум": "orum", "Тиу": "tiu",
	"Купец": "merchant", "Носильщик": "porter", "Начальник дозора": "guard",
	"Рыцарь Двух Фонарей": "knight"
}

var flow: Flow
var _adventure: Adventure
var _overlay: InterludeOverlay
var _audio: AudioRuntime
var _settings: Node
var _duck: AudioEffectAmplify
var _fade: Tween
var _cast: Dictionary
var _portraits := {}
var participants: Array[String] = []
var _partner := ""
var _speaker := ""
var _queue := []
var _current := {}
var _options := []
var _index := 0
var _selected := 0
var _panel_open := false


func _ready() -> void:
	hide()
	name = "ChapterSpeech"
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_audio = get_node_or_null("/root/Audio") as AudioRuntime
	_settings = get_node_or_null("/root/Settings")


func setup(data: Dictionary, model: RefCounted, adventure: Adventure = null) -> void:
	flow = Flow.new(data, model)
	_cast = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/art.json")).actors
	_adventure = adventure
	if _adventure != null:
		_overlay = _adventure.presentation_overlay()
	else:
		_overlay = INTERLUDE.instantiate()
		add_child(_overlay)


func is_active() -> bool:
	return visible


func proposals(point_id: String) -> Array:
	return flow.proposals(point_id)


func start(point_id: String, number := "", verb := "do", item := "") -> bool:
	if visible: return false
	return _begin(flow.contact(point_id, number, verb, item))


func address(point_id: String, who: String) -> bool:
	if visible or who.is_empty(): return false
	return _begin(flow.address(point_id, who))


func start_room(room_id: String) -> bool:
	if visible: return false
	var saved: Dictionary = flow.s.get("speech", {})
	flow.s.erase("speech")
	if saved.get("room") == room_id:
		var parts := flow.resume(saved.get("parts", []))
		# После согласия идти пешком сохранение уже на том берегу.
		# Игра из меню должна продолжить и незаконченный разговор, и прощание.
		if room_id == "shore" and not parts.is_empty() and parts[0].get("mark") == "story03-ferry/6":
			parts.append_array(flow.opening(room_id))
		if _begin(parts, saved): return true
	return _begin(flow.opening(room_id))


func _remember() -> void:
	var parts := []
	for part in [_current] + _queue:
		var token: Dictionary = part.duplicate()
		token.erase("lines")
		parts.append(token)
	flow.s.speech = {"room": flow.s.room, "parts": parts, "index": _index,
		"selected": _selected, "partner": _partner}


func _begin(parts: Array, saved := {}) -> bool:
	if parts.is_empty(): return false
	_queue = parts
	participants.clear()
	_partner = saved.get("partner", "")
	if not _next(saved): return false
	show()
	_duck_music(true)
	return true


func _next(saved := {}) -> bool:
	_options.clear()
	while not _queue.is_empty():
		_current = _queue.pop_front()
		if _current.has("lines"):
			if flow.heard(_current.mark): continue
			_index = clampi(int(saved.get("index", 0)), 0, _current.lines.size() - 1)
			_present()
			return true
		if _current.has("ask"):
			_options = flow.options(_current.ask)
			if _options.is_empty(): continue
			if not _options.any(func(row): return row.key in flow.LEAVE):
				var wait := "Погоди. Дай ещё разок попробую." if _current.ask == "story03-ferry" else "Закончить разговор"
				_options.append({"key": "", "text": wait, "number": ""})
			_selected = clampi(int(saved.get("selected", 0)), 0, _options.size() - 1)
			_index = 0
			_present()
			return true
		_finish(_current)
		return false
	if visible: _finish()
	return false


func _voice(who: String) -> StringName:
	if who == "Варн" and flow.s.room == "varn": return &"hollow_armor"
	return VOICES.get(who, &"")


func _face(who: String) -> Texture2D:
	var asset: String = FACES.get(who, "")
	if asset.is_empty(): return Locals.portrait(who)
	if who == "Крон" and flow.s.room in ["return", "exit"]:
		asset = "res://chapter/changes/cron_after.png"
	if not _portraits.has(asset):
		if _cast.has(asset):
			var region := AtlasTexture.new()
			var rect: Array = _cast[asset].rect
			region.atlas = load(_cast[asset].path)
			region.region = Rect2(rect[0], rect[1], rect[2], rect[3])
			_portraits[asset] = region
		else:
			_portraits[asset] = load(asset)
	return _portraits[asset]


func _line_text(row: Array, i: int) -> String:
	var sentence := flow.spoken_line(_current.mark, i, row[1])
	if "{время_круга}" in sentence:
		var elapsed := float(flow.s.get("race_time", 0.0))
		if elapsed <= 0.0: return "Бесцветный, первое место! Прошу победителя принять ленту."
		var clock := "%d мин %05.2f с" % [floori(elapsed / 60), fmod(elapsed, 60.0)]
		return sentence.replace("{время_круга}", clock)
	return sentence


func _actor_ids() -> Array:
	var actors := ["colorless"]
	for who in participants:
		var id: String = FACES.get(who, who)
		actors.append(id.get_file().get_basename())
	return actors


func _portrait_fraction(_who: String) -> float:
	return .64


func _faces_right(who: String) -> bool:
	return Locals.faces_right(who)


func _present() -> void:
	_stop_voice()
	var messages := []
	var rows: Array = _current.get("lines", [[HERO, ""]])
	var right := _partner
	for row in rows:
		if row[0] != HERO:
			right = row[0]
			break
	if right.is_empty() and _current.has("ask"):
		for row in flow.dialogs[_current.ask].lines:
			if row[0] != HERO:
				right = row[0]
				break
	for i in rows.size():
		var row: Array = rows[i]
		var who: String = row[0]
		if who != HERO: right = who
		if not right.is_empty() and right not in participants:
			participants.append(right)
		var art := _face(right)
		var message := {
			"speaker": "" if who == "Титр" else who, "voice": _voice(who),
			"text": _line_text(row, i) if _options.is_empty() else "",
			"right_portrait": InterludeOverlay.crop_portrait(art, _portrait_fraction(right)) if art != null else null,
			"portrait_voices": [&"colorless", _voice(right)], "silent": who == "Титр",
			"right_flip_h": _faces_right(right), "partner": right
		}
		if not _options.is_empty():
			var answers := []
			for answer in _options: answers.append(answer.text)
			message.answers = answers
			message.selected = _selected
		messages.append(message)
	cast_changed.emit()
	var config := {"in_field": true, "left": _face(HERO), "portrait_crop_fraction": .64,
		"bottom_inset": SceneUiContract.DETAIL_BACK.size.y if str(flow.s.room).begins_with("z") or flow.s.room == "secret" else 0.0,
		"actors": _actor_ids(),
		"messages": messages, "start_index": _index}
	# Adventure приостанавливает взаимодействия один раз на всю беседу.
	# У ветвления меняются только сообщения в уже открытом InterludeOverlay.
	_overlay.set_process_input(false)
	if _adventure != null and not _adventure.is_playable_dialogue_active():
		_adventure.show_playable_dialogue(config, "ru")
	else:
		_overlay.show_interlude(config, "ru")
	_current_message()


func _current_message() -> void:
	_speaker = _overlay._speaker.text
	_partner = _overlay._messages[_index].partner
	_remember()


func advance() -> void:
	if not visible: return
	if not _options.is_empty():
		_select(_selected)
	elif _overlay.is_typing():
		_overlay.advance()
		_stop_voice()
	elif _index + 1 < _current.lines.size():
		_stop_voice()
		_index += 1
		_overlay.advance()
		_current_message()
	else:
		flow.mark(_current.mark)
		_next()


func _select(i: int) -> void:
	if i < 0 or i >= _options.size(): return
	var key: String = _options[i].key
	if key.is_empty():
		_finish()
		return
	var follow := flow.answer(key)
	if key in flow.LEAVE or flow.is_resolution(key): _queue.clear()
	_queue = follow + _queue
	_next()
	if visible: changed.emit()


func skip() -> void:
	if not visible: return
	# Esc не выбирает ответ. Уже принятое решение сохраняется.
	var event := {}
	for part in [_current] + _queue:
		if part.has("mark"):
			flow.mark(part.mark)
		elif not part.has("ask"):
			event = part
			break
	_finish(event)


func _finish(event := {}) -> void:
	flow.s.erase("speech")
	hide()
	_stop_voice()
	_duck_music(false)
	_overlay.finish()
	_overlay.set_process_input(true)
	_queue.clear()
	_options.clear()
	_current = {}
	finished.emit()
	if event.has("ending"): ending_requested.emit()


func _stop_voice() -> void:
	if is_instance_valid(_audio): _audio.stop_group(&"dialogue.voice")


func _duck_music(active: bool) -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	if bus < 0: return
	if _duck == null:
		if not active: return
		_duck = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(bus, _duck)
	if is_instance_valid(_fade): _fade.kill()
	_fade = create_tween()
	_fade.tween_property(_duck, "volume_db", -5.0 if active else 0.0, .13 if active else .42)
	if not active: _fade.tween_callback(_release_duck)


func _release_duck() -> void:
	if _duck == null: return
	var bus := AudioServer.get_bus_index(&"Music")
	if bus >= 0:
		for i in range(AudioServer.get_bus_effect_count(bus)):
			if AudioServer.get_bus_effect(bus, i) == _duck:
				AudioServer.remove_bus_effect(bus, i)
				break
	_duck = null


func _exit_tree() -> void:
	_release_duck()
	if visible:
		_stop_voice()
		if is_instance_valid(_overlay): _overlay.set_process_input(true)


func set_panel_open(open: bool) -> void:
	if not visible or open == _panel_open: return
	_panel_open = open
	_overlay.visible = not open
	_overlay.set_process(not open)


func _input(event: InputEvent) -> void:
	if not visible or _panel_open: return
	if not GlobalNavigationHud.document_for(event).is_empty(): return
	if event.is_action_pressed(&"toggle_pause_menu") and not (event is InputEventKey and event.keycode==KEY_ESCAPE): return
	if _settings != null and (_settings.is_open() or _settings.is_menu_button_pointer_event(event)): return
	if event is InputEventMouse:
		var local: Vector2 = _overlay.transform.affine_inverse() * event.position
		if not _overlay.contains_pointer(local): return
		var hit := _option_at(local)
		if hit >= 0 and _selected != hit:
			_selected = hit
			_remember()
			_overlay.highlight_answer(_selected)
		if event is InputEventMouseMotion: return
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				if _options.is_empty(): advance()
				elif hit >= 0: _select(hit)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				skip()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: skip()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: advance()
			KEY_UP, KEY_DOWN, KEY_TAB:
				if not _options.is_empty():
					var dir := -1 if event.keycode == KEY_UP or event.shift_pressed else 1
					_selected = posmod(_selected + dir, _options.size())
					_remember()
					_overlay.highlight_answer(_selected)
			_:
				if event.keycode >= KEY_1 and event.keycode <= KEY_9:
					_select(event.keycode - KEY_1)
	get_viewport().set_input_as_handled()


func _choice_rect(i: int) -> Rect2:
	return _overlay.answer_rect(i)


func _option_at(local: Vector2) -> int:
	for i in range(_options.size()):
		if _choice_rect(i).has_point(local): return i
	return -1
