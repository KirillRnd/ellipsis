extends RefCounted
## Состояние первой главы. Сцена передаёт сюда только реальные касания волн
## и исходы испытаний. В s нет ссылок на узлы.

const Equipment := preload("res://scripts/chapter/ChapterEquipment.gd")
const JOURNAL := "Журнал"
const LETTER := "Запечатанное письмо"
const ORDER := "Распоряжение для караула"
const BLUE_ONE := Equipment.BLUE_ITEMS[0]
const BLUE_TWO := Equipment.BLUE_ITEMS[1]
const STOPS := {"violet": "vh", "indigo": "camp", "blue": "hub"}
const APPROACHES := {
	"treasure": ["lev", "stores"], "sea": ["port", "song"], "siege": ["gates"],
	"sluice": ["river"], "traces": ["district", "war"], "vault": ["cat"],
	"varn": ["hub"], "battle": ["line"], "race": ["line"], "fight": ["recogn"],
}
const HISTORY_LIMIT := 120

var data: Dictionary
var s: Dictionary
var gear: Equipment
var _items: Dictionary
var error := ""
var _cascade := false
var _return_port := {}
var _departures := {}

# Same routes after casting off. Each new painting puts the open water,
# return and headland in different places. Keep hit, arrow and QA pin together.
const DEPARTURES := {
	"11":{"port":[107,639,152,60], "sea":[290,134,94,83], "vout":[720,67,103,63]},
	"12":{"port":[380,228,124,62], "sea":[647,302,100,58], "vout":[669,174,128,73]},
	"13":{"port":[399,589,143,69], "sea":[887,311,116,54], "vout":[948,189,90,89]},
}


func _init(chapter: Dictionary, items: Dictionary = {}) -> void:
	data = chapter
	_items = items
	restore({})


func restore(saved: Dictionary) -> void:
	error = ""
	# Попадание верхнего приёмника живёт ровно один залп, не переживает загрузку.
	begin_volley()
	s = {
		"room": "bank", "seen": ["bank"], "bag": [], "collected": [],
		"results": {}, "witnessed": [], "spoken": [], "talk": 0,
		"done": [], "saw": [], "cleared": [], "mixes": [], "history": [],
		"amp": ["", "", "", ""], "tri": ["Ф", "Ф", "Ф"], "vertex_ids": [],
	}
	gear = Equipment.new(s, _items)
	if not data.rooms.has(saved.get("room", "")):
		return
	var snapshot := saved.duplicate(true)
	for key in snapshot:
		if not s.has(key) or typeof(s[key]) == typeof(snapshot[key]):
			s[key] = snapshot[key]
	if snapshot.get("talk") is float:
		s.talk = int(snapshot.talk)
	s.talk = clampi(s.talk, 0, 2)
	_add(s.seen, s.room)
	for item in s.bag:
		_add(s.collected, item)
	for start in s.results.keys():
		if data.goals.get(s.results[start], {}).get("start", "") != start:
			s.results.erase(start)
	if s.tri.size() != 3 or s.tri.count("С") > blue() or s.tri.count("С") + s.tri.count("Ф") != 3:
		s.tri = ["Ф", "Ф", "Ф"]
	gear.restore()


func inherit_blueprint(vertices: Array) -> void:
	gear.inherit_blueprint(vertices)


func room() -> Dictionary:
	# На старом молу после первого рейса можно сразу вернуться к маякам.
	# Не меняем общие данные главы, когда открываем старое сохранение у причала.
	if s.room == "port" and "sea" in s.cleared:
		if _return_port.is_empty():
			_return_port = data.rooms.port.duplicate(true)
			for route in _return_port.routes:
				if route.has("revisit"):
					route.to = route.revisit
		return _return_port
	if s.room == "song" and s.results.has("song"):
		var number: String = s.results.song
		if not _departures.has(number):
			var deck: Dictionary = data.rooms.song.duplicate(true)
			for route in deck.routes:
				var area: Array = DEPARTURES[number][route.to]
				route.hit = area
				route.pin = [area[0]+area[2]*.5, area[1]+area[3]*.5]
			_departures[number] = deck
		return _departures[number]
	return data.rooms[s.room]


func has(item: String) -> bool:
	return item in s.bag


func taken(item: String) -> bool:
	return item in s.collected


