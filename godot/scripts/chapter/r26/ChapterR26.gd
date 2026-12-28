extends RefCounted
## Состояние r26 для подключения к сценам. Только подтверждённые игровым
## экраном действия. Экран решает, когда сработал Приёмник или завершён бой.
## Правила переходов и тексты читаются из сборки схем, без сценария агента.

signal path_point_awarded(path: String)

const DATA := "res://chapter/r26.json"
const SAVE_VERSION := 2
const PATHS := ["g", "s", "o"]
const PATH_NAMES := {"g": "Золотой", "s": "Серый", "o": "Другой"}
const AMPLIFIER := "item:Путевой усилитель"
const Gifts := preload("res://scripts/chapter/r26/Keepsakes.gd")

var data: Dictionary
var _s: Dictionary
var _known: Dictionary
var _by_screen: Dictionary
var _local_points := {}
var _objects: Dictionary
var _states: Dictionary
var _health := 0
var screen: String:
	get: return _s.get("screen", "")
var previous_screen: String:
	get: return _s.get("previous", "")
var battle: String:
	get: return _s.get("battle", "")
var health: int:
	get: return _health


func load_data(path := DATA, from_flight := false) -> bool:
	var parsed = _read_json(path)
	if not parsed is Dictionary or parsed.get("schema") != 1:
		return false
	for section in ["screens", "exits", "map_exits", "events", "states", "objects", "actors", "dialogue", "commitments",
			"equipment", "observations", "combat", "rewards", "map_notes", "tasks"]:
		if not parsed.get(section) is Dictionary:
			return false
	if not parsed.combat.get("arenas") is Dictionary or not parsed.screens.has(parsed.get("start")):
		return false
	if not parsed.equipment.get("initial") is Array or parsed.equipment.initial.size() != 3:
		return false
	for group in ["vertices", "edges", "centers"]:
		if not parsed.equipment.get(group) is Dictionary:
			return false
	for event in parsed.events.values():
		if not event is Dictionary or not event.get("screens") is Array or not event.has("when"):
			return false
		for id in event.screens:
			if not parsed.screens.has(id):
				return false
	for group in [parsed.objects, parsed.states]:
		for row in group.values():
			if not row is Dictionary or not parsed.screens.has(row.get("screen")) or not row.has("when"):
				return false
	for table in [parsed.exits, parsed.map_exits]:
		for id in table:
			if not parsed.screens.has(id) or not table[id] is Array:
				return false
			for edge in table[id]:
				if not edge is Dictionary or not parsed.screens.has(edge.get("to")) or not edge.has("when"):
					return false
	# Only profiles that actually flew here start on the sand. Keep the
	# original entry and its visited fact for the standalone r26 chapter.
	if from_flight:
		parsed.start = "crash"
		parsed.screens.crash = {"code":"Ф–00", "title":"Парус на мелководье",
				"disc":0, "kind":"street", "parent":""}
		parsed.exits.crash = [{"to":"bank", "kind":"walk", "when":true}]
		parsed.exits.bank.append({"to":"crash", "kind":"walk", "when":{"not":"visited:ferry"}})
	data = parsed
	_index()
	new_game()
	return true


func new_game() -> void:
	_s = {
		"chapter": "r26", "schema": SAVE_VERSION, "screen": "", "facts": {},
		"blueprint": {"vertices": data.equipment.initial.duplicate(), "edges": ["", "", ""], "center": ""},
		"local": {}, "battle": "", "survivors": {}, "times": {}, "gifts": {},
	}
	_enter(data.start)


func _index() -> void:
	_by_screen = {}
	_objects = {}
	_states = {}
	_known = {AMPLIFIER: true}
	_local_points.clear()
	for id: String in data.commitments:
		if id.begins_with("L"):
			for path: String in PATHS:
				_local_points[data.commitments[id][path]] = path
	for id in data.screens:
		_by_screen[id] = []
		_objects[id] = []
		_states[id] = []
		_known["visited:" + id] = true
		if data.combat.arenas.has(id):
			_known["clear:" + id] = true
		for table in [data.exits, data.map_exits]:
			for edge in table.get(id, []):
				for key in edge.get("set", []):
					_known[key] = true
	for id in data.objects:
		_objects[data.objects[id].screen].append(id)
	for id in data.states:
		_states[data.states[id].screen].append(id)
	for ref in data.events:
		_known["step:" + ref] = true
		var event: Dictionary = data.events[ref]
		if event.has("bypass"):
			_known["bypass:" + ref] = true
		for id in event.screens:
			_by_screen[id].append(ref)
		for key in event.get("set", []):
			_known[key] = true
	for key in data.observations:
		_known[key] = true
	for tier in data.rewards:
		for path in PATHS:
			_known["reward:" + tier + ":" + path] = true


