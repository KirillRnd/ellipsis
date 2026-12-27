extends "res://scripts/chapter/r26/combat/FrontBoard.gd"

## На мостах считаются имена, а не процент зачистки. Отряд при возвращении
## строится только из тех, кого игрок обошёл. Удар мечом всегда виден.
const FIRST := preload("res://assets/chapter/r26/combat/bridge01.png")
const SECOND := preload("res://assets/chapter/r26/combat/bridge02.png")
const MEETING := preload("res://assets/chapter/r26/combat/bridge03.png")
const ELDERS := preload("res://assets/chapter/r26/combat/bridge04.png")
const ARMOR := preload("res://assets/chapter/r26/combat/wardens.png")
const OPENED := preload("res://assets/chapter/r26/houses/opened1.png")
const ARMS := [Vector2(12, -24), Vector2(22, -52)]
var units: Array[Dictionary] = []
var anger := [false, false]
var number := 0
var reverse := false
var ends: Array[Vector2]
var left_start := false
var right_start := false
var recalled := false
var call_at := 1.07
var called := false


func setup() -> void:
	number = int(room.right(1))
	reverse = game.previous_room in ["d05/A%d" % (number + 1), "d05/dawn"]
	recalled = "step:L5/G2" in game.facts
	var left := Vector2(162, 366)
	var right := Vector2(941 if number == 4 else 1008, 366)
	ends = [left, right]
	var start := right - Vector2(28, 0) if reverse else left + Vector2(28, 0)
	match number:
		1:
			layout(FIRST, start, right, [Rect2(125, 277, 936, 185), Rect2(131, 171, 925, 36),
					Rect2(131, 186, 47, 134), Rect2(998, 187, 61, 138)])
		2:
			layout(SECOND, start, right, [Rect2(128, 267, 928, 189), Rect2(170, 508, 832, 31),
					Rect2(157, 418, 95, 116), Rect2(908, 395, 114, 139)])
		3:
			layout(MEETING, start, right, [Rect2(129, 317, 932, 96), Rect2(354, 242, 478, 259),
					Rect2(468, 169, 236, 382), Rect2(538, 130, 102, 474)])
		4:
			layout(ELDERS, start, right, [Rect2(130, 314, 852, 100), Rect2(354, 244, 452, 258),
					Rect2(429, 219, 311, 300)])
	hud.title = "Два дома   ·   " + str(game.rules.title)
	var roster: Array = game.rules.roster
	for i in roster.size():
		var id: String = roster[i]
		var flank := id.contains("/flank") or (number == 4 and i == 1)
		var hp := 21 if number == 4 else 7
		var unit := person(id, _home(i), hp)
		unit.house = 1 if flank else 0
		unit.order = i
		unit.phase = "advance"
		unit.began = 0.0
		unit.angle = PI
		unit.drive = Vector2.LEFT
		unit.target = Vector2.ZERO
		unit.from = unit.p
		unit.awake = false
		unit.moving = false
		unit.scale = 1.22 if number == 4 else .95
		unit.alert = {}
		unit.clang = -10.0
		unit.active = false
		unit.bladed = false
		if id not in game.roster:
			unit.hp = 0
			unit.phase = "down"
		units.append(unit)


func _home(i: int) -> Vector2:
	match number:
		1: return Vector2(618, 286 + 78 * i) if i < 3 else Vector2(842, 319 + (i-3) * 90)
		2: return Vector2(551 + 289 * floori(i / 2.0), 323 + 102 * (i % 2))
		3:
			if recalled: return Vector2(396 if i < 3 else 783, 278 + (i % 3) * 92)
			return Vector2(496 if i < 3 else 696, 262 + (i % 3) * 105)
		_: return Vector2(492, 287) if i == 0 else Vector2(678, 446)


func update_board(delta: float) -> void:
	walk()
	if number == 3 and not recalled and not anger[0]:
		if not called and beat >= call_at and units.any(func(u): return u.house == 0 and u.hp>0):
			called = true
			game.sound.emit("latch")
		if called and beat >= call_at + 1.62:
			called = false
			call_at += 8
	var slots := [0, 1, 2]
	for unit in units:
		if unit.hp <= 0:
			continue
		_impacts(unit)
		if unit.hp <= 0:
			continue
		var lane := -1
		if number == 1 and not slots.is_empty():
			lane = int(slots.pop_front())
		_act(unit, lane, delta)
		if not game._active:
			return
	var x := player.position.x
	left_start = left_start or x > 295
	right_start = right_start or x < 824
	if (number > 1 or reverse) and left_start and player.position.distance_to(ends[0]) < 43:
		if number > 1: game.next_room = "d05/A%d" % (number - 1)
		if reverse and number > 1: game.finish()
		else: game._leave()
	elif right_start and player.position.distance_to(ends[1]) < 43:
		if number == 4:
			# Вход к застёжке откроется у хоста лишь после проверки обоих
			# караулов. При уцелевших там же остаётся ход к ставням.
			game.next_room = "d05/helm" if game.remaining.is_empty() else "d05/light"
		else:
			game.next_room = "d05/A%d" % (number + 1)
		game.finish()


