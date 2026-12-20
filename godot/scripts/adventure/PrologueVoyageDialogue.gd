extends Node
## Реплики пролога. Выход из Д–01 не завершает сборы. Только выбор
## «отправляемся» возвращает сцене depart, после снятия сходней начинается oath.

signal finished(result: String)
signal topic_finished(index: int)

const INTERLUDE := preload("res://scenes/InterludeOverlay.tscn")
const STONE := preload("res://assets/arena/mechanisms/stone.png")
const ASK := ["А давай ты меня ещё раз спросишь?", "How about you quiz me again?"]
const LEAVE := ["Ладно, я за дело.", "All right, back to work."]
const DEPART := ["Ну что, учитель, отправляемся?", "Well, teacher, shall we set sail?"]

# Д–01, docs/prologue_geography.html. Первую строку Бесцветный выбирает
# и произносит. Дальше идут два вопроса Астарима и два ответа ученика.
const TOPICS := [
	[
		["Давай с самого начала. Про Поток.", "Let's start at the beginning. The Stream."],
		["Что такое Поток?", "What is the Stream?"],
		["Поток — разумное существо, источник Спектра. Он даёт миру свет и цвет и приводит во вращение диски Эллипса.",
			"The Stream is a sentient being, the source of the Spectrum. It gives the world light and color and sets the discs of the Ellipse spinning."],
		["А каково на него смотреть?", "And what's it like to look at it?"],
		["Понятия не имею. Я же отсюда ни разу не выбирался. Ты мне обещал показать.",
			"No idea. I've never been away from here. You promised you'd show me."],
	],
	[
		["Спроси меня про Эллипс.", "Ask me about the Ellipse."],
		["Что такое Эллипс?", "What is the Ellipse?"],
		["Огромный прут из Мёртвого металла, изогнутый в форме эллипса. В одном его фокусе находится Поток, в другом — Море обломков.",
			"A huge rod of Dead Metal bent into an ellipse. The Stream is at one focus, the Sea of Debris at the other."],
		["А что ты в прошлый раз поместил во второй фокус?", "And what did you put at the second focus last time?"],
		["Наш дом. Ты у меня тогда ещё полдня выяснял, далеко ли он от середины.",
			"Our house. You spent half the day asking me how far it was from the middle."],
	],
	[
		["Теперь про диски. Я даже все по порядку помню.", "The discs next. I even remember them all in order."],
		["Сколько дисков в Эллипсе и где на них живут люди?", "How many discs are there in the Ellipse, and where on them do people live?"],
		["Шестнадцать. Диски нанизаны на прут. Люди живут на наружной боковой поверхности каждого диска. Пока участок этой поверхности обращён к Потоку, там день. Потом наступает ночь.",
			"Sixteen. The discs are strung on the rod. People live on the outer rim of each disc. While a stretch of the rim faces the Stream, it's day there. Then night falls."],
		["Я про ночь не спрашивал.", "I didn't ask you about night."],
		["А ты всегда следующим спрашиваешь про ночь.", "You always ask about night next."],
	],
	[
		["А про ваших спросишь?", "Will you ask me about your people?"],
		["Кто такие Шлемоголовые?", "Who are the Helmetheads?"],
		["Странствующие воины. Служат проводниками, нанимаются на войну, берутся за опасные поручения. У них общие обычаи, а за кого сражаться, каждый решает сам.",
			"Wandering warriors. They work as guides, hire out as soldiers and take on dangerous jobs. They share the same customs, but each decides whom to fight for."],
		["Допустим, ты встречаешь троих за одним столом. Как узнаешь, кто у них старший?",
			"Suppose you meet three of them at the same table. How will you find out who's in charge?"],
		["Я им так и скажу, что ты велел узнать. А сам отойду подальше.",
			"I'll tell them you told me to find out. Then I'll stand well back."],
	],
	[
		["Давай про резонаторы. Только я сначала отвечу, потом покажу.", "Let's do Resonators. I'll answer first, then show you."],
		["Что такое Резонатор?", "What is a Resonator?"],
		["Прибор, выпускающий волну цветного света. В точках пересечения волн одинаковых или соседних цветов возникает резонанс.",
			"An instrument that emits a wave of colored light. Resonance occurs where waves of the same or adjacent colors intersect."],
		["А если дуга пройдёт мимо?", "And if the arc misses?"],
		["Переставлю резонатор. Учитель, я это уже с закрытыми глазами могу.",
			"I'll move the Resonator. Teacher, I can do this with my eyes shut by now."],
	],
]

