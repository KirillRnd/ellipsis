extends RefCounted

## Береговые стычки проходят в координатах реки.
## Прицелы солдат и все удары направлены вдоль тропы, не в фарватер.
const River := preload("res://scripts/chapter/r26/combat/RiverCourse.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const MEN := preload("res://assets/chapter/r26/combat/troops.png")
const PRINCE := preload("res://assets/chapter/r26/combat/golden.png")
const CRON := preload("res://assets/actors/chapter/cron_topdown.png")
const RAHN := preload("res://assets/actors/rahn/rahn_move_sheet.png")
const BANKS := [
	[Vector2(12, 513), Vector2(214, 432), Vector2(208, 297), Vector2(30, 173), Vector2(219, 93)],
	[Vector2(19, 572), Vector2(204, 605), Vector2(21, 489), Vector2(211, 489), Vector2(28, 90)],
	[Vector2(207, 605), Vector2(13, 513), Vector2(196, 429), Vector2(21, 297), Vector2(211, 240), Vector2(28, 151)]
]
const WARM := Color("ff824d")
const COLD := Color("60caff")
const LIGHT := Color("fff7a4")

var section := 0
var bearing := Vector2.DOWN
var followed := false
var intensity := 0.0


func _at(course, where: Vector2) -> Vector2:
	return Vector2(River.AREA.position.x + where.x * River.SCALE, course.WATERLINE + (where.y - course.row) * River.SCALE)


func step(course, delta: float) -> void:
	if section != 1: return
	var eye := _at(course, Vector2(32, 545))
	var sight := eye.direction_to(course.player.position)
	if eye.y >= 192:
		var turn := rotate_toward(bearing.angle(), sight.angle(), delta * 1.94)
		bearing = Vector2.from_angle(turn)
		intensity = smoothstep(197, 445, eye.y)
		followed = followed or (intensity >= .95 and bearing.dot(sight) >= .9)


func paint(course) -> void:
	for i in BANKS[section].size():
		var bank := _at(course, BANKS[section][i])
		if bank.y < 24 or bank.y > 785: continue
		var cycle: float = course.beat * .53 + i * .63
		var step_side := sin(cycle * TAU)
		var walk := 9 * step_side
		var retreat := section == 2
		var red := bank + Vector2(13, -48 + walk - (37 if retreat else 0))
		var blue := bank + Vector2(-7, 51 - walk)
		var phase := fposmod(cycle, 1)
		var target := Vector2.DOWN if not retreat else Vector2.UP
		_soldier(course, red, target, phase < .13 and not retreat, false)
		_soldier(course, blue, Vector2.UP, phase > .48 and phase < .68, true)
		if section == 0 and i in [3, 4]:
			var p := blue + Vector2(-43 if i == 4 else 36, 34)
			_gold(course, p, Vector2.UP, false)
		if not retreat:
			_shot(course, red, blue, phase * 2.0, WARM)
		_shot(course, blue, red, (phase - .51) * 2.0, COLD)
	if section == 0:
		_soldier(course, _at(course, Vector2(173, 246)), Vector2.LEFT, true, true)
	elif section == 1:
		# Рахн в последний раз виден до острова. За ним остаются
		# только бегущие Красные, без сцены гибели на глазах гребца.
		var chief := _at(course, Vector2(198, 538))
		var cron := _at(course, Vector2(205, 563))
		if chief.y > -12 and chief.y < 739:
			var stride := floori(course.beat * 5)
			_actor(course, RAHN, Rect2(stride % 4 * 288, 0, 288, 288), chief, 104, PI)
			var cell := CRON.get_size() * Vector2(.5, 1)
			_actor(course, CRON, Rect2(Vector2(cell.x * (stride % 2), 0), cell), cron, 90, 0)
			_shot(course, cron, chief, fposmod(course.beat, 1), COLD)
		var knight := _at(course, Vector2(32, 545))
		if knight.y > -28 and knight.y < 791:
			_gold(course, knight, bearing, true)
			for side in [-1, 1]:
				var lamp: Vector2 = knight + bearing.orthogonal() * side * 27.0 + bearing * 15
				var range_to := knight.distance_to(course.player.position)
				var axis := bearing.rotated(side * .075)
				var length := clampf(range_to, 40, 510) * intensity
				var pool := lamp + axis * length
				Surf.glow(course, lamp, Vector2.ONE * 83, LIGHT)
				if length > 0:
					Surf.glow(course, lamp.lerp(pool, .5), Vector2(length * 1.49, 66), Color(LIGHT, intensity * .41), axis.angle())
					Surf.glow(course, pool, Vector2(117, 67), Color(LIGHT, intensity * .88), axis.angle())
	elif section == 2:
		var knight := _at(course, Vector2(184, 96))
		if knight.y > 0:
			_gold(course, knight, Vector2.LEFT, true)
			for side in [-1, 1]:
				var lamp := knight + Vector2(-18, side * 28)
				Surf.glow(course, lamp, Vector2.ONE * (85 + 9 * cos(course.beat * 3)), LIGHT)


func _actor(course, image: Texture2D, area: Rect2, place: Vector2, width: float, angle: float) -> void:
	Surf.paint(course, image, area, place + Vector2(-3, 5), Vector2.ONE * width, Color("2011269c"), angle)
	Surf.paint(course, image, area, place, Vector2.ONE * width, Color.WHITE, angle)


func _soldier(course, p: Vector2, axis: Vector2, casting: bool, blue: bool) -> void:
	var cell := MEN.get_size() / Vector2(4, 2)
	var frame := 3 if casting else 1 + floori(course.beat * 4) % 2
	var source := Rect2(Vector2(frame, 1 if blue else 0) * cell, cell)
	_actor(course, MEN, source, p, 67, axis.angle() + PI * .5)


func _gold(course, p: Vector2, axis: Vector2, commander: bool) -> void:
	var cell := PRINCE.get_size() / Vector2(4, 2)
	var frame := 3 if commander else 1 + floori(course.beat * 4) % 2
	_actor(course, PRINCE, Rect2(Vector2(frame, 1 if commander else 0) * cell, cell),
			p, 113 if commander else 81, axis.angle() + PI * .5)


func _shot(course, a: Vector2, b: Vector2, progress: float, color: Color) -> void:
	if progress < 0 or progress > 1: return
	var axis := a.direction_to(b)
	var p := a.lerp(b, progress)
	var angle := axis.angle()
	var hue := Color(color, sin(PI * progress))
	Surf.glow(course, p, Vector2(68, 109), hue, angle)
	course.draw_arc(a, a.distance_to(p), angle - .49, angle + .49, 23, hue, 3.0, true)
	var hit := smoothstep(.7, 1, progress)
	Surf.glow(course, b, Vector2.ONE * 106, Color(color, hit))
