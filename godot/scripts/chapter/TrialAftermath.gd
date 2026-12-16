extends RefCounted

## Между окончанием испытания и крупным планом остаются его конструкции.
## Точки, предметы и действующих лиц поверх них рисует ChapterCanvas.
const SHADOW := Color("24192166")
const WOOD := Color("59372a")
const BRASS := Color("cf9a54")
const STEEL := Color("536274")


static func draw(canvas: Control, room_id: String) -> void:
	var c = canvas
	match room_id:
		"treasure":
			# Швартовы сходятся на салазках, у самого груза видны полозья.
			for side in [-1, 1]:
				var runner := Vector2(626 + side * 47, 205)
				var mooring := Vector2(610 + side * 233, 387 + side * 46)
				_timbers(c, runner - Vector2(0, 40), runner + Vector2(0, 49), 16)
				_cable(c, runner + Vector2(0, 35), mooring, 38)
				_cable(c, mooring, Vector2(528 + side * 340, 620), 43)
				c.figure("rope", mooring, Vector2(95, 74))
		"siege":
			var down: bool = c.host.model.did("bridge")
			var end := Vector2(523, 576 if down else 524)
			_cable(c, Vector2(251, 184), end, 16 if down else 73)
			c.figure("winch", Vector2(248, 172), Vector2(68, 84))
			c.draw_rect(Rect2(507, 564, 179, 49), Color("362836b8"))
			for i in 8:
				var p := Vector2(518 + i * 22, 560)
				_timbers(c, p, p + Vector2(0, 62 if down else -38), 21)
			_beam(c, Vector2(504, 560), Vector2(687, 560), 7, STEEL)
			var edge := 622 if down else 522
			c.focus.surface("siege.01", PackedVector2Array([Vector2(507,560), Vector2(507,edge),
				Vector2(683,edge), Vector2(683,560)]))
			if not down:
				c.figure("rope", Vector2(680, 578), Vector2(66, 50))
		"sluice":
			# Две половины затвора разошлись. Тяги остаются у пульта.
			for side in [-1, 1]:
				var p := Vector2(1033, 379 + side * 78)
				_beam(c, Vector2(586, 174), p, 6, STEEL)
				_timbers(c, p - Vector2(0, 24), p + Vector2(0, 24), 43)
				c.figure("blocks", p, Vector2(69, 53), Color("bcc9dc"))
				c.focus.fixture("sluice.01", "blocks", p, Vector2(69,53), "sluice/" + str(side))
			_beam(c, Vector2(586, 174), Vector2(353, 369), 5, STEEL)
			_lamp(c, Vector2(382, 340))
			_lamp(c, Vector2(1027, 344))
		"traces":
			# Разобранный настил обрывается у опоры с парными насечками.
			for i in [0, 1, 2, 4, 7, 8, 11]:
				var a := Vector2(144 + i * 31, 188 + i * 26)
				var b := a + Vector2(108, -66 + (i % 3) * 12)
				_timbers(c, a, b, 21, Color("889094"))
				if i in [2, 7]:
					var along := a.direction_to(b)
					var across := along.orthogonal() * 6
					for side in [-1, 1]:
						var mark: Vector2 = a.lerp(b, 0.5) + along * (3 * side)
						c.draw_line(mark - across, mark + across, Color("dcc498"), 3, true)
			c.figure("blocks", Vector2(212, 140), Vector2(146, 83), Color("c6d3ea"))
			c.focus.fixture("traces.01", "blocks", Vector2(212,140), Vector2(146,83))
		"vault":
			_timbers(c, Vector2(145, 531), Vector2(231, 531), 37)
			c.figure("blocks", Vector2(184, 532), Vector2(120, 71))
			c.focus.fixture("vault.01", "blocks", Vector2(184,532), Vector2(120,71))
			for side in [-1, 1]:
				var foot := Vector2(833 + side * 31, 558)
				_timbers(c, foot, foot + Vector2(67, -207), 13)
				_cable(c, foot, Vector2(731, 594), 12)
			for i in 8:
				var rung := Vector2(805 + 8 * i, 547 - i * 25)
				_timbers(c, rung, rung + Vector2(62, 0), 10)
			c.figure("rope", Vector2(733, 590), Vector2(76, 57))
			c.focus.fixture("vault.02", "rope", Vector2(733,590), Vector2(76,57))
		"varn":
			var hatch := Vector2(707, 601)
			for i in 4:
				var p := hatch + Vector2(-40, -15 + 10 * i)
				_beam(c, p, p + Vector2(80, 0), 10, STEEL)
			c.draw_arc(hatch, 10, 0, TAU, 22, BRASS, 4, true)
			c.focus.surface("varn.03", PackedVector2Array([hatch + Vector2(-40,-20),
				hatch + Vector2(40,-20), hatch + Vector2(40,20), hatch + Vector2(-40,20)]))
			if c.host.model.did("light"):
				c.draw_colored_polygon(PackedVector2Array([hatch + Vector2(-38, 0), hatch + Vector2(38, 0),
					Vector2(639, 292), Vector2(426, 345)]), Color("fff4b531"))
			for i in 11:
				var p := Vector2(586, 379) + Vector2.from_angle(2.4 * i) * (31 + i * 5)
				var shard := PackedVector2Array([p, p + Vector2(3, -8), p + Vector2(4 + i, 5)])
				c.draw_colored_polygon(shard, Color("dceffff0"))
				if i >= 5: c.focus.surface("varn.01", shard, "shard/" + str(i))
		"battle":
			for post in [Vector2(333, 366), Vector2(849, 407)]:
				_beam(c, post, Vector2(586, 395), 11, STEEL)
				c.figure("blocks", post, Vector2(120, 67), Color("babccf"))
			_cable(c, Vector2(333, 366), Vector2(323, 467), 9)
		"race":
			for offset in [-9.0, 9.0]:
				var marks := PackedVector2Array()
				for i in 50:
					var turn := float(i) * PI / 88
					marks.append(Vector2(580, 360) + Vector2((382 + offset) * cos(turn), (209 + offset) * sin(turn)))
				c.draw_polyline(marks, Color("7d503446"), 5, true)
			_timbers(c, Vector2(913, 431), Vector2(908, 331), 13)
			c.draw_circle(Vector2(282, 260), 41, Color("ffe18949"))
		"fight":
			_cable(c, Vector2(454, 470), Vector2(558, 411), 12)
			for side in [-1, 1]:
				var p := Vector2(576 + side * 73, 426)
				_beam(c, p - Vector2(0, 122), p + Vector2(0, 67), 9, STEEL)
				_lamp(c, p - Vector2(0, 106))


