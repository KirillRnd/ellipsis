extends RefCounted
## События живут в разметке главы. В сохранение попадают только ключи
## уже прозвучавших сцен, ответов и отложенных реплик.

const LETTER := "Запечатанное письмо"
const ORDER := "Распоряжение для караула"
const WEIGHT := "Гирька с ладьёй"
const THREAD := "Выцветшая нить"
const PLATE := "Бронзовая накладка"
const WAX := "Слепок второго клейма"
const NEEDLE := "Латунный язычок"
const PEG := "Разметочный колышек"
const REPEATABLE := ["B18/2", "B18/3", "B29/0", "B29/1"]
const LEAVE := [
	"ferry-journal/0", "ferry-journal/1", "vh-table/2", "vh-cron/2",
	"gates-parley/3", "song-seats/2", "B04/3", "B11/2", "B21/3", "B22/0", "B29/0"
]
# Даже если путь выбран в диалоге, доступность перехода проверит сама сцена.
const TRAVEL := {
	"port-again/0": "stores", "town-return/0": "iout", "B03/2": "cat",
	"B05/2": "zoom-07", "B08/2": "district", "B14/2": "cat",
	"B17/2": "road", "B18/2": "hub", "B19/0": "hub", "B20/2": "hub",
	"B22/1": "race", "B25/1": "recogn", "B26/0": "fight", "B26/1": "fight",
	"B27/0": "return", "B27/1": "return", "B28/2": "exit"
}
const AFTER_AT := {
	"bench-visit/1": "zoom-02", "lev-mouth/2": "lev", "song-seats/3": "stores",
	"secret-back/1": "iout", "B09/2": "war", "B19/0": "hub",
	"siege-gallery/1": "zoom-04", "B02/4": "zoom-07", "town-return/0": "iout"
}
const CONTACT := {
	"vh.01": "vh-cron", "vh.03": "vh-varn", "zoom-01.02": "bench-visit",
	"secret.01": "secret-back", "secret.02": "secret-back",
	"port.03": "song-port", "zoom-02.03": "stores-scale", "song.01": "song-seats",
	"song.07": "song-seats", "zoom-04.05": "siege-gallery", "court.04": "court-litter",
	"zoom-05.03": "court-desk", "hub.01": "B01", "district.01": "B03",
	"river.01": "B04", "sluice.03": "B05", "traces.01": "B09", "war.03": "B11",
	"cat.01": "B13", "vault.01": "B14", "vault.02": "B15", "varn.01": "B18",
	"road.02": "B20", "line.01": "B21", "line.02": "B21", "line.04": "B21",
	"battle.01": "B23", "battle.04": "B23", "race.01": "B24", "race.02": "B24",
	"after.01": "B25", "recogn.01": "B26", "recogn.02": "B26",
	"fight.01": "B27", "return.01": "B28", "exit.01": "B29"
}

var model: RefCounted
var data: Dictionary
var dialogs: Dictionary
var s: Dictionary:
	get: return model.s


func _init(chapter: Dictionary, state: RefCounted) -> void:
	model = state
	data = chapter
	dialogs = data.dialogs


func heard(key: String) -> bool:
	return key in s.spoken


func mark(key: String) -> void:
	if not key.is_empty() and not heard(key):
		s.spoken.append(key)


func spoken_line(key: String, index: int, original: String) -> String:
	# Меняются только реплики, зависящие от того, что уже сделал игрок.
	match key:
		"story03-ferry/0":
			if index == 1: return "Погоди. Второе окошко даже не мигнуло."
		"bench-visit/1":
			if index == 1: return "А ползунок у тебя на сколько ушёл?"
			if index == 3: return "Ты полоску переверни. Видишь?"
		"town-stop/2":
			if index == 0: return "Два огонька у меня, два внизу. Клянусь, они у меня оба горели!"
		"lev-mouth/1":
			if not model.has("Костяная чека"): return "Теперь зубец не выскочит."
		"B18":
			if not model.did("mirror"):
				if index == 1: return "Тут же темно."
				if index == 2: return "А шлем у тебя белый."
		"B14":
			if model.did("plumb") and model.did("wedge"):
				if index == 1: return "Виден. До клина как раз в ладонь было."
				if index == 2: return "А теперь?"
				if index == 3: return "На месте. Руку убирай."
	return original