var _overlay: InterludeOverlay
var _settings: SettingsMenu
var _audio: AudioRuntime
var _sheet: TextureRect
var _stone: TextureRect
var _kind := ""
var _page := ""
var _depart := false
var _topic := 0
var _selected := 0
var _answers := []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_settings = get_node_or_null("/root/Settings") as SettingsMenu
	_audio = get_node_or_null("/root/Audio") as AudioRuntime
	if _settings != null:
		_settings.language_changed.connect(_on_language_changed)
	_overlay = INTERLUDE.instantiate()
	add_child(_overlay)
	_overlay.set_process_input(false)
	_overlay.finished.connect(_on_block_finished)
	_sheet = _prop(_overlay, PrologueFourRoomCatalog.OPEN_MAP, Vector2(358, 205))
	_stone = _prop(_sheet, STONE, Vector2(58, 54))
	_stone.position = Vector2(212, 70)
	_sheet.draw.connect(_draw_city)
	_stone.draw.connect(_draw_mark.bind(_stone, Vector2(30, 26), 2.2))
	_sheet.hide()


func _prop(parent: Node, texture: Texture2D, bounds: Vector2) -> TextureRect:
	var prop := TextureRect.new()
	prop.texture = texture
	prop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prop.size = bounds
	parent.add_child(prop)
	return prop


# На оригинальном листе есть только диски. В свободном поле между фокусами
# Астарим дорисовал город. Ромб на башне повторяется на обломке с окна.
func _draw_city() -> void:
	var ink := Color("472818cc")
	for roof in [
		[Vector2(133, 120), Vector2(136, 106), Vector2(142, 99), Vector2(148, 105), Vector2(156, 104), Vector2(157, 119)],
		[Vector2(181, 117), Vector2(182, 101), Vector2(190, 96), Vector2(198, 102), Vector2(201, 119)],
		[Vector2(130, 120), Vector2(151, 121), Vector2(171, 119), Vector2(207, 120)],
		[Vector2(155, 119), Vector2(158, 85), Vector2(178, 85), Vector2(181, 119)],
		[Vector2(152, 85), Vector2(161, 80), Vector2(168, 67), Vector2(174, 79), Vector2(184, 85), Vector2(152, 85)],
	]:
		_sheet.draw_polyline(PackedVector2Array(roof), ink, 1.2, true)
	for x in [139, 145, 151, 186, 192, 197]:
		_sheet.draw_line(Vector2(x, 108), Vector2(x, 113), ink, 1.6, true)
	_sheet.draw_arc(Vector2(168, 119), 8, PI, TAU, 12, ink, 1.3, true)
	_draw_mark(_sheet, Vector2(168, 97), 1)


func _draw_mark(item: CanvasItem, center: Vector2, scale: float) -> void:
	var mark := PackedVector2Array()
	for delta in [Vector2(-7, -5), Vector2(0, 5), Vector2(7, -5), Vector2(0, -9), Vector2(-7, -5)]:
		mark.append(center + delta * scale)
	item.draw_polyline(mark, Color("442315bf"), 1.3 * scale, true)
	item.draw_circle(center - Vector2.DOWN * 3 * scale, 1.6 * scale, Color("442315cc"), true, -1, true)


func active() -> bool:
	return not _kind.is_empty()


func begin(kind: String, context: Dictionary = {}) -> void:
	if active(): return
	_kind = kind
	_depart = context.get("depart", false)
	_page = context.get("page", "main")
	_topic = clampi(int(context.get("topic", 0)), 0, TOPICS.size() - 1)
	_selected = int(context.get("selected", 0))
	_present(int(context.get("index", 0)))


func snapshot() -> Dictionary:
	if not active(): return {}
	return {"kind": _kind, "depart": _depart, "page": _page, "topic": _topic,
		"selected": _selected, "index": _overlay._message_index}


