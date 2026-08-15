class_name PrologueFourRoomCatalog
extends RefCounted

const WORKSHOP := preload("res://assets/prologue/backgrounds/astarim_workshop_16x9.png")
const TRAINING_GROUND := preload("res://assets/prologue/backgrounds/astarim_training_ground_16x9.png")
const FINAL_SHIP := preload("res://assets/prologue/backgrounds/astarim_final_ship_16x9.png")
const ASTARIM := preload("res://assets/prologue/actors/astarim_3quarter_alpha_cropped.png")
const BLUEPRINT := preload("res://assets/prologue/items/blueprint_sheet_alpha.png")
const ROLLED_BLUEPRINT := preload("res://assets/prologue/items/rolled_blueprint_scroll_alpha.png")
const ROLLED_MAP := preload("res://assets/prologue/items/rolled_map_scroll_alpha.png")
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
		1: return _blueprint_room()
		3: return _yellow_adventure_room()
		4: return _green_room()
		6: return _yellow_green_resonance_room()
		8: return _cyan_room()
		10: return _full_trio_room()
		12: return _prefinal_room()
		14: return _epilogue_room()
		_: return {}


static func room_title(room_index: int) -> String:
	var titles := [
		"ПРИВАЛ АСТАРИМА", "ЧЕРТЁЖ", "ARENA #1 · ЖЁЛТЫЙ", "НАПРАВЛЯЮЩИЙ ЗАТВОР",
		"ЗЕЛЁНЫЙ РЕЗОНАТОР", "ARENA #2 · Ж/З", "ПЕРВЫЙ РЕЗОНАНС Ж/З", "ARENA #3 · Ж/З",
		"ГОЛУБОЙ РЕЗОНАТОР", "ARENA #4 · Ж/З/Г", "РЕЗОНАНС З/Г", "ARENA #5 · ЭКЗАМЕН",
		"ПОСЛЕДНИЙ РАЗГОВОР", "АСТАРИМ", "НАСЛЕДИЕ АСТАРИМА",
	]
	return titles[clampi(room_index, 0, titles.size() - 1)]


static func _dialogue(lines: Array[Dictionary]) -> Dictionary:
	return {"messages": lines}


static func _line(ru: String, en: String, speaker: String = "АСТАРИМ") -> Dictionary:
	return {
		"speaker": {"ru": speaker, "en": "ASTARIM" if speaker == "АСТАРИМ" else speaker},
		"voice": &"irvel",
		"text": {"ru": ru, "en": en},
	}


static func _astarim(rect: Rect2, dialogue: Dictionary, label: String = "АСТАРИМ") -> Dictionary:
	return {
		"id": &"astarim", "label": label, "kind": &"npc", "rect": rect, "z": 6,
		"texture": ASTARIM,
		"inspect_text": "Астарим ждёт ответа.",
		"effects": {"inspect": {"event": &"dialogue_requested", "payload": {"dialogue": dialogue}}},
	}


static func _door(id: StringName, label: String, rect: Rect2, opened: bool = false) -> Dictionary:
	return {
		"id": id, "label": label, "kind": &"door", "rect": rect, "z": 2,
		"initial_state": &"open" if opened else &"default",
		"inspect_text": "Проход пока закрыт.",
	}


static func _base(id: StringName, title: String, background: Texture2D, intro: String, items: Array, dialogue: Dictionary = {}) -> Dictionary:
	var result := {
		"id": id,
		"background": background,
		"title": "МОРЕ ОБЛОМКОВ · %s" % title,
		"horizon_y": 405.0,
		"intro_text": intro,
		"items": items,
	}
	if not dialogue.is_empty():
		result["entry_dialogue"] = dialogue
	return result


