extends "res://scripts/chapter/TrialBoard.gd"

const DECK := [Vector2(405, 224), Vector2(676, 490), Vector2(936, 262)]
const PASSAGES := [378.0, 605.0, 841.0]
const GATES := [Vector2(344, 252), Vector2(586, 476), Vector2(848, 264)]
const LIFTS := [Vector2(910, 520), Vector2(312, 352), Vector2(945, 179)]
const RUINS := [Vector2(318, 232), Vector2(580, 204), Vector2(876, 246), Vector2(454, 453), Vector2(805, 497)]
const BRANDS := ["II", "III", "I", "I", "II"]
const LAP := [Vector2(248, 335), Vector2(386, 192), Vector2(675, 189), Vector2(935, 288),
	Vector2(943, 430), Vector2(760, 526), Vector2(525, 526), Vector2(281, 501)]
const HATCH := preload("res://assets/arena/mechanisms/hatch.png")
const LADDER := preload("res://assets/arena/mechanisms/ladder.png")
const STONE := preload("res://assets/arena/mechanisms/stone.png")
const VANE := preload("res://assets/arena/mechanisms/vane.png")
const PLATE := preload("res://assets/arena/mechanisms/plate.png")
const WHEEL := preload("res://assets/arena/mechanisms/wheel.png")
const FIXTURES := preload("res://chapter/people/fixtures.png")
const FINISH := Vector2(981, 373)
const TIME_LIMIT := 28.0
const FIRING_INTERVAL := 4
const TIDE := 4.0

var progress := 0.0
var locked_until := -1.0
var released := false
var hits := {}
var window_hits := {}
var reveal := {}
var visited: Array[int] = []
var last_fire := -1
var sway := 0.0


func setup() -> void:
	origin = Vector2(249, 367)
	match room:
		"treasure":
			origin = Vector2(265, 426)
			hud.instruction = "Стойте в каждом кольце, пока оно не заполнится. Когда тянет влево, вбейте Ковырялку (%s)." % hud.bindings.crossbar
		"siege":
			hud.instruction = "Пройдите в просвет между щитами. Упритесь Ковырялкой в край щита (%s), чтобы задержать его." % hud.bindings.crossbar
		"sluice":
			player.set_movement_bounds(Rect2(190, 140, 836, 429))
			origin = Vector2(210, 365)
			hud.instruction = "У каждого маяка сведите пару Синих или нажмите %s вплотную. Пройдите через открывшийся затвор." % hud.bindings.crossbar
			if "seal" in flags:
				hud.hint("Уплотнение на месте. Напор ослаб.")
		"traces":
			origin = Vector2(580, 346)
			hud.instruction = "Поставьте прибор у досок (%s) и дайте залп (%s). Встаньте на обе доски со знаком II, пока он виден." % [hud.bindings.place_resonator, hud.bindings.resonator_volley]
		"vault":
			origin = Vector2(267, 520)
			hud.instruction = "Держитесь настила и обходите осыпь. У лестницы нажмите %s, чтобы подняться к следующему пролёту." % hud.bindings.crossbar
		"race":
			origin = LAP.back()
			hud.instruction = "Пройдите все маяки по порядку. У маяков 3 и 6 дайте залп или нажмите %s рядом. Вернитесь на старт." % hud.bindings.crossbar


func _describe() -> void:
	match room:
		"treasure":
			hud.objective = "К сундуку   %d / 3     ·     %s" % [index, "Вдох!" if _inhaling() else "Передышка"]
		"siege":
			hud.objective = "Пройдите между щитами   %d / 3" % index if index < 3 else "К площадке за галереей"
		"sluice":
			hud.objective = "Откройте затворы   %d / 3" % index if index < 3 else "Перейдите к пульту"
		"traces":
			hud.objective = "Два клейма II   ·   Найдено   %d / 2" % index
		"vault":
			hud.objective = "Ярус   %d / 3   ·   %s" % [mini(3, index + 1), "К лестнице" if index < 2 else "К пяте ребра"]
		"race":
			hud.objective = "Пройдите круг   %d / 8     ·     Осталось %.1f с" % [index, maxf(0, TIME_LIMIT - beat * GameplayMetronome.T)]


func _is_signal() -> bool:
	return index == 2 or index == 5