func _intro() -> Array:
	return [
		PrologueFourRoomCatalog._line(
			"Бесцветный, помоги мне со сборами. Я дорисую вот эту башню и выйду к тебе в лагерь.",
			"Colorless, give me a hand packing up. I'll finish drawing this tower and join you at camp."),
		PrologueFourRoomCatalog._colorless_line(
			"Мы сегодня отплываем? А как же последнее занятие?",
			"We're sailing today? What about my last lesson?"),
		PrologueFourRoomCatalog._line(
			"Успеем. Для начала поможешь мне снять полог. Помнишь стекло на стойке?",
			"We have time. First, help me take down the canopy. Remember the glass on the post?"),
		PrologueFourRoomCatalog._colorless_line(
			"Волной по стеклу? Дашь мне попробовать один из твоих Фиолетовых?",
			"Hit the glass with a wave? Will you let me try one of your Violet ones?"),
		PrologueFourRoomCatalog._line(
			"У тебя теперь свой. Я его сам собрал. Разверни Чертёж на столе и поставь прибор в любую вершину.",
			"You have one of your own now. I made it myself. Unroll the Blueprint on the table and put the instrument at any vertex."),
	]


func _oath() -> Array:
	var lines := [
		PrologueFourRoomCatalog._colorless_line(DEPART[0], DEPART[1]),
		PrologueFourRoomCatalog._line(
			"Погоди, Бесцветный. Разверни Карту. Помнишь башню, которую я дорисовывал?",
			"Wait, Colorless. Unroll the map. Remember the tower I was drawing?"),
		PrologueFourRoomCatalog._colorless_line(
			"Это же камень с нашего окна. Смотри, на нём такой же узор, как на башне!",
			"That's the one from our windowsill. Look, it has the same pattern as the tower!"),
		PrologueFourRoomCatalog._line(
			"Это часть башни. Я отмечал на Карте города, откуда к нам приносило обломки.",
			"It's part of the tower. I marked the cities whose debris reached us on the map."),
		PrologueFourRoomCatalog._colorless_line(
			"А я думал, ты просто любишь старые камни.",
			"And I thought you just liked old stones."),
		PrologueFourRoomCatalog._line(
			"Я надеялся найти хотя бы один город, который ещё стоит. Их уничтожали один за другим. Вот здесь след обрывается. Почти у самого Таши-Ло.",
			"I hoped to find at least one city still standing. They were destroyed one by one. The trail ends here, almost at Tashi-Lo."),
	]
	# От вопроса о дороге до конца клятвы звучит авторская версия STORY09.
	var errand: Array = PrologueFourRoomCatalog.causality_completion_dialogue().messages
	lines.append_array(errand.slice(4))
	for i in range(1, lines.size()):
		lines[i].chart = true
		lines[i].stone = i >= 2
	lines.append_array(PrologueFourRoomCatalog.story09_dialogue("prologue.astarim.battle.entry").messages)
	return lines


func _talk(language: String) -> Array:
	match _page:
		"request":
			return [PrologueFourRoomCatalog._colorless_line(ASK[0], ASK[1])]
		"question":
			var lines := []
			for i in TOPICS[_topic].size():
				var pair: Array = TOPICS[_topic][i]
				lines.append(PrologueFourRoomCatalog._colorless_line(pair[0], pair[1])
					if i % 2 == 0 else PrologueFourRoomCatalog._line(pair[0], pair[1]))
			return lines
	var lang := 1 if language == "en" else 0
	if _page == "topics":
		for rows in TOPICS:
			_answers.append(rows[0][lang])
		_answers.append(LEAVE[lang])
	else:
		_answers.append(ASK[lang])
		_answers.append(LEAVE[lang])
		if _depart: _answers.append(DEPART[lang])
	_selected = clampi(_selected, 0, _answers.size() - 1)
	var prompt := PrologueFourRoomCatalog._colorless_line("", "")
	prompt.answers = _answers
	prompt.selected = _selected
	return [prompt]