func did(id: String) -> bool:
	if id == "varnWon":
		return "varn" in s.cleared
	return _cascade if id == "cascade" else id in s.done


func blue() -> int:
	return int(has(BLUE_ONE)) + int(has(BLUE_TWO))


func _add(list: Array, value: String) -> void:
	if value not in list:
		list.append(value)


func _give(item: String) -> void:
	if taken(item):
		return
	_add(s.collected, item)
	_add(s.bag, item)
	if item == BLUE_ONE or item == BLUE_TWO:
		var colors: Array = s.tri.duplicate()
		while colors.count("С") < blue():
			colors[colors.rfind("Ф")] = "С"
		gear.set_colors(colors)


func _fail(message: String) -> String:
	error = message
	return message


func _record(message: String, id := "") -> String:
	var entry := {"room": s.room, "id": id, "m": message}
	if s.history.is_empty() or s.history.back() != entry:
		s.history.append(entry)
		if s.history.size() > HISTORY_LIMIT:
			s.history.pop_front()
	return message


func _allowed(gate: String) -> bool:
	var key := gate.get_slice("/", 0)
	match key:
		"": return true
		"moored": return not s.results.has("song") or did("landed") or ("sea" in s.seen and "sea" not in s.cleared)
		"departure": return s.results.has("song") and "sea" not in s.cleared
		"passage": return s.results.has("song") and "sea" in s.cleared
		"slab", "bridge", "race_start", "rescue": return did(key)
		"withdraw": return not s.results.has("line") and not did("race_start")
		"notstarted": return not did("race_start")
		"cat": return s.results.has("cat") and "vault" in s.cleared
		"sea": return "sea" in s.cleared
	if not s.results.has(key):
		return false
	if "/" not in gate:
		return true
	return data.goals[s.results[key]].path in gate.get_slice("/", 1).split(",")


func blocked(to: String) -> String:
	for route in room().routes:
		if route.to != to:
			continue
		if not _allowed(route.get("gate", "")):
			return route.why
		if to == "line" and s.results.has("line"):
			return "Наступление уже остановлено. На рубеже больше нет постов."
		# Выйти из испытания назад можно всегда, пока сюжет не зафиксирован.
		# Вороток, крышка затвора и люк Варна доступны ещё до победы.
		if s.room not in s.cleared and to in ["zoom-03", "zoom-08", "zoom-09", "after", "return", "town"]:
			if room().kind == "arena":
				return "Сначала пройдите испытание."
		return ""
	return "Отсюда нет такого пути."


func _arrive(to: String, withdrew := false) -> String:
	begin_volley()
	var returning: bool = to in s.seen
	if to == "secret": s.detail_from = s.room
	s.room = to
	_add(s.seen, to)
	if to == "ferry" and not taken(JOURNAL):
		_give(JOURNAL)
		_add(s.done, "journal_received")
		return _record("Рахн передал Журнал. Первая запись — доставить карту Астарима Пеме Норбу в Таши-Ло.", "journal_received")
	if to == "vout" and s.results.has("song"):
		_add(s.done, "landed")
	var effects := PackedStringArray()
	for number in s.results.values():
		var goal: Dictionary = data.goals[number]
		if goal.witness == to:
			_add(s.witnessed, number)
			effects.append(goal.effect)
	if not effects.is_empty():
		return _record(" ".join(effects))
	if withdrew:
		return _record("Вы отступили. Можно попробовать ещё раз.")
	if returning:
		if to=="camp" and absent("camp.01"):
			return "Белый флаг убрали. Через приоткрытые ворота виден двор."
		if to=="vh" and absent("vh.01"):
			return "За столом остался Ирвель." if taken("Вставка Крона") else "На верстаке осталась вставка Крона."
		if to=="hub" and absent("hub.01"):
			return "Крон оставил дверь открытой. Тиу по-прежнему у окна."
		for point in room().items:
			if point.group == "2.2" and taken(point.name):
				return point.revisit
		return "Вы вернулись."
	return ""


func move(to: String) -> String:
	error = ""
	var reason := blocked(to)
	if not reason.is_empty():
		return _fail(reason)
	if to not in s.cleared and s.room in APPROACHES.get(to, []):
		s.trial_from = s.room
	_record("Переход → " + data.rooms[to].name)
	return _arrive(to)