func pry(contact: Vector2) -> void:
	match room:
		"siege":
			if index < 3 and absf(contact.x - PASSAGES[index]) <= 76:
				sway = _gap(index)
				locked_until = beat + 2.8
				game.sound.emit("latch")
				hud.hint("Щит остановлен. Пройдите в просвет.")
		"sluice":
			if index < 3 and contact.distance_to(GATES[index]) < 68:
				_open_gate()
		"vault":
			if index < 2 and contact.distance_to(LIFTS[index]) < 63:
				var landing := Vector2(LIFTS[index].x, LIFTS[index+1].y)
				feedback.strike(index, .4)
				player.position = landing
				origin = landing
				index += 1
				success(landing, "Поднялись на следующий ярус", "wood")
		"race":
			if _is_signal() and contact.distance_to(LAP[index]) <= 65:
				_release_vane()


func update_board(delta: float) -> void:
	match room:
		"treasure": _deck(delta)
		"siege": _walls()
		"sluice": _sluice(delta)
		"traces": _traces()
		"vault": _vault()
		"race": _race()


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
			success(p, "", "wood")
			if index == DECK.size():
				game.finish()
	else:
		progress = maxf(0, progress - 2*delta)
		if _inhaling() and not field.protected_at(player.position):
			player.position.x = maxf(244, player.position.x - GameplayMetronome.speed(2.15)*delta)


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
	var closed := absf(player.position.y - gap) > 58
	if feedback.against_stop(index, player.position.x, x - 34, closed):
		rejected(Vector2(x - 16, player.position.y))
	if closed:
		player.position.x = minf(player.position.x, x - 34)
	elif player.position.x > x + 24:
		success(player.position, "", "weight")
		index += 1
		locked_until = -1
		# В пройденном пролёте щиты сходятся за спиной.
		player.set_movement_bounds(Rect2(x+25, 150, 1000-x, 410))


func _open_gate() -> void:
	if released:
		return
	released = true
	feedback.strike(index)
	success(GATES[index], "Затвор открыт. Идите направо.", "latch")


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
		if field.wave_hits(point, 19, window_hits) > 0:
			feedback.strike(&"partial", .42)
			game.sound.emit("partial")
		if feedback.against_stop(&"grate", player.position.x, x - 26):
			rejected(Vector2(x - 16, player.position.y))
		player.position.x = minf(player.position.x, x - 26)
		if "seal" not in flags and absf(player.position.y - point.y) > 48:
			player.position.x = maxf(player.movement_bounds.position.x, player.position.x - 56 * delta)
	elif player.position.x > x + 13:
		index += 1
		released = false
		hits.clear()
		window_hits.clear()
		feedback.touch(&"grate", false)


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
			game.sound.emit("stone")
		var standing := beat <= float(reveal.get(i, -1)) and point.distance_to(player.position) <= 42
		if BRANDS[i] != "II":
			if feedback.touch(i, standing):
				rejected(point)
				hud.hint("Другая зарубка. Ищите две черты.")
			continue
		if not standing:
			continue
		visited.append(i)
		success(point, "Первое клеймо запомнили" if index == 0 else "Оба клейма найдены")
		index += 1
		if index == 2:
			game.finish()


func _rock(i: int) -> Vector2:
	return Vector2(600 + 202 * sin(beat * 0.96 + i * 2.1), LIFTS[i].y + 44 * cos(beat * 1.7 + i))


func _vault() -> void:
	var point: Vector2 = LIFTS[index]
	if absf(player.position.y - point.y) > 61:
		flash(player.position, RED)
		player.position = origin
		player.take_hit(5)
		hud.hint("Сорвались. Возвращайтесь по светлому настилу.", RED)
	if player.position.distance_to(_rock(index)) < 30:
		var hp := player.hit_points
		damage(5)
		if player.hit_points < hp:
			feedback.strike(&"rock")
	if index == 2 and player.position.distance_to(point) < 46:
		game.finish()


func _release_vane() -> void:
	if released: return
	released = true
	feedback.strike(index)
	flash(LAP[index])
	game.sound.emit("receiver")
	hud.hint("Маяк зажёгся", LIT)


