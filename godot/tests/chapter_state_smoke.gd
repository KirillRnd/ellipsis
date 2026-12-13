extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/chapter_state_smoke.gd
## Модель получает событие победы отдельно. Этот прогон не проверяет сам бой.

const Model := preload("res://scripts/chapter/ChapterState.gd")
const VERBS := {"a": "do", "t": "take", "p": "pry", "w": "wave", "z": "pair", "l": "look"}

# Решения из playdesk/verify.cjs с реальным морским путём и финишем гонки.
const ROUTES := [
	"ferry z2 shore vh a1 t4 zoom-01 t1 t2 vh port stores lev treasure zoom-03 p4 p5 w6 t1 treasure lev 1#07 stores port a3 song a1 a7 3#11 sea camp t2 t3 gates 1#14 siege zoom-04 t1 t2 3:Железный_палец 4:Петля_от_щита siege a2 zoom-04 t6 siege town court a1 zoom-05 t1 t2 3#17 court iout p2 secret z1 t2 iout hub iout hub road hub district hub a2 t3 varn t2 hub district river sluice 3#24 river district war a1 district traces zoom-08 t1 traces district war a2 a3 3#28 district cat a1 t3 vault zoom-09 1:Мерка t2 t3 p4 4:Отвес_без_шнура 5:Каменный_клин vault 1#31 cat road line battle a3 p4 4#21 after recogn fight return exit",
	"ferry p3 shore vh port stores lev a1 t6 stores zoom-02 3:Гирька_с_ладьёй stores lev a2 stores l1 1#08 a4 port song a7 l6 3#12 sea camp t2 gates 1#15 siege zoom-04 p3 p4 siege town court a2 zoom-05 t1 t2 3#18 court iout hub district river sluice 3#25 river district traces zoom-08 t1 traces district war a2 a3 3#29 district cat a1 t3 vault 1:Мерка 1#32 cat road line battle a1 1#22 after recogn fight return exit",
	"ferry a1 a1 1#05 vh port stores lev a5 stores 5#09 port song 2#13 sea camp t2 1#16 gates siege zoom-04 p3 p4 siege town court 4#19 iout hub district river sluice 3#26 river district war p2 2#30 traces district cat vault p2 2#33 cat road line p5 a5 race after t2 recogn fight return exit",
	"ferry p3 shore vh port sea camp t2 1#16 gates siege zoom-04 p3 p4 siege town iout hub road line battle a1 1#22 after recogn fight return exit",
]
const EXPECTED := [
	["03", "07", "11", "14", "17", "24", "28", "31", "21"],
	["04", "08", "12", "15", "18", "25", "29", "32", "22"],
	["05", "09", "13", "16", "19", "26", "30", "33", "23"],
	["04", "16", "22"],
]
const ROOM_COUNTS := [41, 36, 33, 22]
const DEPARTURES := {
	"11": "a3 song a1 a7 3#11",
	"12": "stores a4 port song l6 a7 3#12",
	"13": "song p2",
	"": "",
}
const MIX_ROUTE := (
	"ferry p3 shore vh zoom-01 t2 vh port 2:Пустая_шпуля t2 +0 stores lev a1 t6 a5 stores zoom-02 t2 stores treasure zoom-03 t2 +1 treasure lev stores 5#09 +2 port sea " +
	"camp t2 t3 1#16 gates siege zoom-04 p3 p4 siege town court zoom-05 t1 t2 +3 court 4#19 iout hub a2 t3 +4 zoom-06 t2 hub district p1 t5 river sluice zoom-07 t2 sluice river +5 " +
	"district hub zoom-06 t3 hub district war a1 t4 t5 district traces zoom-08 t1 t3 a4 4:Восковая_лепёшка t2 +6 +7 +8 traces district cat a1 t5 vault zoom-09 t3 +9 +10"
)