static func _astarim_room() -> Dictionary:
	var intro := _dialogue([
		_line("Ты в Море обломков. Здесь Резонатор — физический прибор, а не заклинание.", "You are in the Sea of Debris. A Resonator is a physical instrument, not a spell."),
		_line("Сначала научись двигаться, читать фронты и управлять прибором. Потом спорь с моими решениями.", "First learn to move, read fronts, and control the instrument. Then argue with my solutions."),
	])
	return _base(&"prologue_01_astarim", "ПРИВАЛ АСТАРИМА · 1/15", WORKSHOP,
		"Осмотрите Астарима, карту и оборудование. Проход справа ведёт к Чертежу.", [
			_astarim(Rect2(105, 180, 205, 355), intro),
			{"id": &"astarim_map", "label": "КАРТА АСТАРИМА", "kind": &"object", "rect": Rect2(390, 300, 230, 145), "z": 4, "texture": ROLLED_MAP, "inspect_text": "Старая карта покрыта слоями маршрутов. Пока она принадлежит Астариму."},
			{"id": &"training_rack", "label": "УЧЕБНЫЕ ПРИБОРЫ", "kind": &"mechanism", "rect": Rect2(705, 270, 210, 185), "z": 4, "texture": TRAINING_TARGET, "inspect_text": "Мишень и три заёмных корпуса приготовлены для обучения."},
			_door(&"next", "К ЧЕРТЕЖУ", Rect2(1080, 190, 145, 350), true),
		], intro)


static func _blueprint_room() -> Dictionary:
	var lesson := _dialogue([
		_line("Чертёж неизменен: три вершины, три ребра и место Ковырялки. Пустые места усилителей пока просто запомни.", "The Blueprint is immutable: three vertices, three edges, and a Prying Tool place. Just remember the empty enhancement slots for now."),
		_line("Возьми Жёлтые. Три корпуса дадут увидеть FIFO ещё до того, как мы смешаем цвета.", "Take the Yellow instruments. Three bodies will make FIFO visible before we mix colors."),
	])
	return _base(&"prologue_02_blueprint", "ЧЕРТЁЖ · 2/15", WORKSHOP,
		"Возьмите учебные Жёлтые Резонаторы. После получения Чертёж всегда доступен рядом с меню.", [
			{"id": &"blueprint", "label": "ЧЕРТЁЖ", "kind": &"object", "rect": Rect2(180, 105, 650, 500), "z": 2, "texture": BLUEPRINT, "inspect_text": "Три вершины и три постоянных ребра. Геометрия Чертежа никогда не меняется."},
			{"id": &"yellow_training_set", "label": "ЖЁЛТЫЕ ×3", "kind": &"mechanism", "rect": Rect2(875, 235, 185, 185), "z": 5, "texture": YELLOW, "inspect_text": "Прямой учебный Резонатор Раафы.", "effects": {"inspect": {"event": &"yellow_acquired", "text": "Три Жёлтых корпуса заняли вершины Чертежа.", "set_states": {&"yellow_training_set": &"moved", &"next": &"open"}, "set_enabled": {&"yellow_training_set": false}, "acquire_items": [&"training_yellow_1", &"training_yellow_2", &"training_yellow_3"]}}},
			_door(&"next", "ARENA #1", Rect2(1090, 190, 135, 350)),
		], lesson)


static func _yellow_adventure_room() -> Dictionary:
	var lesson := _dialogue([
		_line("На арене ты запускал волны сам. Здесь прибор работает автономно. Направь Жёлтый на затвор.", "In the Arena you launched waves yourself. Here the instrument runs autonomously. Aim Yellow at the shutter."),
		_line("И да — можешь разрушить опору Ковырялкой. Обход тоже является решением.", "And yes—you may break the support with the Prying Tool. A bypass is still a solution."),
	])
	return _base(&"prologue_04_yellow_adventure", "НАПРАВЛЯЮЩИЙ ЗАТВОР · 4/15", TRAINING_GROUND,
		"1–3 — выбрать · ПКМ — поставить и направить Жёлтый · E — выбрать/убрать Ковырялку.", [
			_astarim(Rect2(70, 220, 175, 310), lesson),
			{"id": &"yellow_shutter", "label": "Ж-ЗАТВОР", "kind": &"mechanism", "rect": Rect2(720, 240, 165, 165), "z": 5, "texture": TRAINING_TARGET, "required_wave_color": 4, "inspect_text": "Затвор отвечает на прямой фронт.", "effects": {"wave": {"event": &"yellow_solved", "text": "Прямой фронт сдвинул затвор.", "set_states": {&"yellow_shutter": &"activated", &"next": &"open"}}}},
			{"id": &"shutter_support", "label": "ОПОРА", "kind": &"barrier", "rect": Rect2(900, 310, 95, 190), "z": 6, "inspect_text": "Опора держит затвор снизу.", "pry_action": &"break", "pry_text": "Опора сломана. Затвор падает.", "effects": {"pry": {"event": &"pry_bypass", "set_states": {&"next": &"open"}}}},
			_door(&"next", "К ЗЕЛЁНОМУ", Rect2(1080, 190, 145, 350)),
		], lesson)


