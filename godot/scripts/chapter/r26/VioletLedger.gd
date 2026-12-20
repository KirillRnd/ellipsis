extends RefCounted
## КП-13 и КП-14 используют один разворот. Печати берём прямо с него.
## Все величины серебра здесь в тысячах мер, в сундуке сто мер.

const Type := preload("res://scripts/ui/UiTypography.gd")
const INK := Color("402620")
const FADED := Color("835239")
const NOTE := Color("442958")
const BLUE := Color("194653")
const SHIP := "boat"
const SHELL := "shell"
const HOUSE := {SHIP: "Ладья", SHELL: "Раковина"}
const SEALS := {SHIP: Vector3(1204, 201, 68), SHELL: Vector3(1232, 344, 47)}
const HOLD := {
	"16": ["II", 400, 40],
	"17": ["III", 200, 20, SHELL],
	"18": ["III", 300, 30, SHIP],
	"19": ["III", 600, 60, SHELL],
	"20": ["III", 900, 90, SHIP],
	"21": ["IV", 500, 50],
}
const LOTS := ["17", "18", "19", "20"]
const TAG := "18"
const TAG_RECT := Rect2(205, 190, 362, 122)
const RECEIPT := Rect2(675, 420, 376, 187)
const SUMS := [50, 80, 90, 110, 120, 150]


func _ink(c, words: String, x: float, y: float, size := 24, color := INK, italic := false, width := 0.0) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT
	c.draw_string(Type.face(400, italic), Vector2(x, y), words, align, width if width > 0 else -1, size, color)


func _seal_shape(center: Vector2, radius: float) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for i in 36:
		polygon.append(center + Vector2.from_angle(i * TAU / 36) * radius)
	return polygon


func _seal(c, key: String, pos: Vector2, radius: float) -> void:
	var region: Vector3 = SEALS[key]
	var uv := _seal_shape(Vector2(region.x, region.y), region.z)
	for i in uv.size():
		uv[i] /= Vector2(1280, 720)
	c.draw_circle(pos + Vector2(2, 3), radius + 1, Color("35191866"))
	c.draw_polygon(_seal_shape(pos, radius), PackedColorArray([Color.WHITE]), uv, c.base)


