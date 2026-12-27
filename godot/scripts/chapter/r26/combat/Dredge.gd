extends "res://scripts/chapter/r26/combat/FrontBoard.gd"

const DECK := preload("res://assets/chapter/r26/combat/barge.png")
const PIT := preload("res://assets/chapter/r26/combat/sluice03.png")
const PARTS := preload("res://assets/chapter/r26/combat/dredge_cut.png")
const BODY := Rect2(1, 0, 509, 509)
const ARM := Rect2(514, 159, 507, 175)
const SCOOP := Rect2(1027, 0, 508, 509)
const FOOT := Rect2(0, 515, 510, 507)
const BLOCK := Rect2(1029, 517, 496, 491)
const BOW := Vector2(247, 361)
const ROCKS := [Vector2(435, 239), Vector2(667, 476)]
const PERIOD := 3.75
var barge := false
var drive: Dictionary
var hull := Vector2(640, 359)
var legs: Array[Vector2] = []
var jammed := -1
var turn := .0
var stroke := -1
var landed := false
var aim := Vector2.ZERO
var swing := PI
var reach := 192.0
var lift := 0.0
var bucket: Vector2
var struck := false
var next_blue := .5
var contact := false
var last_landing := -1.0


func setup() -> void:
	barge = game.rules.sources[0].get("mount", "") == "barge"
	if barge:
		layout(DECK, Vector2(364, 371), Vector2.ZERO, [Rect2(266, 259, 569, 191)])
		hud.instruction = "Ковш достаёт до самого борта. Красное стекло на приводе поворачивается вместе с ним."
	else:
		layout(PIT, Vector2(261, 375), Vector2.ZERO, [Rect2(204, 201, 632, 331)])
		hud.instruction = "Каждый шаг даёт волну. Можно направить её в красное стекло."
	drive = person("drive", hull + Vector2.UP * 60, 54)
	legs.assign([hull + Vector2(0, -117), hull + Vector2(0, 117)])
	bucket = hull + Vector2.LEFT * reach
	aim = origin
	hud.title = "Землечерпалка"


func on_ground(point: Vector2) -> bool:
	if not super.on_ground(point):
		return false
	if not barge:
		for rock in ROCKS:
			if point.distance_to(rock) < 47:
				return false
	return true


func update_board(_delta: float) -> void:
	walk()
	var phase := fposmod(beat, PERIOD)
	var cycle := floori(beat / PERIOD)
	if cycle != stroke:
		stroke = cycle
		landed = false
		struck = false
		aim = player.position
		contact = false
	if barge:
		_boat()
	else:
		_step_floor(phase)
	_scoop(phase)
	drive.p = hull + Vector2.UP.rotated(turn) * 58.0
	touch_target(drive, 32)
	if drive.hp <= 0:
		game.sound.emit("weight")
		game.finish()


func _boat() -> void:
	hull = Vector2(646 + 55 * sin(beat * .47), 360 + 36 * cos(beat * .83))
	turn = sin(beat * .86) * 1.19
	if beat >= next_blue:
		field.launch(1, BOW, &"bow", 0, &"environment")
		next_blue += 2.0


func _step_floor(phase: float) -> void:
	var leg := stroke % 2 if jammed < 0 else 1 - jammed
	var stride := smoothstep(.08, 1.04, phase)
	if jammed < 0:
		# Вторая опора встаёт вплотную к выступу и остаётся осью поворота.
		var landing := ROCKS[1] if leg == 1 else Vector2(524, 238)
		var start := Vector2(640, 476 if leg == 1 else 242)
		legs[leg] = start.lerp(landing, stride)
		hull = legs[0].lerp(legs[1], .5)
		turn = (legs[1] - legs[0]).angle() - PI * .5
	else:
		turn = .48 + .39 * sin((beat - PERIOD - 1.04) * .81)
		var shaft := Vector2.UP.rotated(-turn) * 236
		legs[leg] = legs[jammed] + shaft
		hull = legs[jammed] + shaft * .5
		turn = -turn
	if not landed and phase >= 1.04:
		landed = true
		last_landing = beat
		game.sound.emit("weight")
		field.launch(1, legs[leg], StringName("leg%d" % leg), 0, &"environment")
		if jammed < 0 and legs[leg].distance_to(ROCKS[leg]) < 30:
			jammed = leg
			game.sound.emit("latch")
			hud.hint("Опору заклинило!")


