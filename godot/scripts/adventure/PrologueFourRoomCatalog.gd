class_name PrologueFourRoomCatalog
extends RefCounted

const WORKSHOP := preload("res://assets/prologue/backgrounds/astarim_workshop_16x9.png")
const TRAINING_GROUND := preload("res://assets/prologue/backgrounds/astarim_training_ground_16x9.png")
const FINAL_SHIP := preload("res://assets/prologue/backgrounds/astarim_final_ship_16x9.png")
const ASTARIM := preload("res://assets/prologue/actors/astarim_3quarter_alpha_cropped.png")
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
		5: return _green_adventure_room()
		7: return _cyan_green_resonance_room()
		10: return _yellow_adventure_room()
		12: return _blueprint_causality_room()
		14: return _epilogue_room()
		_: return {}


static func room_title(room_index: int) -> String:
	var titles := [
		"ПРИВАЛ АСТАРИМА", "ЧЕРТЁЖ · ГОЛУБОЙ", "КРУГ", "ARENA #1 · ГОЛУБОЙ",
		"ЧЕРТЁЖ · ЗЕЛЁНЫЙ", "СПИРАЛЬ", "ARENA #2 · Г/З", "ПЕРВЫЙ РЕЗОНАНС З/Г",
		"ARENA #3 · З/Г", "ЧЕРТЁЖ · ЖЁЛТЫЙ", "НАПРАВЛЕННЫЙ ФРОНТ",
		"ARENA #4 · ПОЛНАЯ ТРОЙКА", "ЧЕРТЁЖ КАК ПРИЧИНА", "АСТАРИМ", "НАСЛЕДИЕ",
	]
	return titles[clampi(room_index, 0, titles.size() - 1)]


static func _dialogue(lines: Array[Dictionary]) -> Dictionary:
	return {"left": "res://assets/prologue/actors/astarim_3quarter_alpha_cropped.png", "messages": lines}


static func _line(ru: String, en: String) -> Dictionary:
	return {
		"speaker": {"ru": "АСТАРИМ", "en": "ASTYRIM"},
		"voice": &"astarim",
		"text": {"ru": ru, "en": en},
	}


static func _astarim(rect: Rect2, dialogue: Dictionary, label: String = "АСТАРИМ") -> Dictionary:
	return {
		"id": &"astarim", "label": label, "kind": &"npc", "rect": rect, "z": 8,
		"texture": ASTARIM, "inspect_text": "Астарим наблюдает за упражнением.",
		"effects": {"inspect": {"event": &"dialogue_requested", "payload": {"dialogue": dialogue}}},
	}