func _rect(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func _tag(r: Rect2) -> PackedVector2Array:
	var x := r.position.x
	var y := r.position.y
	var h := r.size.y
	return PackedVector2Array([Vector2(x, y + 34), Vector2(x + 38, y), Vector2(r.end.x, y),
		r.end, Vector2(x + 38, r.end.y), Vector2(x, r.end.y - 34)])


func _zones(c) -> Dictionary:
	var zones := {}
	if c.rm.id == "z13":
		zones["o041"] = _tag(TAG_RECT)
		for i in HOLD.size():
			zones["o042." + HOLD.keys()[i]] = _rect(Rect2(666, 181 + 64 * i, 389, 49))
	else:
		var w = c.host.world
		if not c.host.step("L1/P8"):
			if _owners_match(w.recall("o046")):
				for key in HOUSE:
					for i in SUMS.size():
						var y := 208 if key == SHELL else 336
						zones["o046.%s.%d" % [key, SUMS[i]]] = _rect(Rect2(670 + i * 64, y, 62, 45))
			else:
				for key in SEALS:
					var p: Vector3 = SEALS[key]
					zones["o046." + key] = _seal_shape(Vector2(p.x, p.y), p.z)
				for i in LOTS.size():
					zones["o046." + LOTS[i]] = _rect(Rect2(180, 181 + 64 * i, 397, 52))
		elif not c.host.step("L1/P9") and not w.has_fact("result:L1"):
			if w.recall("o047").get("signed", false):
				zones["o048"] = _rect(RECEIPT)
			else:
				zones["o047"] = _rect(Rect2(681, 492, 360, 57))
	return zones


func hit(c, p: Vector2) -> String:
	var zones := _zones(c)
	for id in zones:
		if Geometry2D.is_point_in_polygon(p, zones[id]): return id
	return ""


func draw(c) -> void:
	if c.rm.id == "z13":
		_manifest(c)
	else:
		_book(c)
	var zones := _zones(c)
	for id in zones:
		c.focus.polygon(id, zones[id])


func _slip(c, polygon: PackedVector2Array) -> void:
	c.draw_colored_polygon(Transform2D(0.0, Vector2(3, 5)) * polygon, Color("3c221d4d"))
	# Неразлинованный срез той же бумаги на верхнем поле страницы.
	var uv := PackedVector2Array()
	for p in polygon:
		uv.append(Vector2(190 + p.x - polygon[0].x, 59 + (p.y - polygon[1].y) * .28) / Vector2(1280,720))
	c.draw_polygon(polygon, PackedColorArray([Color("ffede0")]), uv, c.base)
	var closed := polygon.duplicate()
	closed.append(closed[0])
	c.draw_polyline(closed, FADED, 1.5, true)


func _manifest(c) -> void:
	var state: Dictionary = c.host.world.recall("o042")
	var done: bool = c.host.step("L1/K11")
	var tagged: bool = state.get("tag", false) or done
	var checked: Array = LOTS if done else state.get("rows", [])
	_ink(c, "Бирки у коромысла", 167, 112, 31, INK, true, 430)
	_slip(c, _tag(Rect2(182, 149, 369, 122)))
	_seal(c, SHIP, Vector2(493, 185), 29)
	_slip(c, _tag(TAG_RECT))
	var hole := TAG_RECT.position + Vector2(29, 61)
	c.draw_circle(hole, 11, FADED)
	c.draw_circle(hole, 8, INK)
	for i in 2:
		var end := Vector2(134, 298 + i * 27)
		c.draw_line(hole, end, Color("59331c"), 6, true)
		c.draw_line(hole, end, Color("cda46b"), 3, true)
	_seal(c, SHIP, Vector2(499, 250), 46)
	_ink(c, "Ладья", 245, 240, 29, INK, true, 197)
	_ink(c, "№ " + TAG, 245, 287, 36, NOTE if tagged else INK, false, 197)
	if tagged: c.draw_line(Vector2(293, 296), Vector2(396, 292), NOTE, 3, true)
	if not tagged:
		_ink(c, "Казначейское судно", 188, 402, 25, FADED, true)
		_ink(c, "Копия весовщика", 188, 435, 24, FADED, true)
	else:
		_ink(c, "Ладья   ·   № " + TAG, 183, 401, 26, NOTE, true)
		if checked.is_empty():
			_ink(c, "В каком трюме?", 183, 465, 24, NOTE, true)
		else:
			_ink(c, "Трюм III", 183, 464, 27, NOTE, true)
			var numbers := PackedStringArray()
			for id in LOTS:
				if id in checked: numbers.append(id)
			_ink(c, "Партии    " + "   ·   ".join(numbers), 183, 499, 23, NOTE)
			if not done: _ink(c, "Что ещё погружено сюда?", 183, 562, 23, NOTE, true)
			else: _ink(c, "Сверить с обеими книгами", 183, 562, 23, NOTE, true)
	_ink(c, "Погрузочная ведомость", 656, 112, 31, INK, true, 408)
	var columns := [663, 730, 810, 943]
	for j in 4:
		_ink(c, ["№", "Трюм", "Сундуков", "Тыс. мер"][j], columns[j], 145, 21, FADED, false, [67, 80, 133, 111][j])
	for i in HOLD.size():
		var id: String = HOLD.keys()[i]
		var y := 209 + i * 64
		if id in checked:
			c.draw_rect(Rect2(668, y - 31, 383, 38), Color("82593622"))
			c.draw_polyline(PackedVector2Array([Vector2(661, y - 7), Vector2(667, y), Vector2(680, y - 21)]), NOTE, 3, true)
		var values: Array = [id] + HOLD[id]
		for j in 4:
			_ink(c, str(values[j]), columns[j], y, 24, NOTE if id in checked else INK, false, [67, 80, 133, 111][j])


func _owners_match(state: Dictionary) -> bool:
	return LOTS.all(func(id): return state.get(id, "") == HOLD[id][3])


func _total(house: String) -> int:
	var weight := 0
	for id in LOTS:
		if HOLD[id][3] == house: weight += HOLD[id][2]
	return weight


func _book(c) -> void:
	var w = c.host.world
	var state: Dictionary = w.recall("o046")
	var done: bool = c.host.step("L1/P8")
	var ready := done or _owners_match(state)
	var seal: String = state.get("seal", "") if not ready else ""
	if SEALS.has(seal):
		var p: Vector3 = SEALS[seal]
		c.draw_arc(Vector2(p.x, p.y), p.z + 4, 0, TAU, 56, Color("fff0a8"), 4, true)
	_ink(c, "Серебро   ·   трюм III", 170, 112, 31, INK, true, 423)
	_ink(c, "№", 185, 145, 21, FADED)
	_ink(c, "Тыс. мер", 258, 145, 21, FADED)
	_ink(c, "Владелец", 411, 145, 21, FADED)
	for i in LOTS.size():
		var id: String = LOTS[i]
		var y := 209 + 64 * i
		var owner: String = HOLD[id][3] if done else state.get(id, "")
		_ink(c, id, 185, y, 25)
		_ink(c, str(HOLD[id][2]), 264, y, 25, INK, false, 78)
		if HOUSE.has(owner):
			_seal(c, owner, Vector2(405, y - 8), 23)
			_ink(c, HOUSE[owner], 442, y, 24, NOTE, true)
		else:
			c.draw_dashed_line(Vector2(388, y + 3), Vector2(564, y + 3), FADED, 2, 9)
	_ink(c, "Всего   ·   200 тысяч мер", 179, 464, 24)
	if ready:
		_ink(c, "Партии сверены", 179, 529, 23, NOTE, true)
	elif seal != "":
		_ink(c, "Печать   ·   " + HOUSE[seal], 179, 528, 23, NOTE, true)
	else:
		_ink(c, "Печати домов", 179, 529, 23, NOTE, true)
	if not ready:
		_ink(c, "«Клейма домов» в Журнале", 179, 565, 22, NOTE, true)
	_ink(c, "Доли домов", 660, 112, 31, INK, true, 403)
	for house in [SHELL, SHIP]:
		var y := 177 if house == SHELL else 305
		var value: int = _total(house) if done else state.get("sum_" + house, 0)
		_ink(c, HOUSE[house], 676, y, 26)
		_ink(c, "%d" % value if value else "…", 851, y, 28, BLUE, true, 83)
		_ink(c, "тыс. мер", 947, y, 23)
		if ready and not done:
			for i in SUMS.size():
				var x := 670 + 64 * i
				_ink(c, str(SUMS[i]), x, y + 64, 23, NOTE, false, 62)
				if value == SUMS[i]:
					c.draw_line(Vector2(x + 6, y + 68), Vector2(x + 55, y + 68), BLUE, 2, true)
	if done:
		_ink(c, "В счёт долга Раковины", 676, 400, 25, FADED, true)
		_ink(c, "Одна восьмая доли", 683, 463, 24)
		_ink(c, "Кому", 683, 529, 23, FADED)
		if c.host.step("L1/P9"):
			_ink(c, "Разносчику", 810, 529, 26, BLUE, true)
			_ink(c, "Расписка выдана", 685, 594, 22, FADED, true)
		elif w.recall("o047").get("signed", false):
			_slip(c, _rect(RECEIPT))
			_ink(c, "Расписка", 685, 464, 29, INK, true, 354)
			_ink(c, "Разносчику", 700, 515, 25, NOTE, true)
			_ink(c, "1/8 доли Раковины", 700, 561, 23)
			_seal(c, SHELL, Vector2(990, 544), 44)
		else:
			c.draw_dashed_line(Vector2(774, 534), Vector2(1030, 534), NOTE, 2, 9)
	else:
		_ink(c, "Казначейское судно", 680, 464, 24, FADED, true)
		_ink(c, "Раковина и Ладья", 680, 497, 24, FADED, true)


func click(host, id: String) -> void:
	if host.world.has_fact("result:L1"):
		host.tell("Они уже сторговались.")
		return
	if host.world.screen == "z13":
		_match_tag(host, id)
	elif host.world.screen == "z14":
		_assign(host, id)


func _save(host, object: String, state: Dictionary, text: String) -> void:
	host.world.remember(object, state)
	host.snd.cue("book")
	host.tell(text)
	host.sync()


func _match_tag(host, id: String) -> void:
	if host.step("L1/K11"):
		host.tell("Третий трюм, четыре партии. У каждого дома свой счёт.")
		return
	var state: Dictionary = host.world.recall("o042")
	if id == "o041":
		state.tag = true
		_save(host, "o042", state, "Ладья. Восемнадцатая партия.")
		return
	var number := id.get_slice(".", 1)
	if number not in HOLD or not state.get("tag", false):
		host.tell("Номера есть, а чья какая партия? Посмотрю на бирках.")
		return
	if not host.step("L1/P1"):
		host.tell("Это точно то самое судно? Посмотрю ещё в книге Раковины.")
		return
	var rows: Array = state.get("rows", [])
	if rows.is_empty() and number != TAG:
		host.tell("У Ладьи на бирке другой номер.")
		return
	if number not in LOTS:
		host.tell("Это не из третьего трюма.")
		return
	if number not in rows: rows.append(number)
	state.rows = rows
	if rows.size() == LOTS.size():
		host.world.remember("o042", state)
		host.complete("L1/K11", "Все четыре в одном трюме. Теперь бы узнать по книгам, сколько у каждого.")
	else:
		_save(host, "o042", state, "Третий трюм. Посмотрим, что ещё туда погрузили.")


func _assign(host, id: String) -> void:
	if host.step("L1/P8"):
		if host.step("L1/P9"): return
		if id == "o047":
			_save(host, "o047", {"signed":true}, "Разносчику. И печать уже стоит.")
		elif id == "o048" and host.world.recall("o047").get("signed", false):
			host.complete("L1/P9", "Посмотрим, даст ли Ладья за эту бумажку зерно.")
		return
	if "L1/P8" not in host.world.available_events():
		host.tell("Я бы долю и сейчас купил. А они всё боятся, что Левиафан уплывёт.")
		return
	var state: Dictionary = host.world.recall("o046")
	var k := id.get_slice(".", 1)
	var number := id.get_slice(".", 2)
	if k in HOUSE and number == "":
		state.seal = k
		_save(host, "o046", state, "Печать Ладьи. Где тут её партии?" if HOUSE[k]=="Ладья" else "Печать Раковины. С каких сундуков начнём?")
	elif k in LOTS:
		if state.get("seal", "") not in HOUSE:
			host.tell("Чья это партия? Вместо имени тут ставят печать.")
			return
		state[k] = state.seal
		state.erase("sum_boat")
		state.erase("sum_shell")
		var text := "Оттиск есть. Печать пока у меня."
		if _owners_match(state):
			text = "А на какую сумму каждый из них теперь может выдать расписок?"
		elif LOTS.all(func(lot): return state.has(lot)):
			text = "Перепутал клейма. Я же записал, у кого какие номера."
		_save(host, "o046", state, text)
	elif k in HOUSE and _owners_match(state) and int(number) in SUMS:
		state["sum_" + k] = int(number)
		if state.get("sum_boat") == _total(SHIP) and state.get("sum_shell") == _total(SHELL):
			host.world.remember("o046", state)
			host.complete("L1/P8", "Восьмая часть его доли? Вот это я понимаю, плата за работу! На чьё имя выписать?")
		else:
			var both := state.has("sum_boat") and state.has("sum_shell")
			_save(host, "o046", state, "Мда. Придётся ещё раз сложить." if both else "Осталось вписать, сколько у второго.")