func has_fact(key: String) -> bool:
	if key.begins_with("battle:"):
		return battle != "" and battle == key.trim_prefix("battle:")
	if key.begins_with("equipped:"):
		var id := key.trim_prefix("equipped:")
		return not id.is_empty() and (id == _s.blueprint.center or id in _s.blueprint.edges or id in _s.blueprint.vertices)
	if key.begins_with("threshold:"):
		var tier := key.trim_prefix("threshold:")
		return data.rewards.has(tier) and PATHS.any(func(path): return score(path) >= int(tier))
	if key == "flag:posts_clear":
		# L5. Отряд можно обойти и вернуться позже. Для шлемов нужны
		# все четыре опустевшие арены, одного открытого моста недостаточно.
		var found := false
		for id in data.combat.arenas:
			if data.combat.arenas[id].cleared == "remaining":
				found = true
				if not has_fact("clear:" + id) or not _s.survivors.has(id) or not _s.survivors[id].is_empty():
					return false
		return found
	return _s.facts.has(key)


func matches(condition: Variant) -> bool:
	if condition is bool:
		return condition
	if condition is String:
		return has_fact(condition)
	if not condition is Dictionary or condition.size() != 1:
		return false
	if condition.has("not"):
		return not matches(condition["not"])
	if condition.has("all"):
		return condition.all.all(matches)
	return condition.has("any") and condition.any.any(matches)


func _enter(id: String) -> void:
	_s.previous = screen
	_s.screen = id
	_s.facts["visited:" + id] = true
	_s.battle = ""
	if data.combat.arenas.has(id):
		var again := has_fact("clear:" + id)
		_s.battle = "active" if not again or not survivors().is_empty() else "clear"
	_health = health_limit()
	_automatic()


func _open(table: Dictionary) -> Array:
	if battle in ["active", "defeat"]:
		return []
	return table.get(screen, []).filter(func(edge): return matches(edge.when))


func available_exits() -> Array:
	return _open(data.exits)


func map_destinations() -> Array:
	return _open(data.map_exits).map(func(edge): return edge.to)


func map_notes() -> Array:
	return data.map_notes.keys().filter(func(id): return matches(data.map_notes[id].when))


func journal_tasks() -> Array:
	var tasks := []
	if not has_fact("flag:journal"):
		return tasks
	for key in data.tasks:
		var task: Dictionary = data.tasks[key]
		if matches(task.when):
			tasks.append({"id": key, "title": task.title, "closed": matches(task.closed)})
	return tasks


func go(to: String, kind := "") -> bool:
	return _move(available_exits(), to, kind)


func travel(to: String) -> bool:
	return _move(_open(data.map_exits), to, "")


func _move(options: Array, to: String, kind: String) -> bool:
	# Две стороны могут входить на одно поле. Направление нельзя выбирать по порядку строк.
	var found := options.filter(func(e): return e.to == to and (kind.is_empty() or e.kind == kind))
	if found.size() != 1:
		return false
	# Уйти от маяка к шатру и есть «отложить». Никакой подсказки о нише.
	if screen=="beacon" and to=="camp" and has_fact("step:P2/M1") and not has_fact("step:P2/B1"):
		resolve("P2/X1")
	# Вид с воды ещё не означает, что игрок оттолкнулся. Эффект этого ребра
	# сохраняем с первым гребком. Загрузка на старте опирается на тот же факт.
	if to != "d08/A9" or screen != "start":
		_apply(found[0])
	_enter(to)
	return true


func at_starting_jetty() -> bool:
	return screen=="d08/A9" and battle=="active" and not has_fact("fight:o")


func first_stroke() -> bool:
	if not at_starting_jetty(): return false
	for edge in data.exits.start:
		if edge.to=="d08/A9" and matches(edge.when):
			_apply(edge)
			return true
	return false


func _apply(effect: Dictionary, bypass := false) -> void:
	for key in _removed(effect, bypass):
		_s.facts.erase(key)
	for key: String in effect.get("set", []):
		if _s.facts.has(key):
			continue
		_s.facts[key] = true
		var path := _point_path(key)
		if not path.is_empty():
			path_point_awarded.emit(path)


