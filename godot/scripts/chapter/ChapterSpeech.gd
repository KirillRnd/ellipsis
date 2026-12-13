extends Control
## События и условия — ChapterSpeechFlow. Здесь только показ реплик,
## псевдоречь, управление и передача управления обратно игровой сцене.

signal finished
signal changed
signal travel_requested(destination: String)
signal boss_requested
signal journal_requested
signal ending_requested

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
const CHARS := "res://chapter/portraits/"
const TOWNSPEOPLE := "res://chapter/people/locals.png"
# Кадрируем прямо в движке. Координаты указаны в пикселях исходного PNG.
const FACES := {
	"Бесцветный": [InterludeCatalog.COLORLESS, Rect2(0, 0, 571, 571), "dedcce"],
	"Крон": [InterludeCatalog.CRON, Rect2(133, 0, 742, 742), "a8d7f6"],
	"Незнакомец": [InterludeCatalog.RAHN, Rect2(0, 0, 626, 626), "ffb494"],
	"Рахн": [InterludeCatalog.RAHN, Rect2(0, 0, 626, 626), "ffb494"],
	"Варн": [CHARS + "warn.png", Rect2(90, 0, 852, 852), "dfccc1"],
	"Ирвель": [CHARS + "irvel.png", Rect2(160, 122, 876, 876), "b7da9a"],
	"Орум": [CHARS + "orum.png", Rect2(46, 60, 866, 866), "f7dca6"],
	"Тиу": [CHARS + "tiu.png", Rect2(147, 42, 776, 776), "b4deff"],
	"Купец": [TOWNSPEOPLE, Rect2(1140, 0, 244, 244), "ddbbef"],
	"Носильщик": [TOWNSPEOPLE, Rect2(152, 512, 281, 281), "eac28c"],
	"Начальник дозора": [TOWNSPEOPLE, Rect2(620, 512, 242, 242), "eecdad"],
	"Рыцарь Двух Фонарей": [CHARS + "golden_knight.png", Rect2(168, 30, 802, 802), "ffe69b"]
}
const PANEL := Color("121822fa")
const EDGE := Color("937d59")
const GOLD := Color("f4d396")
const LIGHT := Color("faf1df")
const SUB := Color("b9bfca")
const ROW := 44

var flow: Flow
var _audio: AudioRuntime
var _settings: Node
var _ui: SceneUiRuntime
var _voice := {}
var _duck: AudioEffectAmplify
var _fade: Tween
var _faces := {}
var _text: Label
var _speaker := ""
var _queue := []
var _current := {}
var _options := []
var _index := 0
var _selected := 0
var _reveal := 0
var _wait := 0.0
var _syllable := 0


func _ready() -> void:
	hide()
	name = "ChapterSpeech"
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 1000
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_audio = get_node_or_null("/root/Audio") as AudioRuntime
	_settings = get_node_or_null("/root/Settings")
	_ui = get_node_or_null("/root/SceneUI") as SceneUiRuntime
	_text = Label.new()
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 24)
	_text.add_theme_color_override("font_color", LIGHT)
	_text.add_theme_constant_override("line_spacing", 3)
	add_child(_text)


func setup(data: Dictionary, model: RefCounted) -> void:
	flow = Flow.new(data, model)


func is_active() -> bool:
	return visible


func start(point_id: String, number := "", verb := "do", item := "") -> bool:
	if visible: return false
	return _begin(flow.contact(point_id, number, verb, item))


func start_room(room_id: String) -> bool:
	if visible: return false
	var saved: Dictionary = flow.s.get("speech", {})
	flow.s.erase("speech")
	if saved.get("room") == room_id:
		var parts := flow.resume(saved.get("parts", []))
		if _begin(parts):
			if _current.has("lines"):
				_index = clampi(int(saved.get("index", 0)), 0, _current.lines.size() - 1)
				_line()
			elif not _options.is_empty():
				_selected = clampi(int(saved.get("selected", 0)), 0, _options.size() - 1)
				_remember()
			return true
	return _begin(flow.opening(room_id))


func _remember() -> void:
	var parts := []
	for part in [_current] + _queue:
		var token: Dictionary = part.duplicate()
		token.erase("lines")
		parts.append(token)
	flow.s.speech = {"room": flow.s.room, "parts": parts, "index": _index, "selected": _selected}


