class_name PrologueTutorialCatalog
extends RefCounted


static func for_room(room_index: int) -> Dictionary:
	match room_index:
		3:
			return _card("prologue.arena.cyan", "ПЕРВЫЙ ЦИКЛ",
				"Треугольник повторяет Чертёж: верхняя вершина — следующий прибор. ПКМ ставит его, короткое нажатие запускает фронт.",
				"FIRST CYCLE", "The triangle mirrors the Blueprint: its top vertex is next. RMB places it; a short press launches the front.", "resonator")
		6:
			return _card("prologue.arena.cyan_green", "ГОЛУБОЙ → ЗЕЛЁНЫЙ",
				"После установки верхняя вершина поворачивается автоматически. Поставьте Г, затем З; удержание запускает каскад.",
				"CYAN → GREEN", "After placement the top vertex rotates automatically. Place C then G; holding launches a cascade.", "violet_pair")
		8:
			return _card("prologue.arena.zg", "ПОВТОРЕНИЕ З/Г",
				"Воспроизведите только что найденный З/Г-Резонанс под Фиолетовыми фронтами. Выбора цифрами нет — порядок задаёт Чертёж.",
				"GREEN/CYAN REPEAT", "Reproduce the Green/Cyan Resonance under Violet fronts. Number keys do not select instruments; the Blueprint sets the order.", "blue_violet")
		11:
			return _card("prologue.arena.trio", "ПОЛНАЯ ТРОЙКА",
				"Г→З→Ж: круг, спираль и направленная прямая. Треугольник показывает цикл и оранжевым отмечает старейший узел FIFO.",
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