func _part(key: String, rows: Array) -> Array:
	return [] if rows.is_empty() or heard(key) else [{"mark": key, "lines": rows}]


func _talk(id: String, initial := false, ask := true) -> Array:
	if initial and heard(id):
		return []
	var parts := _part(id, dialogs[id].lines)
	if ask and not dialogs[id].choices.is_empty():
		parts.append({"ask": id})
	return parts


func _option(key: String) -> Dictionary:
	return dialogs[key.get_slice("/", 0)].choices[int(key.get_slice("/", 1))]


func _reply(key: String, repeat := false) -> Array:
	var c := _option(key)
	var rows: Array = c.lines.duplicate()
	if not AFTER_AT.has(key) and not _later(c.number):
		rows.append_array(c.after)
	var parts := _part("" if repeat else key, rows)
	if repeat and not parts.is_empty(): parts[0].again = key
	return parts


func _valid_option(key: String) -> bool:
	var id := key.get_slice("/", 0)
	var number := key.get_slice("/", 1)
	return dialogs.has(id) and number.is_valid_int() and int(number) >= 0 and int(number) < dialogs[id].choices.size()


func resume(parts: Array) -> Array:
	# В сохранении только ключи. Для текущей фразы заново читаем текст из данных главы.
	var restored := []
	for part in parts:
		if not part is Dictionary: return []
		if part.has("mark"):
			var key: String = part.get("again", part.mark)
			if key.begins_with("after/"):
				var ref := key.trim_prefix("after/")
				if AFTER_AT.has(ref): restored.append_array(_part(key, _option(ref).after))
				elif data.goals.has(ref): restored.append_array(_part(key, model.choice(ref).after))
			elif dialogs.has(key): restored.append_array(_talk(key, false, false))
			elif _valid_option(key): restored.append_array(_reply(key, key in REPEATABLE))
		elif dialogs.has(part.get("ask", "")) or data.rooms.has(part.get("travel", "")):
			restored.append(part)
		elif part.has("journal") or part.has("ending") or part.has("boss"):
			restored.append(part)
	return restored


func _later(n: String) -> bool:
	# Эту часть диалога услышит игрок, когда впервые дойдёт до места последствий.
	return n in ["07", "08", "09", "11", "12", "13", "14", "15", "16",
		"21", "22", "23", "24", "25", "26", "31", "32", "33"]


func _goal_key(n: String) -> String:
	var id: String = data.goals[n].sid
	for i in range(dialogs[id].choices.size()):
		if dialogs[id].choices[i].number == n:
			return id + "/" + str(i)
	return ""


func outcome(number: String) -> Array:
	if not data.goals.has(number):
		return []
	var goal: Dictionary = data.goals[number]
	if s.results.get(goal.start) != number:
		return []
	var parts := _talk(goal.sid, false, false) + _reply(_goal_key(number))
	if number == "04":
		parts.append_array(_talk("story03-boarding"))
	return parts