func withdraw_to(id: String) -> String:
	var entrances: Array = APPROACHES.get(id, [])
	if entrances.is_empty():
		return ""
	var origin: String = s.get("trial_from", "")
	if origin in entrances:
		return origin
	if id == "sea" and s.results.has("song"):
		return "song"
	return entrances[0]


func withdraw_trial(id: String) -> String:
	error = ""
	var back := withdraw_to(id)
	if s.room != id or back.is_empty() or id in s.cleared:
		return _fail("Здесь уже нет незаконченного испытания.")
	if id == "race":
		# Неудачный круг не лишает игрока возможности вернуться к обороне.
		s.done.erase("race_start")
	s.erase("trial_from")
	return _arrive(back, true)


func complete_trial(id: String, elapsed_seconds := 0.0) -> String:
	error = ""
	if s.room != id or id not in APPROACHES or id in s.cleared:
		return _fail("Здесь уже нет незаконченного испытания.")
	s.cleared.append(id)
	s.erase("trial_from")
	match id:
		"sea":
			# До этой точки ни румпель, ни огонь на буе не дают права на высадку.
			return move("vout")
		"sluice":
			_add(s.done, "sluiceOpen")
			return _record("Последний затвор поднялся. Теперь можно подойти к пульту.")
		"race":
			s.race_time = elapsed_seconds
			_add(s.done, "track")
			return choose("23")
		"fight":
			_add(s.done, "cover")
			_add(s.done, "rescue")
			return _record("Крон встал между мной и Рыцарем. Дверь за его спиной открыта.")
	return _record("Путь свободен. Теперь можно осмотреться.")


func destinations() -> Dictionary:
	# На карте видны только уже открытые остановки. Во время отплытия,
	# испытания и развязки главы нельзя выйти в обход обязательного перехода.
	if room().kind in ["arena", "zoom"]:
		return {}
	if s.results.has("song") and not did("landed"):
		return {}
	if (did("race_start") or s.results.has("line")) and "exit" not in s.seen:
		return {}
	var stops := {}
	for disc in STOPS:
		if STOPS[disc] in s.seen and (disc != room().disc or s.room == "exit"):
			stops[disc] = STOPS[disc]
	# После финала можно закончить пропущенные истории и вернуться к отъезду
	# без повторной обороны, гонки или встречи с Рыцарем.
	if "exit" in s.seen and s.room != "exit":
		stops["exit"] = "exit"
	return stops


func fast_travel(disc: String) -> String:
	error = ""
	var stops := destinations()
	if not stops.has(disc):
		return _fail("Сейчас туда не попасть по карте.")
	var to: String = stops[disc]
	_record("По карте → " + data.rooms[to].name)
	return _arrive(to)


func choice(number: String) -> Dictionary:
	if data.goals.has(number):
		for option in data.dialogs[data.goals[number].sid].choices:
			if option.number == number:
				return option
	return {}


func goals_for(id: String) -> Array:
	var numbers := []
	for goal in data.goals.values():
		if goal.room == s.room and goal.target == id and goal.start != "ferry" and not s.results.has(goal.start):
			numbers.append(goal.number)
	return numbers


func _knows_chorus() -> bool:
	return did("song.01") and did("port.03") and did("song.07")


func _knows_course() -> bool:
	return did("stores.04") and (did("float") or "song.06" in s.saw) and did("song.07")