static func _lamp(c, at: Vector2) -> void:
	c.draw_circle(at, 29, Color("ffe18932"))
	c.figure("lamp", at, Vector2(26, 43))


static func _beam(c, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	c.draw_line(a + Vector2(1, 4), b + Vector2(1, 4), SHADOW, width + 4, true)
	c.draw_line(a, b, color.darkened(0.47), width + 2, true)
	c.draw_line(a, b, color, width, true)
	c.draw_line(a, b, Color("f5dabd64"), 1.5, true)


static func _timbers(c, a: Vector2, b: Vector2, width: float, tint := Color("c7a582")) -> void:
	var length := a.distance_to(b)
	var plank: Texture2D = c.texture(c.art.backgrounds.vault)
	c.draw_set_transform(a - c.position, (b - a).angle())
	var area := Rect2(0, -width * 0.5, length, width)
	c.draw_rect(area.grow(3), SHADOW)
	c.draw_texture_rect_region(plank, area, Rect2(383, 234 + int(a.x) % 147, length, width), tint)
	c.draw_rect(area, Color(WOOD, 0.79), false, 1.5, true)
	for x in [6, length - 6]:
		c.draw_circle(Vector2(x, 0), 2.2, WOOD)
	c.draw_set_transform(-c.position)


static func _cable(c, a: Vector2, b: Vector2, sag: float) -> void:
	var cable := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16
		cable.append(a.lerp(b, t) + Vector2(0, sag * 4 * t * (1 - t)))
	c.draw_polyline(cable, SHADOW, 9, true)
	c.draw_polyline(cable, WOOD, 6, true)
	c.draw_polyline(cable, BRASS, 2.5, true)