func _begin(parts: Array) -> bool:
	if parts.is_empty(): return false
	_queue = parts
	if not _next(): return false
	show()
	if _ui != null:
		_ui.set_overlay_active(SceneUiContract.OverlayType.INTERLUDE, true)
	_duck_music(true)
	return true


func _next() -> bool:
	_options.clear()
	while not _queue.is_empty():
		_current = _queue.pop_front()
		if _current.has("lines"):
			if flow.heard(_current.mark): continue
			_index = 0
			_line()
			return true
		if _current.has("ask"):
			_options = flow.options(_current.ask)
			if _options.is_empty(): continue
			var last: String = _options.back().key
			if last not in ["vh-table/2", "B11/2", "B21/3"]:
				var leave := "Отойти" if _queue.is_empty() else "Дальше"
				_options.append({"key": "", "text": leave})
			_selected = 0
			_speaker = HERO
			_text.hide()
			_stop_voice()
			_remember()
			queue_redraw()
			return true
		_finish(_current)
		return false
	if visible: _finish()
	return false


func _line() -> void:
	_stop_voice()
	var row: Array = _current.lines[_index]
	_speaker = row[0]
	var sentence := flow.spoken_line(_current.mark, _index, row[1])
	if "{время_круга}" in sentence:
		var elapsed := float(flow.s.get("race_time", 0.0))
		if elapsed > 0.0:
			sentence = sentence.replace("{время_круга}", "%d мин %05.2f с" % [floori(elapsed / 60), fmod(elapsed, 60.0)])
		else:
			sentence = "Бесцветный, первое место! Прошу победителя принять ленту."
	var voice: StringName = VOICES.get(_speaker, &"")
	if _speaker == "Варн" and flow.s.room == "varn": voice = &"hollow_armor"
	_voice = InterludeOverlay.VOICE_PROFILES.get(voice, {})
	_reveal = 0
	_wait = 0.0
	_syllable = 0
	_text.show()
	_text.position = Vector2(_text_x(), 538)
	_text.size = Vector2(_text_width(), 106)
	_text.text = sentence
	_text.visible_characters = 0
	_remember()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or not _options.is_empty() or _reveal >= _text.text.length(): return
	if _settings != null and _settings.is_open(): return
	_wait -= minf(.1, delta)
	while _wait <= 0.0 and _reveal < _text.text.length():
		var c := _text.text.substr(_reveal, 1)
		_reveal += 1
		_wait += 1.0 / (float(_voice.get("speed", 32)) * InterludeOverlay.TYPEWRITER_SPEED_MULTIPLIER)
		if InterludeOverlay.PUNCTUATION_PAUSES.has(c):
			_wait += float(InterludeOverlay.PUNCTUATION_PAUSES[c]) / InterludeOverlay.TYPEWRITER_SPEED_MULTIPLIER
			_syllable = 0
		elif not _voice.is_empty() and not c.strip_edges().is_empty():
			if _syllable == 0 and _audio != null: _audio.play_global(_voice.event)
			_syllable = (_syllable + 1) % int(_voice.step)
	_text.visible_characters = _reveal


func advance() -> void:
	if not visible: return
	if not _options.is_empty():
		_select(_selected)
	elif _reveal < _text.text.length():
		_reveal = _text.text.length()
		_text.visible_characters = -1
		_stop_voice()
	elif _index + 1 < _current.lines.size():
		_index += 1
		_line()
	else:
		flow.mark(_current.mark)
		_next()


func _select(i: int) -> void:
	if i < 0 or i >= _options.size(): return
	var key: String = _options[i].key
	if not key.is_empty():
		var follow := flow.answer(key)
		_queue = follow + _queue
		if key == "gates-parley/3": _queue = follow
	_next()
	if not key.is_empty() and visible: changed.emit()


func skip() -> void:
	if not visible: return
	# Esc не выбирает ответ. Если переход уже выбран, он состоится и при пропуске реплик.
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
	if _ui != null: _ui.set_overlay_active(SceneUiContract.OverlayType.INTERLUDE, false)
	_queue.clear()
	_options.clear()
	_current = {}
	finished.emit()
	if event.has("travel"): travel_requested.emit(event.travel)
	elif event.has("journal"): journal_requested.emit()
	elif event.has("ending"): ending_requested.emit()
	elif event.has("boss"): boss_requested.emit()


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
		if is_instance_valid(_ui): _ui.set_overlay_active(SceneUiContract.OverlayType.INTERLUDE, false)


