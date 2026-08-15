class_name PrologueTutorialCatalog
extends RefCounted


static func for_room(room_index: int) -> Dictionary:
	match room_index:
		2:
			return _card("prologue.arena1", "ПЕРВЫЙ ФРОНТ",
				"WASD — движение, Space — рывок. 1–3 выбирают корпус. ПКМ ставит Жёлтый и задаёт направление. ЛКМ — точный залп, удержание ЛКМ — каскад.",
				"FIRST FRONT", "WASD moves, Space dashes. 1–3 select a body. RMB places and aims Yellow. Tap LMB for precision; hold LMB for a cascade.", "resonator")
		5:
			return _card("prologue.arena2", "ДВА ЦВЕТА",
				"Переключайтесь между Жёлтым и Зелёным. FIFO справа показывает старейший из трёх установленных приборов.",
				"TWO COLORS", "Switch between Yellow and Green. The FIFO on the right marks the oldest of the three placed instruments.", "violet_pair")
		7:
			return _card("prologue.arena3", "Ж/З ПОД ДАВЛЕНИЕМ",
				"Воспроизведите найденный Ж/З-Резонанс, пока опасные фронты меняют свободное пространство.",
				"YELLOW/GREEN UNDER PRESSURE", "Reproduce the discovered Yellow/Green Resonance while hostile fronts reshape free space.", "blue_violet")
		9:
			return _card("prologue.arena4", "ПОЛНАЯ ТРОЙКА",
				"Теперь доступны прямая, спираль и круг. Поставьте все три цвета и следите за FIFO.",
				"FULL TRIO", "Line, spiral, and circle are now available. Place all three colors and watch FIFO.", "resonator")
		11:
			return _card("prologue.arena5", "КОНТРОЛЬНЫЙ БОЙ",
				"Выберите нужную геометрию, используйте короткий и каскадный запуск, известные пары и Ковырялку. Дальше подсказок не будет.",
				"COMBAT TEST", "Choose the geometry, use precise and cascade launches, known pairs, and the Prying Tool. There will be no more hints.", "crossbar")
		_:
			return {}


static func _card(id: String, ru_title: String, ru_body: String, en_title: String, en_body: String, diagram: String) -> Dictionary:
	return {
		"id": id,
		"title": {"ru": ru_title, "en": en_title},
		"body": {"ru": ru_body, "en": en_body},
		"diagram": diagram,
	}