func need_goal(number: String) -> String:
	var goal: Dictionary = data.goals.get(number, {})
	if goal.is_empty() or s.room != goal.room:
		return "Здесь такого решения нет."
	if s.results.has(goal.start):
		return "Уже решено. " + choice(s.results[goal.start]).label
	if room().kind == "arena" and s.room not in s.cleared:
		return "Сначала пройдите испытание."
	match number:
		"03":
			if not did("lit"):
				return "Совместите волны Ф+Ф на блоке."
		"04":
			if not did("brake"):
				return "Поднимите собачку тормоза Ковырялкой."
		"05":
			if s.talk < 2:
				return "Дважды спросите Рахна про обход."
		"07":
			if not has("Серебро"):
				return "Серебро осталось в пасти."
		"08":
			if not (did("weigh") and did("lev.02") and "stores.01" in s.saw):
				return "Сверьте груз на весах склада с гирькой, затем проверьте чаши у купца и запасы на пристани."
		"09":
			if not did("lev.05") or has("Серебро"):
				return "Нужна запись из книги купца. Серебро должно остаться в пасти."
		"11":
			if not _knows_chorus():
				return "В песне ещё не хватает слов."
		"12":
			if not _knows_course():
				return "Я пока не уверен, где менять курс."
		"14", "15", "16":
			if not has(LETTER):
				return "Заберите запечатанное письмо у Рахна в лагере."
		"17", "18":
			if not did("court.01" if number == "17" else "court.02"):
				return "Поговорите с Орумом." if number == "17" else "Поговорите с чиновниками."
			if not (has("Дело") and has("Печать")):
				return "Возьмите дело и печать со стола."
		"28", "29":
			if number == "28" and not did("war.01"):
				return "Выслушайте обе семьи."
			if not (has("Бронзовая накладка") and did("war.02") and did("war.03")):
				return "Найдите накладку у переправы, осмотрите обороты реликвий и сопоставьте клейма."
		"30":
			if not did("leverWar"):
				return "Примените Ковырялку к обеим реликвиям."
		"31":
			if not (did("arch") and did("wedge") and did("plumb")):
				return "Нужны профиль по мерке на сколе, клин в гнезде и отвес над пазом."
		"32":
			if not did("measure"):
				return "Приложите мерку к пролёту."
		"33":
			if not (did("ties") or (did("cat.04") and did("vault.02"))):
				return "Проверьте крепление во дворе и вязку наверху или освободите вязку Ковырялкой."
		"21":
			if not (did("battle.03") and did("post")):
				return "Выставьте рейку первого поста и зафиксируйте вторую тягу."
		"22":
			if not did("battle.01"):
				return "Сначала подайте сигнал людям у затвора."
	return ""


func choose(number: String) -> String:
	error = ""
	var reason := need_goal(number)
	if not reason.is_empty():
		return _fail(reason)
	var goal: Dictionary = data.goals[number]
	match goal.start:
		"lev":
			if number == "07":
				s.bag.erase("Серебро")
			elif number == "09":
				_give("Расписка на долю")
		"camp": s.bag.erase(LETTER)
		"court": _give(ORDER)
	s.results[goal.start] = number
	_add(s.saw, goal.target)
	_add(s.done, goal.target)
	var message: String = choice(number).action
	_record(goal.action if message.is_empty() else message, goal.target)
	if number == "05":
		return _arrive("shore")
	return goal.action if message.is_empty() else message


func begin_volley() -> void:
	_cascade = false


# A visit by map keeps the room's geography. An empty seat can be examined,
# but can no longer teach a password or start a conversation with the traveller.
func absent(id: String) -> bool:
	match id:
		"vh.01","vh.03": return "camp" in s.seen
		"hub.01": return "line" in s.seen
		"camp.01","camp.02": return s.results.has("camp")
		"varn.01": return did("varnWon")
	return false


func _vacancy(point: Dictionary) -> Dictionary:
	var x := point.duplicate()
	x.group = "2.1"
	x.erase("do")
	x.erase("pry")
	x.use = {}
	match x.id:
		"vh.01":
			x.name = "Место Крона"
			x.look = "Крон оставил мне место за верстаком." if taken("Вставка Крона") else "На краю верстака Крон оставил для меня вставку."
		"vh.03":
			x.name = "Пустое место за столом"
			x.look = "Постучал дважды. Никто не ответил." if did("vh.03") else "Здесь сидел Варн. На доске два следа от его локтей."
		"hub.01":
			x.name = "Распахнутая дверь"
			x.look = "В прошлый раз Крон придержал её для меня. Теперь под дверью лежит камень."
		"camp.01":
			x.name = "Дорога под стеной"
			x.look = "Древка с белым полотнищем уже нет. У ворот снова пропускают пеших."
		"camp.02":
			x.name = "У парапета"
			x.look = "Отсюда было видно, как Рахн уехал с письмом." if s.results.camp=="16" else "Здесь Рахн передал мне письмо. Печать я так и не сломал."
		"varn.01":
			x.name = "Пустой пролёт"
			x.look = "Слышно, как с козырька капает в колодец."
	x.revisit = x.look
	x.fail = "Здесь больше никого нет."
	return x


func _point(id: String) -> Dictionary:
	for point in room().items:
		if point.id == id:
			return _vacancy(point) if absent(id) else point
	return {}


