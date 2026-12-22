class_name PrologueTutorialCatalog
extends RefCounted


# A saved four-room lesson concerned different instruments. Keep its IDs
# separate from the current voyage and tie each card to the playable situation.
static func for_voyage(place: String, done: Dictionary) -> Dictionary:
	match place:
		"home":
			if not done.has("intro") or done.has("first") or done.has("left"): return {}
			return _lesson("inspect", "ОСМОТР",
				"Удерживайте {show_hotspots} или лупу. Кружки отмечают вещи и людей, стрелки — выходы.\nЩёлкните по столу, затем по свитку или Фиолетовому. «Отойти» вернёт вас в комнату.\nПодобранные вещи ищите в Сумке, резонаторы — на Чертеже.",
				"LOOK AROUND", "Hold {show_hotspots} or the magnifying glass. Circles mark objects and people. Arrows mark exits.\nClick the table, then the scroll or the Violet. Use Back to return to the room.\nLook for items in your Bag and Resonators on your Blueprint.")
		"table":
			if not done.has("first") or done.has("a1"): return {}
			return _lesson("resonator", "ПЕРВЫЙ РЕЗОНАТОР",
				"Наведите курсор на стол и нажмите {place_resonator}, чтобы поставить Фиолетовый.\nНажмите {place_resonator} в другой точке, чтобы переставить его.\nДля залпа нажмите {resonator_volley} на свободном месте. Попробуйте прямо здесь.",
				"YOUR FIRST RESONATOR", "Point at the table and press {place_resonator} to place your Violet.\nPress {place_resonator} at a different spot to move it.\nPress {resonator_volley} over an empty spot to fire. Try it here.")
		"camp":
			if done.has("hung") and done.has("second") and not done.has("cargo"):
				return _lesson("arc", "РЕЗОНАНС Ф/Ф",
					"Дайте залп из двух Фиолетовых. На пересечении волн вспыхнет электрическая дуга.\nПроведите её через оба стекла у основания грузовой стрелы справа.\nЕсли дуга прошла мимо, переставьте один из приборов и повторите залп.",
					"VIOLET RESONANCE", "Fire both Violets together. An electric arc flashes where their waves meet.\nPass it through the two lenses at the foot of the crane on the right.\nIf you miss, move one instrument and fire again.")
			if done.has("glass") or done.has("break") or done.has("a1"): return {}
			return _lesson("receiver", "ФИОЛЕТОВЫЕ ПРИЁМНИКИ",
				"Круглое стекло на левой стойке — приёмник. Его включает фиолетовая волна.\nПоставьте Фиолетовый рядом со стойкой ({place_resonator}). Дайте залп по свободному месту ({resonator_volley}). Когда волна коснётся стекла, оно вспыхнет и парус опустится." if done.has("first") else
				"Стекло на левой стойке откликается на фиолетовую волну. Возьмите Фиолетовый со стола Астарима и закрепите его на Чертеже.\nПоставьте прибор у стойки ({place_resonator}) и дайте залп по свободному месту ({resonator_volley}).",
				"VIOLET RECEIVERS", "The round glass on the left post is a receiver. A violet wave activates it.\nPlace your Violet near the post ({place_resonator}). Fire over an empty spot ({resonator_volley}). When the wave touches the glass, it lights up and the sail drops." if done.has("first") else
				"The glass on the left post responds to a violet wave. Take the Violet from the teacher’s table and fit it to the Blueprint.\nPlace it near the post ({place_resonator}) and fire over an empty spot ({resonator_volley}).")
		"a1":
			return _lesson("targets", "ДВЕ МИШЕНИ",
				"Движение — {move_up} · {move_left} · {move_down} · {move_right}. Рывок — {dash}.\nПоставьте Фиолетовый рядом с мишенью ({place_resonator}). Удерживайте {resonator_volley} для серии залпов.\nСбейте обе мишени. Если волна не достаёт, переставьте прибор ближе.",
				"TWO TARGETS", "Move with {move_up} · {move_left} · {move_down} · {move_right}. Dash with {dash}.\nPlace a Violet by a target ({place_resonator}). Hold {resonator_volley} to fire repeatedly.\nKnock down both targets. If the wave falls short, move the instrument closer.")
		"a2":
			return _lesson("crossbar", "ВСТРЕЧНЫЕ ВОЛНЫ",
				"Погасите оба приёмника. Теперь в ответ идут волны со штриховкой.\nТам, где их пересекут ваши волны, откроется безопасный проход.\nНажмите {crossbar}, чтобы вбить Ковырялку и поглотить часть волны. Для долгой защиты удерживайте {crossbar} до полной зарядки и отпустите.",
				"OPPOSING WAVES", "Disable both receivers. They fire back with striped waves.\nYour waves open safe gaps where they intersect incoming waves.\nTap {crossbar} to drive the Crossbar into the floor and absorb part of a wave. For longer protection, hold {crossbar} until fully charged, then release.")
		"a3":
			return _lesson("trio", "ТРИ ФИОЛЕТОВЫХ",
				"Три боевые мишени стреляют в ответ. Поставьте все три Фиолетовых и дайте общий залп.\nЧетвёртое нажатие {place_resonator} переместит к курсору первый прибор, пятое — второй.\nМетка «Далее» на треугольнике показывает, какой прибор на очереди.",
				"THREE VIOLETS", "All three targets shoot back. Place your three Violets and fire a volley.\nPress {place_resonator} a fourth time to move the first one to the cursor. Press again to move the second.\nThe vertex marked Next shows which one will move.")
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
