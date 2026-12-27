class_name PrologueTutorialCatalog
extends RefCounted


# A saved four-room lesson concerned different instruments. Keep its IDs
# separate from the current voyage and tie each card to the playable situation.
static func for_voyage(place: String, done: Dictionary) -> Dictionary:
	var part := str(done.get("bag_lesson", ""))
	if part in ["handle", "pin", "part"]:
		var bag := _lesson("bag", "СУМКА", "Деталь пригодится на корабле. Откройте Сумку, выберите деталь и нажмите «Взять в руку». Затем нажмите на лебёдку.",
			"BAG", "You’ll need this part aboard the ship. Open your Bag, select the part and choose “Take in hand”. Then click the winch.")
		bag.part = part
		return bag
	match place:
		"home":
			if not done.has("intro") or done.has("first") or done.has("left"): return {}
			return _lesson("inspect", "СТОЛ АСТАРИМА", "Наведите курсор на стол. Когда появится светлая стрелка, нажмите, чтобы подойти. Возьмите Фиолетовый.",
				"ASTYRIM’S TABLE", "Point at the table. When the pale arrow appears, click to step closer. Pick up the Violet.")
		"table":
			if not done.has("first") or done.has("a1"): return {}
			return _lesson("resonator", "ПЕРВЫЙ РЕЗОНАТОР", "Попробуйте на столе. Чтобы выстрелить, укажите на свободное место.",
				"YOUR FIRST RESONATOR", "Try it on the table. Aim at an empty spot to fire.")
		"camp":
			if done.has("a3"):
				if not done.has("third"):
					return _lesson("pry", "КОВЫРЯЛКА", "У дальних перил подденьте Фиолетовый, привинченный к помосту.",
						"CROSSBAR", "Pry the Violet bolted to the platform loose by the far rail.")
				if not done.has("test"):
					return _lesson("trio", "ТРИ ФИОЛЕТОВЫХ", "Следующая установка перенесёт первый прибор. Очередь видна на Чертеже.",
						"THREE VIOLETS", "The next placement moves the first instrument. Your Blueprint shows the order.")
				return {}
			if done.has("second") and not done.has("cargo"):
				if not done.has("hung"):
					return _lesson("hook", "КРЮК КРАНА", "Нажмите на крюк над бинетом. Крюк опустится и подцепит петлю сетки.",
						"CRANE HOOK", "Click the hook above the bonnet. It will drop and catch the loop of the net.")
				return _lesson("arc", "РЕЗОНАНС Ф/Ф", "Поставьте два Фиолетовых так, чтобы дуга прошла через оба стекла сдвоенного приёмника.",
					"VIOLET RESONANCE", "Position two Violets so the arc between their waves passes through both lenses.")
			if done.has("a1"): return {}
			if done.has("glass") or done.has("break"):
				if not done.has("briefed") or not done.has("first"): return {}
				return _lesson("ring", "ВХОД НА АРЕНУ", "Стрелка с красным кольцом и загнутыми краями ведёт на Арену. Нажмите в центре учебного круга, чтобы начать испытание.",
					"ENTERING THE ARENA", "An arrow with a red ring and curved tips leads to an Arena. Click the centre of the training ring to start your trial.")
			if not done.has("first"): return {}
			return _lesson("receiver", "ФИОЛЕТОВЫЕ ПРИЁМНИКИ", "Поставьте Фиолетовый у левой арки и дайте залп. Когда волна дойдёт до стекла, бинет опустится.",
				"VIOLET RECEIVERS", "Place the Violet by the left arch and fire. When the wave reaches the glass, the bonnet drops.")
		"a1":
			return _lesson("targets", "ДВЕ МИШЕНИ", "Сбейте обе мишени волнами. Если волна не достаёт, переставьте Фиолетовый ближе к мишени.",
				"TWO TARGETS", "Knock down both targets with waves. If a wave falls short, place the Violet closer to the target.")
		"a2":
			return _lesson("crossbar", "ОТВЕТНЫЙ ОГОНЬ", "Сбейте обе мишени. Каждая стреляет, пока стоит. Встречные волны отмечены штрихами. Ваш залп пробивает в них брешь.",
				"RETURN FIRE", "Knock down both targets. Each one fires until it falls. Look for hatching on incoming waves. Your volley opens a gap in them.")
		"a3":
			if done.has("crossbar"): return {}
			return _lesson("movement", "ОБЛОМКИ С ДИСКОВ", "Уворачивайтесь от обломков. Чтобы подобрать находку, подойдите к ней.",
				"DEBRIS FROM THE DISCS", "Dodge the debris. Walk up to anything useful to pick it up.")
	return {}


static func _lesson(key: String, ru_title: String, ru: String, en_title: String, en: String) -> Dictionary:
	return _card("prologue.voyage." + key, ru_title, ru, en_title, en, "voyage_" + key)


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
