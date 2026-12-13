extends "res://scripts/chapter/TrialBoard.gd"

const DECK := [Vector2(405, 224), Vector2(676, 490), Vector2(936, 262)]
const PASSAGES := [378.0, 605.0, 841.0]
const GATES := [Vector2(344, 252), Vector2(586, 476), Vector2(848, 264)]
const LIFTS := [Vector2(910, 520), Vector2(312, 352), Vector2(945, 179)]
const RUINS := [Vector2(318, 232), Vector2(580, 204), Vector2(876, 246), Vector2(454, 453), Vector2(805, 497)]
const BRANDS := ["II", "III", "I", "I", "II"]
const LAP := [Vector2(248, 335), Vector2(386, 192), Vector2(675, 189), Vector2(935, 288),
	Vector2(943, 430), Vector2(760, 526), Vector2(525, 526), Vector2(281, 501)]
const CHANNEL := [428.0, 726.0, 510.0, 323.0, 619.0, 862.0, 585.0]
const FINISH := Vector2(981, 373)
const TIME_LIMIT := 28.0
const WATERLINE := 480.0
const FIRING_INTERVAL := 4
const TIDE := 4.0

var progress := 0.0
var locked_until := -1.0
var released := false
var hits := {}
var reveal := {}
var visited: Array[int] = []
var last_fire := -1
var misses := 0
var sway := 0.0


func setup() -> void:
	origin = Vector2(249, 367)
	match room:
		"treasure":
			origin = Vector2(265, 426)
			hud.instruction = "Идите по стрелке. Удержитесь в каждом кольце один такт. При вдохе вас сносит влево."
		"sea":
			origin = Vector2(584, WATERLINE)
			player.set_movement_bounds(Rect2(264, WATERLINE, 743, 0))
			hud.instruction = "Ведите судно между буями. Следите за сносом по пене. Третье столкновение сорвёт высадку."
			if "reflector" in flags:
				hud.hint("Блик отражателя отмечает широкий проход")
		"siege":
			hud.instruction = "Пройдите в просвет между щитами. Упритесь Ковырялкой в край щита (E), чтобы задержать его."
		"sluice":
			player.set_movement_bounds(Rect2(190, 140, 836, 429))
			origin = Vector2(210, 365)
			hud.instruction = "У каждого маяка сведите пару Синих или нажмите E вплотную. Пройдите через открывшийся затвор."
			if "seal" in flags:
				hud.hint("Уплотнение на месте. Напор ослаб.")
		"traces":
			origin = Vector2(580, 346)
			hud.instruction = "Подсветите доски залпом. Встаньте на две доски с клеймом II. Повторный залп вновь проявит знаки."
		"vault":
			origin = Vector2(267, 520)
			hud.instruction = "Держитесь настила и обходите осыпь. У лестницы нажмите E, чтобы подняться к следующему пролёту."
		"race":
			origin = LAP.back()
			hud.instruction = "Пройдите все маяки по порядку. У маяков 3 и 6 дайте залп или нажмите E рядом. Вернитесь на старт."
	_describe()


func _describe() -> void:
	match room:
		"treasure":
			hud.objective = "Швартовы   %d / 3     ·     %s" % [index, "Вдох!" if _inhaling() else "Передышка"]
		"sea":
			hud.objective = "Гряды   %d / 7      ·      Столкновения   %d / 3" % [index, misses]
		"siege":
			hud.objective = "Между щитами   %d / 3" % index if index < 3 else "К площадке за галереей"
		"sluice":
			hud.objective = "Затворы   %d / 3" % index if index < 3 else "Перейдите к пульту"
		"traces":
			hud.objective = "Два клейма II   ·   Найдено   %d / 2" % index
		"vault":
			hud.objective = "Ярус   %d / 3   ·   %s" % [mini(3, index + 1), "К лестнице" if index < 2 else "К пяте ребра"]
		"race":
			hud.objective = "Маяки   %d / 8     ·     Осталось %.1f с" % [index, maxf(0, TIME_LIMIT - beat * GameplayMetronome.T)]


func _is_signal() -> bool:
	return index == 2 or index == 5


