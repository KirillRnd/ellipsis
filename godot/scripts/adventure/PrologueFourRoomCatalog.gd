class_name PrologueFourRoomCatalog
extends RefCounted

const SECOND_FOCUS_BACKGROUND := preload("res://assets/interlude/backgrounds/steel_crossbar.png")


static func room(room_index: int) -> Dictionary:
	match room_index:
		0:
			return _astarim_room()
		1:
			return _blueprint_room()
		3:
			return _yellow_adventure_room()
		_:
			return {}


static func _dialogue(lines: Array[Dictionary]) -> Dictionary:
	return {"messages": lines}


static func _astarim_room() -> Dictionary:
	var introduction := _dialogue([
		{
			"speaker": {"ru": "АСТАРИМ", "en": "ASTARIM"},
			"voice": &"irvel",
			"text": {
				"ru": "Ты в Море обломков. Здесь Резонатор — не заклинание, а физический прибор.",
				"en": "You are in the Sea of Debris. A Resonator is a physical instrument here, not a spell.",
			},
		},
		{
			"speaker": {"ru": "АСТАРИМ", "en": "ASTARIM"},
			"voice": &"irvel",
			"text": {
				"ru": "Осмотри мою карту и стойку. Затем пройдём к Чертежу.",
				"en": "Inspect my map and equipment rack. Then we will move to the Blueprint.",
			},
		},
	])
	return {
		"id": &"prologue_01_astarim",
		"background": SECOND_FOCUS_BACKGROUND,
		"title": "МОРЕ ОБЛОМКОВ · ПРИВАЛ АСТАРИМА · 1/4",
		"horizon_y": 388.0,
		"intro_text": "ЛКМ — осмотреть предмет · поговорите с Астаримом · дверь ведёт к Чертежу",
		"entry_dialogue": introduction,
		"items": [
			{
				"id": &"astarim",
				"label": "АСТАРИМ",
				"kind": &"npc",
				"rect": Rect2(155.0, 240.0, 125.0, 220.0),
				"z": 5,
				"inspect_text": "Астарим ждёт, когда вы будете готовы к уроку.",
				"effects": {"inspect": {"event": &"dialogue_requested", "payload": {"dialogue": introduction}}},
			},
			{
				"id": &"astarim_map",
				"label": "КАРТА АСТАРИМА",
				"kind": &"object",
				"rect": Rect2(370.0, 235.0, 270.0, 175.0),
				"z": 3,
				"inspect_text": "Физическая карта покрыта рисунками мест и пометками на полях.",
				"effects": {"inspect": {"event": &"map_inspected", "discover_secrets": [&"astarim_map_seen"]}},
			},
			{
				"id": &"training_rack",
				"label": "УЧЕБНАЯ СТОЙКА",
				"kind": &"mechanism",
				"rect": Rect2(705.0, 260.0, 185.0, 190.0),
				"z": 3,
				"inspect_text": "В стойке закреплены три одинаковых корпуса Yellow: ring, fork и cage.",
			},
			{
				"id": &"blueprint_door",
				"label": "К ЧЕРТЕЖУ",
				"kind": &"door",
				"rect": Rect2(1025.0, 215.0, 160.0, 315.0),
				"z": 2,
				"initial_state": &"open",
				"inspect_text": "Проход к рабочему столу Астарима открыт.",
			},
		],
	}