func opening(room: String) -> Array:
	var parts := []
	for n in s.results.values():
		if _later(n) and data.goals[n].witness == room:
			parts.append_array(_part("after/" + n, model.choice(n).after))
	for key in AFTER_AT:
		if key in ["siege-gallery/1", "B02/4"]: continue
		if key == "lev-mouth/2" and not model.taken("Серебро"): continue
		if AFTER_AT[key] == room and heard(key):
			parts.append_array(_part("after/" + key, _option(key).after))
	match room:
		"ferry":
			if not s.results.has("ferry"):
				parts.append_array(_talk("story03-enter") + _talk("ferry-journal", true))
		"shore":
			var n: String = s.results.get("ferry", "")
			if n in ["03", "04"]:
				parts.append_array(_talk("story03-arrive" + n))
			if not n.is_empty():
				parts.append_array(_talk("story03-farewell"))
		"vh":
			if not model.absent("vh.01"): parts.append_array(_talk("vh-table", true))
		"port":
			if not s.results.has("lev"):
				parts.append_array(_talk("port-again" if model.did("landed") else "port-first", true))
		"zoom-01":
			if "camp" not in s.seen:
				parts.append_array(_talk("bench-visit", true))
		"zoom-02":
			if not s.results.has("lev"):
				parts.append_array(_talk("stores-scale", true))
		"zoom-03":
			if not model.taken("Серебро") and s.results.get("lev") != "09":
				parts.append_array(_talk("lev-mouth", true))
		"camp":
			if not s.results.has("camp"):
				parts.append_array(_talk("flag-reunion", true))
		"zoom-05":
			if not s.results.has("court"):
				parts.append_array(_talk("court-desk", true))
		"hub":
			if not model.absent("hub.01"): parts.append_array(_talk("B01", true))
		"district": parts.append_array(_talk("B03", true, false))
		"river":
			if s.results.has("river"):
				parts.append_array(_talk("B07", true))
		"varn":
			if model.did("varnWon") and not model.taken("Вставка Варна"):
				parts.append_array(_talk("B19", true))
		"road":
			if "line" not in s.seen:
				parts.append_array(_talk("B20", true))
		"line":
			if not model.did("race_start") and not s.results.has("line"):
				parts.append_array(_talk("B21", true))
		"battle": parts.append_array(_talk("B23", true, false))
		"race": parts.append_array(_talk("B24", true, false))
		"after": parts.append_array(_talk("B25", true))
		"recogn": parts.append_array(_talk("B26", true))
		"fight":
			if _safe():
				parts.append_array(_talk("B27", true))
		"return": parts.append_array(_talk("B28", true))
		"exit": parts.append_array(_talk("B29", true))
	return parts


func _safe() -> bool:
	return model.did("rescue") and "fight" in s.cleared


