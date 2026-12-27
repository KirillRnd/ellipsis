extends "res://scripts/chapter/r26/combat/FrontBoard.gd"

const CLAY := preload("res://assets/chapter/r26/combat/sluice01.png")
const HIGH := preload("res://assets/chapter/r26/combat/sluice02.png")
const LOW := preload("res://assets/chapter/r26/combat/sluice03.png")
const PARTS := preload("res://assets/chapter/r26/combat/dredge_cut.png")
const WHEEL := preload("res://assets/arena/mechanisms/wheel.png")
const GATE := Vector2(903, 367)
const PIVOT := Vector2(556, 310)
const PILLARS := [Vector2(697, 304), Vector2(512, 439)]
var posts: Array[Dictionary] = []
var opened_at := -5.0
var repaired := false
var tilt := .0


func setup() -> void:
	var lower := room in ["d04/A6", "d04/A7"]
	var outer := room in ["d04/A1", "d04/A2"]
	layout(CLAY if outer else (LOW if lower else HIGH),
			Vector2(182, 367), Vector2(1009, 367),
			[Rect2(161, 339, 899, 57), Rect2(205, 196, 765 if outer else 655, 340)])
	hud.title = "Старый шлюз   ·   " + str(game.rules.title)
	opened = game.rules.win == "reach"
	repaired = "flag:repaired" in game.facts
	var points: Array[Vector2] = []
	match room:
		"d04/A1":
			points.assign([Vector2(343, 306), Vector2(582, 430), Vector2(813, 280)])
			hud.instruction = "Проход свободен. Пока по камню бегут трещины, я успею отскочить."
		"d04/A2":
			points.assign([Vector2(423, 288), Vector2(730, 425)])
			hud.instruction = "Там, где Красная волна налетает на Синюю, можно проскочить."
		"d04/A3":
			points.assign([Vector2(868, 265)])
			hud.instruction = "Замок связан с Красным. Надо выбить его волнами."
		"d04/A4":
			points.assign([PIVOT + Vector2(96, 0), Vector2(839, 272)])
			hud.instruction = "Можно поймать волну маяка своим Фиолетовым."
		"d04/A5":
			points.assign([Vector2(863, 264)])
			hud.instruction = "Три удара, потом передышка. За камнем их почти не слышно."
		"d04/A6":
			points.assign([Vector2(528, 548)])
			hud.instruction = "Как же я рад, что починил сальник." if repaired else "Течь усилилась. Того и гляди, снесёт к решётке."
		"d04/A7":
			points.assign([Vector2(835, 251), Vector2(836, 484)])
			hud.instruction = "Если погасить хоть одну тягу, камень перестанет трескаться."
	for source in game.rules.sources:
		for i in int(source.count):
			var post := person("%s/%d" % [source.id, i], points[posts.size()], int(source.get("hp", 9)))
			post.blue = source.color == "blue"
			post.locked = post.blue or source.get("invulnerable", false)
			post.next = source.starts[i] if source.has("starts") else 1.0
			post.burst = int(source.get("burst", 1))
			post.pause = int(source.get("pause", 1))
			post.pivot = source.get("mount", "") == "pivot"
			posts.append(post)


func on_ground(point: Vector2) -> bool:
	if not super.on_ground(point):
		return false
	if not opened and point.x >= GATE.x - 39:
		return false
	if room == "d04/A5":
		for pillar in PILLARS:
			if point.distance_to(pillar) < 53:
				return false
	if room == "d04/A6" and point.y > 485 and absf(point.x - 529) < 100:
		return false
	return true


func can_place(point: Vector2) -> bool:
	for post in posts:
		if post.hp > 0 and point.distance_to(post.p) < 40:
			return false
	return super.can_place(point)