static func _green_room() -> Dictionary:
	var lesson := _dialogue([_line("Зелёный строит спираль. Основы ты уже знаешь — добавь его во вторую рабочую позицию.", "Green builds a spiral. You know the basics—add it to the second working position.")])
	return _base(&"prologue_05_green", "ЗЕЛЁНЫЙ РЕЗОНАТОР · 5/15", WORKSHOP,
		"Возьмите Зелёный Резонатор. Старые операции повторно не объясняются.", [
			_astarim(Rect2(95, 200, 190, 330), lesson),
			{"id": &"green_resonator", "label": "ЗЕЛЁНЫЙ", "kind": &"mechanism", "rect": Rect2(510, 240, 210, 210), "z": 5, "texture": GREEN, "inspect_text": "Спиральный Резонатор Хеневи.", "effects": {"inspect": {"event": &"green_acquired", "text": "Зелёный добавлен в рабочую сборку.", "set_states": {&"green_resonator": &"moved", &"next": &"open"}, "set_enabled": {&"green_resonator": false}, "acquire_items": [&"training_green"]}}},
			_door(&"next", "ARENA #2", Rect2(1080, 190, 145, 350)),
		], lesson)


static func _yellow_green_resonance_room() -> Dictionary:
	var lesson := _dialogue([_line("Не ищи третий прибор. Поставь Жёлтый и Зелёный так, чтобы их волны встретились у мишени.", "Do not look for a third instrument. Place Yellow and Green so their waves meet at the target.")])
	return _base(&"prologue_07_yz", "ПЕРВЫЙ ЕСТЕСТВЕННЫЙ РЕЗОНАНС · 7/15", TRAINING_GROUND,
		"Создайте естественный Ж/З-Резонанс у мишени. Формула не выдаётся заранее.", [
			_astarim(Rect2(65, 210, 175, 315), lesson),
			{"id": &"resonance_target", "label": "МИШЕНЬ Ж/З", "kind": &"mechanism", "rect": Rect2(690, 275, 175, 175), "z": 5, "texture": TRAINING_TARGET, "required_resonance": &"yz", "resonance_text": "Пересечение стало самостоятельной фигурой Резонанса.", "unavailable_text": "Мишень слишком далеко и слишком высоко для Ковырялки.", "effects": {"resonance": {"event": &"yz_discovered", "text": "Ж/З возник между двумя волнами. Это не новый Резонатор.", "set_states": {&"next": &"open"}}}},
			_door(&"next", "ARENA #3", Rect2(1080, 190, 145, 350)),
		], lesson)


static func _cyan_room() -> Dictionary:
	var lesson := _dialogue([_line("Голубой строит окружность. Теперь у тебя есть все три базовые геометрии.", "Cyan builds a circle. You now have all three basic geometries.")])
	return _base(&"prologue_09_cyan", "ГОЛУБОЙ РЕЗОНАТОР · 9/15", WORKSHOP,
		"Возьмите Голубой. Рабочая учебная тройка станет Ж/З/Г.", [
			_astarim(Rect2(95, 200, 190, 330), lesson),
			{"id": &"cyan_resonator", "label": "ГОЛУБОЙ", "kind": &"mechanism", "rect": Rect2(510, 240, 210, 210), "z": 5, "texture": CYAN, "inspect_text": "Круговой Резонатор Мутея.", "effects": {"inspect": {"event": &"cyan_acquired", "text": "Учебная тройка Ж/З/Г собрана.", "set_states": {&"cyan_resonator": &"moved", &"next": &"open"}, "set_enabled": {&"cyan_resonator": false}, "acquire_items": [&"training_cyan"]}}},
			_door(&"next", "ARENA #4", Rect2(1080, 190, 145, 350)),
		], lesson)


