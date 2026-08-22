class_name PrologueFourRoomCatalog
extends RefCounted

const WORKSHOP := preload("res://assets/prologue/backgrounds/astarim_workshop_16x9.png")
const TRAINING_GROUND := preload("res://assets/prologue/backgrounds/astarim_training_ground_16x9.png")
const FINAL_SHIP := preload("res://assets/prologue/backgrounds/astarim_final_ship_16x9.png")
const ASTARIM := preload("res://assets/prologue/actors/astarim_3quarter_alpha_cropped.png")
const COLORLESS_PATH := "res://assets/interlude/characters/colorless.png"
const ASTARIM_PATH := "res://assets/prologue/actors/astarim_3quarter_alpha_cropped.png"
const OPEN_MAP := preload("res://assets/prologue/items/astarim_map_sheet_alpha.png")
const TRAINING_TARGET := preload("res://assets/prologue/items/training_target_alpha_cropped.png")
const YELLOW := preload("res://assets/prologue/resonators/resonator_yellow_helios_alpha_cropped.png")
const GREEN := preload("res://assets/prologue/resonators/resonator_green_celtic_alpha_cropped.png")
const CYAN := preload("res://assets/prologue/resonators/resonator_cyan_babylon_alpha_cropped.png")
const PURPLE_TYRIAN := preload("res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png")
const PURPLE_LISSAJOUS := preload("res://assets/prologue/resonators/resonator_purple_lissajous_alpha_cropped.png")
const PURPLE_MAIN := preload("res://assets/actors/resonator_crystal_base.png")


static func room(room_index: int) -> Dictionary:
	match room_index:
		0: return _astarim_room()
		2: return _cyan_adventure_room()
		5: return _cyan_green_resonance_room()
		8: return _yellow_adventure_room()
		10: return _blueprint_causality_room()
		13: return _epilogue_room()
		_: return {}


static func room_title(room_index: int) -> String:
	var titles := [
		"ПРИВАЛ АСТАРИМА", "ЧЕРТЁЖ · ГОЛУБОЙ", "КРУГ", "ARENA #1 · ГОЛУБОЙ",
		"ЧЕРТЁЖ · ЗЕЛЁНЫЙ", "РЕЗОНАНС ЗЕЛЁНОГО И ГОЛУБОГО", "ARENA #2 · ЗЕЛЁНЫЙ И ГОЛУБОЙ",
		"ЧЕРТЁЖ · ЖЁЛТЫЙ", "НАПРАВЛЕННЫЙ ФРОНТ", "ARENA #3 · ПОЛНАЯ ТРОЙКА",
		"ЧЕРТЁЖ КАК ПРИЧИНА", "АСТАРИМ", "НАСЛЕДИЕ АСТАРИМА", "КАРТА АСТАРИМА",
	]
	return titles[clampi(room_index, 0, titles.size() - 1)]


static func _dialogue(lines: Array[Dictionary]) -> Dictionary:
	return {"left": ASTARIM_PATH, "right": COLORLESS_PATH, "actors": [&"astarim", &"colorless"], "messages": lines}


static func _colorless_dialogue(lines: Array[Dictionary]) -> Dictionary:
	return {"left": COLORLESS_PATH, "actors": [&"colorless"], "messages": lines}


static func _line(ru: String, en: String) -> Dictionary:
	return {
		"speaker": {"ru": "АСТАРИМ", "en": "ASTYRIM"},
		"voice": &"astarim",
		"text": {"ru": ru, "en": en},
	}


static func _colorless_line(ru: String, en: String) -> Dictionary:
	return {
		"speaker": {"ru": "БЕСЦВЕТНЫЙ", "en": "COLORLESS"},
		"voice": &"colorless",
		"text": {"ru": ru, "en": en},
	}