func _removed(event: Dictionary, bypass: bool) -> Array:
	var spent: Array = event.get("remove", [])
	return event.get("bypass", {}).get("remove", spent) if bypass else spent


func _available(ref: String, automatic: bool) -> bool:
	var event: Dictionary = data.events[ref]
	if event.get("auto", false) != automatic or has_fact("step:" + ref) or not matches(event.when):
		return false
	return not data.dialogue.has(ref) or actor_present(data.dialogue[ref].owner)


func available_events() -> Array:
	if battle in ["active", "defeat"]:
		return []
	return _by_screen[screen].filter(func(ref): return _available(ref, false))


func available_bypasses() -> Array:
	# Включая уже пройденные арены. Там Ковырялка только поглощает волны.
	if not battle.is_empty():
		return []
	var refs := []
	for ref in _by_screen[screen]:
		var event: Dictionary = data.events[ref]
		if not event.has("bypass") or has_fact("step:" + ref) or event.bypass.screen != screen:
			continue
		if matches(event.bypass.get("when", event.when)):
			refs.append(ref)
	return refs


func _complete(ref: String) -> void:
	var key := "step:" + ref
	_s.facts[key] = true
	if _local_points.has(key):
		path_point_awarded.emit(_local_points[key])
	_apply(data.events[ref], has_fact("bypass:" + ref))


func _automatic() -> void:
	if battle in ["active", "defeat"]:
		return
	var pending: Array = _by_screen[screen].duplicate()
	var changed := true
	while changed:
		changed = false
		for ref in pending.duplicate():
			if _available(ref, true):
				_complete(ref)
				pending.erase(ref)
				changed = true


func resolve(ref: String, bypass := false) -> bool:
	if bypass:
		if ref not in available_bypasses():
			return false
		_s.facts["bypass:" + ref] = true
	elif ref not in available_events():
		return false
	_complete(ref)
	_automatic()
	return true


func mark(key: String) -> bool:
	var record: Dictionary = data.observations.get(key, {})
	if battle in ["active", "defeat"] or record.get("screen") != screen or has_fact(key):
		return false
	if not matches(record.when):
		return false
	_s.facts[key] = true
	_automatic()
	return true


func active_states() -> Array:
	return _states[screen].filter(func(id): return matches(data.states[id].when))


func visible_objects() -> Array:
	return _objects[screen].filter(func(id): return matches(data.objects[id].when))


func actor_present(who: String) -> bool:
	if who == "player":
		return true
	for id in data.actors.get(who, {}).get("objects", []):
		if id in _objects[screen] and matches(data.objects[id].when):
			return true
	return false


func topics(who: String) -> Array:
	return available_events().filter(func(ref): return data.dialogue.has(ref) and data.dialogue[ref].owner == who)


func dialogue_lines(ref: String, include_optional := false) -> Array:
	# Вставка присутствующего спутника не переключает собеседника.
	var talk: Dictionary = data.dialogue.get(ref, {})
	if talk.is_empty() or not actor_present(talk.owner):
		return []
	return talk.lines.filter(func(line):
		return actor_present(line.speaker) and matches(line.get("when", true)) \
			and (include_optional or not line.get("optional", false)))


func journal_entries() -> Array:
	# Сами тексты остаются в данных главы. Сохранение помнит порядок получения.
	var entries: Array = []
	if not has_fact("flag:journal"):
		return entries
	for key: String in _s.facts:
		var ref := key.trim_prefix("step:")
		var event: Dictionary = data.events[ref] if key != ref else data.observations.get(key, {})
		if event.get("journal", "") != "":
			entries.append({"ref": ref, "text": event.journal})
	return entries


# Выбор, завершение дела и подарок могут приходиться на три разных
# посещения. У старых профилей учитываем и исход без записи о действии.
func _point_path(key: String) -> String:
	if _local_points.has(key):
		return _local_points[key]
	if not (key.begins_with("point:") or key.begins_with("result:")):
		return ""
	if key.get_slice_count(":") != 3:
		return ""
	var path := key.get_slice(":", 2)
	var quest := key.get_slice(":", 1)
	if quest.begins_with("L") and has_fact(data.commitments.get(quest, {}).get(path, "")):
		return ""
	return path if path in PATHS else ""