func _race() -> void:
	if beat * GameplayMetronome.T >= TIME_LIMIT:
		game.fail("Время круга истекло")
		return
	if index >= LAP.size():
		return
	var point: Vector2 = LAP[index]
	if _is_signal() and not released and field.impact(point, 20, hits) > 0:
		_release_vane()
	if feedback.touch(&"vane", _is_signal() and not released and point.distance_to(player.position) <= 50):
		rejected(point)
		hud.hint("Лопасть опущена. Нажмите %s или дайте залп." % hud.bindings.crossbar)
	if point.distance_to(player.position) > 50:
		return
	if _is_signal() and not released:
		return
	success(point, "", "pin")
	index += 1
	released = false
	hits.clear()
	if index == LAP.size():
		game.finish()


func _draw() -> void:
	match room:
		"treasure":
			for i in range(1, DECK.size()):
				var a: Vector2 = DECK[i-1]
				var b: Vector2 = DECK[i]
				draw_line(a, b, Color("35201b"), 7, true)
				draw_line(a, b, Color("bb8c51"), 4, true)
				draw_dashed_line(a, b, Color("f6d79e"), 2, 5)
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
				var region := Rect2(732, 424, 340, 265) if i == 2 else Rect2(1103, 434, 331, 258)
				draw_texture_rect_region(FIXTURES, Rect2(point - Vector2(36, 28), Vector2(72, 56)), region)
				if i <= index:
					# The bight tightens as the player stays in place. The two
					# bound ropes remain after the crew has taken the load.
					var tied := 1.0 if i < index else progress
					if tied > 0:
						for side: int in [-1, 1]:
							var tie := point + Vector2(23 * side, 30)
							var end := tie.lerp(point + Vector2(-23 * side, -30), tied)
							draw_line(tie, end, INK, 6, true)
							draw_line(tie, end, GOLD, 3, true)
				tag(point + Vector2(0, -58), "Сундук" if i == 2 else "Швартов %d" % (i+1))
		"siege":
			for i in PASSAGES.size():
				var gap := _gap(i)
				var x: float = PASSAGES[i]
				if i < index:
					_bar(x, 112, 607, LIT)
					continue
				var locked := i == index and beat < locked_until
				var edge := GOLD if locked else RED
				var shift := feedback.kick(i).x
				_bar(x + (shift if player.position.y < gap else 0.0), 112, gap - 72, edge)
				_bar(x + (shift if player.position.y >= gap else 0.0), gap + 72, 607, edge)
				if locked:
					_bolt(Vector2(x, gap - 87))
					_bolt(Vector2(x, gap + 87))
				if i == index:
					route(Vector2(x - 64, gap), Vector2(x + 62, gap))
			_draw_finish("Галерея")
		"sluice":
			for i in GATES.size():
				var point: Vector2 = GATES[i]
				var open := i < index or (i == index and released)
				var x := point.x + 65
				if open:
					var pull := smoothstep(0, CombatTargetFeedback.HIT_DURATION, feedback.left(i))
					_bar(x, 110, lerpf(135,point.y,pull), LIT)
					_bar(x, lerpf(586,point.y,pull), 611, LIT)
				else:
					_bar(x + (feedback.kick(&"grate").x if i == index else 0.0), 110, 611, ICE)
				ring(point, 38, LIT if open else ICE, i == index)
				sprite(BEACON, point, 64)
				var partial := feedback.left(&"partial")/.42 if i == index else 0.0
				_lamp(point + Vector2(-10, -5), 1.0 if open else partial, LIT if open else GOLD)
				_lamp(point + Vector2(10, -5), 1.0 if open else 0.0, LIT)
				if i == index:
					if released:
						route(point, point + Vector2(125, 0))
					else:
						tag(point - Vector2(0, 45), "С + С  /  %s" % crossbar_key)
			sprite(EMITTER, Vector2(435 + 270 * (maxi(last_fire, 0) % 3), 365), 68)
			_draw_finish("Пульт")
		"traces":
			for i in RUINS.size():
				var point: Vector2 = RUINS[i] + feedback.kick(i)
				var found := i in visited
				var lit := found or float(reveal.get(i, -1)) > beat
				ring(point, 39, LIT if found else (ICE if lit else GOLD), not found)
				sprite(HATCH, point + Vector2(2, 3), 57, Color("21150cc0"))
				sprite(HATCH, point, 55, feedback.tint(i))
				if lit:
					var opacity := 1.0 if found else clampf(float(reveal[i])-beat,.18,1.0)
					for j in BRANDS[i].length():
						var p := point + Vector2(10*j - 5*(BRANDS[i].length()-1), 0)
						draw_line(p - Vector2(2, 17), p + Vector2(2, 15), INK, 8, true)
						draw_line(p - Vector2(2, 17), p + Vector2(2, 15), Color(LIT if found else WHITE,opacity), 4, true)
		"vault":
			for i in LIFTS.size():
				var point: Vector2 = LIFTS[i]
				var strip := Rect2(205, point.y - 61, 831, 122)
				draw_rect(strip, Color("f6dc9920") if i == index else Color("23172536"))
				for y: float in [strip.position.y, strip.end.y]:
					var rail := Vector2(strip.position.x, y)
					var end := Vector2(strip.end.x, y)
					draw_line(rail, end, Color("472719ae"), 6)
					draw_line(rail, end, GOLD if i == index else Color("a47a54"), 2)
				var stone := _rock(i) + (feedback.kick(&"rock") if i == index else Vector2.ZERO)
				ring(stone, 24, RED, false)
				sprite(STONE, stone + Vector2(2, 3), 45, Color("281915be"))
				sprite(STONE, stone, 43, feedback.tint(&"rock") if i == index else WHITE)
				if i < 2:
					sprite(LADDER, point + Vector2(2, -81), 74, Color("25160bce"))
					sprite(LADDER, point + Vector2(0, -84), 74)
					for j in 4:
						if i < index and j < 4 * (1.0 - feedback.left(i)/.4):
							draw_line(point + Vector2(-14, -63-j*14), point + Vector2(14, -63-j*14), LIT, 3)
				if i == index:
					route(origin, point)
					ring(point, 42)
					tag(point + Vector2(0, 5), "Лестница · %s" % crossbar_key if i < 2 else "Пята ребра")
		"race":
			for i in LAP.size():
				var point: Vector2 = LAP[i]
				if i == index or "track" in flags:
					route(LAP[posmod(i-1, LAP.size())], point, GOLD if i == index else Color("e4dbac7a"))
				var active := i == index
				var lit := i < index or (active and released)
				ring(point, 38, LIT if lit else (GOLD if active else ICE), active)
				sprite(BEACON, point, 61)
				if i in [2, 5]:
					_vane(i, point, lit)
				if lit:
					_lamp(point - Vector2(0,7), 1, LIT)
				var text := "Финиш" if i == 7 else str(i+1)
				if active and _is_signal() and not released:
					text += "  ·  %s / волна" % crossbar_key
				tag(point - Vector2(0, 44), text, GOLD if active else WHITE)
	super._draw()


