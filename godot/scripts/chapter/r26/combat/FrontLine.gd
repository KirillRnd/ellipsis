extends "res://scripts/chapter/r26/combat/Legion.gd"

const SIGN := preload("res://assets/chapter/r26/combat/outpost.png")
const ROADS := preload("res://assets/chapter/r26/combat/fork.png")
const ARCH := preload("res://assets/chapter/r26/combat/front_gate.png")
const BRIDGE := preload("res://assets/chapter/r26/combat/front_bridge.png")
const RAHN := preload("res://assets/actors/rahn/rahn_move_sheet.png")
const ACTION := preload("res://assets/actors/rahn/rahn_action_sheet.png")
const DEFEAT := preload("res://assets/actors/rahn/rahn_defeat_sheet.png")
const LANES := [228.0, 478.0]
const HEIGHTS := Vector2(854, 149)
const FLAG := 269.0
const Contact := preload("res://scripts/resonance/ResonanceContact.gd")
var troops: Array[Dictionary] = []
var friends: Array[Dictionary] = []
var wounded: Array[Dictionary] = []
var posts: Array[Vector2] = []
var number := 0
var golden := false
var joined := false
var rescue := false
var fork := false
var arch := false
var initial := 0
var marked := false
var break_at := -1.0
var chief: Dictionary
var last_target := Vector2.ZERO
var interception := Vector2.ZERO
var guard := Vector2.ZERO
var flank := Vector2.ZERO
var shielding := false
var volleys := 0
var wounded_bits := 0
var assigned := -1.0


func setup() -> void:
	golden = "fight:g" in game.facts
	joined = "knight" in game.rules.participants
	rescue = game.rules.win == "rescue" and not (golden and room == "d08/A6")
	number = int(room.right(1))
	fork = number in [2, 5]
	arch = number in [3, 4]
	var entry := Vector2(368, 348) if number <= 3 else Vector2(193, 352)
	if number == 3:
		entry.x = 552
	var end := Vector2(186, 350) if rescue else Vector2(1002, .0 if fork else 348.0)
	if fork:
		if not rescue:
			end.y = LANES[1]
		layout(ROADS, entry, end, [Rect2(131, 203, 927, 305)])
	elif arch:
		layout(ARCH, entry, end, [Rect2(134, 275, 194, 129), Rect2(296, 313, 330, 65),
				Rect2(600, 265, 459, 154)])
	elif number in [1, 6]:
		layout(SIGN, entry, end, [Rect2(133, 264, 920, 160)])
	else:
		layout(BRIDGE, entry, end, [Rect2(166, 236, 859, 239)])
	hud.title = "На мосту   ·   " + str(game.rules.title) if number < 8 else "Рахн"
	opened = false
	for group in game.rules.sources:
		match group.actor:
			"red":
				initial = int(group.count)
				for i in initial:
					_enemy(i)
			"rahn":
				chief = person("rahn", Vector2(837, 366), 76 if golden else 60)
				chief.facing = Vector2.LEFT
				posts.assign([Vector2(639, 285), Vector2(720, 429)])
			"cron", "blue", "gold":
				for i in int(group.count):
					_ally(group.actor, i)
			"knight":
				arrive(Vector2(269, 399 if not fork else 340), Vector2.RIGHT)
	if rescue:
		var count := 2 if number in [1, 3] else 3
		for i in count:
			var p := Vector2(494 + i * 59, 309 + 79 * (i % 2))
			if number == 3:
				p = Vector2(599 + 34 * i, 334 + 40 * i)
			if fork:
				p = Vector2(561 + i * 71, LANES[i % 2] + (40 if i == 2 else 0))
			var unit := person("wounded%d" % i, p, 1)
			unit.moving = false
			unit.wait = 0.0
			unit.order = i
			wounded.append(unit)


func _enemy(i: int) -> void:
	var lane := i % 2
	var p := Vector2(652 + 93 * floori(i / 2.0), 298 + 99 * lane)
	if number == 1:
		p = Vector2(630 + 91 * i, 282 + i * 62)
	elif number == 6:
		p.x += 64
	elif fork:
		lane = floori(i / 2.0) % 2
		p = Vector2(739 + 90 * (i % 2) + 171 * floori(i / 4.0), LANES[lane] + 30 * (i % 2))
	elif arch:
		p.x += 100
	elif number == 7:
		lane = i % 4
		p = Vector2(665 + 149 * floori(i / 4.0) + 43 * (i % 2), 246 + 71 * lane)
	var unit := person("red%d" % i, p, 7)
	unit.next = .77 + floori(i / 2.0) * .67
	unit.order = i
	unit.home = p
	unit.lane = lane
	unit.facing = Vector2.LEFT
	unit.moving = false
	unit.emitter = p - Vector2(39, 0)
	troops.append(unit)


