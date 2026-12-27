extends "res://scripts/chapter/r26/combat/FrontBoard.gd"

## Настил описан его действительными гранями. Поле и шаг проверяют один
## набор опор. У пролетающей птицы опасен клюв только на снижении.
const NAVE := preload("res://assets/chapter/r26/combat/nave.png")
const HIGH := preload("res://assets/chapter/r26/combat/clerestory.png")
const WOOD := preload("res://assets/chapter/r26/combat/rigging.png")
const SWIFTS := preload("res://assets/chapter/r26/combat/swifts.png")
const SQUARE := Rect2(48, 34, 425, 439)
const BEAM := Rect2(535, 151, 465, 212)
const STONE := Rect2(1061, 53, 417, 404)
const NEST := Rect2(14, 523, 470, 483)
const LOAD := Rect2(534, 515, 460, 466)
const ROPE := Rect2(1039, 679, 468, 122)
const BIRD := [Rect2(18, 42, 673, 491), Rect2(709, 10, 521, 534),
		Rect2(236, 561, 159, 678), Rect2(824, 573, 249, 663)]
const PIER := Vector2(959, 370)
const CRADLE := Vector2(146, 97)
const PULLEYS := [Vector2(429, 205), Vector2(745, 520)]
## Обратный путь к лебёдке показывает тот же настил, уже без боя.
const BOARDS := [
	Rect2(237,234,660,95), Rect2(235,403,664,94),
	Rect2(129,211,190,310), Rect2(780,211,158,310), Rect2(890,300,152,132)
]
var platforms: Array[Rect2] = []
var birds: Array[Dictionary] = []
var hoist := Vector2(477, 367)
var hoist_signal := .5
var step_signal := 0
var blocks: Array[Vector2] = [Vector2(429, 299), Vector2(745, 585)]
var carried := false
var displaced := -1.0


func setup() -> void:
	layout(HIGH if room in ["d06/A4", "d06/A5"] else NAVE,
			Vector2(183, 368), Vector2(979, 368), [])
	hud.title = "Под сводом   ·   " + str(game.rules.title)
	match room:
		"d06/A1":
			_rafter(Rect2(163, 322, 310, 93))
			_rafter(Rect2(383, 231, 90, 177))
			_rafter(Rect2(390, 231, 400, 91))
			_rafter(Rect2(709, 242, 89, 175))
			_rafter(Rect2(709, 322, 292, 93))
			_platform(origin, Vector2(145, 172))
			_platform(passage, Vector2(168, 189))
			_bird(PIER - Vector2(202, 130), false)
			hud.instruction = "Вон её тень. Сейчас клюнет!"
		"d06/A2":
			_rafter(Rect2(163, 312, 257, 112))
			_rafter(Rect2(754, 312, 276, 112))
			_platform(origin, Vector2(148, 181))
			_platform(passage, Vector2(147, 177))
			hud.instruction = "На площадке с камнем ещё хватит места для меня."
		"d06/A3":
			origin.y = 465
			passage.y = 244
			_rafter(Rect2(162, 421, 469, 90))
			_rafter(Rect2(540, 201, 92, 306))
			_rafter(Rect2(565, 201, 420, 90))
			_platform(origin, Vector2(160, 155))
			_platform(passage, Vector2(187, 176))
			_platform(CENTER, Vector2(171, 168))
			_bird(Vector2(920, 437), true)
			_bird(Vector2(312, 208), false)
			hud.instruction = "До окна с лестницей две балки. А птиц уже две."
		"d06/A4", "d06/A5":
			for deck: Rect2 in BOARDS:
				if deck.size.x > deck.size.y * 2: _rafter(deck)
				else: _platform(deck.get_center(),deck.size)
			if room == "d06/A4":
				hud.instruction = "Волна приходит раньше груза. Успею пройти следом."
			else:
				_bird(Vector2(867, 277), true, true)
				hud.instruction = "Вон откуда писк! Она ведь к гнезду рвётся."


func _rafter(rect: Rect2) -> void:
	platforms.append(rect)
	var margin := Vector2(0, 15) if rect.size.x > rect.size.y else Vector2(15, 0)
	floor_parts.append(Rect2(rect.position + margin, rect.size - margin * 2))


func _platform(center: Vector2, extent: Vector2) -> void:
	var rect := Rect2(center - extent * .5, extent)
	platforms.append(rect)
	floor_parts.append(rect.grow(-14))


func _bird(at: Vector2, left: bool, large := false) -> void:
	var bird := person("%s/%d" % [room, birds.size()], at, 29 if large else 8)
	bird.home = at
	bird.lead = -1 if left else 1
	bird.start = at
	bird.target = Vector2.ZERO
	bird.from = at
	bird.end = at
	bird.shadow = at
	bird.heading = Vector2.LEFT
	bird.phase = "watch"
	bird.began = .35 * birds.size()
	bird.large = large
	bird.attack = false
	bird.struck = false
	bird.height = 0.0
	birds.append(bird)