func _lamp(p: Vector2, strength: float, light: Color) -> void:
	draw_circle(p, 8, INK)
	draw_circle(p, 6, Color("34526e").lerp(light, strength))
	if strength > 0:
		draw_circle(p, 15, Color(light, .36*strength))
		draw_circle(p, 3, Color(WHITE, strength))


func _bolt(p: Vector2) -> void:
	draw_line(p - Vector2(23,0), p + Vector2(23,0), INK, 10)
	draw_line(p - Vector2(23,0), p + Vector2(23,0), GOLD, 5)
	draw_circle(p, 7, WHITE)
	draw_circle(p, 5, INK)


func _vane(i: int, point: Vector2, lit: bool) -> void:
	var side := 1 if i == 2 else -1
	var closed := smoothstep(0, CombatTargetFeedback.HIT_DURATION, feedback.left(i)) if lit else 1.0
	var pivot := point + Vector2(-side * 25, -5)
	if index == i and not lit:
		pivot.y += feedback.kick(&"vane").x
	draw_set_transform(pivot, side * (1.0 - closed) * PI * .86)
	sprite(VANE, Vector2.ZERO, 59, LIT if lit else WHITE)
	draw_set_transform(Vector2.ZERO, 0)


func _draw_finish(label: String) -> void:
	ring(FINISH, 44, LIT if index == 3 else ICE, index == 3)
	var target := WHEEL if room == "sluice" else PLATE
	sprite(target, FINISH + Vector2(2, 3), 63, Color("26160e99"))
	sprite(target, FINISH, 61, LIT if index == 3 else WHITE)
	tag(FINISH - Vector2(0, 48), label)


func _bar(x: float, top: float, bottom: float, tint: Color) -> void:
	draw_bar(x, top, bottom, tint, room == "sluice")
