class_name PrologueTutorialCatalog
extends RefCounted


static func for_room(room_index: int) -> Dictionary:
	match room_index:
		3:
			return _card("prologue.arena.cyan", "ПЕРВЫЙ ЦИКЛ",
				"Треугольник повторяет Чертёж: верхняя вершина — следующий прибор. ПКМ ставит его, короткое нажатие запускает фронт.",
				"FIRST CYCLE", "The triangle mirrors the Blueprint: its top vertex is next. RMB places it; a short press launches the front.", "resonator")
		6:
			return _card("prologue.arena.zg", "ЗЕЛЁНЫЙ И ГОЛУБОЙ",
				"Воспроизведите Резонанс Зелёного и Голубого под Фиолетовыми фронтами. Порядок Резонаторов задаёт Чертёж.",
				"GREEN/CYAN REPEAT", "Reproduce the Green/Cyan Resonance under Violet fronts. Number keys do not select instruments; the Blueprint sets the order.", "blue_violet")
		9:
			return _card("prologue.arena.trio", "ПОЛНАЯ ТРОЙКА",
				"Голубой, Зелёный, Жёлтый: круг, спираль и направленная прямая. Треугольник показывает порядок и отмечает старейший прибор оранжевым.",
				"FULL TRIO", "C→G→Y: circle, spiral, and directional line. The triangle shows the cycle and marks the oldest FIFO node in orange.", "crossbar")
		_:
			return {}


static func _card(id: String, ru_title: String, ru_body: String, en_title: String, en_body: String, diagram: String) -> Dictionary:
	return {
		"id": id,
		"title": {"ru": ru_title, "en": en_title},
		"body": {"ru": ru_body, "en": en_body},
		"diagram": diagram,
	}