func _scoop(phase: float) -> void:
	# Пока ковш поднимается, его тень уже на земле. Ведём до
	# середины замаха, затем удар приходится в запомненную точку.
	if phase < .79:
		aim = player.position
	var direction := hull.angle_to_point(aim)
	var extent := clampf(hull.distance_to(aim), 100.0, 345.0)
	var rest := .5 if stroke % 2 == 0 else -.5
	lift = smoothstep(.14, 1.28, phase) * (1.0 - smoothstep(1.44, 1.78, phase))
	var sweep := smoothstep(1.69, 2.42, phase)
	swing = direction + rest * (.68 - 1.36 * sweep)
	reach = lerpf(126, extent, smoothstep(0, 1.3, phase) - smoothstep(2.6, 3.56, phase))
	bucket = hull + Vector2.from_angle(swing) * reach
	contact = phase >= 1.76 and phase < 2.47
	if contact:
		if not struck:
			game.sound.emit("weight")
			struck = true
			feedback.strike(&"bucket")
		if player.position.distance_to(bucket) < 60:
			player.take_hit(7)


func _draw() -> void:
	draw_texture_rect(plate, AREA, false)
	if barge:
		lens(COBALT, BOW, 75, ICE, 1 - smoothstep(0, 1.0, next_blue - beat))
		for y in [192, 530]:
			var p := Vector2(544 + 61 * sin(beat * .47), y)
			Surf.paint(self, Surf.SPRAY, Surf.WAKE, p, Vector2(356, 84), Color("a3e6ee9e"))
	else:
		for rock in ROCKS:
			paint(PARTS, rock, Vector2.ONE * 104, .0, Color.WHITE, BLOCK)
		for i in 2:
			var foot := legs[i]
			_arm(hull, foot)
			paint(PARTS, foot, Vector2.ONE * 106, 0, Color.WHITE, FOOT)
			var pulse := maxf(0, 1 - 2 * (beat - last_landing))
			if i != jammed:
				Surf.glow(self, foot, Vector2.ONE * 137, Color(ICE, pulse))
	Surf.glow(self, bucket, Vector2(124, 112) * (1 + lift * .3),
			Color(Color("44190d"), .7 + .25 * lift), swing)
	var scoop := bucket - Vector2(0, 49 * lift) + feedback.kick(&"bucket")
	var knee := hull.lerp(scoop, .49) + Vector2.from_angle(swing + PI * .5) * (55 - reach * .12)
	_arm(hull, knee)
	_arm(knee, scoop)
	var stop := smoothstep(0, .61, finished)
	paint(PARTS, hull + feedback.kick(drive.id), Vector2.ONE * 194, turn,
			feedback.tint(drive.id).lerp(Color("877267"), stop), BODY)
	Surf.glow(self, drive.p, Vector2.ONE * 81, Color(RED, (1 - stop) * (.66 + .3 * cos(beat * 4))))
	paint(PARTS, scoop, Vector2.ONE * (114 + lift * 29), swing,
			Color.WHITE.lerp(Color("ffcca9"), lift), SCOOP, 3 + lift * 8)
	if contact:
		Surf.paint(self, Surf.SPRAY, Surf.SPLASH, bucket, Vector2(139, 85), Color("f5d69cba"), swing)
	bar(drive, 44, true)
	super._draw()


func _arm(a: Vector2, b: Vector2) -> void:
	paint(PARTS, a.lerp(b, .5), Vector2(a.distance_to(b) + 35, 44), a.angle_to_point(b), Color.WHITE, ARM)
