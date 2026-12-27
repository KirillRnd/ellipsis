extends "res://scripts/chapter/r26/combat/FrontBoard.gd"

const COURT := preload("res://assets/chapter/r26/combat/well01.png")
const WALK := preload("res://assets/chapter/r26/combat/well02.png")
const GLASS := preload("res://assets/chapter/r26/combat/well03.png")
const HALL := preload("res://assets/chapter/r26/combat/well04.png")
const DEAD := preload("res://assets/chapter/r26/combat/wardens.png")
const VARN := preload("res://assets/actors/chapter/varn_topdown.png")
const TILES := preload("res://assets/chapter/r26/combat/dredge_cut.png")
const CENTERS := [Vector2(317, 283), Vector2(452, 476), Vector2(519, 266),
		Vector2(623, 506), Vector2(734, 436), Vector2(787, 292)]
var broken: Array[Vector2] = []
var duel := false
var guard: Dictionary
var rifle := PI
var bearings := Vector2.ZERO
var pursuit := 0.0
var angle_covered := .0


func setup() -> void:
	var start := Vector2(174, 366)
	var exit := Vector2(1009, 365)
	duel = room == "d07/B6"
	match room:
		"d07/A1":
			layout(COURT, start, exit, [Rect2(145, 193, 875, 345), Rect2(243, 145, 697, 425)])
			broken.assign([Vector2(386, 273), Vector2(743, 447)])
		"d07/A2":
			layout(WALK, start, exit, [Rect2(148, 336, 884, 61)])
			broken.assign([Vector2(916, 350)])
		"d07/A3":
			layout(GLASS, start, Vector2(826, 366), [Rect2(143, 191, 677, 342), Rect2(289, 163, 522, 395)])
			broken.assign([Vector2(461, 254), Vector2(695, 461), Vector2(743, 298)])
		"d07/B6":
			layout(HALL, Vector2(292, 367), exit, [Rect2(192, 242, 781, 245),
					Rect2(316, 161, 526, 410)])
			guard = person("varn", Vector2(801, 370), 133)
			guard.next = .75
			bearings = CENTER
	hud.title = "Варн" if duel else "Световой колодец   ·   " + str(game.rules.title)


func update_board(delta: float) -> void:
	walk()
	if not duel:
		leave_through_exit()
		return
	# Варн бежит по восьмёрке, постепенно смещая её к противнику.
	# У следующего фронта сохраняется свой номер даже с той же винтовкой.
	var center := player.position.lerp(CENTER, .63)
	bearings = bearings.move_toward(center, delta * 82.0)
	pursuit = move_toward(pursuit, 0.0, delta * 1.37)
	angle_covered += delta / T * (.55 + .33 * pursuit)
	var cycle := angle_covered
	var flank := Vector2(sin(cycle * .5), cos(cycle)) * pursuit * 33
	guard.p = bearings + Vector2(201 * cos(cycle), 132 * sin(2 * cycle)) + flank
	if not on_ground(guard.p):
		guard.p.x = clampf(guard.p.x, 319, 837)
		guard.p.y = clampf(guard.p.y, 168, 565)
	var look := player.position + player.velocity.limit_length(211.0) * (.43 if guard.shots % 3 == 2 else .0)
	var turn := Vector2(guard.p).angle_to_point(look)
	rifle = rotate_toward(rifle, turn, delta * 8.6)
	if touch_target(guard, 31) >= 5:
		pursuit = 1.0
	if guard.hp == 0:
		game.sound.emit("release")
		game.finish()
	elif beat >= guard.next:
		var muzzle := Vector2(guard.p) + Vector2.from_angle(rifle) * 38
		field.launch(4, muzzle, StringName("varn/%d" % guard.shots), rifle)
		guard.last = beat
		guard.shots += 1
		guard.next += 2.0 if guard.hp > guard.max_hp * .45 and guard.shots % 4 == 0 else 1.0


func _draw() -> void:
	draw_texture_rect(plate, AREA, false)
	if duel:
		var dead: bool = guard.hp <= 0
		var ready: bool = not dead and (guard.next - beat <= .26 or beat - guard.last < .14)
		var pulse: float = 1.0 - smoothstep(.0, .51, guard.next - beat)
		var at := Vector2(guard.p) + feedback.kick(guard.id)
		var angle := rifle
		if dead:
			var fall := smoothstep(0, .63, finished)
			angle += fall * 1.39
			at += Vector2(-14, 14) * fall
			pulse = 0.0
		else:
			at += Vector2(0, 3 * sin(beat * 15))
			at -= Vector2.from_angle(rifle) * 6 * (1.0 - smoothstep(0, .16, beat - guard.last))
		_gunner(at, angle, ready, feedback.tint(guard.id).lerp(Color("75717a"), minf(1, finished * 1.5)))
		if not dead:
			var muzzle := at + Vector2.from_angle(rifle) * 41
			Surf.glow(self, muzzle, Vector2(91, 83), Color(Color("ffec55"), pulse))
			bar(guard, 44, true)
	else:
		_still()
	super._draw()


func _still() -> void:
	var high := room == "d07/A2"
	var number := 3 if room == "d07/A1" else 6
	var size := Vector2.ONE * (61 if high else 104)
	var tone := Color("55596f9a") if high else Color("acabbd")
	for i in number:
		var p := Vector2(CENTERS[i])
		if high:
			p.y += 52 if p.y > 368 else -54
		if room == "d07/A3":
			p += Vector2(14 * sin(i * 3.2), 34 * cos(i * 2.55))
		var cell := DEAD.get_size() / Vector2(4, 2)
		var part := Rect2(Vector2(3, 0) * cell + Vector2(2, 2), cell - Vector2(5, 5))
		paint(DEAD, p, size, i * 2.092 - .63, tone, part)
		if not high and i % 2 == 0:
			paint(TILES, p + Vector2(30, 30), Vector2(67, 59), .33 * i, tone, Rect2(1031, 516, 492, 485))
	for i in broken.size():
		var p := broken[i]
		var phase := fposmod(beat * .87 + i * 1.29 + .1, 2.58)
		var pulse := (.81 + .19 * sin(phase * 82)) * (1.0 - smoothstep(.06, .46, phase))
		paint(COBALT, p, Vector2.ONE * 42, .61, Color("7a8695"))
		Surf.glow(self, p, Vector2(241, 150), Color(ICE, .09 + .65 * pulse))
		Surf.glow(self, p, Vector2.ONE * 41, Color(Color.WHITE, .86 * pulse))
	if room == "d07/A3":
		_gunner(Vector2(968, 345), PI - .08, false, Color("bebaacde"))
		Surf.glow(self, Vector2(934, 365), Vector2(177, 324), Color("85bdf84f"))
	else:
		light_exit(passage, Vector2.RIGHT, .45)


func _gunner(at: Vector2, angle: float, firing: bool, tone: Color) -> void:
	var part := Rect2(887 if firing else 0, 0, 887, 887)
	paint(VARN, at, Vector2.ONE * 130, angle + PI * .5, tone, part)