func pry(contact: Vector2) -> void:
	match room:
		"siege":
			if index < 3 and absf(contact.x - PASSAGES[index]) <= 76:
				sway = _gap(index)
				locked_until = beat + 2.8
				hud.hint("Щит остановлен. Пройдите в просвет.")
		"sluice":
			if index < 3 and contact.distance_to(GATES[index]) < 68:
				_open_gate()
		"vault":
			if index < 2 and contact.distance_to(LIFTS[index]) < 63:
				var landing := Vector2(LIFTS[index].x, LIFTS[index+1].y)
				player.position = landing
				origin = landing
				index += 1
				success(landing, "Поднялись на следующий ярус")
		"race":
			if _is_signal() and contact.distance_to(LAP[index]) <= 65:
				released = true
				hud.hint("Маяк зажёгся", LIT)


func update_board(delta: float) -> void:
	match room:
		"treasure": _deck(delta)
		"sea": _sea(delta)
		"siege": _walls()
		"sluice": _sluice(delta)
		"traces": _traces()
		"vault": _vault()
		"race": _race()
	_describe()


func _inhaling() -> bool:
	return fposmod(beat, TIDE) >= 2.6


func _deck(delta: float) -> void:
	if index >= DECK.size():
		return
	var p: Vector2 = DECK[index]
	if player.position.distance_to(p) < 52:
		progress += delta / GameplayMetronome.T
		if progress >= 1:
			progress = 0
			origin = p
			index += 1
			success(p)
			if index == DECK.size():
				game.finish()
	else:
		progress = maxf(0, progress - 2*delta)
		if _inhaling() and not field.protected_at(player.position):
			player.position.x = maxf(244, player.position.x - GameplayMetronome.speed(2.15)*delta)


func _channel_width() -> float:
	return 94.0 if "reflector" in flags else 72.0


func _foam_y(i: int) -> float:
	return WATERLINE + (beat - (5.0 + i * TIDE)) * 108.0


func _current() -> float:
	return 64.0 * sin(beat * 1.18)


func _sea(delta: float) -> void:
	player.position.x = clampf(player.position.x + delta * _current(), 264, 1007)
	if index >= CHANNEL.size() or _foam_y(index) < WATERLINE:
		return
	if absf(player.position.x - CHANNEL[index]) <= _channel_width():
		success(player.position)
	else:
		misses += 1
		player.take_hit(10)
		hud.hint("Судно задело гряду!", RED)
	index += 1
	if misses >= 3:
		game.fail("Судно село на мель")
	elif index >= CHANNEL.size():
		game.finish()


func _gap(i: int) -> float:
	if i == index and beat < locked_until:
		return sway
	return 356.0 + 131.0 * sin(beat * 1.22 + 2.4 * i)


func _walls() -> void:
	if index == PASSAGES.size():
		if player.position.distance_to(FINISH) < 50:
			game.finish()
		return
	var x := float(PASSAGES[index])
	var gap := _gap(index)
	if absf(player.position.y - gap) > 58:
		player.position.x = minf(player.position.x, x - 34)
	elif player.position.x > x + 24:
		success(player.position)
		index += 1
		locked_until = -1
		# В пройденном пролёте щиты сходятся за спиной.
		player.set_movement_bounds(Rect2(x+25, 150, 1000-x, 410))


func _open_gate() -> void:
	if released:
		return
	released = true
	success(GATES[index], "Затвор открыт. Идите направо.")


func _sluice(delta: float) -> void:
	var turn := floori(beat / FIRING_INTERVAL)
	if turn > last_fire:
		last_fire = turn
		field.fire_external(6, Vector2(435 + 270 * (turn % 3), 365), &"sluice-red", 0, &"enemy")
	if index >= GATES.size():
		if player.position.distance_to(FINISH) < 52:
			game.finish()
		return
	var point: Vector2 = GATES[index]
	var x := point.x + 65
	if not released and field.impact(point, 19, hits, true) > 0:
		_open_gate()
	if not released:
		player.position.x = minf(player.position.x, x - 26)
		if "seal" not in flags and absf(player.position.y - point.y) > 48:
			player.position.x = maxf(190, player.position.x - 56 * delta)
	elif player.position.x > x + 13:
		index += 1
		released = false
		hits.clear()


