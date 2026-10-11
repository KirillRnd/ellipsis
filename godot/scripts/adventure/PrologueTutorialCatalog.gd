class_name PrologueTutorialCatalog
extends RefCounted


static func for_room(room_index: int) -> Dictionary:
	match room_index:
		3:
			var card := _card("prologue.arena.cyan", "КОРОТКИЙ ЗАЛП",
				"{volley} выпускает один фронт из всех установленных Резонаторов. Дождитесь просвета во Фиолетовой волне.",
				"SHORT VOLLEY", "{volley} releases one front from every placed Resonator. Wait for an opening in the Violet wave.", "cyan_front")
			card["movement_lesson"] = true
			return card
		6:
			return _card("prologue.arena.zg", "ЗЕЛЁНЫЙ И ГОЛУБОЙ",
				"Совместите круг Голубого и спираль Зелёного у цели. Их реальное пересечение создаёт Резонанс З/Г.",
				"GREEN/CYAN", "Meet the Cyan circle and Green spiral at the target. Their actual intersection creates G/C Resonance.", "zg_resonance")
		9:
			var tutorial: Dictionary = PrologueFourRoomCatalog.trio_order_story()["trio"]["tutorial"]
			return _card("prologue.arena.trio", tutorial["title"]["ru"],
				tutorial["body"]["ru"] + "\n\n" + tutorial["full_goal"]["ru"],
				tutorial["title"]["en"], tutorial["body"]["en"] + "\n\n" + tutorial["full_goal"]["en"], "trio_fifo")
		_:
			return {}


static func _card(id: String, ru_title: String, ru_body: String, en_title: String, en_body: String, diagram: String) -> Dictionary:
	return {
		"id": id,
		"title": {"ru": ru_title, "en": en_title},
		"body": {"ru": ru_body, "en": en_body},
		"diagram": diagram,
	}


static func movement_hint(settings: SettingsMenu, language: String, compact: bool = false) -> String:
	var keys: Array[String] = []
	for action in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		keys.append(settings.get_action_short_text(action))
	if compact:
		return ("Движение: ↑ %s · ↓ %s · ← %s · → %s" if language == "ru" else "Move: ↑ %s · ↓ %s · ← %s · → %s") % keys
	return ("Бесцветный может ходить: вверх — %s, вниз — %s, влево — %s, вправо — %s. Нажмите эти клавиши, чтобы выйти из-под волны или подойти к проходу сверху." if language == "ru" else "Colorless can walk: up — %s, down — %s, left — %s, right — %s. Press these keys to move out of a wave or approach the passage at the top.") % keys