func _ally(kind: String, i: int) -> void:
	var slot := friends.size()
	var pos := Vector2(308 - 67 * ceili(slot * .5), 285 + 110 * (slot % 2))
	if kind == "gold":
		pos = Vector2(164, 300 if i == 0 else 393)
	elif number == 7:
		pos.y = 255 + 67 * slot
	if fork:
		pos = Vector2(277, 317 + slot * 37)
	var unit := person(kind + str(i), pos, 1)
	unit.kind = kind
	unit.order = slot
	unit.facing = Vector2.RIGHT
	unit.moving = false
	unit.next = 1.46 if kind == "gold" else 1.21 + slot * .34
	unit.emitter = pos + Vector2(44, 0)
	friends.append(unit)


func on_ground(point: Vector2) -> bool:
	if not fork:
		return super.on_ground(point)
	if point.x < 138 or point.x > 1045:
		return false
	# Обе дороги расходятся у покосившегося обелиска.
	var k := smoothstep(231, 498, point.x)
	if point.y < 321 - k * 140 or point.y > 408 + k * 111:
		return false
	if point.x > 443:
		var gap := smoothstep(439, 646, point.x)
		if point.y > 348 - gap * 68 and point.y < 370 + gap * 65:
			return false
	return true


func update_board(delta: float) -> void:
	walk()
	if number == 8:
		_duel(delta)
		return
	var live := 0
	var nearest := Vector2(975, 348)
	for unit in troops:
		if unit.hp <= 0:
			continue
		_march(unit, delta)
		if unit.hp > 0:
			live += 1
			if unit.p.x < nearest.x:
				nearest = unit.p
	if rescue:
		_withdraw(live, delta)
		return
	_support(nearest, delta)
	if live == 0 and not opened:
		opened = true
		game.sound.emit("release")
	if opened:
		if fork and player.position.distance_to(Vector2(passage.x, LANES[0])) < 52:
			game.finish()
		else:
			leave_through_exit(52)


func _march(unit: Dictionary, delta: float) -> void:
	touch_target(unit, 28)
	if unit.hp <= 0:
		return
	var n := int(unit.order)
	var p := Vector2(unit.p)
	var home := Vector2(unit.home)
	var delay := floori(n / 2.0) * .94
	var push := smoothstep(delay, delay + 5.3, beat)
	var stride := .5 - .5 * cos((beat - delay) * 1.26)
	var distance := 237 if rescue else 182
	if number == 3 or number == 4:
		distance = 147
	if number == 6 and golden:
		distance = -95
	var goal := home + Vector2(-distance * push + 59 * stride, sin(beat * 1.2 + n) * 18)
	goal.x = minf(goal.x, 1008)
	if fork:
		goal.x = maxf(528, goal.x)
	if arch:
		goal.x = maxf(goal.x, 641)
	var placement := 1.0 - smoothstep(.0, .51, unit.next - beat)
	unit.moving = placement < .32 and p.distance_to(goal) > 5
	if unit.moving:
		unit.p = p.move_toward(goal, 88 * delta)
	unit.facing = Vector2(-1, clampf((player.position.y - p.y) * .0032, -.41, .41)).normalized()
	unit.emitter = unit.p + unit.facing * 41
	if beat >= unit.next:
		field.launch(6, unit.emitter, StringName(unit.id))
		unit.shots += 1
		unit.last = beat
		unit.next += 2.6 if troops.size() <= 5 else 3.5


func _withdraw(live: int, delta: float) -> void:
	var passed := 0
	for unit in wounded:
		var p := Vector2(unit.p)
		if p.x < FLAG:
			passed += 1
			unit.p.x = maxf(113, p.x - 113 * delta)
			continue
		# Укрытие держится, пока Бесцветный принимает обстрел впереди
		# раненых, держит просвет или противник отступает.
		var cover := player.position.x > p.x - 73 and absf(player.position.y - p.y) < (150 if fork else 118)
		if cover or field.protected_at(p) or live < initial:
			unit.wait = beat + 2.25
		unit.moving = beat < unit.wait and beat >= .38 * unit.order
		if not unit.moving:
			continue
		var goal := Vector2(199, 346)
		if fork and p.x > 457:
			goal = Vector2(408, LANES[unit.order % 2] + (21 if unit.order % 2 == 0 else -23))
		elif arch and p.x > 521:
			goal = Vector2(458, 350)
		unit.p = p.move_toward(goal, (79 + 9 * (unit.order % 2)) * delta)
	if passed != wounded_bits:
		wounded_bits = passed
		game.sound.emit("cloth")
	if passed == wounded.size():
		if assigned < 0:
			assigned = beat
		if beat - assigned > .72:
			game.finish()
	elif not marked and beat > 4.5 and passed == 0:
		marked = true
		hud.hint("Они ждут, чтобы я их прикрыл.")


