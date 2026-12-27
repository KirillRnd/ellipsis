extends "res://scripts/chapter/r26/combat/FrontBoard.gd"

## От шатров Рахна к арке. Солдаты продолжают стрелять друг в друга,
## задача парламентёра — только пронести письмо через их линии.
const CAMP := preload("res://assets/chapter/r26/combat/siege01.png")
const BREACH := preload("res://assets/chapter/r26/combat/siege02.png")
const GATE := preload("res://assets/chapter/r26/combat/siege03.png")
const RUINS := [Rect2(448, 142, 59, 162), Rect2(634, 404, 62, 195)]
const BASTIONS := [194.0, 519.0, 792.0]
var soldiers: Array[Dictionary] = []
var concealed := false


func setup() -> void:
	match room:
		"d03/A1":
			layout(CAMP, Vector2(189, 366), Vector2(1002, 365),
					[Rect2(130, 270, 940, 179), Rect2(368, 178, 402, 377)])
			hud.instruction = "За щитами — пролом. Мне бы проскочить, пока они заняты друг другом."
			_guard(Vector2(443, 286), false, .65)
			_guard(Vector2(443, 461), false, .65)
			_guard(Vector2(852, 291), true, .65)
		"d03/A2":
			layout(BREACH, Vector2(166, 362), Vector2(994, 358),
					[Rect2(130, 332, 935, 58), Rect2(210, 178, 543, 382),
					Rect2(723, 329, 323, 63)])
			hud.instruction = "Между стенами ещё цела мостовая. Кладка гасит волну."
			_guard(Vector2(284, 298), false, 1, Vector2(364, 324))
			_guard(Vector2(352, 411), false, 1, Vector2(480, 389))
			_guard(Vector2(296, 525), false, 2, Vector2(410, 521))
			_guard(Vector2(789, 263), true, .75)
			_guard(Vector2(815, 471), true, .75)
		"d03/A3":
			layout(GATE, Vector2(189, 476), Vector2(939, 181),
					[Rect2(202, 267, 865, 259), Rect2(151, 443, 135, 85),
					Rect2(183, 218, 835, 251), Rect2(909, 143, 59, 122)])
			hud.instruction = "Арка открыта. У самой стены меня не увидят."
			_guard(Vector2(555, 485), false, .5)
			_guard(Vector2(773, 509), false, .5)
			for i in BASTIONS.size():
				_guard(Vector2(BASTIONS[i], 145), true, .5 + i)
	hud.title = "Осада   ·   " + str(game.rules.title)


func _guard(at: Vector2, blue: bool, first: float, onward := Vector2.ZERO) -> void:
	var unit := person("%s/%d" % [room, soldiers.size()], at, 8)
	unit.blue = blue
	unit.home = at
	unit.onward = onward
	unit.next = first
	unit.facing = Vector2.LEFT if blue else Vector2.RIGHT
	if room == "d03/A3":
		unit.facing = Vector2.DOWN if blue else Vector2.UP
	unit.emitter = at + Vector2(unit.facing) * 49.0
	unit.moving = false
	unit.blocked = false
	soldiers.append(unit)


func on_ground(point: Vector2) -> bool:
	if not super.on_ground(point):
		return false
	if room == "d03/A2":
		for wall in RUINS:
			if wall.has_point(point):
				return false
	if room == "d03/A3" and point.y < 263:
		for post in BASTIONS:
			if absf(post - point.x) < 70:
				return false
	return true


func update_board(_delta: float) -> void:
	walk()
	concealed = room == "d03/A3" and player.position.y < 265 and player.position.x < 875
	for guard in soldiers:
		_act(guard)
	leave_through_exit(42.0)


func _act(unit: Dictionary) -> void:
	touch_target(unit, 28.0)
	if unit.hp <= 0:
		return
	if unit.onward != Vector2.ZERO:
		var step := fposmod(beat - 1.52, 8.0)
		var k := smoothstep(0, 1.22, step) - smoothstep(4, 5.22, step)
		unit.moving = k > .001 and k < .999
		unit.p = Vector2(unit.home).lerp(unit.onward, k)
		unit.emitter = unit.p + unit.facing * 49
	unit.blocked = unit.blue and concealed
	if beat < unit.next:
		return
	unit.next += 3.0 if room == "d03/A3" and unit.blue else 2.0
	if unit.blocked:
		return
	var angle := 0.0
	var gap := 0.0
	if room == "d03/A2":
		# Обломок закрывает угол обстрела именно со своей стороны.
		# Открытая дуга участвует и в рисовании, и в пересечениях.
		var wall: Rect2 = RUINS[1 if unit.blue else 0]
		var x := wall.end.x if unit.blue else wall.position.x
		var point := Vector2(unit.emitter)
		if absf(x - point.x) < ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS:
			var start := point.angle_to_point(Vector2(x, wall.position.y))
			var diff := angle_difference(start, point.angle_to_point(Vector2(x, wall.end.y)))
			angle = start + diff * .5
			gap = absf(diff * .5)
	unit.last = beat
	unit.shots += 1
	field.launch(1 if unit.blue else 6, unit.emitter, StringName(unit.id), angle, &"enemy", gap)


func _draw() -> void:
	draw_texture_rect(plate, AREA, false)
	light_exit(passage, Vector2.UP if room == "d03/A3" else Vector2.RIGHT)
	for unit in soldiers:
		var alive: bool = unit.hp > 0
		var open: bool = alive and not unit.blocked and (unit.next - beat < .41 or beat - unit.last < .36)
		troop(unit, unit.facing, unit.blue, unit.moving, open)
		if not alive:
			continue
		var light := 0.0 if unit.blocked else maxf(1.0 - smoothstep(0, .51, unit.next - beat),
				1.0 - smoothstep(0, .33, beat - unit.last))
		var p := Vector2(unit.emitter)
		lens(COBALT if unit.blue else EMBER, p, 43.0, ICE if unit.blue else RED, light)
		bar(unit)
	super._draw()