func _traces() -> void:
	for i in RUINS.size():
		if i in visited:
			continue
		var point: Vector2 = RUINS[i]
		if not hits.has(i):
			hits[i] = {}
		if field.impact(point, 20, hits[i]) > 0:
			reveal[i] = beat + 8
			flash(point, ICE)
		if beat > float(reveal.get(i, -1)) or point.distance_to(player.position) > 42:
			continue
		if BRANDS[i] != "II":
			hud.hint("Другая зарубка. Ищите две черты.")
			continue
		visited.append(i)
		success(point, "Первое клеймо запомнили")
		index += 1
		if index == 2:
			game.finish()


func _rock(i: int) -> Vector2:
	return Vector2(600 + 202 * sin(beat * 0.96 + i * 2.1), LIFTS[i].y + 44 * cos(beat * 1.7 + i))


func _vault() -> void:
	var point: Vector2 = LIFTS[index]
	if absf(player.position.y - point.y) > 61:
		player.position = origin
		player.take_hit(5)
		hud.hint("Сорвались. Возвращайтесь по светлому настилу.", RED)
	if player.position.distance_to(_rock(index)) < 30:
		damage(5)
	if index == 2 and player.position.distance_to(point) < 46:
		game.finish()


func _race() -> void:
	if beat * GameplayMetronome.T >= TIME_LIMIT:
		game.fail("Время круга истекло")
		return
	if index >= LAP.size():
		return
	var point: Vector2 = LAP[index]
	if _is_signal() and not released and field.impact(point, 20, hits) > 0:
		released = true
		flash(point)
	if point.distance_to(player.position) > 50:
		return
	if _is_signal() and not released:
		hud.hint("Лопасть опущена. Нажмите E или дайте залп.")
		return
	success(point)
	index += 1
	released = false
	hits.clear()
	if index == LAP.size():
		game.finish()


func _draw() -> void:
	match room:
		"treasure":
			if _inhaling():
				for i in 12:
					var a := Vector2(1000 - fposmod(i * 217 + beat * 188, 800), 160 + i * 34)
					draw_line(a, a + Vector2(87, 0), Color("b8edffc2"), 3, true)
			for i in DECK.size():
				var point: Vector2 = DECK[i]
				if i == index:
					route(origin, point)
					draw_arc(point, 45, -PI/2, -PI/2+TAU*progress, 64, LIT, 8, true)
				ring(point, 52, LIT if i < index else GOLD, i == index)
				tag(point + Vector2(0, -58), "Груз" if i == 2 else "Швартов %d" % (i+1))
		"sea": _draw_sea()
		"siege":
			for i in PASSAGES.size():
				var gap := _gap(i)
				var x: float = PASSAGES[i]
				if i < index:
					_bar(x, 112, 607, LIT)
					continue
				_bar(x, 112, gap - 72, RED)
				_bar(x, gap + 72, 607, RED)
				if i == index:
					route(Vector2(x - 64, gap), Vector2(x + 62, gap))
			_draw_finish("Галерея")
		"sluice":
			for i in GATES.size():
				var point: Vector2 = GATES[i]
				var open := i < index or (i == index and released)
				if not open:
					_bar(point.x + 65, 110, 611, ICE)
				ring(point, 38, LIT if open else ICE, i == index)
				sprite(BEACON, point, 64)
				if i == index:
					if released:
						route(point, point + Vector2(125, 0))
					else:
						tag(point - Vector2(0, 45), "С + С  /  E")
			sprite(EMITTER, Vector2(435 + 270 * (last_fire % 3), 365), 68)
			_draw_finish("Пульт")
		"traces":
			for i in RUINS.size():
				var point: Vector2 = RUINS[i]
				var found := i in visited
				var lit := found or float(reveal.get(i, -1)) > beat
				ring(point, 39, LIT if found else (ICE if lit else GOLD), not found)
				for row in 3:
					var plank := Rect2(point + Vector2(-30, -24 + 16 * row), Vector2(60, 14))
					draw_rect(plank, Color("795439"))
					draw_rect(plank, Color("ddbd85"), false, 1)
				tag(point + Vector2(0, 6), BRANDS[i] if lit else "?", WHITE if lit else GOLD, 21)
		"vault":
			for i in LIFTS.size():
				var point: Vector2 = LIFTS[i]
				var strip := Rect2(205, point.y - 61, 831, 122)
				draw_rect(strip, Color("f6dc9938") if i == index else Color("11192977"))
				draw_rect(strip, GOLD if i == index else Color("675344"), false, 3)
				var stone := _rock(i)
				ring(stone, 23, RED, false)
				draw_circle(stone, 17, Color("69594c"))
				draw_circle(stone - Vector2(4, 4), 13, Color("b69a73"))
				if i < 2:
					for side in [-16, 16]:
						draw_line(point + Vector2(side, -111), point + Vector2(side, -56), INK, 5)
					for j in 5:
						draw_line(point + Vector2(-16, -58-j*12), point + Vector2(16, -58-j*12), GOLD, 4)
				if i == index:
					route(origin, point)
					ring(point, 42)
					tag(point + Vector2(0, 5), "Лестница · E" if i < 2 else "Пята ребра")
		"race":
			for i in LAP.size():
				var point: Vector2 = LAP[i]
				if i == index or "track" in flags:
					route(LAP[posmod(i-1, LAP.size())], point, GOLD if i == index else Color("e4dbac7a"))
				var active := i == index
				var lit := i < index or (active and released)
				ring(point, 38, LIT if lit else (GOLD if active else ICE), active)
				sprite(BEACON, point, 61)
				var text := "Финиш" if i == 7 else str(i+1)
				if active and _is_signal() and not released:
					text += "  ·  E / волна"
				tag(point - Vector2(0, 44), text, GOLD if active else WHITE)
	super._draw()