func _input(event: InputEvent) -> void:
	if not visible: return
	if _settings != null and (_settings.is_open() or _settings.is_menu_button_pointer_event(event)): return
	if event is InputEventMouse:
		var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		var hit := _option_at(local)
		if hit >= 0 and _selected != hit:
			_selected = hit
			_remember()
			queue_redraw()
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
					queue_redraw()
			_:
				if event.keycode >= KEY_1 and event.keycode <= KEY_9:
					_select(event.keycode - KEY_1)
	get_viewport().set_input_as_handled()


func _choice_rect(i: int) -> Rect2:
	return Rect2(180, 628 - (_options.size() - i - 1) * ROW, 920, ROW - 3)


func _option_at(local: Vector2) -> int:
	for i in range(_options.size()):
		if _choice_rect(i).has_point(local): return i
	return -1


func _text_x() -> int:
	return 282 if _speaker == HERO else 80


func _text_width() -> int:
	return 918 if FACES.has(_speaker) else 1120


func _draw() -> void:
	if not visible: return
	draw_rect(Rect2(0, 0, 1280, 720), Color("080d184c"))
	var font := get_theme_default_font()
	if not _options.is_empty():
		var first := _choice_rect(0)
		_panel(Rect2(150, first.position.y - 62, 980, 101 + _options.size() * ROW))
		draw_string(font, Vector2(187, first.position.y - 21), HERO, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, GOLD)
		for i in range(_options.size()):
			var box := _choice_rect(i)
			var chosen := i == _selected
			var color := GOLD if chosen else LIGHT
			draw_rect(box, Color("463c32") if chosen else Color("202936"))
			draw_rect(Rect2(box.position, Vector2(3, box.size.y)), GOLD if chosen else EDGE)
			draw_string(font, box.position + Vector2(18, 28), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD)
			draw_string(font, box.position + Vector2(60, 28), _options[i].text, HORIZONTAL_ALIGNMENT_LEFT, 841, 20, color)
		draw_string(font, Vector2(180, 695), "↑ ↓    Выбор      Enter    Ответить      Esc    Закрыть", HORIZONTAL_ALIGNMENT_RIGHT, 920, 15, SUB)
		return
	_panel(Rect2(42, 464, 1196, 226))
	var accent := GOLD
	if FACES.has(_speaker):
		var portrait: Array = FACES[_speaker]
		if _speaker=="Крон" and flow.s.room in ["return","exit"]:
			portrait = ["res://chapter/changes/cron_after.png",Rect2(102,16,550,550),"a8d7f6"]
		accent = Color(portrait[2])
		var square := Rect2(66 if _speaker == HERO else 1024, 482, 190, 190)
		draw_rect(square, Color("efe7d4") if portrait[0].begins_with(CHARS) else Color("212936"))
		if not _faces.has(portrait[0]): _faces[portrait[0]] = load(portrait[0])
		if _faces[portrait[0]] != null: draw_texture_rect_region(_faces[portrait[0]], square, portrait[1])
		draw_rect(square, EDGE, false, 2)
	var x := _text_x()
	var w := _text_width()
	draw_string(font, Vector2(x, 512), _speaker if _speaker != "Титр" else "", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, accent)
	draw_line(Vector2(x, 526), Vector2(x + w, 526), EDGE, 1.0)
	draw_string(font, Vector2(x, 665), "%d / %d" % [_index + 1, _current.lines.size()], HORIZONTAL_ALIGNMENT_LEFT, w, 15, SUB)
	draw_string(font, Vector2(x, 665), "ЛКМ  /  Enter    Дальше      Esc    Пропустить", HORIZONTAL_ALIGNMENT_RIGHT, w, 15, SUB)


func _panel(rect: Rect2) -> void:
	draw_rect(rect.grow(6.0), Color("090e16aa"))
	draw_rect(rect, PANEL)
	draw_rect(rect, EDGE, false, 2)
	draw_rect(rect.grow(-6.0), Color("494338"), false, 1)
