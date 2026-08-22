class_name PrologueTutorialCatalog
extends RefCounted


static func for_room(room_index: int) -> Dictionary:
	match room_index:
		3:
			return _card("prologue.arena.cyan", "КОРОТКИЙ ЗАЛП",
				"ЛКМ выпускает один фронт из всех установленных Резонаторов. Дождитесь просвета во Фиолетовой волне.",
				"SHORT VOLLEY", "LMB releases one front from every placed Resonator. Wait for an opening in the Violet wave.", "cyan_front")
		6:
			return _card("prologue.arena.zg", "ЗЕЛЁНЫЙ И ГОЛУБОЙ",
				"Совместите круг Голубого и спираль Зелёного у цели. Их реальное пересечение создаёт Резонанс З/Г.",
				"GREEN/CYAN", "Meet the Cyan circle and Green spiral at the target. Their actual intersection creates G/C Resonance.", "zg_resonance")
		9:
			return _card("prologue.arena.trio", "ЗАМЕНА FIFO",
				"После трёх установок следующий ПКМ переносит выбранный Резонатор в конец очереди. Оранжевая вершина HUD показывает старейший прибор.",
				"FIFO REPLACEMENT", "After three placements, the next RMB moves the selected Resonator to the back of the queue. The orange HUD vertex marks the oldest instrument.", "trio_fifo")
		_:
			return {}


static func _card(id: String, ru_title: String, ru_body: String, en_title: String, en_body: String, diagram: String) -> Dictionary:
	return {
		"id": id,
		"title": {"ru": ru_title, "en": en_title},
		"body": {"ru": ru_body, "en": en_body},
		"diagram": diagram,
	}