func _draw_finish(label: String) -> void:
	ring(FINISH, 44, LIT if index == 3 else ICE, index == 3)
	tag(FINISH + Vector2(0, 5), label)


func _bar(x: float, top: float, bottom: float, tint: Color) -> void:
	var bar := Rect2(x - 16, top, 32, bottom - top)
	draw_rect(bar, Color("35313a"))
	draw_rect(bar.grow(-3), Color(tint, 0.36))
	draw_rect(bar, INK, false, 2)
	draw_rect(bar.grow(-3), tint, false, 2)
	for y in range(int(top) + 10, int(bottom) - 5, 28):
		draw_circle(Vector2(x, y), 4, GOLD)


func _draw_sea() -> void:
	for i in range(52):
		var y := 84 + fposmod(i * 97 + beat * 108, 568)
		var x := 120 + fposmod(i * 277 - 54 * cos(beat * 1.18), 875)
		draw_line(Vector2(x, y), Vector2(x + _current()*0.43, y + 34), Color("d3f8ff6a"), 2, true)
	for i in CHANNEL.size():
		var y := _foam_y(i)
		if y < 62 or y > 675:
			continue
		for side in [-1, 1]:
			var edge: float = CHANNEL[i] + _channel_width() * side
			for j in 32:
				var px: float = edge + side * (24 + 29*j)
				if px > 1050 or px < 114:
					break
				var p := Vector2(px, y + 5*sin(j * 3 + beat))
				draw_circle(p, 20, Color("c6eff5ac"))
				draw_circle(p, 14, Color("394558"))
				draw_arc(p, 9, PI, TAU, 15, ICE, 3, true)
			sprite(BEACON, Vector2(edge, y), 52)
		ring(Vector2(CHANNEL[i], y), 24, GOLD, true)
		if "reflector" in flags:
			draw_dashed_line(Vector2(CHANNEL[i], y), Vector2(CHANNEL[i], WATERLINE), Color("ffe6a786"), 4)
	var p := player.position
	for side in [-1, 1]:
		draw_line(p, p + Vector2(side*44, 104), Color("dcf5fcc5"), 4, true)
	var hull := PackedVector2Array([p + Vector2(0,-53), p + Vector2(23,-22), p + Vector2(18,34),
		p + Vector2(-18,34), p + Vector2(-23,-22), p + Vector2(0,-53)])
	draw_colored_polygon(hull, Color("704328"))
	draw_polyline(hull, Color("fee4aa"), 3, true)
	draw_line(p + Vector2(-32,-13), p + Vector2(32,-13), INK, 4)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-30,-12), p + Vector2(30,-12), p + Vector2(20,14), p + Vector2(-20,14)]), Color("cba2e5"))
	draw_line(p + Vector2(0,-14), p + Vector2(0,25), INK, 4)