func _support(mark: Vector2, delta: float) -> void:
	for friend in friends:
		var slot := int(friend.order)
		var gold: bool = friend.kind == "gold"
		var target := mark
		if number != 8:
			var best := INF
			for enemy in troops:
				if enemy.hp == 0:
					continue
				var distance := absf(enemy.p.x - player.position.x) + 2.0 * absf(enemy.p.y - (445 if slot % 2 else 279))
				if distance < best:
					best = distance
					target = enemy.p
		var offset := 153.0 if friend.kind == "cron" else 221.0
		var destination := Vector2(clampf(target.x - offset, 171, 816), target.y + (-17 if slot % 2 else 27))
		if gold:
			# В отличие от Рыцаря, каждый солдат несёт по одному
			# фонарю. Держатся парой, иначе огням не сойтись.
			destination = Vector2(clampf(mark.x - 267, 213, 720), 301 if slot == 3 else 388)
		elif fork:
			destination.y = LANES[slot % 2]
			destination.x = maxf(424, destination.x)
		elif arch and destination.x < 601:
			destination.y = 328 + slot * 28
		else:
			destination.y = clampf(destination.y, 267, 418)
		var p := Vector2(friend.p)
		friend.facing = Vector2.RIGHT if gold else p.direction_to(target)
		friend.moving = p.distance_to(destination) > 7 and friend.next - beat > .29
		if friend.moving:
			friend.p = p.move_toward(destination, delta * (99 if not fork else 117))
		friend.emitter = friend.p + friend.facing * 42
		if beat >= friend.next:
			var angle := Vector2(friend.facing).angle()
			if gold:
				angle += .23 if slot == 3 else -.23
			field.launch(5 if gold else 1, friend.emitter, StringName(friend.id), angle, &"ally")
			friend.next = beat + (1.73 if friend.kind == "cron" else 3.0)
			friend.last = beat
	if not joined:
		return
	var goal := Vector2(clampf(player.position.x - 71, 253, 590), 407)
	if arch: goal.y = 353
	if fork:
		goal = Vector2(483, LANES[1])
		mark = Vector2(812, LANES[1])
	if number == 8:
		goal = player.position.lerp(mark, .28)
	advance_to(goal, mark, 90, delta)
	if knight.next <= beat:
		cross_lamps(2.6)


func _duel(delta: float) -> void:
	if break_at >= 0:
		_end_battle(delta)
		return
	var goal := Vector2(667 + 147 * cos(beat * 1.44), 361 + 103 * sin(beat * 1.71))
	chief.p = Vector2(chief.p).move_toward(goal, 195 * delta)
	chief.facing = Vector2(chief.p).direction_to(player.position)
	var hit := field.impact(chief.p, 34, chief.marks)
	if hit > 0:
		strike(chief, mini(hit, int(chief.hp) - 1))
	if golden:
		_support(chief.p, delta)
	if beat >= chief.next:
		var side := int(chief.shots) % 2
		var p := Vector2(chief.p).lerp(player.position, .57)
		var y := 298 if side == 0 else 419
		posts[side] = Vector2(clampf(p.x + sin(beat) * 74, 226, 807), y)
		for index in 2:
			field.launch(6, posts[index], StringName("rahn/%d" % index))
		chief.shots += 1
		chief.next += 1.38
		chief.last = beat
	if chief.hp <= (6 if golden else 15):
		break_at = beat
		last_target = Vector2(chief.p)
		if golden:
			_intercept()
		else:
			field.clear_waves()
			game.sound.emit("cloth")


func _intercept() -> void:
	# Бросок уже начат. С этого мгновения направление Рахна сохраняется,
	# даже если Бесцветный увернулся. Две стороны бегут к одному створу.
	var axis := last_target.direction_to(player.position)
	var length := clampf(last_target.distance_to(player.position)-153.,0.,248.)
	interception = last_target + axis*length
	_position_guard(axis)


func _position_guard(axis:Vector2) -> void:
	guard = interception + axis*131.
	var bounds := Rect2(187,257,818,195)
	guard = guard.clamp(bounds.position,bounds.end)
	if guard.distance_to(interception)<95:
		guard = interception + Vector2(-131 if interception.x>560 else 131,0)
	# Крон закрывает свободный бок, не пересекая линию двух фонарей.
	var across := interception.direction_to(guard).orthogonal() * 134.
	var upper := (interception+across).clamp(bounds.position,bounds.end)
	var lower := (interception-across).clamp(bounds.position,bounds.end)
	flank = upper if upper.distance_squared_to(interception)>lower.distance_squared_to(interception) else lower
	knight.next = beat + .65
	game.sound.emit("latch")