func _problem(x: Dictionary, verb: String, item: String) -> String:
	var id: String = x.id
	var pry := verb == "pry"
	var use := verb == "use"
	var wave := verb in ["pair", "wave"]
	if verb == "look":
		return ""
	if not use and not item.is_empty():
		return x.fail
	if use:
		if not has(item) or not x.use.has(item):
			return x.fail
	elif wave:
		if not x.has(verb):
			return x.fail
		if x[verb].count("С") > blue():
			return "Не хватает Синих Резонаторов. Один у белого флага, второй у Тиу."
	elif pry:
		if not x.has("pry"):
			return x.fail
	elif verb == "take":
		if x.group != "2.2":
			return x.fail
	elif verb != "do" or not x.has("do") or id in ["song.02", "stores.05", "race.02"]:
		return x.fail
	if x.group == "2.2" and taken(x.name) and not use:
		return x.revisit
	if room().kind == "arena" and s.room not in s.cleared:
		if s.room in ["battle", "fight", "vault"] or id in ["siege.02", "sluice.03", "varn.02", "race.02", "sea.01"]:
			return "Сначала пройдите испытание."
		if id == "race.01" and wave:
			return "Сначала пройдите трассу до последнего маяка."
	var ready := true
	match id:
		"ferry.02", "ferry.03":
			if (wave or pry) and s.results.has("ferry"):
				return "Переправа уже закончена."
		"vh.04": ready = did("vh.01") or absent("vh.01")
		"zoom-01.03": ready = not (pry or use) or did("glass")
		"zoom-01.04": ready = not use or did("fixed")
		"secret.02": ready = did("niche")
		"lev.01", "lev.02":
			if item == "Серебро" and s.results.has("lev"):
				return "Купец уже рассчитался за зерно."
		"lev.06": ready = did("lev.01")
		"stores.02": ready = s.results.get("lev") == "09"
		"zoom-03.01":
			if s.results.get("lev") == "09":
				return "Доля уже оформлена. Серебро остаётся в пасти."
			ready = did("slide") and did("hold") and did("shutter")
		"zoom-03.05": ready = did("slide")
		"song.02":
			if s.results.has("song") and not use:
				return "Судно уже ушло."
		"song.05": ready = did("song.01")
		"camp.02":
			if s.results.has("camp"):
				return "Письмо уже передано."
		"gates.02": ready = has(LETTER)
		"siege.02": ready = did("bridge")
		"zoom-04.04": ready = did("drum")
		"zoom-04.06": ready = did("siege.02") and "siege" in s.cleared
		"town.05": ready = not wave or did("cascade")
		"court.05": ready = s.results.has("court")
		"hub.03": ready = did("hub.02")
		"zoom-06.03": ready = "district.01" in s.saw
		"zoom-06.04": ready = not (wave or pry) or did("tongue")
		"zoom-06.05":
			if pry and not has("Зубчатый сектор"):
				return "Зажать нечего. Сектор остался под крышкой затвора."
		"district.04": ready = did("meter") and s.results.has("river")
		"river.04", "river.05": ready = did("river.01")
		"river.06": ready = item != "Латунный язычок" or (did("calibrated") and not s.results.has("river"))
		"sluice.03": ready = did("sluiceOpen")
		"zoom-07.03": ready = item != "Зубчатый сектор" or did("straight")
		"war.02":
			if s.results.has("war") and pry:
				return "Рассказы домов уже записаны."
			if item == "Футляр от стекла" and not did("case"):
				return "В футляре нет защищённого слепка. Приложите к реликвиям бронзовую накладку."
		"war.04", "war.05": ready = did("war.01")
		"war.07": ready = s.results.get("war") == "30"
		"zoom-08.02": ready = did("wax")
		"zoom-08.04":
			if item == "Восковая лепёшка" and not did(id):
				return "Сначала разверните доску знаком вверх."
		"cat.01":
			if item == "Мерка" and not s.results.has("cat"):
				return "Мерка ещё нужна на лесах. Верну её при спуске."
		"cat.03", "cat.05": ready = did("cat.01")
		"zoom-09.04":
			if item == "Отвес без шнура" and not did("loop") and not has("Короткая цепочка"):
				return "Нужна короткая цепочка или петля из вязки."
		"zoom-09.05":
			if pry and not did("wedge"):
				return "Сначала подведите клин."
		"zoom-10.05": ready = not use or (did("panel") and did("light"))
		"line.05":
			if did("race_start"):
				return "Заезд уже начался. Путь лежит через трассу."
		"battle.01":
			if pry and not did(id):
				return "Сначала подайте людям знак выйти из горловины."
		"battle.04": ready = did("battle.03")
		"after.02": ready = s.results.get("line") == "23"
	if item == JOURNAL and id == "song.03" and not (_knows_chorus() or _knows_course()):
		return "Кормчие переглянулись. Моих записей им пока мало."
	return "" if ready else x.get("need", x.fail)