var data: Dictionary
var game: Model
var failures := 0
var checks := 0
var visited := {}


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress:
		progress.persistence_enabled = false
	data = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json"))
	for test in [_graph, _routes, _mixes, _restrictions, _voyages, _arenas, _cascade, _actions, _returns, _late_stories]:
		if test.call() != true:
			_check(false, "%s прерван" % test.get_method())
	print("chapter_state_smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("chapter_state_smoke: " + label)


func _graph() -> bool:
	var total := 0
	var routes := 0
	var choices := 0
	var uses := 0
	for screen in data.rooms.values():
		game = Model.new(data)
		game.s.room = screen.id
		for point in screen.items:
			total += 1
			uses += point.use.size()
			game.act(point.id, "look")
			_check(game.error.is_empty() and point.id in game.s.saw, "осмотр " + point.id)
			for number in point.get("decisions", []):
				choices += 1
				_check(data.goals[number].target == point.id and not game.choice(number).is_empty(), number)
		for route in screen.routes:
			routes += 1
			_check(data.rooms.has(route.to), screen.id + " → " + route.to)
	_check([data.rooms.size(), total, routes, choices, uses] == [46, 185, 90, 27, 79], "состав графа")
	return true


func _step(step: String) -> bool:
	if step.begins_with("~"):
		game.fast_travel(step.substr(1))
	elif data.rooms.has(step):
		game.move(step)
		if game.error.is_empty() and game.room().kind == "arena" and step not in game.s.cleared:
			game.complete_trial(step, 72.5)
	elif step.begins_with("+"):
		game.mix(int(step.substr(1)))
	else:
		var direct := step[0].is_valid_int()
		var index := int(step[0] if direct else step[1]) - 1
		var point: Dictionary = game.room().items[index]
		if step[1] == "#":
			var number := step.substr(2)
			if number == "05":
				_check(point.id == "ferry.01" and game.need_goal(number).is_empty(), "обход с Рахном")
			else:
				_check(number in game.goals_for(point.id), "выбор " + number + " у " + point.id)
			game.choose(number)
			_check(number in game.s.results.values(), "запись " + number)
		elif step[1] == ":":
			game.act(point.id, "use", step.substr(2).replace("_", " "))
		else:
			if step[0] in ["z", "w"]:
				game.begin_volley()
			game.act(point.id, VERBS[step[0]])
			if step[0] == "t":
				_check(game.has(point.name), "подбор " + point.name)
	if not game.error.is_empty():
		_check(false, "%s / %s / %s" % [game.s.room, step, game.error])
		return false
	# После каждого шага продолжаем новым экземпляром модели, без общих массивов.
	var saved: Dictionary = game.s
	game = Model.new(data)
	game.restore(JSON.parse_string(JSON.stringify(saved, "", false)))
	_check(game.s == saved, "восстановление " + step)
	return true


func _play(route: String) -> bool:
	game = Model.new(data)
	return _resume(route)


func _resume(route: String) -> bool:
	for step in route.split(" ", false):
		if not _step(step):
			return false
	for id in game.s.seen:
		visited[id] = true
	return true


func _routes() -> bool:
	for index in ROUTES.size():
		if not _play(ROUTES[index]):
			return false
		print("Route %d: %s, %d rooms" % [index + 1, game.s.results.values(), game.s.seen.size()])
		_check(game.s.room == "exit", "доход до финала")
		_check(game.s.seen.size() == ROOM_COUNTS[index], "число экранов")
		_check(game.s.results.values() == EXPECTED[index], "исходы")
		_check(game.s.witnessed == EXPECTED[index], "увиденные последствия")
		_check(game.s.cleared.count("sea") == 1, "обязательный рейс")
		_check(not game.did("song.04") and not game.did("reflector"), "без действий в Журнале и на буе")
		_check(game.did("rescue") and not game.did("fight.01"), "Крон спасает в бою")
		_check(game.taken("Запечатанное письмо") and not game.has("Запечатанное письмо"), "передача письма")
		if index == 0:
			for item in ["Вставка Крона", "Вставка из галереи", "Вставка из ниши", "Вставка Варна"]:
				_check(game.has(item), item)
			_check(not game.has("Серебро"), "серебро у купца")
		if index == 2:
			_check(game.has("Лента победителя") and game.has("Расписка на долю"), "награды")
			_check(game.s.race_time == 72.5 and not game.did("lastLight"), "время фиксируется на финише")
		game.fast_travel("violet")
		_check(game.s.room == "vh", "возврат после финала")
		game.fast_travel("blue")
		_check(game.s.room == "hub" and game.s.results.values() == EXPECTED[index], "обратно на Синий")
		game.move("road")
		_check(not game.blocked("line").is_empty(), "уже пройденный рубеж не запускается снова")
		game.fast_travel("exit")
		_check(game.s.room == "exit" and game.s.results.values() == EXPECTED[index], "снова у отправления")
	return true


func _mixes() -> bool:
	if not _play(MIX_ROUTE):
		return false
	_check(game.s.mixes.size() == 11 and game.did("case") and game.did("loop"), "11 сочетаний")
	_check(game.s.tri == ["Ф", "С", "С"], "два Синих в Чертеже")
	game.mix(10)
	_check(game.s.mixes.size() == 11, "повторное сочетание")
	return true


func _restrictions() -> bool:
	game = Model.new(data)
	game.move("hub")
	game.fast_travel("blue")
	game.act("camp.03", "take")
	_check(game.s.room == "bank" and game.s.bag.is_empty(), "нельзя телепортироваться или брать издалека")
	game.move("ferry")
	_check(game.has("Журнал") and not game.blocked("shore").is_empty(), "Журнал до переправы")
	game.act("ferry.01", "do")
	game.act("ferry.01", "do")
	var saved := game.s.duplicate(true)
	game.restore(saved)
	game.act("ferry.02", "wave")
	_check(not game.did("lit"), "одна волна не заменяет пару")
	game.act("ferry.03", "pry")
	game.act("ferry.02", "pair")
	game.choose("05")
	_check(game.s.results == {"ferry": "04"} and not game.did("lit"), "решение зафиксировано один раз")
	_check(saved.results.is_empty() and not saved.done.has("brake"), "снимок не изменён")
	game.restore(saved)
	game.act("ferry.01", "do")
	game.act("ferry.01", "do")
	_check(game.s.room == "ferry" and game.s.talk == 2 and game.s.results.is_empty(), "разговор не выбирает обход")
	game.choose("05")
	_check(game.s.room == "shore" and game.s.results == {"ferry": "05"}, "возобновление диалога")
	game.move("vh")
	game.move("secret")
	game.act("secret.01", "pair")
	_check(not game.did("niche") and not game.blocked("iout").is_empty(), "ниша с другой стороны")
	game.move("vh")
	game.move("port")
	game.move("vout")
	_check(game.s.room == "port" and not game.error.is_empty(), "мол без рейса закрыт")
	game.move("song")
	game.act("song.04", "look")
	_check(game.error.is_empty() and not game._point("song.04").has("do"), "мыс можно осмотреть без ручной записи")
	game.act("song.07", "do")
	for number in ["11", "12"]:
		game.choose(number)
		_check(not game.error.is_empty() and not game.s.results.has("song"), "неполные записи " + number)
	_check(not game.blocked("vout").is_empty() and not game.blocked("sea").is_empty(), "судно ещё у причала")
	if not _play("ferry p3 shore vh port stores a4 port a3 song a7 a1 t5 2:Пробковый_поплавок"):
		return false
	_check(game.need_goal("11").is_empty() and game.need_goal("12").is_empty(), "обе версии сразу, течение по пробке")
	_check(not game.did("song.04") and game.s.results == {"ferry":"04"}, "Журнал не подменяет выбор")
	game.choose("12")
	game.choose("11")
	_check(game.s.results.song == "12" and not game.error.is_empty(), "невозможно передумать за кормчих")
	return true


func _voyages() -> bool:
	for number in DEPARTURES:
		if not _play("ferry p3 shore vh port " + DEPARTURES[number]):
			return false
		var source: String = game.s.room
		_check(not game.blocked("vout").is_empty(), "высадка до рейса " + number)
		_check(game.s.results.get("song", "") == number and number not in game.s.witnessed, "у причала " + number)
		if number != "":
			_check(not game.blocked("port").is_empty(), "судно отчалило " + number)
		game.fast_travel("indigo")
		_check(game.s.room == source and game.destinations().is_empty(), "нет обхода по карте " + number)
		game.move("sea")
		game.restore(game.s)
		game.act("sea.02", "wave")
		game.act("sea.01", "do")
		_check(game.s.room == "sea" and not game.blocked("vout").is_empty(), "румпель без рейса " + number)
		_check(game.withdraw_to("sea") == source, "путь к причалу " + number)
		game.withdraw_trial("sea")
		game.restore(game.s)
		_check(game.s.room == source and "sea" not in game.s.cleared, "неудачный рейс " + number)
		_check(not game.did("landed") and number not in game.s.witnessed, "не было высадки " + number)
		game.complete_trial("sea")
		_check(not game.error.is_empty() and game.s.room == source, "запоздавшая победа " + number)
		if source == "song":
			game.move("port")
			_check(game.s.room == "port", "можно отойти от причала после отступления")
			game.move("song")
		game.move("sea")
		game.complete_trial("sea")
		game.restore(game.s)
		_check(game.s.room == "vout" and game.s.cleared == ["sea"], "высадка " + number)
		_check((number in game.s.witnessed) == (number != ""), "последствие после рейса " + number)
		game.move("port")
		_check(game.s.room == "port" and not game.blocked("sea").is_empty(), "повторное отплытие " + number)
		game.move("vout")
		game.move("camp")
		_check(game.s.room == "camp" and game.s.cleared == ["sea"], "известным путём к лагерю " + number)
		game.fast_travel("violet")
		_check(game.s.room == "vh" and not game.destinations().has("blue"), "карта до осады " + number)
		game.move("port")
		game.move("vout")
		_check(game.s.room == "vout" and game.s.results.get("song", "") == number, "возврат после карты " + number)
	return true


func _arenas() -> bool:
	# Изолированные проверки закрытых выходов и отступлений без победы.
	var cases := {
		"treasure": ["zoom-03", "lev"], "traces": ["zoom-08", "district"],
		"vault": ["zoom-09", "cat"], "siege": ["town", "gates"],
		"battle": ["after", "line"], "varn": ["", "hub"], "sluice": ["", "river"],
	}
	for id in cases:
		game = Model.new(data)
		game.s.room = id
		game.s.done.append("bridge")
		_check(not game.blocked(cases[id][0]).is_empty() and game.blocked(cases[id][1]).is_empty(), id)
		if id == "varn":
			game.act("varn.02", "take")
			_check(not game.has("Вставка Варна"), "награда после победы")
			game.move("zoom-10")
			visited[game.s.room] = true
			_check(game.s.room == "zoom-10", "люк Варна до боя")
		if id == "sluice":
			game.act("sluice.01", "pry")
			game.choose("26")
			_check(game.did("sluiceOpen") and game.s.results.is_empty(), "испытание у Шлюза")
	# Обе развилки в казну и под переправу возвращают к реальному входу.
	for id in ["treasure", "traces", "vault", "siege", "varn", "sluice", "battle"]:
		for entrance in Model.APPROACHES[id]:
			game.restore({"room": entrance, "results": {"camp":"16", "war":"30"}})
			game.move(id)
			game.restore(game.s)
			_check(game.s.room == id and game.withdraw_to(id) == entrance, "вход " + entrance + " → " + id)
			game.withdraw_trial(id)
			_check(game.s.room == entrance and game.s.cleared.is_empty(), "отступление " + id + " → " + entrance)
			game.move(id)
			game.complete_trial(id)
			game.withdraw_trial(id)
			_check(game.s.room == id and game.s.cleared == [id] and not game.error.is_empty(), "вторая попытка " + id)
	_check(visited.size() == 46, "все 46 экранов")
	return true


func _cascade() -> bool:
	game = Model.new(data)
	game.s.room = "town"
	game.s.bag.append("Первый Синий Резонатор")
	game.act("town.02", "pair")
	game.begin_volley()
	game.act("town.05", "pair")
	_check(not game.did("town.05"), "касания разных залпов")
	game.act("town.02", "pair")
	game.act("town.05", "pair")
	_check(game.did("town.05"), "каскад одного залпа")
	return true


func _actions() -> bool:
	# В отличие от маршрутов, здесь у каждой точки независимые начальные условия.
	# Исключаем невозможные выдачи и проверяем ответы на все пары предмет/цель.
	var required := [
		"vh.01", "glass", "fixed", "niche", "lev.01", "slide", "hold", "shutter",
		"song.01", "song.07", "port.03", "drum", "bridge", "siege.02", "hub.02", "tongue",
		"meter", "river.01", "calibrated", "sluiceOpen", "straight", "war.01", "case",
		"wax", "zoom-08.04", "cat.01", "wedge", "loop", "panel", "light",
		"battle.01", "battle.03", "track", "lastLight",
	]
	var counts := {"take": 0, "use": 0, "pry": 0, "wave": 0, "pair": 0}
	for screen in data.rooms.values():
		for x in screen.items:
			var seed := {
				"room": screen.id, "cleared": data.rooms.keys(), "bag": data.inventory.keys(),
				"done": required, "saw": ["district.01"], "results": {},
			}
			if x.group == "2.2":
				seed.bag.erase(x.name)
			match x.id:
				"stores.02": seed.results.lev = "09"
				"cat.01": seed.results.cat = "31"
				"district.04": seed.results.river = "24"
				"after.02": seed.results.line = "23"
			for verb in ["take", "pry", "wave", "pair"]:
				if not (x.group == "2.2" if verb == "take" else x.has(verb)):
					continue
				game.restore(seed)
				if x.id == "town.05":
					game.act("town.02", "pair")
				var response := game.act(x.id, verb)
				counts[verb] += 1
				_check(game.error.is_empty() and not response.is_empty(), x.id + " " + verb + " " + game.error)
				if x.group == "2.2":
					game.act(x.id, verb)
					_check(game.s.bag.count(x.name) == 1 and not game.error.is_empty(), "однократный подбор " + x.id)
			for item in x.use:
				game.restore(seed)
				game.s.bag.erase(item)
				game.act(x.id, "use", item)
				_check(not game.error.is_empty(), "нет в сумке " + item)
				game.restore(seed)
				game.act(x.id, "use", item)
				counts.use += 1
				_check(game.error.is_empty() and game.did(x.id), x.id + " / " + item + " / " + game.error)
	_check(counts.values() == [44, 79, 61, 12, 10], "матрица взаимодействий " + str(counts))
	return true


func _returns() -> bool:
	if not _play("ferry p3 shore vh port sea camp t2 1#16 gates siege zoom-04 p3 p4 siege town iout"):
		return false
	_check(not game.blocked("secret").is_empty(), "городская плита закрыта")
	game.act("iout.02", "pry")
	game.move("secret")
	game.move("vh")
	_check(game.destinations() == {"indigo": "camp"}, "до посещения Синего хаба через тайник не попасть на Синий")
	game.move("secret")
	game.move("iout")
	game.move("hub")
	_check(game.blue() == 0 and not game.destinations().has("exit"), "можно пропустить оба Синих")
	game.fast_travel("indigo")
	_check(game._point("camp.01").group=="2.1" and not game._point("camp.02").has("do"), "лагерь после передачи письма")
	game.act("camp.03", "take")
	game.fast_travel("blue")
	_check(game.s.room == "hub" and game.blue() == 1, "поздний подбор первого Синего")
	game.move("road")
	game.move("line")
	game.move("battle")
	game.fast_travel("violet")
	_check(game.s.room == "battle" and not game.error.is_empty(), "нельзя телепортироваться из боя")
	game.withdraw_trial("battle")
	game.act("line.05", "pry")
	_check(game.blocked("battle").is_empty() and not game.blocked("race").is_empty(), "отступление к старту")
	game.act("line.05", "do")
	_check(game.destinations().is_empty() and not game.blocked("road").is_empty(), "после запуска остаётся трасса")
	game.move("race")
	game.act("race.01", "wave")
	game.restore(game.s)
	_check(not game.did("lastLight") and not game.blocked("after").is_empty(), "отступление не заменяет победу")
	game.withdraw_trial("race")
	game.restore(game.s)
	_check(game.s.room == "line" and not game.did("race_start") and not game.s.results.has("line"), "старт сброшен")
	_check(game.blocked("road").is_empty() and game.blocked("battle").is_empty(), "снова доступна оборона")
	game.act("line.05", "do")
	game.move("race")
	game.complete_trial("race", 54.25)
	game.complete_trial("race", 57.5)
	_check(game.s.results.get("line") == "23" and game.s.race_time == 54.25, "финиш единожды")
	game.move("after")
	game.move("recogn")
	game.move("fight")
	game.restore(game.s)
	_check(game.s.room == "fight" and not game.blocked("return").is_empty(), "до вмешательства Крона")
	game.withdraw_trial("fight")
	_check(game.s.room == "recogn" and not game.did("rescue"), "возврат к Рыцарю без спасения")
	game.move("fight")
	game.complete_trial("fight")
	game.move("return")
	game.move("exit")
	_check(game.s.room == "exit", "финал после отступления")
	# Дополнительную морскую историю можно начать после финала. Пока корабль
	# не пришёл к причалу, путь назад по карте тоже недоступен.
	game.fast_travel("blue")
	_check(game.absent("hub.01"), "Крон покинул картографа")
	game.fast_travel("violet")
	_check(game.absent("vh.01") and game.absent("vh.03"), "нет двойников за столом")
	game.act("vh.03","do")
	_check(not game.error.is_empty() and not game.did("vh.03"), "нельзя задним числом договориться с Варном")
	game.act("vh.04","take")
	_check(game.has("Вставка Крона"), "вставка остаётся на верстаке")
	game.move("port")
	game.move("song")
	game.choose("13")
	game.fast_travel("exit")
	_check(game.s.room == "song" and game.destinations().is_empty(), "отплытие после финала")
	_check(not game.blocked("sea").is_empty() and "13" not in game.s.witnessed, "поздняя Песня без повтора арены")
	game.move("vout")
	game.fast_travel("exit")
	_check(game.s.room == "exit" and "13" in game.s.witnessed and game.s.cleared.count("sea") == 1, "возврат после поздней морской истории")
	return true


func _late_stories() -> bool:
	# Выйти без кормчих, оглянуться с высадки на порт и вернуться до лагеря.
	if not _play("ferry p3 shore vh port sea"):
		return false
	var quay := game.s.duplicate(true)
	for number in ["11", "12", "13"]:
		game.restore(quay)
		if not _resume("port " + DEPARTURES[number]):
			return false
		_check(game.s.results.song == number and number not in game.s.witnessed, "поздно у причала " + number)
		if not _resume("vout port vout camp"):
			return false
		_check(game.s.cleared == ["sea"] and game.s.witnessed.count(number) == 1, "второй рейс " + number)

	# Из одного финала без побочных историй доигрываем три набора из шести.
	if not _play(ROUTES[3]):
		return false
	var ending := game.s.duplicate(true)
	var branches := [
		["stores lev treasure zoom-03 p4 p5 w6 t1 treasure lev 1#07 stores port",
		 "a1 zoom-05 t1 t2 3#17 court",
		 "3#24 river district war a1 district traces zoom-08 t1 traces district war a2 a3 3#28 district cat a1 t3 vault zoom-09 1:Мерка t2 t3 p4 4:Отвес_без_шнура 5:Каменный_клин vault 1#31 cat"],
		["stores lev a1 t6 stores zoom-02 3:Гирька_с_ладьёй stores lev a2 stores l1 1#08 port",
		 "a2 zoom-05 t1 t2 3#18 court",
		 "3#25 river district traces zoom-08 t1 traces district war a2 a3 3#29 district cat a1 t3 vault 1:Мерка 1#32 cat"],
		["stores lev a5 stores 5#09 port",
		 "4#19",
		 "3#26 river district war p2 2#30 traces district cat vault p2 2#33 cat"],
	]
	for index in branches.size():
		game.restore(ending)
		var expected: Array = EXPECTED[3].duplicate()
		for i in [1, 2, 4, 5, 6, 7]:
			expected.append(EXPECTED[index][i])
		var path := "~violet port %s %s vout ~indigo gates siege town court %s iout ~blue district river sluice %s ~exit"
		var branch: Array = branches[index]
		if not _resume(path % [branch[0], DEPARTURES[EXPECTED[index][2]], branch[1], branch[2]]):
			return false
		_check(game.s.room == "exit" and game.s.results.values() == expected, "отложенные истории " + str(index))
		_check(game.s.witnessed == expected and game.s.cleared.count("sea") == 1, "последствия после финала " + str(index))
	return true