func _impacts(unit: Dictionary) -> void:
	# Фронт поворачивает противника к стрелявшему. Только сама
	# светящаяся фигура проходит сквозь броню.
	var hit: int = field.impact(unit.p, 29, unit.marks)
	if hit > 0:
		anger[unit.house] = true
		if hit >= ArenaResonanceField.MIXED_RESONANCE_DAMAGE:
			strike(unit, hit)
			if unit.hp <= 0:
				unit.phase = "down"
				game.lose_warden(unit.id)
				return
		elif beat - unit.clang > .48:
			unit.clang = beat
			game.sound.emit("latch")


func _mark(unit: Dictionary) -> Vector2:
	if number != 3 or anger[unit.house]:
		return player.position
	if recalled:
		return unit.p
	var best: Vector2 = unit.p
	var distance := INF
	for foe in units:
		if foe.hp <= 0 or foe.house == unit.house:
			continue
		var d := Vector2(foe.p).distance_to(unit.p)
		if d < distance:
			best = foe.p
			distance = d
	return best


func _act(unit: Dictionary, lane: int, delta: float) -> void:
	var flank: bool = unit.house == 1
	var p := Vector2(unit.p)
	var mark := _mark(unit)
	if called and unit.house == 0 and not anger[0] and unit.phase == "advance":
		var line := Vector2(432.0 if unit.order != 1 else 367.0,265 if unit.order != 2 else 468)
		unit.angle = (line-p).angle()
		_approach(unit,p.move_toward(line,delta*121))
		return
	if number == 3 and unit.phase == "advance" and mark == p and not anger[unit.house]:
		unit.angle = PI if flank else 0.0
		return
	var elapsed := beat - float(unit.began)
	var speed := 112.0 if flank else 69.0
	var wind := .47 if flank else .84
	var blow := .32 if flank else .44
	var reach := 121.0 if flank else 85.0
	var lunge := 82.0 if flank else 33.0
	var stretch: float = unit.scale
	match unit.phase:
		"advance":
			var to := mark
			if number == 1:
				if lane < 0:
					return
				to.y = 285 + lane * 81
			if number == 2:
				if unit.order >= 2 and player.position.x < 485 and not reverse and beat < 6.5:
					return
				if unit.order % 2 == 1 and not unit.awake:
					to = Vector2(965, 525) if not unit.moving else Vector2(209, 525)
					if p.distance_to(to) < 14:
						if unit.moving:
							unit.awake = true
						else:
							unit.moving = true
					if not unit.moving and p.x < 929:
						to.y = 415
					if unit.moving and p.x < 228:
						unit.awake = true
			if number == 4 and flank and p.distance_to(mark) > reach:
				to = Vector2(mark.x + 37, mark.y + (88 if p.y > mark.y else -88))
			if number == 4 and not flank:
				speed = 89
			if not mark.is_equal_approx(p):
				unit.drive = p.direction_to(mark)
			unit.angle = Vector2(unit.drive).angle()
			unit.bladed = false
			if p.distance_to(mark) < reach * stretch and beat >= unit.next:
				unit.phase = "wind"
				unit.began = beat
				unit.from = p
				unit.target = p + Vector2(unit.drive) * (minf(lunge, maxf(0, p.distance_to(mark)-37)))
				unit.active = false
				return
			if p.distance_to(mark) > 61:
				var next := p.move_toward(to, speed * delta)
				var steer := Vector2.ZERO
				for other in units:
					if other.hp == 0 or other.id == unit.id:
						continue
					var away: Vector2 = p - other.p
					if away.length() < 68:
						steer += away.normalized() * (68 - away.length())
				next += steer.limit_length(32) * delta
				_approach(unit, next)
		"wind":
			if elapsed >= wind:
				unit.phase = "cut"
				unit.began = beat
				game.sound.emit("cloth")
		"cut":
			var t := minf(elapsed / blow, 1)
			_approach(unit, Vector2(unit.from).lerp(unit.target, smoothstep(0, .7, t)))
			unit.angle = Vector2(unit.drive).angle() + (-.42 if flank else 1.11 - t * 2.99)
			unit.bladed = true
			if not unit.active and _cuts(unit, player.position):
				unit.active = true
				player.take_hit(5 if flank else 7)
			if t >= 1:
				if number == 3 and not anger[unit.house]:
					game.sound.emit("latch")
				unit.phase = "recover"
				unit.began = beat
		"recover":
			if elapsed > (.53 if flank else .85):
				unit.next = beat + .21
				unit.phase = "advance"