func _bind(x: Dictionary, verb: String, item: String) -> void:
	var id: String = x.id
	var wave := verb in ["pair", "wave"]
	var pry := verb == "pry"
	var tool := pry or verb == "use"
	_add(s.saw, id)
	if verb == "look":
		return
	_add(s.done, id)
	if x.group == "2.2" and verb in ["pry", "take"]:
		_give(x.name)
	# Обычное действие у механизма только знакомит с ним. Важен способ,
	# которым изменено его состояние, а не сам факт обращения к точке.
	var flag := ""
	match id:
		"ferry.02":
			if wave: flag = "lit"
		"ferry.03":
			if pry: flag = "brake"
		"vh.05", "zoom-01.05":
			if wave: flag = "glass"
			if item == "Вставка Крона" and item not in s.amp:
				var edge: int = s.amp.find("")
				if edge in [0, 1, 2]:
					s.amp[edge] = item
		"zoom-01.03":
			if tool:
				flag = "fixed"
				if item=="Шплинт из мягкой меди": _add(s.done,"stand_pin")
		"secret.01":
			if wave: flag = "niche"
		"zoom-01.04":
			if item == "Шкальная полоска": flag = "rule_marked"
		"zoom-02.03":
			if item == "Гирька с ладьёй": flag = "weigh"
			elif item == "Шкальная полоска": flag = "scale_zero"
			elif item == "Выцветшая нить": flag = "sorted_bale"
		"zoom-03.04":
			if tool: flag = "slide"
			if item == "Свободный конец стропа": _add(s.done, "sling_set")
		"zoom-03.05":
			if tool: flag = "hold"
			if item == "Костяная чека": _add(s.done, "latch_pin")
		"zoom-03.06":
			if wave: flag = "shutter"
		"song.02", "stores.04":
			if item == "Пробковый поплавок": flag = "float"
		"sea.02":
			if wave: flag = "reflector"
		"gates.03":
			if wave: flag = "watch_fire"
		"gates.06":
			if item == LETTER: flag = "tray"
			elif pry or verb == "do": flag = "tray_out"
		"zoom-04.03":
			if tool: flag = "drum"
			if item == "Железный палец": _add(s.done, "drum_pin")
		"zoom-04.04":
			if tool: flag = "bridge"
			if item == "Петля от щита": _add(s.done, "bridge_loop")
		"zoom-05.03":
			if item == "Печать": flag = "proof_stamp"
		"town.01":
			if wave or pry: flag = "latch"
		"town.02":
			if wave: _cascade = true
		"town.05":
			if wave:
				_cascade = false
				flag = "cascade_complete"
		"town.06":
			if item == ORDER: flag = "postern"
		"court.05": _give(ORDER)
		"iout.02":
			if wave or pry: flag = "slab"
		"zoom-06.04":
			if item == "Латунный язычок": flag = "tongue"
			if wave or pry: flag = "calibrated"
		"zoom-06.05":
			if tool: flag = "straight"
		"district.01":
			if wave or pry: flag = "meter"
		"river.06":
			if item == "Латунный язычок": flag = "gauge"
		"sluice.01", "sluice.02":
			if wave or pry: flag = "sluiceOpen"
		"zoom-07.01":
			if pry: flag = "straight"
		"zoom-07.03":
			if item == "Пучок льна":
				s.bag.erase(item)
				_add(s.done, "gland_packing")
			if item == "Зубчатый сектор": _add(s.done, "gland_sector")
			if verb == "use": flag = "seal"
		"war.02":
			if pry: flag = "leverWar"
		"zoom-08.02":
			if item == "Футляр от стекла":
				_give(x.name)
				flag = "case"
		"zoom-08.04":
			if item == "Восковая лепёшка": flag = "wax"
		"zoom-08.05":
			if pry: flag = "cleared_groove"
		"cat.01":
			if item == "Мерка": s.bag.erase(item)
		"vault.01":
			if item == "Мерка": flag = "measure"
		"vault.02":
			if pry: flag = "ties"
		"zoom-09.01":
			if item == "Мерка": flag = "arch"
		"zoom-09.04":
			if pry: flag = "loop"
			if item == "Короткая цепочка": flag = "hanging_chain"
			if item == "Деревянная пята": flag = "heel_sample"
			if item == "Отвес без шнура": flag = "plumb"
		"zoom-09.05":
			if item == "Каменный клин": flag = "wedge"
		"zoom-10.03":
			if tool or did("vh.03"): flag = "panel"
		"zoom-10.04":
			if wave or pry: flag = "light"
		"zoom-10.05":
			if item == "Треснувший отражатель": flag = "mirror"
		"line.05":
			if verb == "do": flag = "race_start"
		"battle.04":
			if tool: flag = "post"
		"race.01":
			if verb == "do": flag = "track"
			if wave:
				_add(s.done, "track")
				flag = "lastLight"
		"fight.01":
			if did("cover"): flag = "rescue"
		"fight.02", "fight.03": flag = "cover"
		"fight.04":
			if tool or wave: flag = "cover"
	if not flag.is_empty():
		_add(s.done, flag)