static func _full_trio_room() -> Dictionary:
	var lesson := _dialogue([_line("Ж/З ты уже нашёл. Теперь найди соседство Зелёного и Голубого без моей формулы.", "You already found Yellow/Green. Now discover the Green/Cyan adjacency without my formula.")])
	return _base(&"prologue_11_zg", "ПОЛНАЯ ТРОЙКА · 11/15", TRAINING_GROUND,
		"Самостоятельно создайте З/Г-Резонанс у распределённого механизма.", [
			_astarim(Rect2(65, 210, 175, 315), lesson),
			{"id": &"distributed_target", "label": "МЕХАНИЗМ З/Г", "kind": &"mechanism", "rect": Rect2(660, 245, 220, 220), "z": 5, "texture": TRAINING_TARGET, "required_resonance": &"zg", "resonance_text": "Круг и спираль собрали радиальную структуру.", "unavailable_text": "Распределённую волновую структуру нельзя поддеть металлом.", "effects": {"resonance": {"event": &"zg_discovered", "text": "З/Г открыт без подсказки. Проход к контрольному бою открыт.", "set_states": {&"next": &"open"}}}},
			_door(&"next", "ARENA #5", Rect2(1080, 190, 145, 350)),
		], lesson)


static func _prefinal_room() -> Dictionary:
	var talk := _dialogue([
		_line("Дальше я не подсказываю. Ты уже умеешь видеть причинность сам.", "From here I give no hints. You can already see causality for yourself."),
		_line("Когда войдёшь на корабль, это будет не урок.", "When you enter the ship, it will not be a lesson."),
	])
	return _base(&"prologue_13_pause", "ПОСЛЕДНИЙ РАЗГОВОР · 13/15", FINAL_SHIP,
		"Поговорите с Астаримом и осмотрите корабль. Когда будете готовы, войдите на арену.", [
			_astarim(Rect2(150, 185, 220, 380), talk),
			{"id": &"purple_pair", "label": "ФИОЛЕТОВАЯ ПАРА", "kind": &"mechanism", "rect": Rect2(840, 300, 180, 145), "z": 4, "texture": PURPLE_LISSAJOUS, "inspect_text": "Два собственных Резонатора Астарима готовы к бою."},
			_door(&"next", "ВОЙТИ В БОЙ", Rect2(1080, 190, 145, 350), true),
		], talk)


static func _epilogue_room() -> Dictionary:
	var farewell := _dialogue([
		_line("Отнеси мою карту Пеме Норбу в монастырь Таши-Ло.", "Take my map to Pema Norbu at the Tashi-Lo monastery."),
		_line("Учебные приборы останутся здесь. Эти три Фиолетовых теперь твои.", "The training instruments remain here. These three Violet Resonators are yours now."),
	])
	return _base(&"prologue_15_legacy", "НАСЛЕДИЕ АСТАРИМА · 15/15", FINAL_SHIP,
		"Примите наследие Астарима: Ф/Ф/Ф, карту и поручение Пеме Норбу.", [
			{"id": &"astarim_remains", "label": "АСТАРИМ", "kind": &"object", "rect": Rect2(80, 190, 255, 390), "z": 3, "texture": ASTARIM, "inspect_text": "Астарим окончательно мёртв."},
			{"id": &"astarim_legacy", "label": "КАРТА АСТАРИМА", "kind": &"mechanism", "rect": Rect2(365, 175, 430, 345), "z": 5, "texture": OPEN_MAP, "inspect_text": "Карта и последнее поручение Астарима.", "effects": {"inspect": {"event": &"legacy_acquired", "text": "Получены постоянные Ф/Ф/Ф и карта Астарима. Задание: Пема Норбу, Таши-Ло.", "set_states": {&"astarim_legacy": &"moved", &"next": &"open"}, "set_enabled": {&"astarim_legacy": false}, "acquire_items": [&"player_violet_tyrian", &"player_violet_lissajous", &"player_violet_third", &"astarim_map"]}}},
			{"id": &"legacy_violet_tyrian", "label": "Ф · ТИРСКИЙ", "kind": &"object", "rect": Rect2(820, 145, 125, 125), "z": 6, "texture": PURPLE_TYRIAN, "inspect_text": "Первый физический Фиолетовый экземпляр наследия."},
			{"id": &"legacy_violet_lissajous", "label": "Ф · ЛИССАЖУ", "kind": &"object", "rect": Rect2(900, 290, 125, 125), "z": 6, "texture": PURPLE_LISSAJOUS, "inspect_text": "Второй физический Фиолетовый экземпляр наследия."},
			{"id": &"legacy_violet_main", "label": "Ф · ОСНОВНОЙ", "kind": &"object", "rect": Rect2(810, 445, 125, 125), "z": 6, "texture": PURPLE_MAIN, "inspect_text": "Третий Фиолетовый экземпляр, используемый в основной игре."},
			_door(&"next", "ПОКИНУТЬ МОРЕ", Rect2(1080, 190, 145, 350)),
		], farewell)