func contact(point: String, number: String, verb: String, item: String) -> Array:
	if not number.is_empty():
		return outcome(number)
	if verb == "again":
		return []
	if model.absent(point): return []
	var look := verb == "look"
	var r: Dictionary = s.results
	match point:
		"ferry.01":
			if verb == "do" and not r.has("ferry") and s.talk in [1, 2]:
				return _reply("story03-ferry/" + str(1 + int(s.talk)))
		"ferry.02", "ferry.03":
			if look and not r.has("ferry"):
				return _reply("story03-ferry/0" if point == "ferry.02" else "story03-ferry/1")
		"ferry.04":
			if not r.has("ferry"): return _talk("ferry-journal")
		"vh.01", "vh.03":
			if "camp" in s.seen: return []
			if point == "vh.01" and not look:
				return _talk("vh-cron") + (_talk("vh-table") if heard("vh-cron") else [])
		"vh.02":
			if not look:
				if r.has("lev"): return _talk("vh-irvel-again")
				if not model.did("lev.01"): return _talk("vh-irvel")
		"vh.04":
			if model.has("Вставка Крона") and "camp" not in s.seen: return _reply("vh-cron/2")
		"zoom-01.02", "zoom-01.04":
			if "camp" in s.seen: return []
			if item == "Шкальная полоска": return _reply("bench-visit/1")
			if not look and point == "zoom-01.02": return _reply("bench-visit/0")
		"secret.01", "secret.02":
			if not model.did("slab"): return []
			if verb == "pair": return _reply("secret-back/1")
			return _talk("secret-back")
		"port.01", "port.02":
			if not r.has("lev"):
				if model.has(THREAD) and not look: return _reply("port-first/1")
				return _talk("port-again" if model.did("landed") else "port-first")
		"port.03":
			if r.has("song") or look: return []
		"lev.01", "lev.03", "lev.04", "lev.05", "lev.06":
			if r.has("lev"): return []
			if item == THREAD: return _reply("lev-intro/2")
			if point == "lev.04": return _reply("lev-intro/0")
			if look: return []
			if point == "lev.06": return _reply("lev-intro/1")
			if point == "lev.05": return _reply("lev-intro/3")
			if model.has("Серебро"): return _talk("lev-metal")
			return _talk("lev-intro")
		"stores.01", "stores.05":
			var n := "08" if point == "stores.01" else "09"
			if model.need_goal(n).is_empty(): return _talk(data.goals[n].sid)
		"zoom-02.01", "zoom-02.02", "zoom-02.03":
			if r.has("lev") or look: return []
			if point == "zoom-02.01": return _reply("stores-scale/0")
			if point == "zoom-02.02": return _reply("stores-scale/4")
			if item == WEIGHT: return _reply("stores-scale/2")
			if item == THREAD and heard("lev-intro/2"): return _reply("stores-scale/3")
		"zoom-03.04", "zoom-03.05", "zoom-03.06":
			if model.taken("Серебро") or r.get("lev") == "09": return []
			if point == "zoom-03.04": return _reply("lev-mouth/0")
			if point == "zoom-03.05" and model.did("hold"): return _reply("lev-mouth/1")
			if point == "zoom-03.06" and model.did("shutter") and model.did("hold"): return _reply("lev-mouth/2")
		"song.01", "song.07":
			if r.has("song") or look: return []
		"song.02":
			if look and not r.has("song"): return _talk("song-cast-off")
		"song.03":
			if not look and not r.has("song"):
				if model.need_goal("11").is_empty(): return _talk("song-chorus")
				if model.need_goal("12").is_empty(): return _talk("song-course")
		"camp.01", "camp.02", "camp.03":
			if r.has("camp") or look: return []
			if point == "camp.02": return _reply("flag-reunion/3")
			if point == "camp.03": return _reply("flag-reunion/4")
			return _talk("flag-reunion") + (_talk("flag-back") if model.has(LETTER) else [])
		"gates.01", "gates.02", "gates.03", "gates.06":
			if r.has("camp"): return []
			if point == "gates.03": return _reply("gates-parley/2") if verb == "pair" else []
			if not model.has(LETTER): return []
			if point == "gates.01" and verb == "do": return _talk("gates-parley") + _talk("gates-tray")
			if point == "gates.06" or item == LETTER or not look: return _talk("gates-tray")
		"zoom-04.04":
			if item == "Петля от щита": return _reply("siege-gallery/1")
		"zoom-04.06":
			if heard("siege-gallery/1") and model.has("Вставка из галереи"):
				return _part("after/siege-gallery/1", _option("siege-gallery/1").after)
		"town.04", "town.06":
			if model.has(ORDER): return _talk("town-return")
			if not r.has("court"): return _talk("town-stop")
		"court.01", "court.02":
			if not look: return _talk("court-orum-again" if r.has("court") else "court-door")
		"court.04", "zoom-05.03":
			if r.has("court"): return []
			return _talk(CONTACT[point])
		"hub.01":
			if "line" in s.seen: return []
		"hub.02":
			if not look:
				var parts := _talk("B02")
				if not model.did("varnWon"): parts.append_array(_talk("B17"))
				if model.has("Второй Синий Резонатор") and model.blue() == 1: parts.append_array(_talk("B01"))
				return parts
		"hub.03":
			if model.has("Второй Синий Резонатор") and not look: return _reply("B01/0") + _talk("B01")
		"district.01", "district.04":
			if point == "district.04" and not look: return _reply("B03/1")
			if verb in ["wave", "pry"]: return _reply("B03/0")
			return _talk("B03")
		"river.01", "river.06":
			if r.has("river"): return _talk("B07")
			if item == NEEDLE: return _reply("B04/2")
		"zoom-07.03":
			if item == "Зубчатый сектор" and heard("B02/4"):
				return _part("after/B02/4", _option("B02/4").after)
		"sluice.03":
			if not model.did("sluiceOpen") or r.has("river"): return []
		"war.01", "war.02", "war.03":
			if r.has("war") or look: return []
			if verb == "pry" and model.did("leverWar"): return _talk("B12")
			if point == "war.03": return _talk("B11") if model.need_goal("29").is_empty() else []
			if model.has(PLATE) or model.has(WAX) or model.has("Щепа с краской"):
				return (_talk("B08") if not heard("B08") else []) + _talk("B10")
			return _talk("B08")
		"traces.01":
			if r.has("war"): return []
			return _talk("B09")
		"cat.01", "cat.06":
			if r.has("cat"):
				if item == "Мерка" or heard("B16"): return _talk("B16")
				if model.has("Мерка") and not look:
					_act("cat.01", "use", "Мерка")
					return _talk("B16")
				return []
		"vault.01", "vault.02":
			if r.has("cat"): return []
			if point == "vault.02" and not model.did("ties"): return []
		"varn.01", "varn.03":
			if model.did("varnWon"): return []
			if not look and (point == "varn.01" or model.did("light")): return _talk("B18")
		"varn.02":
			if model.did("varnWon") and model.has("Вставка Варна"): return _talk("B19", false, false) + _reply("B19/0")
		"line.05":
			if r.has("line"): return []
			if model.did("race_start"): return _talk("B22", false, false) + _reply("B22/1")
			if look: return _talk("B22")
		"battle.01", "battle.04", "race.01", "race.02", "line.01", "line.02", "line.04", "road.02":
			if r.has("line"): return []
			if item == PEG and point == "race.01": return _reply("B24/0")
			if model.did("race_start") and not point.begins_with("race."): return []
		"fight.01":
			if not _safe(): return []
		"exit.01": return _talk("B29")
	if CONTACT.has(point) and not look:
		return _talk(CONTACT[point])
	return []