static func scene_dialogue(room_index: int) -> Dictionary:
	match room_index:
		0:
			return _dialogue([
				_line("Поток даёт миру цвет. Всё, до чего он не дотянулся, оседает в Море обломков.", "The Stream gives color to the world. Everything beyond its reach settles in the Sea of Debris."),
				_colorless_line("Поэтому я Бесцветный?", "Is that why I am Colorless?"),
				_line("Поэтому тебе открыт любой цвет. Начнём с Голубого.", "That is why every color is open to you. We begin with Cyan."),
			])
		1:
			return _dialogue([
				_line("Голубой Резонатор Мутея. Поставь его в первую вершину.", "Muteya's Cyan Resonator. Place it in the first vertex."),
				_colorless_line("Чертёж запомнит его?", "Will the Blueprint remember it?"),
				_line("И прибор, и его место в порядке.", "Both the instrument and its place in the order."),
			])
		2:
			return _dialogue([
				_line("Поставь Голубой Резонатор напротив мишени. Его волна расходится кругом.", "Place the Cyan Resonator opposite the target. Its wave spreads in a circle."),
				_colorless_line("А когда ей выйти — решаю я.", "And I decide when to release it."),
				_line("Именно.", "Exactly."),
			])
		3:
			return _dialogue([
				_line("Теперь повтори это, пока мои волны тебе мешают.", "Now do it again while my waves get in your way."),
				_colorless_line("Сперва найду просвет.", "First I find an opening."),
			])
		4:
			return _dialogue([
				_line("Это Зелёный Резонатор Хеневи. Его волна идёт по спирали.", "This is Henevi's Green Resonator. Its wave follows a spiral."),
				_colorless_line("Ставлю вторым, после Голубого.", "Second, after the Cyan one."),
				_line("Запоминай не только что ставишь, но и когда.", "Remember not only what you place, but when."),
			])
		5:
			return _dialogue([
				_line("Сведи у цели круг Голубого и спираль Зелёного.", "Bring the Cyan circle and the Green spiral together at the target."),
				_colorless_line("Они сцепились.", "They locked together."),
				_line("Это Резонанс Зелёного и Голубого. Он возникает только при встрече обеих волн.", "This is the Green and Cyan Resonance. It appears only when both waves meet."),
				_colorless_line("Значит, заранее его не поставить.", "So I cannot place it in advance."),
				_line("Можно только устроить встречу.", "You can only arrange the meeting."),
			])
		6:
			return _dialogue([
				_line("Здесь приборы стоят иначе. Тебе нужна та же встреча волн.", "The instruments stand differently here. You still need the same meeting of waves."),
				_colorless_line("Значит, повторять надо не расстановку, а результат.", "Then I repeat the result, not the arrangement."),
			])
		7:
			return _dialogue([
				_line("Жёлтый Резонатор Раафы. Его волна идёт по прямой.", "Raafa's Yellow Resonator. Its wave travels in a straight line."),
				_colorless_line("Ставлю третьим?", "Third?"),
				_line("Да. Теперь у тебя есть круг, спираль и прямая.", "Yes. Now you have a circle, a spiral, and a straight line."),
			])
		8:
			return _dialogue([
				_line("Поверни Жёлтый Резонатор так, чтобы волна прошла через мишень.", "Turn the Yellow Resonator so its wave passes through the target."),
				_colorless_line("Прямая волна уже не обогнёт цель.", "A straight wave will not bend around its target."),
				_line("Поэтому сперва целься, потом запускай.", "That is why you aim first and fire second."),
			])
		9:
			return _dialogue([
				_line("На поле держатся только три прибора. Поставишь четвёртый — вернётся тот, что был первым.", "Only three instruments remain on the field. Place a fourth, and the first returns."),
				_colorless_line("Значит, порядок на Чертеже решает, что я потеряю.", "Then the Blueprint order decides what I lose."),
				_line("Следи за первым прибором, а не только за последним.", "Watch the first instrument, not only the last."),
			])
		11:
			return _dialogue([
				_colorless_line("Ты запер арену.", "You locked the arena."),
				_line("Я умер раньше, чем закончил тебя учить. Скоро под шлемом от меня ничего не останется.", "I died before I finished teaching you. Soon there will be nothing of me left beneath the helmet."),
				_colorless_line("И последний урок — убить тебя?", "And the final lesson is to kill you?"),
				_line("Пока я жив, лицо моё открыто Потоку, а когда я умру, шлем мой достанется Эллипсу.", "While I live, my face is open to the Stream; when I die, my helmet belongs to the Ellipse."),
				_colorless_line("Учитель…", "Teacher…"),
				_line("Не дай мне нарушить клятву. Защищайся.", "Do not let me break my oath. Defend yourself."),
			])
		12:
			return _colorless_dialogue([
				_colorless_line("Мне перешли Фиолетовые Резонаторы Астарима — полный комплект.", "Astyrim's Violet Resonators passed to me—the complete set."),
				_colorless_line("Он учил меня не повторять расстановку, а понимать причину. Значит, я сам решу, где им стоять.", "He taught me not to copy an arrangement, but to understand its cause. So I will decide where they belong."),
				_colorless_line("Не сейчас. Сначала закончу путь, который он не успел пройти.", "Not now. First I will finish the road he could not."),
			])
		13:
			return _colorless_dialogue([
				_colorless_line("Таши-Ло. Пема Норбу.", "Tashi-Lo. Pema Norbu."),
				_colorless_line("Вот и первый путь без тебя, учитель.", "My first road without you, teacher."),
				_colorless_line("Ладно. Начнём с синего диска.", "All right. We begin with the blue disc."),
			])
		_:
			return {}


