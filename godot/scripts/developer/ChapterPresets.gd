extends RefCounted
## Проигрывает маршрут на отдельной модели, без дерева сцен, профиля и записи на диск.
## Сохраняет вход до первого разговора и до запуска испытания в выбранной комнате.

const Model := preload("res://scripts/chapter/ChapterState.gd")
const Flow := preload("res://scripts/chapter/ChapterSpeechFlow.gd")
const Paths := preload("res://scripts/developer/ChapterRoutes.gd")

# Смешанный путь с верстаком, двумя Синими и парой вставок, без сбора всех наград.
const TYPICAL := (
	"ferry z2 shore vh a1 a3 t4 zoom-01 t1 t2 w5 3:Шплинт_из_мягкой_меди vh " +
	"port stores lev a1 t6 stores zoom-02 t1 3:Гирька_с_ладьёй stores lev a2 stores l1 1#08 " +
	"port a3 song a1 a7 3#11 sea camp t2 t3 gates 1#15 siege zoom-04 p3 p4 siege a2 zoom-04 t6 siege " +
	"town court 4#19 iout hub a2 t3 district river sluice 3#25 river district war p2 2#30 " +
	"traces district cat a1 t3 vault 1:Мерка 1#32 cat road line battle a1 1#22 after recogn fight return exit"
)

# Первая комната ветки — реальная развилка маршрута. У отдельных крупных планов
# перед входом оставляем в сумке нужную деталь, даже если на этом пути её пропустили.
const DETOURS := {
	"zoom-01": "vh a1 t4 zoom-01",
	"zoom-02": "port stores lev a1 t6 stores zoom-02",
	"treasure": "port stores lev treasure",
	"zoom-03": "port stores lev treasure zoom-03",
	"secret": "iout p2 secret",
	"zoom-05": "town court a1 zoom-05",
	"zoom-06": "hub a2 t3 district l1 hub zoom-06",
	"zoom-07": "river a1 t5 sluice zoom-07",
	"zoom-09": "cat a1 t3 vault zoom-09",
	"varn": "hub a2 t3 varn",
	"zoom-10": "hub a2 t3 varn zoom-10",
	"race": "line p5 a5 race",
	"battle": "line battle",
}
const SHORT_DETOURS := {
	"stores": "port stores",
	"lev": "port stores lev a5 stores 5#09",
	"song": "port song 2#13",
	"court": "town court 4#19",
	"district": "hub district",
	"river": "hub district river sluice 3#25",
	"zoom-07": "hub district river a1 t5 sluice zoom-07",
	"zoom-08": "hub district war a1 t4 district traces zoom-08",
	"zoom-09": "hub district cat a1 t3 vault zoom-09",
	"war": "hub district war p2 2#30",
	"cat": "hub district cat vault p2 2#33",
	"traces": "hub district traces",
	"vault": "hub district cat vault",
	"sluice": "hub district river sluice",
}

# Для локальных решений нужна последовательность действий на месте. Для девяти
# историй берём решение из самого маршрута, даже когда его принимают в другой комнате.
const LOCAL := {
	"vh": "a1 a3 t4 5:Вставка_Крона",
	"secret": "z1 t2",
	"town": "p1",
	"iout": "p2",
	"hub": "a2 t3",
	"district": "p1 t5",
	"zoom-01": "t1 t2 w5 3:Шплинт_из_мягкой_меди",
	"zoom-02": "t1 t2 3:Гирька_с_ладьёй",
	"zoom-03": "t2 t3 4:Свободный_конец_стропа 5:Костяная_чека w6 t1",
	"zoom-04": "t1 t2 3:Железный_палец 4:Петля_от_щита siege a2 zoom-04 t6",
	"zoom-05": "t1 t2 3:Печать",
	"zoom-06": "t1 t2 t3 4:Латунный_язычок p4",
	"zoom-07": "t1 t2 3:Пучок_льна",
	"zoom-08": "t1 t3 a4 4:Восковая_лепёшка t2",
	"zoom-09": "1:Мерка t2 t3 p4 4:Отвес_без_шнура 5:Каменный_клин",
	"zoom-10": "t1 t2 3:Скоба_люка p4 5:Треснувший_отражатель",
}
const STORIES := ["ferry","lev","song","camp","court","river","war","cat","line"]

var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json"))


static func supports_after(room_id: String, variant: int = 0) -> bool:
	return variant >= 0 and variant <= Paths.ROUTES.size() and (
		room_id in Model.APPROACHES or room_id in STORIES or room_id in LOCAL)