func options(id: String) -> Array:
	var choices := []
	for i in range(dialogs[id].choices.size()):
		var key := id + "/" + str(i)
		if _available(key):
			choices.append({"key": key, "text": _option(key).label})
	# Если игрок восстановил и песню, и курс, предлагаем оба решения.
	if id == "song-chorus" and _available("song-course/0"):
		choices.append({"key": "song-course/0", "text": _option("song-course/0").label})
	if id == "B05" and _available("B06/0"):
		choices.insert(2, {"key": "B06/0", "text": _option("B06/0").label})
	return choices


func _available(key: String) -> bool:
	if heard(key) and key not in REPEATABLE: return false
	var n: String = _option(key).number
	if not n.is_empty(): return model.need_goal(n).is_empty()
	var r: Dictionary = s.results
	match key:
		"ferry-journal/0", "ferry-journal/1":
			return not (heard("ferry-journal/0") or heard("ferry-journal/1"))
		"vh-cron/2": return model.did("vh.01") and not model.taken("Вставка Крона")
		"bench-visit/0": return not model.taken("Пустая шпуля")
		"bench-visit/1": return model.has("Шкальная полоска") and model.did("fixed")
		"vh-varn/0": return model.has("Журнал")
		"secret-back/0": return "vh.06" in s.saw or heard("vh-irvel/1")
		"secret-back/2": return model.taken("Вставка из ниши")
		"port-first/1": return not model.taken(THREAD)
		"lev-intro/1": return model.did("lev.01") and not model.taken(WEIGHT)
		"lev-intro/2": return model.has(THREAD)
		"stores-scale/0": return not model.taken("Шкальная полоска")
		"stores-scale/2": return model.has(WEIGHT)
		"stores-scale/3": return model.has(THREAD) and heard("lev-intro/2")
		"stores-scale/4": return not model.taken("Деревянная бирка тюка")
		"lev-mouth/1": return model.did("slide") and model.has("Костяная чека")
		"song-seats/1": return model.did("port.03")
		"song-seats/2": return model.did("song.01") and not model.taken("Пробковый поплавок")
		"vh-irvel-again/0": return r.get("lev") == "07"
		"vh-irvel-again/1": return r.get("lev") == "08" and model.has(THREAD)
		"vh-irvel-again/2": return r.get("lev") == "09"
		"flag-reunion/3": return not model.taken(LETTER)
		"flag-reunion/4": return not model.taken("Первый Синий Резонатор")
		"siege-gallery/0": return not model.did("drum")
		"siege-gallery/1": return model.did("drum") and model.has("Петля от щита") and not model.did("bridge")
		"siege-gallery/2": return model.did("bridge") and "siege" in s.cleared
		"town-stop/2": return model.did("latch")
		"court-orum-again/0": return r.get("court") == "17"
		"court-orum-again/1": return r.get("court") == "18"
		"court-orum-again/2": return r.get("court") == "19"
		"B01/0": return not model.taken("Второй Синий Резонатор")
		"B01/1": return model.has("Второй Синий Резонатор") and model.blue() == 1
		"B01/2", "B01/3": return "line" not in s.seen
		"B02/0": return not r.has("river")
		"B02/1": return not r.has("river") and not model.taken(NEEDLE)
		"B02/2": return not model.taken("Футляр от стекла")
		"B02/3": return "district.01" in s.saw and not model.taken("Короткая цепочка")
		"B02/4": return model.has("Зубчатый сектор") and not model.did("straight")
		"B03/1": return model.did("meter") and r.has("river") and model.has("Обломок синей шкалы")
		"B03/2": return not r.has("cat")
		"B04/2": return model.has(NEEDLE) and model.did("calibrated") and not model.did("gauge")
		"B07/0": return model.did("gauge")
		"B07/1": return not model.did("gauge")
		"B07/2": return model.has("Свинцовая пломба")
		"B08/0", "B08/1": return model.did("war.01")
		"B09/0": return not model.taken(PLATE) and "traces" in s.cleared
		"B09/1": return not model.taken(WAX) and model.has("Ткань с вышитым знаком") and model.has("Восковая лепёшка") and "traces" in s.cleared
		"B09/2": return heard("B10/3")
		"B10/0": return model.has(PLATE)
		"B10/1": return model.has("Щепа с краской") and model.has("Ткань с вышитым знаком")
		"B10/2": return model.has(WAX) and model.did("case")
		"B10/3": return model.has(WAX) and not model.did("case")
		"B13/0": return not model.taken("Мерка")
		"B13/2": return model.has("Мерка") and "vault" in s.seen
		"B14/2": return model.has("Мерка")
		"B16/1": return "cat.06" in s.saw
		"B17/0": return "varn" not in s.seen
		"B17/1": return "varn" in s.seen
		"B18/0": return heard("vh-varn/0")
		"B19/0": return model.did("varnWon") and not model.taken("Вставка Варна")
		"B21/3": return not model.taken(PEG)
		"B22/1": return not model.did("race_start")
		"B24/0": return model.has(PEG) and model.did("track")
		"B27/0": return heard("vh-cron/0")
		"B28/1": return heard("after/B19/0")
		# Эти ответы доступны только после реального залпа или работы Ковырялкой.
		"secret-back/1", "lev-mouth/2", "gates-parley/2", "B03/0": return false
	return true