func update_board(delta: float) -> void:
	if room == "d04/A6" and not repaired:
		var wash := 1.0 - smoothstep(97, 184, absf(player.position.x - 527))
		player.position.y += (122 + 35 * sin(beat * PI)) * delta * wash
	walk()
	tilt = sin(beat * PI * .5) * .63
	var locks := 0
	for post in posts:
		if post.pivot:
			post.p = PIVOT + Vector2.from_angle(tilt) * 96
		if not post.locked:
			touch_target(post, 30)
			if post.hp > 0:
				locks += 1
		if post.hp <= 0 or beat < post.next:
			continue
		var face := 0.0
		var gap := 0.0
		if room == "d04/A5":
			face = Vector2(post.p).angle_to_point(PILLARS[0])
			gap = .212
		field.launch(1 if post.blue else 6, post.p, StringName(post.id), face,
				&"environment" if post.blue else &"enemy", gap)
		post.shots += 1
		post.last = beat
		post.next += 1.0 + (post.pause if post.shots % post.burst == 0 else 0)
	if not opened and locks == 0:
		opened = true
		opened_at = beat
		game.sound.emit("latch")
	elif not opened and feedback.touch(&"iron", player.position.x > GATE.x - 53):
		game.sound.emit("blocked")
	leave_through_exit()


func _draw() -> void:
	draw_texture_rect(plate, AREA, false)
	if room == "d04/A6":
		_jet()
	if room == "d04/A5":
		for pillar in PILLARS:
			paint(PARTS, pillar, Vector2(98, 97), 0, Color.WHITE, Rect2(1030, 519, 499, 500))
	if room == "d04/A4":
		var arm := Vector2(posts[0].p) - PIVOT
		paint(PARTS, PIVOT + arm * .5, Vector2(136, 50), arm.angle(), Color.WHITE, Rect2(514, 0, 506, 511))
		paint(WHEEL, PIVOT, Vector2.ONE * 61, tilt)
	if game.rules.win == "source":
		_draw_gate()
	if opened:
		light_exit(passage, Vector2.RIGHT)
	for post in posts:
		var pos := Vector2(post.p) + feedback.kick(post.id)
		if post.hp <= 0:
			var fall := smoothstep(0, .52, beat - post.down)
			paint(EMITTER, pos + Vector2(4, 8) * fall, Vector2.ONE * 72, -.23 * fall,
					Color.WHITE.lerp(Color("58474a"), fall))
			continue
		var pulse := maxf(1.0 - smoothstep(0, .65, post.next - beat), 1.0 - smoothstep(0, .36, beat - post.last))
		var tex := COBALT if post.blue else EMITTER
		lens(tex, pos, 74 if post.locked else 82, ICE if post.blue else RED, pulse,
				tilt if post.pivot else 0.0)
		if not post.locked:
			bar(post, 43, true)
	if room == "d04/A6":
		paint(PARTS, Vector2(528, 564), Vector2(183, 118), 0, Color("b8ae98aa"), Rect2(514, 513, 507, 508))
	super._draw()


func _draw_gate() -> void:
	var phase := smoothstep(0, .6, beat - opened_at) if opened else .0
	for side in [-1, 1]:
		var delta := Vector2(0, (47 + phase * 101) * side)
		var at := GATE + delta + feedback.kick(&"iron")
		paint(PARTS, at, Vector2(92, 102), 0, Color.WHITE, Rect2(514, 514, 509, 508))
		paint(WHEEL, GATE + Vector2(57, 199 * side), Vector2.ONE * 53, side * phase * PI)


func _jet() -> void:
	if repaired:
		return
	for i in 12:
		var t := fposmod(beat * .54 + float(i) * .61803, 1.0)
		var off := sin(i * 2.139) * (31 + 89 * t)
		var at := Vector2(540 + off, 181 + 349 * t)
		Surf.paint(self, Surf.SPRAY, Surf.JET, at, Vector2(187, 83), Color(ICE, .59 * sin(PI * t)),
				PI * .5 - off * .002)
	Surf.paint(self, Surf.SPRAY, Surf.SPLASH, Vector2(568, 184), Vector2(145, 86), Color.WHITE, PI * .5)