func _end_battle(delta: float) -> void:
	var age := beat - break_at
	if golden:
		# Рыцарь заступает дорогу Рахну. Пара настоящих фонарей
		# освещает бегущего навстречу противника.
		var p := Vector2(chief.p)
		if chief.hp > 0:
			chief.p = p.move_toward(interception, delta * 154)
			chief.facing = p.direction_to(guard)
			for friend in friends:
				if friend.kind != "cron": continue
				var start := Vector2(friend.p)
				friend.p = start.move_toward(flank, delta * 264.)
				friend.facing = Vector2(friend.p).direction_to(chief.p)
				friend.moving = start.distance_to(flank)>5.
				friend.emitter = friend.p + friend.facing * 42.
				friend.next = beat+1.
			advance_to(guard, interception, 294, delta)
			var ready := Vector2(knight.p).distance_to(guard)<9 and Vector2(knight.facing).dot(guard.direction_to(interception))>.995
			if knight.next <= beat and ready:
				if volleys>=2:
					# Два залпа подряд могло погасить само поле. Рахн
					# вырывается на другой конец моста. Рыцарь быстрее,
					# Крон огибает сбоку, зажечь плитку надо заново.
					var run := Vector2.RIGHT if interception.x<590 else Vector2.LEFT
					interception = Vector2(854 if run.x>0 else 328, 354)
					_position_guard(run)
					volleys = 0
					return
				if not shielding:
					shielding = true
					field.clear_waves()
				cross_lamps(1.42)
				volleys += 1
			if not shielding or Contact.suppressed(field._snapshot, chief.p): return
			for tile in field._snapshot.groups_by_type.get("gold_gold", []):
				if field.inlay.contains(tile, chief.p, 34):
					strike(chief, 15)
					break
			if chief.hp <= 0:
				field.clear_waves()
				game.sound.emit("weight")
		elif beat - chief.down > .78:
			game.finish()
	elif age > 1.42:
		game.finish()


func _draw() -> void:
	draw_texture_rect(plate, AREA, false)
	if opened:
		light_exit(passage, Vector2.RIGHT)
		if fork:
			light_exit(Vector2(passage.x, LANES[0]), Vector2.RIGHT)
	for unit in wounded:
		if unit.p.x > 135:
			troop(unit, Vector2.LEFT, true, unit.moving, false, .82)
	for unit in troops:
		var open: bool = unit.next - beat < .33 or beat - unit.last < .29
		troop(unit, unit.facing, false, unit.moving, open, .87)
		if unit.hp > 0:
			var glow := 1.0 - smoothstep(0, .57, unit.next - beat)
			lens(EMBER, unit.emitter, 39, RED, glow)
			bar(unit)
	if number == 8:
		_rahn()
	for ally in friends:
		var ready: bool = ally.next - beat < .4
		if ally.kind == "cron":
			paint_cron(ally.p, ally.facing, ally.moving, ready)
		elif ally.kind == "gold":
			_golden(ally.p, Vector2(ally.facing).angle() + PI * .5, 3 if ready else 1)
		else:
			troop(ally, ally.facing, true, ally.moving, ready, .85)
		if ally.kind != "gold":
			lens(COBALT, ally.emitter, 39, ICE, 1.0 - smoothstep(0, .52, ally.next - beat))
	if joined:
		paint_knight()
	elif not golden and number in [4, 8]:
		var move := smoothstep(0, 1.37, beat - break_at) if number == 8 and break_at >= 0 else 0.0
		var pos := HEIGHTS + Vector2(-147, 32) * move
		_golden(pos, PI * 1.31, 0, true)
		for side in [-1, 1]:
			Surf.glow(self, pos + Vector2(22 * side, 7), Vector2.ONE * 52, Color("fff094b3"))
	super._draw()


func _rahn() -> void:
	var p := Vector2(chief.p) + feedback.kick(chief.id)
	var face := Vector2(chief.facing).angle() + PI * .5
	if chief.hp <= 0:
		paint(DEFEAT, p, Vector2.ONE * 136, face)
		return
	var phase := smoothstep(.0, .3, beat - chief.last)
	var action := phase < 1 and break_at < 0
	var frame := floori(phase * 4) if action else floori(beat * 6) % 4
	if break_at >= 0 and not golden:
		action = true
		frame = 1
		face = lerp_angle(face, Vector2(chief.p).angle_to_point(HEIGHTS) + PI * .5, smoothstep(0, .89, beat - break_at))
	paint(ACTION if action else RAHN, p, Vector2.ONE * 140, face, feedback.tint(chief.id), Rect2(frame * 288, 0, 288, 288))
	for i in posts.size():
		var glow := 1 - smoothstep(0, .58, chief.next - beat) if break_at < 0 else .0
		lens(EMITTER, posts[i], 58, RED, glow)
	if break_at < 0:
		bar(chief, 56, true)