func _act(id: String, verb := "do", item := "") -> void:
	model.act(id, verb, item)


func _bench(id: String, item := "") -> void:
	var origin: String = s.room
	model.move(id.get_slice(".", 0))
	if model.error.is_empty():
		_act(id, "take" if item.is_empty() else "use", item)
		model.move(origin)


func answer(key: String) -> Array:
	if not _available(key): return []
	var id := key.get_slice("/", 0)
	var n: String = _option(key).number
	if not n.is_empty():
		model.choose(n)
		return outcome(n)
	match key:
		"vh-cron/2": _act("vh.04", "take")
		"bench-visit/0": _act("zoom-01.02", "take")
		"bench-visit/1": _act("zoom-01.04", "use", "Шкальная полоска")
		"port-first/1": _act("port.02", "take")
		"lev-intro/0": _act("lev.04", "look")
		"lev-intro/1": _act("lev.06", "take")
		"lev-intro/2": _act("lev.03", "use", THREAD)
		"lev-intro/3": _act("lev.05")
		"stores-scale/0": _act("zoom-02.01", "take")
		"stores-scale/1": _act("zoom-02.03")
		"stores-scale/2": _act("zoom-02.03", "use", WEIGHT)
		"stores-scale/3": _act("zoom-02.03", "use", THREAD)
		"stores-scale/4": _act("zoom-02.02", "take")
		"lev-mouth/0": _act("zoom-03.04", "look")
		"lev-mouth/1": _act("zoom-03.05", "use", "Костяная чека")
		"song-seats/0": _act("song.07")
		"song-seats/2": _act("song.05", "take")
		"flag-reunion/3": _act("camp.02", "take")
		"flag-reunion/4": _act("camp.03", "take")
		"siege-gallery/1": _act("zoom-04.04", "use", "Петля от щита")
		"court-door/2": _act("court.02")
		"town-return/0": _act("town.06", "use", ORDER)
		"B01/0":
			if not model.did("hub.02"): _act("hub.02")
			_act("hub.03", "take")
		"B02/1": _bench("zoom-06.01")
		"B02/2": _bench("zoom-06.02")
		"B02/3": _bench("zoom-06.03")
		"B02/4": _bench("zoom-06.05", "Зубчатый сектор")
		"B03/1": _act("district.04", "use", "Обломок синей шкалы")
		"B04/2": _act("river.06", "use", NEEDLE)
		"B07/0", "B07/1": _act("river.06")
		"B07/2": _act("river.02", "use", "Свинцовая пломба")
		"B08/0":
			if not model.taken("Восковая лепёшка"): _act("war.04", "take")
		"B08/1":
			if not model.taken("Ткань с вышитым знаком"): _act("war.05", "take")
		"B09/0":
			_bench("zoom-08.03")
			_bench("zoom-08.01")
		"B09/1":
			model.move("zoom-08")
			_act("zoom-08.04", "use", "Ткань с вышитым знаком")
			_act("zoom-08.04", "use", "Восковая лепёшка")
			if model.has("Футляр от стекла"): _act("zoom-08.02", "use", "Футляр от стекла")
			else: _act("zoom-08.02", "take")
			model.move("traces")
		"B10/0": _act("war.02", "use", PLATE)
		"B10/1": _act("war.05", "use", "Щепа с краской")
		"B10/2", "B10/3": _act("war.02", "use", WAX)
		"B13/0":
			_act("cat.03", "take")
			if not model.taken("Деревянная пята"): _act("cat.05", "take")
			_act("cat.02", "use", "Мерка")
		"B19/0": _act("varn.02", "take")
		"B21/3": _act("line.06", "take")
		"B22/1": _act("line.05")
		"B24/0": _act("race.01", "use", PEG)
	var parts := _reply(key, key in REPEATABLE)
	if TRAVEL.has(key):
		parts.append({"travel": TRAVEL[key]})
	elif key == "ferry-journal/0": parts.append({"journal": true})
	elif key == "B29/1": parts.append({"ending": true})
	elif key == "B18/3": parts.append({"boss": true})
	elif key == "siege-gallery/2": parts.append({"travel": "siege"})
	elif key not in LEAVE: parts.append({"ask": id})
	return parts