func act(id: String, verb: String, item := "") -> String:
	error = ""
	var x := _point(id)
	if x.is_empty():
		return _fail("Здесь этого нет.")
	if verb == "again":
		return x.revisit
	if verb == "do" and x.group == "2.2":
		verb = "take"
	var reason := _problem(x, verb, item)
	if not reason.is_empty():
		return _fail(reason)
	var message: String
	var collected := taken(x.name)
	match verb:
		"look": message = x.revisit if x.group == "2.2" and collected else x.look
		"take": message = x.do
		"use": message = x.use[item]
		"pair", "wave": message = x[verb + "Text"]
		_: message = x[verb]
	_bind(x, verb, item)
	if id=="secret.02" and not did("niche"):
		message = "Под нижней кромкой узкая щель. В глубине поблёскивает металл."
	if x.group == "2.2" and not collected and has(x.name):
		message = "Взято · %s. %s" % [x.name, data.inventory[x.name].keep]
	match id:
		"ferry.01":
			if verb == "do" and not s.results.has("ferry"):
				if s.talk == 2:
					message = "Рахн ждёт моего решения."
				else:
					message = data.dialogs["story03-ferry"].choices[2 + s.talk].label
					s.talk += 1
		"ferry.02":
			if verb == "pair": return choose("03")
		"ferry.03":
			if verb == "pry": return choose("04")
		"lev.01":
			if item == "Серебро": return choose("07")
		"song.02":
			if verb == "pry": return choose("13")
		"camp.01":
			if item == LETTER: return choose("16")
		"gates.06":
			if item == LETTER: message = "Письмо у прорези. Дозор ждёт, как огласить условия."
		"line.05":
			if verb == "do": message = "Заезд начался. Путь лежит через трассу."
		"fight.01":
			if verb == "do" and not did("rescue"):
				message = "Крон ещё далеко. Укройтесь за заслонкой, затем окликните его."
	return _record(message, id)


func mix(index: int) -> String:
	error = ""
	if index < 0 or index >= data.pairs.size():
		return _fail("Эти вещи нельзя соединить.")
	var pair: Dictionary = data.pairs[index]
	if not (has(pair.a) and has(pair.b)):
		return _fail("Обе части должны быть при себе.")
	var key: String = pair.a + "|" + pair.b
	if pair.a == "Футляр от стекла" and s.room != "zoom-08" and not did("case"):
		return _fail("Обернуть слепок можно у опоры на переправе. Здесь кромку уже не поправить.")
	if pair.a == "Деревянная пята" and not did("loop") and not has("Короткая цепочка"):
		return _fail(pair.when)
	match pair.a:
		BLUE_ONE: gear.set_colors(["Ф", "С", "С"])
		"Короткая цепочка": _add(s.done, "loop")
		"Футляр от стекла": _add(s.done, "case")
	_add(s.mixes, key)
	return _record(pair.effect, key)