static func causality_entry_dialogue() -> Dictionary:
	return _dialogue([
		_line("Тебе нужен Резонанс Жёлтого и Зелёного. Но с таким порядком его не собрать.", "You need the Yellow and Green Resonance. This order cannot produce it."),
		_colorless_line("Значит, ошибка на Чертеже.", "Then the mistake is in the Blueprint."),
		_line("Наконец-то ты перестал винить поле.", "At last, you have stopped blaming the field."),
	])


static func causality_completion_dialogue() -> Dictionary:
	return _dialogue([
		_line("Я так же разбирал руины. Один след ничего не говорил. Вместе они сложились в маршрут.", "I studied the ruins the same way. One trace said nothing. Together, they formed a route."),
		_colorless_line("Кто-то шёл от города к городу.", "Someone went from city to city."),
		_line("И дошёл почти до Таши-Ло. Отнеси карту Пеме Норбу.", "And came close to Tashi-Lo. Take the map to Pema Norbu."),
		_colorless_line("А ты?", "And you?"),
		_line("Я уже никуда не дойду.", "I am not going anywhere now."),
	])


static func _quad(top_left: Vector2, top_right: Vector2, bottom_right: Vector2, bottom_left: Vector2) -> PackedVector2Array:
	return PackedVector2Array([top_left, top_right, bottom_right, bottom_left])


static func _astarim(quad: PackedVector2Array, dialogue: Dictionary, label: String = "АСТАРИМ") -> Dictionary:
	return {
		"id": &"astarim", "label": label, "kind": &"npc", "quad": quad, "z": 8, "grounded": true, "dialogue_actor_id": &"astarim",
		"texture": ASTARIM, "inspect_text": "Астарим наблюдает за упражнением.",
		"effects": {"inspect": {"event": &"dialogue_requested", "payload": {"dialogue": dialogue}}},
	}


static func _door(id: StringName, label: String, quad: PackedVector2Array, initially_open: bool = false) -> Dictionary:
	return {
		"id": id, "label": label, "kind": &"door", "quad": quad, "z": 20,
		"initial_state": &"open" if initially_open else &"closed",
		"inspect_text": "Проход открыт." if initially_open else "Проход пока закрыт.",
		"effects": {"inspect": {"event": &"transition_requested", "require_state": &"open"}},
	}


static func _base(id: StringName, title: String, background: Texture2D, intro: String, items: Array, dialogue: Dictionary = {}) -> Dictionary:
	var result := {
		"id": id, "title": title, "background": background,
		"placement_rect": Rect2(300, 145, 720, 450), "intro_text": intro, "items": items,
	}
	if not dialogue.is_empty():
		result["entry_dialogue"] = dialogue
	return result


static func _astarim_room() -> Dictionary:
	var intro := scene_dialogue(0)
	return _base(&"prologue_01_astarim", "ПРИВАЛ АСТАРИМА · 1/14", WORKSHOP,
		"Поговорите с Астаримом и пройдите к Чертежу.", [
			_astarim(_quad(Vector2(545, 235), Vector2(665, 225), Vector2(710, 610), Vector2(515, 610)), intro),
			_door(&"next", "К ЧЕРТЕЖУ", _quad(Vector2(735, 110), Vector2(1060, 100), Vector2(1080, 450), Vector2(720, 425)), true),
		], intro)