func score(path: String) -> int:
	if path not in PATHS:
		return 0
	var amount := 0
	for key: String in _s.facts:
		if _point_path(key) == path:
			amount += 1
	return amount


func reward(tier: int) -> String:
	for path in PATHS:
		if has_fact("reward:%d:%s" % [tier, path]):
			return path
	return ""


func claim(tier: int, path: String) -> bool:
	var offer: Dictionary = data.rewards.get(str(tier), {})
	if offer.get("screen") != screen or path not in PATHS or score(path) < tier:
		return false
	if not reward(tier).is_empty() or not matches(offer.when):
		return false
	# Для порога 5 этот метод вызывается по успешному второму Ф/Ф, до подбора.
	_s.facts["reward:%d:%s" % [tier, path]] = true
	_automatic()
	return true


func take_amplifier() -> bool:
	if screen != data.rewards["5"].screen or reward(5).is_empty() or has_fact(AMPLIFIER):
		return false
	_s.facts[AMPLIFIER] = true
	_automatic()
	return true


func blueprint() -> Dictionary:
	return _s.blueprint.duplicate(true)


func set_blueprint(vertices: Array, edges: Array, center: String) -> bool:
	if battle in ["active", "defeat"] or not _valid_blueprint(vertices, edges, center):
		return false
	_s.blueprint = {"vertices": vertices.duplicate(), "edges": edges.duplicate(), "center": center}
	return true


func _valid_blueprint(vertices: Array, edges: Array, center: String) -> bool:
	if vertices.size() != 3 or edges.size() != 3:
		return false
	var gear: Dictionary = data.equipment
	for id in vertices:
		if vertices.count(id) != 1 or not matches(gear.vertices.get(id, false)):
			return false
	for id in edges:
		if id != "" and (edges.count(id) != 1 or not matches(gear.edges.get(id, false))):
			return false
	if center != "" and not matches(gear.centers.get(center, false)):
		return false
	return true


func remember(id: String, values: Dictionary) -> bool:
	if data.objects.get(id, {}).get("screen") != screen or battle in ["active", "defeat"]:
		return false
	_s.local[id] = values.duplicate(true)
	return true


func recall(id: String) -> Dictionary:
	return _s.local.get(id, {}).duplicate(true)


func current_arena() -> Dictionary:
	var arena: Dictionary = data.combat.arenas.get(screen, {}).duplicate(true)
	if arena.has("variants"):
		var side := ""
		if arena.has("route_flag"):
			side = "g" if has_fact(arena.route_flag) else "s"
		else:
			for path in PATHS:
				if has_fact("fight:" + path):
					side = path
		arena.merge(arena.variants.get(side, {}), true)
	return arena


func survivors() -> Array:
	var arena: Dictionary = data.combat.arenas.get(screen, {})
	if arena.get("cleared") != "remaining" or has_fact("flag:peace"):
		return []
	return _s.survivors.get(screen, arena.roster).duplicate()


## В проломе отступление не оживляет поверженных. Завершение прохода
## учитывается отдельно и по-прежнему требует выхода на другой берег.
func record_wardens(remaining: Array) -> bool:
	if not screen.begins_with("d05/A") or battle != "active":
		return false
	var current := survivors()
	if not _subset(remaining, current):
		return false
	if remaining.size() < current.size(): _s.survivors[screen] = remaining.duplicate()
	return true


## Обратный выход к прежнему караулу не засчитывает новый мост.
## Если весь путь к пролому уже свободен, действуют правила отступления.
func backtrack_wardens(to: String) -> bool:
	if not screen.begins_with("d05/A") or battle != "active":
		return false
	var previous := int(screen.right(1)) - 1
	if previous < 1 or to != "d05/A%d" % previous:
		return false
	for i in range(previous, 0, -1):
		if not cleared("d05/A%d" % i):
			_enter(to)
			return true
	return retreat()


func cleared(id: String) -> bool:
	if not has_fact("clear:" + id): return false
	if not id.begins_with("d05/A"): return true
	if id == screen and battle in ["active","defeat"]: return false
	return has_fact("flag:peace") or _s.survivors.get(id,[]).is_empty()


func race_time_cs() -> int:
	var total := 0
	for value in _s.times.values():
		total += int(value)
	return total


func received(quest: String) -> bool:
	return _s.gifts.has(quest)