func _approach(unit: Dictionary, to: Vector2) -> void:
	var p := Vector2(unit.p)
	if on_ground(to):
		unit.p = to
	elif on_ground(Vector2(to.x, p.y)):
		unit.p.x = to.x
	elif on_ground(Vector2(p.x, to.y)):
		unit.p.y = to.y
	else:
		var y := move_toward(p.y, 363, p.distance_to(to))
		if on_ground(Vector2(p.x, y)):
			unit.p.y = y


func _cuts(unit: Dictionary, p: Vector2) -> bool:
	var relative := (p - Vector2(unit.p)).rotated(-unit.angle - PI * .5) / float(unit.scale)
	var hit := Geometry2D.get_closest_point_to_segment(relative, ARMS[0], ARMS[1])
	return relative.distance_to(hit) <= 23


func _draw() -> void:
	draw_texture_rect(plate, AREA, false)
	if number == 3: _old_watch()
	light_exit(ends[1], Vector2.RIGHT)
	if left_start and (number > 1 or reverse):
		light_exit(ends[0], Vector2.LEFT, .72)
	for unit in units:
		if unit.hp <= 0:
			_armor(unit)
	for unit in units:
		if unit.hp > 0:
			_armor(unit)
	super._draw()


func _old_watch() -> void:
	# Обе фигуры у самого схода остались от старого обвала. На окрик
	# сверху поворачивается лишь закрытый шлем. Внутри другого виден череп.
	var answer := sin(PI*clampf((beat-call_at)/1.62,0,1)) if called and not anger[0] else 0.0
	var cell := ARMOR.get_size() / Vector2(4,2)
	var closed := Vector2(362,459)
	var broken := Vector2(360,268)
	paint(ARMOR,closed,Vector2.ONE*102,1.3-.18*answer,Color("b1aac2"),
			Rect2(cell*Vector2(3,0)+Vector2(2,2),cell-Vector2(4,4)))
	paint(ARMOR,broken,Vector2.ONE*102,.64,Color("9593a9"),
			Rect2(cell*Vector2(3,1)+Vector2(2,2),cell-Vector2(4,4)))
	paint(OPENED,broken,Vector2(27,30),.22,Color("d4c39f"),Rect2(818,41,95,108),0)
	if answer > 0:
		Surf.glow(self,closed,Vector2(97,74),Color("fff0a3",.67*answer))
		Surf.glow(self,Vector2(979,365),Vector2(267,99),Color("f9dc89",.7*answer))


func _armor(unit: Dictionary) -> void:
	var frame := 0
	var direction: float = unit.angle + PI * .5
	var at := Vector2(unit.p) + feedback.kick(unit.id)
	var tone := feedback.tint(unit.id)
	var elapsed := beat - float(unit.began)
	match unit.phase:
		"advance":
			if floori(beat * 4) % 2 == 0:
				frame = 1
		"wind":
			var ready := smoothstep(0, .47 if unit.house == 1 else .84, elapsed)
			direction += (-.35 if unit.house == 1 else 1.0) * ready
			frame = 1
			Surf.glow(self, at + Vector2(23, -44).rotated(direction), Vector2.ONE * 88, Color(RED, ready))
			tone = tone.lerp(Color(1.43, 1.13, 1.02), ready)
		"cut", "recover":
			frame = 2 if unit.phase == "cut" or elapsed < .17 else 0
		"down":
			frame = 3
			tone = Color.WHITE.lerp(Color("84839db5"), smoothstep(0, .57, beat - unit.down))
	var cell := ARMOR.get_size() / Vector2(4, 2)
	var rect := Rect2(cell * Vector2(frame, unit.house) + Vector2(2, 2), cell - Vector2(4, 4))
	paint(ARMOR, at, Vector2.ONE * 113 * unit.scale, direction, tone, rect)
	if unit.phase == "cut":
		var blade: Vector2 = at + Vector2(24, -39).rotated(direction) * unit.scale
		Surf.glow(self, blade, Vector2(23, 62), Color("fff392be"), direction)
	if beat - unit.clang < .27:
		Surf.paint(self, Surf.SPRAY, Surf.GLINT, at, Vector2(76, 46), Color("ffefe0"),
				direction + .6)
	bar(unit, 46)