static func _door(id: StringName, label: String, rect: Rect2, initially_open: bool = false) -> Dictionary:
	return {
		"id": id, "label": label, "kind": &"door", "rect": rect, "z": 20,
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
	var intro := _dialogue([
		_line("Ты не носишь цвет. Начни с формы: сначала Чертёж, затем поле.", "You carry no color. Begin with form: first the Blueprint, then the field."),
		_line("Я покажу один прибор. Всё остальное ты увидишь в его действии.", "I will show you one instrument. You will see the rest in its action."),
	])
	return _base(&"prologue_01_astarim", "ПРИВАЛ АСТАРИМА · 1/15", WORKSHOP,
		"Поговорите с Астаримом и пройдите к Чертежу.", [
			_astarim(Rect2(105, 180, 205, 355), intro),
			_door(&"next", "К ЧЕРТЕЖУ", Rect2(1080, 190, 145, 350), true),
		], intro)


static func _cyan_adventure_room() -> Dictionary:
	var lesson := _dialogue([
		_line("Голубой строит окружность. Поставь его так, чтобы автоматический фронт достиг приёмника.", "Cyan builds a circle. Place it so its automatic front reaches the receiver."),
	])
	return _base(&"prologue_03_cyan_adventure", "КРУГ · 3/15", TRAINING_GROUND,
		"ПКМ — поставить следующий прибор по Чертежу. Голубой не требует направления.", [
			_astarim(Rect2(70, 220, 175, 310), lesson),
			{"id": &"cyan_target", "label": "КРУГОВОЙ ПРИЁМНИК", "kind": &"mechanism", "rect": Rect2(735, 245, 175, 175), "z": 5, "texture": TRAINING_TARGET, "required_wave_color": 2, "inspect_text": "Приёмник ждёт кругового фронта.", "effects": {"wave": {"event": &"cyan_solved", "text": "Круг достиг приёмника. Проход открыт.", "set_states": {&"cyan_target": &"activated", &"next": &"open"}}, "pry": {"event": &"pry_bypass", "text": "Ковырялка сорвала фиксатор приёмника.", "set_states": {&"next": &"open"}}}},
			_door(&"next", "НА ARENA #1", Rect2(1080, 190, 145, 350)),
		], lesson)


static func _green_adventure_room() -> Dictionary:
	var lesson := _dialogue([
		_line("Теперь после круга идёт спираль. Следи не за кнопками, а за поворотом Чертежа.", "The spiral now follows the circle. Watch the Blueprint turn, not the buttons."),
	])
	return _base(&"prologue_06_green_adventure", "СПИРАЛЬ · 6/15", TRAINING_GROUND,
		"Поставьте Голубой, затем Зелёный. Спираль должна задеть механизм.", [
			_astarim(Rect2(70, 220, 175, 310), lesson),
			{"id": &"green_target", "label": "СПИРАЛЬНЫЙ МЕХАНИЗМ", "kind": &"mechanism", "rect": Rect2(735, 245, 175, 175), "z": 5, "texture": TRAINING_TARGET, "required_wave_color": 3, "inspect_text": "Механизм отвечает на Зелёную спираль.", "effects": {"wave": {"event": &"green_solved", "text": "Спираль зацепила механизм.", "set_states": {&"green_target": &"activated", &"next": &"open"}}, "pry": {"event": &"pry_bypass", "text": "Ковырялка сорвала привод.", "set_states": {&"next": &"open"}}}},
			_door(&"next", "НА ARENA #2", Rect2(1080, 190, 145, 350)),
		], lesson)


static func _cyan_green_resonance_room() -> Dictionary:
	var lesson := _dialogue([
		_line("Не ищи третьего прибора. Размести круг и спираль так, чтобы их работа встретилась у цели.", "Do not look for a third instrument. Place circle and spiral so their work meets at the target."),
	])
	return _base(&"prologue_08_zg", "ПЕРВЫЙ ЕСТЕСТВЕННЫЙ РЕЗОНАНС · 8/15", TRAINING_GROUND,
		"Добейтесь физического взаимодействия Голубого и Зелёного. Формула не выдаётся заранее.", [
			_astarim(Rect2(65, 210, 175, 315), lesson),
			{"id": &"resonance_target", "label": "УДАЛЁННАЯ МИШЕНЬ", "kind": &"mechanism", "rect": Rect2(690, 275, 175, 175), "z": 5, "texture": TRAINING_TARGET, "required_resonance": &"zg", "resonance_text": "Круг и спираль стали самостоятельной фигурой.", "unavailable_text": "Мишень находится вне досягаемости Ковырялки.", "effects": {"resonance": {"event": &"zg_discovered", "text": "З/Г возник между двумя волнами.", "set_states": {&"next": &"open"}}}},
			_door(&"next", "НА ARENA #3", Rect2(1080, 190, 145, 350)),
		], lesson)


static func _yellow_adventure_room() -> Dictionary:
	var lesson := _dialogue([
		_line("Жёлтый сложнее: место задаёт начало, жест — направление. Остальное ты уже знаешь.", "Yellow is harder: position sets the start, the gesture sets direction. You know the rest."),
	])
	return _base(&"prologue_11_yellow", "НАПРАВЛЕННЫЙ ФРОНТ · 11/15", TRAINING_GROUND,
		"Дождитесь Жёлтого в верхней вершине, затем ПКМ задайте точку и направление.", [
			_astarim(Rect2(70, 220, 175, 310), lesson),
			{"id": &"yellow_target", "label": "НАПРАВЛЕННЫЙ ЗАТВОР", "kind": &"mechanism", "rect": Rect2(735, 245, 175, 175), "z": 5, "texture": TRAINING_TARGET, "required_wave_color": 4, "inspect_text": "Затвор отвечает на прямой фронт.", "effects": {"wave": {"event": &"yellow_solved", "text": "Прямой фронт сдвинул затвор.", "set_states": {&"yellow_target": &"activated", &"next": &"open"}}}},
			_door(&"next", "НА ARENA #4", Rect2(1080, 190, 145, 350)),
		], lesson)


static func _blueprint_causality_room() -> Dictionary:
	var lesson := _dialogue([
		_line("Здесь важны не только приборы, но и то, что следует за чем. Чертёж меняет порядок в мире.", "Here the instruments are not enough. What follows what matters. The Blueprint changes the order in the world."),
	])
	return _base(&"prologue_13_blueprint_cause", "ЧЕРТЁЖ КАК ПРИЧИНА · 13/15", FINAL_SHIP,
		"Откройте Чертёж и добейтесь порядка, в котором Жёлтый следует перед Зелёным.", [
			_astarim(Rect2(65, 185, 220, 380), lesson),
			{"id": &"ordered_target", "label": "МЕХАНИЗМ Ж/З", "kind": &"mechanism", "rect": Rect2(690, 275, 175, 175), "z": 5, "texture": TRAINING_TARGET, "required_resonance": &"yz", "resonance_text": "Направленный фронт и спираль сложились в Ж/З.", "effects": {"resonance": {"event": &"yz_discovered", "text": "Ж/З подтвердил новый порядок Чертежа.", "set_states": {&"next": &"open"}}}},
			_door(&"next", "К АСТАРИМУ", Rect2(1080, 190, 145, 350)),
		], lesson)


static func last_conversation() -> Dictionary:
	return _dialogue([
		_line("Теперь ты видишь не отдельные формы, а причинность между ними.", "Now you see not separate forms, but causality between them."),
		_line("Дальше я не подсказываю. Собери поле так, как считаешь правильным.", "From here I give no hints. Build the field as you think right."),
	])


static func resonance_explanation() -> Dictionary:
	return _dialogue([
		_line("Резонанс — не новый Резонатор. Это то, что возникает между двумя.", "A Resonance is not a new Resonator. It is what arises between two."),
	])


static func _epilogue_room() -> Dictionary:
	var farewell := _dialogue([
		_line("Учебные приборы останутся здесь. Эти три Фиолетовых — уже твои.", "The training instruments remain here. These three Violet ones are yours."),
		_line("Разложи их на Чертежe сам. Потом возьми карту и продолжай путь.", "Lay them onto the Blueprint yourself. Then take the map and continue."),
	])
	return _base(&"prologue_15_legacy", "НАСЛЕДИЕ АСТАРИМА · 15/15", FINAL_SHIP,
		"Примите три Фиолетовых и карту Астарима.", [
			{"id": &"astarim_remains", "label": "АСТАРИМ", "kind": &"object", "rect": Rect2(80, 190, 255, 390), "z": 3, "texture": ASTARIM, "inspect_text": "Астарим окончательно мёртв."},
			{"id": &"astarim_legacy", "label": "КАРТА АСТАРИМА", "kind": &"mechanism", "rect": Rect2(365, 175, 430, 345), "z": 5, "texture": OPEN_MAP, "inspect_text": "Карта и последнее поручение Астарима.", "effects": {"inspect": {"event": &"legacy_acquired", "text": "Получены Ф/Ф/Ф и карта Астарима.", "set_states": {&"astarim_legacy": &"moved", &"next": &"open"}, "set_enabled": {&"astarim_legacy": false}, "acquire_items": [&"player_violet_tyrian", &"player_violet_lissajous", &"player_violet_third", &"astarim_map"]}}},
			{"id": &"legacy_violet_tyrian", "label": "Ф · ТИРСКИЙ", "kind": &"object", "rect": Rect2(820, 145, 125, 125), "z": 6, "texture": PURPLE_TYRIAN, "inspect_text": "Первый физический Фиолетовый экземпляр."},
			{"id": &"legacy_violet_lissajous", "label": "Ф · ЛИССАЖУ", "kind": &"object", "rect": Rect2(900, 290, 125, 125), "z": 6, "texture": PURPLE_LISSAJOUS, "inspect_text": "Второй физический Фиолетовый экземпляр."},
			{"id": &"legacy_violet_main", "label": "Ф · ОСНОВНОЙ", "kind": &"object", "rect": Rect2(810, 445, 125, 125), "z": 6, "texture": PURPLE_MAIN, "inspect_text": "Третий Фиолетовый экземпляр."},
			_door(&"next", "ПОКИНУТЬ МОРЕ", Rect2(1080, 190, 145, 350)),
		], farewell)