func _on_lift(point: Vector2) -> bool:
	return Rect2(hoist - CRADLE * .5, CRADLE).has_point(point)


func on_ground(point: Vector2) -> bool:
	if room == "d06/A2" and _on_lift(point):
		return true
	if room == "d06/A4":
		for block in blocks:
			if point.distance_to(block) < 52:
				return false
	return super.on_ground(point)


func can_place(point: Vector2) -> bool:
	return super.on_ground(point) and on_ground(point)


func update_board(delta: float) -> void:
	match room:
		"d06/A2": _ferry()
		"d06/A4": _counterweights()
		"d06/A5":
			hoist = Vector2(581 + 99 * sin(beat * 1.15), 368 + 164 * sin(beat * .92))
			if beat >= hoist_signal:
				field.launch(1, hoist, &"hoist", 0, &"environment")
				hoist_signal += 2.0
	walk()
	for bird in birds:
		_flight(bird, delta)
	if room != "d06/A5":
		leave_through_exit()


func _ferry() -> void:
	var previous_lift := hoist
	carried = _on_lift(previous) and not super.on_ground(previous)
	var phase := fposmod(beat, 8.0)
	var ratio := smoothstep(1.48, 3.78, phase) - smoothstep(5.48, 7.78, phase)
	hoist.x = lerpf(477, 696, ratio)
	if beat >= hoist_signal:
		field.launch(1, hoist - Vector2(40, 0), &"cart", 0, &"environment")
		hoist_signal += 4.0
	if carried:
		var delta := hoist - previous_lift
		previous += delta
		player.position += delta


func _counterweights() -> void:
	if beat >= hoist_signal:
		var which := step_signal % 2
		field.launch(1, PULLEYS[which], StringName("chain%d" % which), 0, &"environment")
		hoist_signal += 1.5
		step_signal += 1
	var phase := fposmod(beat, 3.0)
	for i in 2:
		var t := fposmod(phase - 1.5 * i, 3.0)
		var y := 144 + 446 * (smoothstep(.85, 2.05, t) - smoothstep(2.24, 2.88, t))
		blocks[i].y = y if i == 0 else 734 - y
		var point := blocks[i]
		var close := point.distance_to(previous) < 58.0
		if feedback.touch(i, close):
			player.take_hit(4)
			game.sound.emit("weight")
		if close:
			var side := 1.0 if previous.x > point.x else -1.0
			previous.x = point.x + 59 * side
			player.position.x = previous.x


func _flight(bird: Dictionary, delta: float) -> void:
	var elapsed := beat - float(bird.began)
	var large: bool = bird.large
	var span := 77.0 if large else 52.0
	if bird.hp > 0 and bird.phase != "retreat":
		touch_target(bird, 38 if large else 24)
		if bird.hp <= 0:
			bird.phase = "retreat"
			bird.began = beat
			bird.from = bird.p
			bird.heading = Vector2(bird.p).direction_to(PIER)
			bird.attack = false
			# Хозяйка сдалась, она жива и возвращается к кладке.
			if large:
				displaced = beat
				hud.hint("Села у гнезда. Лезть к ней больше не стану.")
			return
	match bird.phase:
		"watch":
			bird.heading = Vector2(bird.p).direction_to(player.position)
			if elapsed > (1.84 if large else .51):
				bird.phase = "hover"
				bird.start = bird.p
				bird.began = beat
				bird.struck = false
		"hover":
			if elapsed < .48:
				bird.target = player.position
			var target := Vector2(bird.target)
			var direction := Vector2(bird.start).direction_to(target)
			if large:
				direction = Vector2(-.18, 1.0 if target.y < 392 else -1.0).normalized()
			if direction.is_zero_approx():
				direction = Vector2.RIGHT
			bird.heading = direction
			var top := target - direction * (287 if large else 211)
			bird.p = Vector2(bird.start).lerp(top, smoothstep(0, 1.08, elapsed)) + direction.orthogonal() * bird.lead * sin(PI * minf(elapsed / 1.05, 1)) * 55
			bird.height = smoothstep(0, .57, elapsed)
			bird.shadow = Vector2(bird.start).lerp(target, smoothstep(0, .74, elapsed))
			if elapsed > 1.32:
				bird.phase = "dive"
				bird.began = beat
				bird.from = top
				bird.end = target + direction * (166 if large else 61)
				game.sound.emit("cloth")
		"dive":
			var time := .76 if large else .51
			var k := minf(1, elapsed / time)
			bird.p = Vector2(bird.from).lerp(bird.end, k)
			bird.height = 1.0 - smoothstep(0, .36, k)
			bird.attack = k > .31
			var tip: Vector2 = bird.p + bird.heading * span
			if bird.attack and not bird.struck and player.position.distance_to(tip) < (49 if large else 34):
				bird.struck = true
				player.take_hit(8 if large else 5)
			if k == 1.0:
				bird.phase = "return"
				bird.began = beat
				bird.attack = false
		"return":
			var pos := Vector2(bird.p)
			var along := pos.direction_to(bird.home)
			var side: Vector2 = along.orthogonal() * bird.lead * (1 - smoothstep(0, .56, elapsed))
			bird.heading = (along + side).normalized()
			bird.p = pos.move_toward(bird.home, delta * 519) + side * delta * 246
			bird.height = .42 * sin(PI * minf(elapsed, 1))
			if pos.distance_to(bird.home) < 17:
				bird.phase = "watch"
				bird.began = beat
				bird.p = bird.home
		"retreat":
			var destination := PIER if large else Vector2(1190, 98)
			bird.p = Vector2(bird.from).lerp(destination, smoothstep(0, 1.09, elapsed))
			if large and elapsed > 1.16:
				game.finish()