func _route(room_id: String, variant: int) -> PackedStringArray:
	var route: String = TYPICAL if variant == 0 else Paths.ROUTES[variant-1]
	var steps := route.split(" ", false)
	# Дополнительный выезд требуется лишь вне основного маршрута. Например,
	# до собора сохраняются все решения у реки и клейм, включая обратные визиты.
	if room_id == "zoom-08" and variant != 4:
		var before := steps.find("traces")
		var via := "war a1 t4 district"
		if steps[before-1] == "2#30":
			# На Другом пути со двора семей идут прямо под мостки.
			before = steps.find("war") + 1
			via = "a1 t4 p2 2#30"
		steps = steps.slice(0, before) + (via + " traces zoom-08").split(" ")
	if room_id == "zoom-10" and "varn" in steps:
		return steps.slice(0, steps.find("varn")+1) + PackedStringArray(["zoom-10"])
	if room_id in steps: return steps
	var side: String = DETOURS.get(room_id, "")
	if variant == 4: side = SHORT_DETOURS.get(room_id, side)
	# Нишу открывает пара Ф+С. До отправления берём прибор у флага.
	if room_id == "secret" and steps[steps.find("camp")+2] != "t3":
		steps.insert(steps.find("camp")+2, "t3")
	if side.is_empty():
		return steps
	var branch := side.split(" ", false)
	var at := steps.find(branch[0])
	if at < 0: return PackedStringArray()
	steps = steps.slice(0, at)
	steps.append_array(branch)
	return steps


func snapshot(room_id: String, variant: int = 0, after: bool = false) -> Dictionary:
	if not _data.rooms.has(room_id) or variant < 0 or variant > Paths.ROUTES.size(): return {}
	if after and not supports_after(room_id, variant): return {}
	var model := Model.new(_data)
	model.inherit_blueprint([])
	var speech := Flow.new(_data, model)
	var steps := _route(room_id, variant)
	if room_id == "bank": return model.s
	for step in steps:
		if not _step(model, speech, step): return {}
		if model.s.room == room_id and not after:
			return _equipped(model)
		if model.room().kind == "arena" and model.s.room not in model.s.cleared:
			# Вход на арену уже отдан выше. Победа нужна для пути дальше
			# или для явной команды осмотреть площадку после испытания.
			_mark(speech, speech.opening(model.s.room))
			var trial: String = model.s.room
			model.complete_trial(trial, 72.5)
			if not model.error.is_empty(): return {}
			if (after and trial == room_id) or (not after and model.s.room == room_id):
				return _equipped(model)
		if after and model.s.results.has(room_id):
			# Рахн ведёт на дальний берег сам. Оба исхода рубежа ведут на after.
			if room_id == "line":
				model.move("after")
			elif room_id != "ferry" and model.s.room != room_id:
				model.move(room_id)
			return _equipped(model) if model.error.is_empty() else {}
		if _data.rooms.has(step) or step == "1#05":
			_mark(speech, speech.opening(model.s.room))
		if after and model.s.room == room_id and room_id in LOCAL:
			for action in LOCAL[room_id].split(" ", false):
				if not _step(model, speech, action): return {}
			return _equipped(model)
	push_error("Не удалось подготовить вход %s, маршрут %d" % [room_id, variant])
	return {}


func _step(model: Model, speech: Flow, token: String) -> bool:
	if _data.rooms.has(token):
		model.move(token)
	else:
		var direct := token[0].is_valid_int()
		var index := int(token[0] if direct else token[1]) - 1
		if index < 0 or index >= model.room().items.size(): return false
		var point: String = model.room().items[index].id
		var item := token.substr(2).replace("_", " ") if token[1] == ":" else ""
		var verb: String = "use" if direct else Paths.VERBS[token[0]]
		var count: int = model.s.results.size()
		if token[1] == "#":
			model.choose(token.substr(2))
		else:
			if verb in ["pair", "wave"]: model.begin_volley()
			model.act(point, verb, item)
			if verb in ["pair", "wave"] and model.error.is_empty():
				if not model.s.has("lit_points"): model.s.lit_points = []
				if point not in model.s.lit_points: model.s.lit_points.append(point)
		if model.error.is_empty():
			var number: String = model.s.results.values().back() if model.s.results.size() > count else ""
			_mark(speech, speech.contact(point, number, verb, item))
	if not model.error.is_empty():
		push_error("%s / %s / %s" % [model.s.room, token, model.error])
		return false
	return true


func _mark(speech: Flow, parts: Array) -> void:
	for part in parts:
		if part.has("mark"): speech.mark(part.mark)


func _equipped(model: Model) -> Dictionary:
	# Ставим только уже полученные усилители. Награда текущего испытания
	# останется на площадке до подбора. Чертёж проверяет совместимость.
	var mods := []
	for item in Model.Equipment.INSERTS:
		mods.append(item if model.has(item) else "")
	model.gear.apply(model.gear.vertices(), mods)
	return model.s