func receive(quest: String) -> bool:
	if not Gifts.DONORS.has(quest) or Gifts.offer(self,Gifts.DONORS[quest][0]) != quest:
		return false
	_s.gifts[quest] = -1
	return true


func pin_position(quest: String) -> int:
	return int(_s.gifts.get(quest,-1))


func set_pin(quest: String, position: int) -> bool:
	if quest not in Gifts.PINS or not received(quest) or position < -1 or position >= Gifts.HOLES:
		return false
	if position >= 0:
		for other in Gifts.PINS:
			if other != quest and pin_position(other) == position: return false
	_s.gifts[quest] = position
	return true


func lens_count() -> int:
	return Gifts.GLASS.filter(received).size()


func player_maximum() -> int:
	return Gifts.START_HP + (Gifts.RING_HP if lens_count() == Gifts.GLASS.size() else 0)


func health_limit() -> int:
	var arena := current_arena()
	if battle != "active" or arena.get("defeat") != "retry":
		return 0
	return int(arena.get("hull", player_maximum()))


func damage(amount: int) -> bool:
	# В бою экран передаёт уже рассчитанный урон, на море — число пробоин.
	if amount <= 0 or battle != "active" or _health <= 0:
		return false
	if amount >= _health:
		return defeat()
	_health -= amount
	return true


func win_arena(remaining: Array = [], elapsed_cs: int = 0) -> bool:
	if battle != "active":
		return false
	var arena := current_arena()
	if arena.get("timed", false) != (elapsed_cs > 0) or elapsed_cs < 0:
		return false
	if arena.cleared == "remaining":
		if not _subset(remaining, survivors()):
			return false
		_s.survivors[screen] = remaining.duplicate()
	elif not remaining.is_empty():
		return false
	if elapsed_cs > 0:
		# В модели всё прохождение участка передаётся одной отсечкой.
		if at_starting_jetty() and not first_stroke(): return false
		_s.times[screen] = elapsed_cs
	_s.facts["clear:" + screen] = true
	_s.battle = "clear"
	_health = 0
	_automatic()
	return true


func defeat() -> bool:
	if battle != "active" or current_arena().defeat != "retry":
		return false
	_s.battle = "defeat"
	_health = 0
	return true


func retry() -> bool:
	# Попытка не меняет состав уцелевших, время гонки и факты мира до win_arena().
	if battle != "defeat":
		return false
	_s.battle = "active"
	_health = health_limit()
	return true


func retreat() -> bool:
	if at_starting_jetty():
		_enter("start")
		return true
	var arena := current_arena()
	if battle not in ["active", "defeat"] or arena.get("fallback", "") not in data.screens:
		return false
	if arena.retreat_mode != "free" and not (arena.retreat_mode == "defeat" and battle == "defeat"):
		return false
	_enter(arena.fallback)
	return true


func save_state() -> Dictionary:
	var state := _s.duplicate(true)
	state.facts = _s.facts.keys()
	return state


func restore_state(state: Dictionary) -> bool:
	if data.is_empty() or state.get("chapter") != "r26":
		return false
	if state.get("schema") != 1 and state.get("schema") != SAVE_VERSION:
		return false
	if state.get("screen") not in data.screens or not state.get("facts") is Array:
		return false
	if state.get("previous","") != "" and state.previous not in data.screens: return false
	for field in ["blueprint", "local", "survivors", "times"]:
		if not state.get(field) is Dictionary:
			return false
	var before := _s
	_s = state.duplicate(true)
	_s.facts = {}
	for key in state.facts:
		if not key is String or not _known.has(key) or _s.facts.has(key):
			_s = before
			return false
		_s.facts[key] = true
	if _s.schema == 1:
		# В первой версии Журнал выдавался ещё на ближнем берегу.
		# Не отменяем знакомство, решение и уже заработанное очко.
		if has_fact("step:S1.1/J1") and not has_fact("visited:shore"):
			if not has_fact("flag:journal") or not has_fact("item:Журнал"):
				_s = before
				return false
			_s.facts.erase("flag:journal")
			_s.facts.erase("item:Журнал")
		_s.schema = SAVE_VERSION
	if not _s.has("gifts"): _s.gifts = {}
	if not Gifts.valid(self,_s.gifts) or not _valid_checkpoint():
		_s = before
		return false
	# Older saves could inspect the ballast before pulling in the beacon.
	# Resume by the loose chain without granting the player a completed step.
	if screen=="z18" and not has_fact("step:0.2/K1"):
		_enter("beacon")
	# Арена сохраняется на границе попытки, без летящих волн и долей урона.
	_health = health_limit()
	return true