func _present(index := 0) -> void:
	_stop_voice()
	_answers = []
	var language := _settings.current_language if _settings != null else "ru"
	var config := {
		"left": PrologueFourRoomCatalog.ASTARIM_PATH, "left_flip_h": true,
		"right": PrologueFourRoomCatalog.COLORLESS_PATH, "portrait_voices": ["astarim", "colorless"]
	}
	match _kind:
		"intro": config.messages = _intro()
		"talk": config.messages = _talk(language)
		"oath": config.messages = _oath()
		"loss": config = PrologueFourRoomCatalog.legacy_dialogue(&"loss")
		"legacy": config = PrologueFourRoomCatalog.legacy_dialogue(&"received")
		"map": config = PrologueFourRoomCatalog.first_map_dialogue()
		_:
			push_error("Unknown prologue dialogue: " + _kind)
			_finish(_kind)
			return
	config.portrait_crop_fraction = .64
	config.in_field = true
	config.start_index = index
	_overlay.show_interlude(config, language)
	_refresh_sheet()


func _refresh_sheet() -> void:
	var line: Dictionary = _overlay._messages[_overlay._message_index]
	_sheet.visible = line.get("chart", false)
	if not _sheet.visible: return
	_stone.visible = line.get("stone", false)
	var field := _overlay._surface.get_global_rect()
	_sheet.position = (Vector2(field.get_center().x, _overlay._panel.global_position.y - 12)
		- Vector2(_sheet.size.x * .5, _sheet.size.y)).round()


func _on_language_changed(_language: String) -> void:
	if active(): _present(_overlay._message_index)


func advance() -> void:
	if not active(): return
	if not _answers.is_empty():
		select_answer(_selected)
		return
	_stop_voice()
	_overlay.advance()
	if _overlay.is_active(): _refresh_sheet()


func select_answer(i: int) -> void:
	if i < 0 or i >= _answers.size(): return
	if _page == "topics":
		if i == TOPICS.size():
			_finish("talk")
			return
		_topic = i
		_page = "question"
		_selected = i
	elif i == 0:
		_page = "request"
		_selected = 0
	else:
		_finish("depart" if i == 2 and _depart else "talk")
		return
	_present()


func skip() -> void:
	if active(): _finish(_kind)


func _on_block_finished() -> void:
	if not active(): return
	if _kind == "talk" and _page in ["request", "question"]:
		var answered := _page == "question"
		_page = "topics"
		_present()
		if answered: topic_finished.emit(_topic)
		return
	_finish(_kind)


func _finish(result: String) -> void:
	_kind = ""
	_answers = []
	_stop_voice()
	_overlay.finish()
	finished.emit(result)


func _stop_voice() -> void:
	if is_instance_valid(_audio): _audio.stop_group(&"dialogue.voice")


func _exit_tree() -> void:
	if active(): _stop_voice()


func _highlight(i: int) -> void:
	if _selected == i: return
	_selected = i
	_overlay.highlight_answer(i)


func set_panel_open(open: bool) -> void:
	if not active() or _overlay.visible == (not open): return
	_overlay.visible = not open
	_overlay.set_process(not open)

func _input(event: InputEvent) -> void:
	if not active() or not _overlay.visible: return
	if _settings != null and (_settings.is_open() or _settings.is_menu_button_pointer_event(event)): return
	if not GlobalNavigationHud.document_for(event).is_empty(): return
	if event is InputEventMouse:
		var point: Vector2 = _overlay.transform.affine_inverse() * event.position
		if not _overlay.contains_pointer(point): return
		var hit := -1
		for i in _answers.size():
			if _overlay.answer_rect(i).has_point(point):
				hit = i
				_highlight(i)
				break
		if event is InputEventMouseButton and event.pressed:
			get_viewport().set_input_as_handled()
			if event.button_index == MOUSE_BUTTON_LEFT:
				if _answers.is_empty(): advance()
				elif hit >= 0: select_answer(hit)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				skip()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed(&"toggle_pause_menu") and event.keycode != KEY_ESCAPE: return
		match event.keycode:
			KEY_ESCAPE: skip()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: advance()
			KEY_UP, KEY_DOWN, KEY_TAB:
				if not _answers.is_empty():
					var step := -1 if event.keycode == KEY_UP or event.shift_pressed else 1
					_highlight(posmod(_selected + step, _answers.size()))
			_:
				if event.keycode < KEY_1 or event.keycode > KEY_9: return
				select_answer(event.keycode - KEY_1)
		get_viewport().set_input_as_handled()