static func _cyan_adventure_room() -> Dictionary:
	var lesson := scene_dialogue(2)
	return _base(&"prologue_03_cyan_adventure", "КРУГ · 3/14", TRAINING_GROUND,
		"ПКМ — поставить прибор. ЛКМ — короткий залп, удержание — каскад.", [
			_astarim(_quad(Vector2(280, 205), Vector2(375, 195), Vector2(430, 535), Vector2(245, 535)), lesson),
			{"id": &"cyan_target", "label": "КРУГОВАЯ МИШЕНЬ", "kind": &"mechanism", "quad": _quad(Vector2(780, 310), Vector2(910, 310), Vector2(930, 480), Vector2(760, 480)), "z": 5, "texture": TRAINING_TARGET, "health_bar": true, "grounded": true, "required_wave_color": 2, "inspect_text": "Мишень ждёт кругового фронта.", "effects": {"wave": {"event": &"cyan_solved", "text": "Круг достиг мишени.", "set_states": {&"cyan_target": &"activated"}}, "pry": {"event": &"pry_bypass", "text": "Ковырялка сорвала фиксатор мишени."}}},
		], lesson)


static func _cyan_green_resonance_room() -> Dictionary:
	var lesson := scene_dialogue(5)
	return _base(&"prologue_06_zg", "ПЕРВЫЙ ЕСТЕСТВЕННЫЙ РЕЗОНАНС · 6/14", TRAINING_GROUND,
		"Поставьте Голубой и Зелёный Резонаторы, затем запустите волны навстречу друг другу у цели.", [
			_astarim(_quad(Vector2(275, 205), Vector2(370, 195), Vector2(425, 530), Vector2(240, 530)), lesson),
			{"id": &"resonance_target", "label": "УДАЛЁННАЯ МИШЕНЬ", "kind": &"mechanism", "quad": _quad(Vector2(750, 275), Vector2(865, 275), Vector2(885, 430), Vector2(730, 430)), "z": 5, "texture": TRAINING_TARGET, "health_bar": true, "grounded": true, "required_resonance": &"zg", "resonance_text": "Круг и спираль стали самостоятельной фигурой.", "unavailable_text": "Мишень находится вне досягаемости Ковырялки.", "effects": {"resonance": {"event": &"zg_discovered", "text": "Резонанс Зелёного и Голубого возник между двумя волнами."}}},
		], lesson)


static func _yellow_adventure_room() -> Dictionary:
	var lesson := scene_dialogue(8)
	return _base(&"prologue_09_yellow", "НАПРАВЛЕННЫЙ ФРОНТ · 9/14", TRAINING_GROUND,
		"ПКМ задаёт точку и направление Жёлтого; ЛКМ запускает выбранную последовательность.", [
			_astarim(_quad(Vector2(280, 205), Vector2(375, 195), Vector2(430, 535), Vector2(245, 535)), lesson),
			{"id": &"yellow_target", "label": "НАПРАВЛЕННАЯ МИШЕНЬ", "kind": &"mechanism", "quad": _quad(Vector2(785, 305), Vector2(915, 305), Vector2(935, 480), Vector2(760, 480)), "z": 5, "texture": TRAINING_TARGET, "health_bar": true, "grounded": true, "required_wave_color": 4, "inspect_text": "Мишень отвечает на прямой фронт.", "effects": {"wave": {"event": &"yellow_solved", "text": "Прямой фронт достиг мишени.", "set_states": {&"yellow_target": &"activated"}}}},
		], lesson)