func _valid_checkpoint() -> bool:
	if not has_fact("visited:" + screen) or not has_fact("visited:" + data.start):
		return false
	var handed_over := has_fact("step:S1.1/P3")
	if handed_over != has_fact("visited:shore") or handed_over != has_fact("flag:journal") \
			or handed_over != has_fact("item:Журнал") or (handed_over and not has_fact("result:S1.1")):
		return false
	var active: Dictionary = current_arena()
	if active.is_empty():
		if _s.get("battle") != "":
			return false
	elif _s.get("battle") not in ["active", "clear", "defeat"]:
		return false
	elif battle == "defeat" and active.defeat != "retry":
		return false
	elif battle == "clear" and not has_fact("clear:" + screen):
		return false
	elif battle != "clear" and has_fact("clear:" + screen) and (not _s.survivors.get(screen) is Array or has_fact("flag:peace")):
		return false
	var exclusive := {}
	var grants := {}
	for key: String in _s.facts:
		var group := key.rsplit(":", false, 1)[0]
		if group == "step":
			# Факты идут в порядке получения. Учитываем и потраченные вещи,
			# чтобы после загрузки не появились повторная награда или ключ.
			var event: Dictionary = data.events[key.trim_prefix("step:")]
			if not event.screens.any(func(id): return has_fact("visited:" + id)):
				return false
			for removed in _removed(event, has_fact("bypass:" + key.trim_prefix("step:"))):
				grants.erase(removed)
			for granted in event.get("set", []):
				grants[granted] = true
		if group == "bypass" and not has_fact("step:" + key.trim_prefix("bypass:")):
			return false
		if group == "fight" or group.begins_with("reward:") or group.begins_with("result:") or group.begins_with("point:"):
			if exclusive.has(group):
				return false
			exclusive[group] = true
	for key in grants:
		if not has_fact(key):
			return false
	for key: String in _s.facts:
		if key != AMPLIFIER and key.get_slice(":", 0) in ["item", "result", "point", "cross"] and not grants.has(key):
			return false
	for tier in data.rewards:
		var path := reward(int(tier))
		if not path.is_empty() and (score(path) < int(tier) or not has_fact("visited:" + data.rewards[tier].screen)):
			return false
	if has_fact(AMPLIFIER) and reward(5).is_empty():
		return false
	for id in _s.local:
		if not data.objects.has(id) or not _s.local[id] is Dictionary or not has_fact("visited:" + data.objects[id].screen):
			return false
	for id in _s.survivors:
		var arena: Dictionary = data.combat.arenas.get(id, {})
		if arena.get("cleared") != "remaining" or not _s.survivors[id] is Array:
			return false
		if not has_fact("visited:" + id) or not _subset(_s.survivors[id], arena.roster):
			return false
		if not has_fact("clear:" + id) and (not id.begins_with("d05/A") or _s.survivors[id].size() == arena.roster.size()):
			return false
	for id in _s.times:
		if not data.combat.arenas.get(id, {}).get("timed", false) or not has_fact("clear:" + id):
			return false
		var t = _s.times[id]
		if typeof(t) not in [TYPE_INT, TYPE_FLOAT] or t <= 0 or int(t) != t:
			return false
	for id in data.combat.arenas:
		if has_fact("clear:" + id):
			var arena: Dictionary = data.combat.arenas[id]
			if not has_fact("visited:" + id) or (arena.get("timed", false) and not _s.times.has(id)):
				return false
			if arena.cleared == "remaining" and not _s.survivors.has(id):
				return false
	var gear: Dictionary = _s.blueprint
	if not gear.get("vertices") is Array or not gear.get("edges") is Array or not gear.get("center") is String:
		return false
	return _valid_blueprint(gear.vertices, gear.edges, gear.center)


static func _subset(ids: Array, allowed: Array) -> bool:
	return ids.all(func(id): return id in allowed and ids.count(id) == 1)


static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var parsed := JSON.new()
	if parsed.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	return parsed.data


func save_file(path: String) -> bool:
	if _s.is_empty() or not path.begins_with("user://"):
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_string(JSON.stringify(save_state()))
	file.close()
	return stored


func load_file(path: String) -> bool:
	var saved = _read_json(path)
	return saved is Dictionary and restore_state(saved)