func _draw() -> void:
	draw_texture_rect(plate, AREA, false)
	if room in ["d06/A2", "d06/A4", "d06/A5"]:
		_lines()
	for deck in platforms:
		var horizontal := deck.size.x > 2 * deck.size.y
		var vertical := deck.size.y > 2 * deck.size.x
		var part := BEAM if horizontal or vertical else SQUARE
		var extent := Vector2(deck.size.y, deck.size.x) if vertical else deck.size
		paint(WOOD, deck.get_center(), extent, PI * .5 if vertical else 0.0, Color.WHITE, part, 9.0)
	if room == "d06/A5":
		paint(WOOD, PIER, Vector2.ONE * 128, 0, Color.WHITE, NEST)
	else:
		light_exit(passage, Vector2.RIGHT)
	if room == "d06/A2":
		paint(WOOD, hoist, CRADLE + Vector2(17, 20), 0, Color.WHITE, STONE, 11)
		lens(COBALT, hoist - Vector2(40, 0), 41, ICE, 1 - smoothstep(0, .63, hoist_signal - beat))
	if room == "d06/A4":
		for i in 2:
			lens(COBALT, PULLEYS[i], 57, ICE, 1 - smoothstep(0, .52, hoist_signal - beat + (1.5 if step_signal % 2 != i else 0.0)))
			paint(WOOD, blocks[i] + feedback.kick(i), Vector2.ONE * 140,
					.02 * sin(beat * 5), feedback.tint(i), LOAD, 13)
	if room == "d06/A5":
		paint(WOOD, hoist, Vector2.ONE * 83, .04 * sin(beat * 5), Color.WHITE, LOAD)
		lens(COBALT, hoist, 49, ICE, 1 - smoothstep(0, .66, hoist_signal - beat))
	for bird in birds:
		_draw_bird(bird)
	super._draw()


func _lines() -> void:
	if room == "d06/A2":
		for y in [331, 405]:
			paint(WOOD, Vector2(586, y), Vector2(512, 16), 0, Color.WHITE, ROPE)
	else:
		var points := blocks.duplicate() if room == "d06/A4" else [hoist]
		for point in points:
			paint(WOOD, Vector2(point.x, 364), Vector2(687, 16), PI * .5, Color.WHITE, ROPE)


func _draw_bird(bird: Dictionary) -> void:
	var frame := 0 if floori(beat * 6) % 2 == 0 else 1
	if bird.phase == "watch" or (bird.large and bird.hp == 0 and beat - displaced > 1.0):
		frame = 3
	elif bird.phase == "dive":
		frame = 2
	var part: Rect2 = BIRD[frame]
	var size := part.size * (159.0 if bird.large else 107.0) / part.size.y
	var at := Vector2(bird.p) + feedback.kick(bird.id)
	var direction := Vector2(bird.heading).angle() + PI * .5
	var mirror: bool = bird.lead < 0
	var shadow := Vector2(bird.shadow) if bird.phase == "hover" else at + Vector2(-5, 6)
	var height := float(bird.height)
	Surf.glow(self, shadow, Vector2(104, 76), Color("171327", .42 + height * .37))
	Surf.paint(self, SWIFTS, part, shadow, size * (1 + height * .24), Color("160d22a4"), direction, mirror)
	Surf.paint(self, SWIFTS, part, at, size * (1 + height * .21), feedback.tint(bird.id), direction, mirror)
	if bird.large:
		bar(bird, 74)