static func _blueprint_causality_room() -> Dictionary:
	var lesson := causality_entry_dialogue()
	return _base(&"prologue_11_blueprint_cause", "ЧЕРТЁЖ КАК ПРИЧИНА · 11/14", FINAL_SHIP,
		"Откройте Чертёж и добейтесь порядка, в котором Жёлтый следует перед Зелёным.", [
			_astarim(_quad(Vector2(250, 220), Vector2(355, 210), Vector2(420, 590), Vector2(215, 590)), lesson),
			{"id": &"ordered_target", "label": "МИШЕНЬ ЖЁЛТОГО И ЗЕЛЁНОГО", "kind": &"mechanism", "quad": _quad(Vector2(745, 290), Vector2(875, 290), Vector2(900, 465), Vector2(720, 465)), "z": 5, "texture": TRAINING_TARGET, "health_bar": true, "grounded": true, "required_resonance": &"yz", "resonance_text": "Прямой фронт и спираль сложились в Резонанс Жёлтого и Зелёного.", "effects": {"resonance": {"event": &"yz_discovered", "text": "Резонанс Жёлтого и Зелёного подтвердил новый порядок Чертежа."}}},
		], lesson)


static func last_conversation() -> Dictionary:
	return causality_completion_dialogue()


static func resonance_explanation() -> Dictionary:
	return _dialogue([
		_line("Это Резонанс Зелёного и Голубого. Он возникает только при встрече обеих волн.", "This is the Green and Cyan Resonance. It appears only when both waves meet."),
	])


static func completion_dialogue(event_id: StringName, _room_index: int) -> Dictionary:
	match event_id:
		&"cyan_solved":
			return {}
		&"zg_discovered":
			return {}
		&"yellow_solved":
			return {}
		&"yz_discovered":
			return last_conversation()
		&"pry_bypass":
			return {}
		_:
			return {}


static func _epilogue_room() -> Dictionary:
	var farewell: Dictionary = {}
	return _base(&"prologue_14_legacy", "КАРТА АСТАРИМА · 14/14", FINAL_SHIP,
		"Примите карту Астарима.", [
			{"id": &"astarim_remains", "label": "АСТАРИМ", "kind": &"object", "quad": _quad(Vector2(235, 220), Vector2(355, 210), Vector2(410, 595), Vector2(205, 595)), "z": 3, "texture": ASTARIM, "grounded": true, "inspect_text": "Астарим окончательно мёртв."},
			{"id": &"astarim_legacy", "label": "КАРТА АСТАРИМА", "kind": &"mechanism", "quad": _quad(Vector2(485, 330), Vector2(720, 315), Vector2(775, 475), Vector2(445, 500)), "z": 5, "texture": OPEN_MAP, "inspect_text": "Карта и последнее поручение Астарима.", "effects": {"inspect": {"event": &"legacy_acquired", "text": "Получена карта Астарима.", "set_states": {&"astarim_legacy": &"moved", &"next": &"open"}, "set_enabled": {&"astarim_legacy": false}, "acquire_items": [&"astarim_map"]}}},
			{"id": &"legacy_violet_tyrian", "label": "ФИОЛЕТОВЫЙ · ТИРСКИЙ", "kind": &"object", "quad": _quad(Vector2(810, 245), Vector2(895, 240), Vector2(910, 355), Vector2(795, 355)), "z": 6, "texture": PURPLE_TYRIAN, "grounded": true, "inspect_text": "Первый физический Фиолетовый экземпляр."},
			{"id": &"legacy_violet_lissajous", "label": "ФИОЛЕТОВЫЙ · ЛИССАЖУ", "kind": &"object", "quad": _quad(Vector2(865, 365), Vector2(950, 360), Vector2(970, 480), Vector2(850, 480)), "z": 6, "texture": PURPLE_LISSAJOUS, "grounded": true, "inspect_text": "Второй физический Фиолетовый экземпляр."},
			{"id": &"legacy_violet_main", "label": "ФИОЛЕТОВЫЙ · ОСНОВНОЙ", "kind": &"object", "quad": _quad(Vector2(780, 480), Vector2(870, 475), Vector2(890, 600), Vector2(765, 600)), "z": 6, "texture": PURPLE_MAIN, "grounded": true, "inspect_text": "Третий Фиолетовый экземпляр."},
			_door(&"next", "ПОКИНУТЬ МОРЕ", _quad(Vector2(970, 225), Vector2(1070, 215), Vector2(1090, 585), Vector2(940, 585))),
		], farewell)