static func _blueprint_room() -> Dictionary:
	return {
		"id": &"prologue_02_blueprint",
		"background": SECOND_FOCUS_BACKGROUND,
		"title": "ЧЕРТЁЖ АСТАРИМА · 2/4",
		"horizon_y": 510.0,
		"intro_text": "Возьмите учебный набор Yellow: три физических экземпляра займут вершины Чертежа",
		"items": [
			{
				"id": &"blueprint_board",
				"label": "НЕИЗМЕННЫЙ ЧЕРТЁЖ",
				"kind": &"object",
				"rect": Rect2(285.0, 155.0, 550.0, 390.0),
				"z": 1,
				"inspect_text": "Три устойчивые вершины, три ребра и глобальный серый слот Ковырялки.",
			},
			{
				"id": &"blueprint_slot_a",
				"label": "ВЕРШИНА I",
				"kind": &"mechanism",
				"rect": Rect2(355.0, 215.0, 105.0, 105.0),
				"z": 3,
				"inspect_text": "Первая постоянная позиция Резонатора.",
			},
			{
				"id": &"blueprint_slot_b",
				"label": "ВЕРШИНА II",
				"kind": &"mechanism",
				"rect": Rect2(655.0, 215.0, 105.0, 105.0),
				"z": 3,
				"inspect_text": "Вторая постоянная позиция Резонатора.",
			},
			{
				"id": &"blueprint_slot_c",
				"label": "ВЕРШИНА III",
				"kind": &"mechanism",
				"rect": Rect2(505.0, 405.0, 105.0, 105.0),
				"z": 3,
				"inspect_text": "Третья постоянная позиция Резонатора.",
			},
			{
				"id": &"yellow_training_set",
				"label": "Ж ×3",
				"kind": &"mechanism",
				"rect": Rect2(925.0, 260.0, 170.0, 145.0),
				"z": 5,
				"inspect_text": "Три заёмных учебных Yellow отличаются корпусами ring, fork и cage.",
				"effects": {
					"inspect": {
						"event": &"training_set_acquired",
						"text": "Учебная тройка Yellow установлена в Чертёж. Пустые слоты усилителей пока остаются пустыми.",
						"set_states": {
							&"yellow_training_set": &"moved",
							&"blueprint_slot_a": &"activated",
							&"blueprint_slot_b": &"activated",
							&"blueprint_slot_c": &"activated",
							&"arena_door": &"open",
						},
						"set_enabled": {&"yellow_training_set": false},
						"acquire_items": [&"training_yellow_ring", &"training_yellow_fork", &"training_yellow_cage"],
					},
				},
			},
			{
				"id": &"arena_door",
				"label": "ARENA #1",
				"kind": &"door",
				"rect": Rect2(1100.0, 205.0, 135.0, 325.0),
				"z": 2,
				"inspect_text": "Сначала установите учебный Yellow в Чертёж.",
			},
		],
	}


static func _yellow_adventure_room() -> Dictionary:
	var lesson := _dialogue([
		{
			"speaker": {"ru": "АСТАРИМ", "en": "ASTARIM"},
			"voice": &"irvel",
			"text": {
				"ru": "В Arena ты запускал прибор вручную. Здесь поставь Yellow и направь его на затвор — дальше он работает сам.",
				"en": "In the Arena you launched it manually. Here, place a Yellow and aim it at the shutter; it will work on its own.",
			},
		},
	])
	return {
		"id": &"prologue_04_yellow_adventure",
		"background": SECOND_FOCUS_BACKGROUND,
		"title": "НАПРАВЛЯЮЩИЙ ЗАТВОР · 4/4",
		"horizon_y": 390.0,
		"intro_text": "1–3 — Yellow · зажмите ПКМ и направьте фронт на затвор · E — физический обход",
		"entry_dialogue": lesson,
		"items": [
			{
				"id": &"astarim_observer",
				"label": "АСТАРИМ",
				"kind": &"npc",
				"rect": Rect2(120.0, 250.0, 120.0, 205.0),
				"z": 4,
				"inspect_text": "Астарим наблюдает за направлением фронта.",
				"effects": {"inspect": {"event": &"dialogue_requested", "payload": {"dialogue": lesson}}},
			},
			{
				"id": &"yellow_shutter",
				"label": "Ж-ЗАТВОР",
				"kind": &"mechanism",
				"rect": Rect2(745.0, 245.0, 145.0, 145.0),
				"z": 5,
				"required_wave_color": 4,
				"inspect_text": "Затвор реагирует на прямой фронт Yellow.",
				"effects": {
					"wave": {
						"event": &"yellow_shutter_opened",
						"text": "Прямой фронт Yellow сдвигает затвор. Проход открыт.",
						"set_states": {&"yellow_shutter": &"activated", &"prologue_exit": &"open"},
					},
				},
			},
			{
				"id": &"shutter_support",
				"label": "ОПОРА",
				"kind": &"barrier",
				"rect": Rect2(905.0, 320.0, 95.0, 175.0),
				"z": 6,
				"inspect_text": "Опора удерживает тот же затвор снизу.",
				"pry_action": &"break",
				"pry_text": "БАМ. Опора разрушена, и затвор падает сам.",
				"effects": {"pry": {"event": &"yellow_lesson_bypassed", "set_states": {&"prologue_exit": &"open"}}},
			},
			{
				"id": &"prologue_exit",
				"label": "ЗАВЕРШИТЬ БЛОК",
				"kind": &"door",
				"rect": Rect2(1060.0, 205.0, 150.0, 325.0),
				"z": 2,
				"inspect_text": "Проход удерживает направляющий затвор.",
			},
		],
	}
