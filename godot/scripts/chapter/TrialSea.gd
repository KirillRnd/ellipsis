extends "res://scripts/chapter/TrialBoard.gd"

## У гряды две вехи. На третьей и шестой поперечная пена
## сносит лодку за один такт примерно на ширину прохода.
const COURSES := {
	"": [434.0, 706.0, 492.0, 344.0, 621.0, 856.0, 584.0],
	"11": [751.0, 492.0, 356.0, 621.0, 888.0, 708.0, 437.0],
	"12": [396.0, 594.0, 831.0, 604.0, 383.0, 641.0, 844.0],
	"13": [763.0, 553.0, 838.0, 633.0, 392.0, 574.0, 324.0],
}
const WATERLINE := 480.0
const INTERVAL := 4.0
const FIRST := 3.0
const RATE := 98.0
const FIXTURES := preload("res://chapter/people/fixtures.png")
const SHIP := preload("res://assets/actors/chapter/ship_topdown.png")
const WATER := preload("res://chapter/art/sea.png")
const STANDARD := preload("res://chapter/art/ferry.png")
# Координаты в пространстве рисунка 1280×720. В исходнике судно
# развёрнуто вправо и лежит на непрозрачном пергаменте.
const HULL := [
	Vector2(33, 431), Vector2(49, 268), Vector2(86, 190), Vector2(154, 143),
	Vector2(167, 162), Vector2(194, 146), Vector2(187, 95), Vector2(159, 53),
	Vector2(104, 92), Vector2(105, 26), Vector2(90, 1), Vector2(178, 1),
	Vector2(243, 106), Vector2(296, 93), Vector2(363, 100), Vector2(398, 104),
	Vector2(431, 76), Vector2(441, 102), Vector2(474, 103), Vector2(467, 51),
	Vector2(510, 106), Vector2(661, 123), Vector2(838, 177), Vector2(938, 226),
	Vector2(994, 217), Vector2(977, 258), Vector2(1053, 282), Vector2(1178, 332),
	Vector2(1263, 334), Vector2(1263, 349), Vector2(1171, 359), Vector2(1110, 381),
	Vector2(1055, 400), Vector2(1072, 488), Vector2(1038, 465), Vector2(1011, 474),
	Vector2(959, 474), Vector2(834, 562), Vector2(735, 573), Vector2(511, 624),
	Vector2(439, 632), Vector2(431, 686), Vector2(419, 640), Vector2(230, 641),
	Vector2(174, 620), Vector2(113, 594), Vector2(79, 566), Vector2(54, 489),
]
const ROCKS := [
	[Vector2(0, 418), Vector2(42, 431), Vector2(64, 413), Vector2(88, 410),
		Vector2(104, 426), Vector2(87, 453), Vector2(94, 466), Vector2(40, 481),
		Vector2(18, 507), Vector2(0, 498)],
	[Vector2(1165, 126), Vector2(1202, 99), Vector2(1239, 87), Vector2(1279, 76),
		Vector2(1279, 171), Vector2(1236, 166), Vector2(1214, 143), Vector2(1181, 161)],
	[Vector2(1148, 599), Vector2(1164, 567), Vector2(1216, 556), Vector2(1252, 531),
		Vector2(1278, 541), Vector2(1278, 623), Vector2(1213, 642), Vector2(1172, 614)],
]
const CENTERS := [Vector2(50, 455), Vector2(1222, 124), Vector2(1215, 585)]

var channel: Array
var song: String
var misses := 0
var reflector := false
var next_wave := 0.0
var marks := {}
var lean := 0.0
var foam_shift := 0.0
var drift := 0.0
var scrape_side := 0.0
var hull_texture: Texture2D = SHIP


func setup() -> void:
	origin = Vector2(584, WATERLINE)
	player.set_movement_bounds(Rect2(264, WATERLINE, 743, 0))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Игровой корабль в десять раз меньше рисунка. Берём отдельную копию
	# для отрисовки, иначе канаты и доски мерцают при повороте.
	var deck := SHIP.get_image()
	if deck != null and (not deck.is_compressed() or deck.decompress() == OK):
		deck.resize(208, 117, Image.INTERPOLATE_LANCZOS)
		hull_texture = ImageTexture.create_from_image(deck)
	song = game.song if game.song in COURSES else ""
	channel = COURSES[song]
	reflector = "reflector" in flags
	match song:
		"11":
			hud.title += "   ·   Хор кормчих"
			hud.instruction = "Ведите судно в просвет. Перед третьей грядой отпустите румпель в такт песне. Гребцы удержат курс."
		"12":
			hud.title += "   ·   По створу мысов"
			hud.instruction = "Совместите огни на одной линии с носом судна. В створе кормчие сами выправляют снос."
		"13":
			hud.title += "   ·   Без песни"
			hud.instruction = "Ищите разрывы в пене между камнями. На каждой третьей гряде резко тянет вбок."
		_:
			hud.title += "   ·   Портовый фарватер"
			hud.instruction = "Держите нос судна между буями. Пена укажет, куда вас сносит. Третья пробоина сорвёт высадку."


func _until(i: int) -> float:
	return FIRST + i * INTERVAL - beat


func _foam_y(i: int) -> float:
	return WATERLINE - _until(i) * RATE


func _width() -> float:
	return (80.0 if song == "" else 66.0) + (14.0 if reflector else 0.0)


func _buoy_offset() -> float:
	# Допуск считается от оси корабля, а не от обшивки борта.
	return _width() + 34.0


func _surge() -> bool:
	return index % 3 == 2 and _until(index) <= 1.5


func _aligned() -> bool:
	return absf(player.position.x - channel[index]) <= 36.0


func _current(at: float) -> float:
	var current := 47.0 * sin(at * 1.18)
	if index % 3 == 2:
		var phase := clampf((at - (FIRST + index * INTERVAL - 1.5)) / 1.5, 0.0, 1.0)
		current += (141.0 if index == 2 else -141.0) * sin(phase * PI)
	return current


func _describe() -> void:
	hud.objective = "Проведите судно через гряды   %d / %d" % [index, channel.size()]
	hud.sea_drift = "Прямо" if absf(drift) < 14 else ("← Влево" if drift < 0 else "Вправо →")
	hud.sea_gear = "На воде пробка" if "float" in flags else ""
	if reflector:
		hud.sea_gear = "Вехи горят"
		hud.controls = "Проведите судно по светлой воде между огнями."
	elif next_wave > beat:
		hud.sea_gear = "Волна идёт"
	match song:
		"11":
			hud.sea_cue = ["Мыс за мысом…", "…глаз за глазом!", "Пропусти пену!"][index % 3]
		"12":
			hud.sea_cue = "В створе" if _aligned() else ("Левее" if channel[index] < player.position.x else "Правее")
		"13":
			hud.sea_cue = "Боковая пена!" if _surge() else "По пене"
		_:
			hud.sea_cue = "Боковая пена!" if _surge() else "Между буями"


func signal_buoy() -> void:
	if reflector or beat < next_wave:
		return
	field.fire_external(field.devices[0].color_index, player.position, &"ship", 0, &"player")
	game.sound.emit("wave")
	next_wave = beat + 1


func _has_marker(_row: int, _side: int) -> bool:
	return true


func update_board(delta: float) -> void:
	if index >= channel.size():
		return
	drift = _current(beat)
	foam_shift += delta * drift
	var steer := Input.get_axis("move_left", "move_right")
	lean = move_toward(lean, steer * 0.17, 1.1 * delta)
	var carried := drift
	if song == "11" and _surge() and is_zero_approx(steer):
		carried = 0.0
	elif song == "12" and _aligned():
		carried = 0.0
	player.position.x = clampf(player.position.x + delta * carried, 264, 1007)
	var x := float(channel[index])
	var y := _foam_y(index)
	if not reflector:
		for side in [-1, 1]:
			if not _has_marker(index, side): continue
			var buoy := Vector2(x + side * _buoy_offset(), y)
			if field.impact(buoy, 20, marks) > 0:
				_light_channel(buoy)
				break
	if y >= WATERLINE:
		if absf(player.position.x - x) <= _width():
			feedback.strike(index, .5)
			success(player.position, "", "cloth")
		else:
			misses += 1
			scrape_side = signf(player.position.x - x)
			player.take_hit(10)
			hud.hint("Судно задело камни! Пробоин %d из 3" % misses, RED)
			if misses == 3:
				return
		index += 1
		if index == channel.size():
			game.finish()
			return


func _light_channel(buoy: Vector2) -> void:
	reflector = true
	success(buoy, "На вехах вспыхнули огни. Держитесь светлой воды.", "receiver")


func _draw() -> void:
	for i in 46:
		var y := 84 + fposmod(i * 97 + beat * RATE, 568)
		var x := 80 + fposmod(i * 281 + foam_shift, 1012)
		var wake := Vector2(drift * 0.26, 15)
		for j in 4:
			var p := Vector2(x, y) + wake * (j * 0.33) + Vector2(3 * sin(j * 1.4 + i), 0)
			draw_circle(p, 0.9 + j * 0.3, Color("e1fbff55"), true, -1.0, true)
	for i in channel.size():
		var y := _foam_y(i)
		if y < 50 or y > 685:
			continue
		_draw_reef(i, y)
	_draw_boat()
	super._draw()


func _draw_reef(i: int, y: float) -> void:
	var x := float(channel[i])
	var half := _width()
	if index == i:
		if song == "12" or reflector:
			draw_rect(Rect2(x - half, y, half * 2, WATERLINE - y), Color("9bfcff29"))
			for side in [-1, 1]:
				draw_line(Vector2(x + half * side, y), Vector2(x + half * side, WATERLINE), Color("bdf8ffa0"), 2)
		if song == "12":
			var lamp := LIT if _aligned() else GOLD
			draw_dashed_line(Vector2(x, 109), Vector2(x, WATERLINE), lamp, 2, 9)
			for cy in [109, y]:
				draw_circle(Vector2(x, cy), 13, Color(lamp, 0.45))
				draw_circle(Vector2(x, cy), 6, WHITE)
		elif song == "11" and i % 3 == 2:
			var hold := _surge() and absf(player.position.x - x) <= _width()
			tag(Vector2(x, y - 78), "Отпустите румпель!" if hold else "Третью пену пропусти!", GOLD, 17)
		elif song == "":
			route(Vector2(x, y + 34), Vector2(x, y - 34))
	_draw_rocks(i, y, _buoy_offset(), reflector)


func _draw_rocks(i: int, y: float, offset: float, lights: bool) -> void:
	var x := float(channel[i])
	for side in [-1, 1]:
		var edge: float = x + side * offset
		for j in 17:
			var px: float = edge + side * (34 + 59 * j)
			if px > 1140 or px < 32:
				break
			var p := Vector2(px, y + 6 * cos(j * 1.34 + i))
			var kind := posmod(j + i + side, ROCKS.size())
			var width := 0.64 + 0.10 * cos(j * 2.67 + i)
			var height := 0.36 + 0.13 * sin(j * 2.12 + i)
			var slope := 0.17 * cos(j * 4.23 + i)
			_cutout(WATER, ROCKS[kind], CENTERS[kind], p, Vector2(width, height), slope)
			for k in 6:
				var foam := p + Vector2(-30 + 11 * k, 13 + 6 * cos(k * 1.87 + j + beat * PI))
				draw_arc(foam, 7 + 4 * sin(k + beat * PI), 0.4, PI, 9, Color("d3f8ff93"), 2, true)
		var buoy := Vector2(edge, y)
		var passed := feedback.left(i) * 2.0
		if lights or passed > 0:
			draw_circle(buoy, 29, Color(LIT if passed > 0 else GOLD, maxf(.38,passed*.67)))
		draw_texture_rect_region(FIXTURES, Rect2(buoy - Vector2(17, 27), Vector2(34, 48)), Rect2(429, 380, 232, 327))
		if lights or passed > 0:
			draw_circle(buoy - Vector2(0, 19), 6, LIT if passed > 0 else GOLD)


func _draw_boat() -> void:
	var shock := feedback.left(&"player") / CombatTargetFeedback.HIT_DURATION
	var p := player.position + feedback.kick(&"player")
	if "float" in flags:
		var cork := p + Vector2(_current(beat + 0.7) * 0.52, -92)
		draw_line(p, cork, GOLD, 2, true)
		draw_circle(cork, 9, INK)
		draw_circle(cork, 7, GOLD)
		draw_circle(cork - Vector2(2, 3), 3, WHITE)
	for side in [-1, 1]:
		var trail := PackedVector2Array()
		for i in 15:
			var t := float(i) / 14
			var foam := 2.5 * sin(i * 2.2 - beat * PI)
			var v := Vector2(side * (30 + foam + 34 * t), 4 + t * 143).rotated(lean)
			trail.append(p + v)
			draw_circle(p + v, 3.8 + foam, Color("d9faff74"), true, -1.0, true)
		draw_polyline(trail, Color("dcf5fc77"), 4, true)
		for i in 3:
			var seat := p + Vector2(side * 22, 7 + i * 12).rotated(lean)
			var blade := seat + Vector2(side * 34, 3 + 9 * sin(beat * TAU)).rotated(lean)
			draw_line(seat, blade, Color("593829"), 4, true)
			draw_line(seat, blade, Color("e1ac6f"), 2, true)
			draw_line(blade, blade + Vector2(side * 8, 2), Color("eed297"), 4, true)
	_cutout(hull_texture, HULL, Vector2(635, 349), p, Vector2(0.115, 0.115), lean - PI / 2, Color(1.40, 1.33, 1.25) * feedback.tint(&"player"))
	_draw_sail(p)
	if shock > 0:
		# Foam is thrown from the struck side of the hull. The sprite
		# shakes without changing the course or touching the helm.
		var side := Vector2(scrape_side, 0).rotated(lean)
		for i in 12:
			var spray := side.rotated(.23*i - 1.25)
			var point := p + side*29 + spray*(9 + (1-shock)*(23 + 13*(i%3)))
			draw_line(point, point + spray*(5 + i%4), Color(WHITE,shock), 3, true)


func _draw_sail(p: Vector2) -> void:
	# Полотнище со знаком порта взято из сцены переправы.
	var bow := 5.0 + 1.75 * sin(beat * PI)
	var sail := PackedVector2Array()
	var uv := PackedVector2Array()
	for edge in [0, 1]:
		for i in 9:
			var t := float(i if edge == 0 else 8 - i) / 8.0
			var arch := 4 * t * (1 - t)
			var width := 32.0 if edge == 0 else 40.0
			var y := -32.0 - bow * arch if edge == 0 else 4.0 - 3.0 * arch
			sail.append(Vector2(width * (2 * t - 1), y))
			uv.append(Vector2(119 + 69 * edge, 166 + t * 153) / STANDARD.get_size())
	draw_set_transform(p + Vector2(2, 6), lean)
	draw_colored_polygon(sail, Color("22162eb8"))
	draw_set_transform(p, lean)
	draw_polygon(sail, PackedColorArray([Color(1.32, 1.22, 1.44) * feedback.tint(&"player")]), uv, STANDARD)
	sail.append(sail[0])
	draw_polyline(sail, Color("472746"), 2, true)
	draw_line(Vector2(-44, 5), Vector2(44, 5), Color("432b2e"), 5, true)
	draw_line(Vector2(-44, 4), Vector2(44, 4), Color("e2ad62"), 2, true)
	for side in [-1, 1]:
		draw_line(Vector2(0, -57), Vector2(33 * side, -32), Color("d7ac70"), 1.2, true)
		draw_circle(Vector2(side * 44, 4), 2.5, GOLD)
	draw_set_transform(Vector2.ZERO)


func _cutout(tex: Texture2D, shape: Array, center: Vector2, at: Vector2, extent: Vector2, angle: float, tint := Color.WHITE) -> void:
	var polygon := PackedVector2Array()
	var uv := PackedVector2Array()
	for vertex: Vector2 in shape:
		polygon.append(((vertex - center) * extent).rotated(angle))
		uv.append(vertex / Vector2(1280, 720))
	draw_set_transform(at + Vector2(2, 4))
	draw_colored_polygon(polygon, Color("12273599"))
	draw_set_transform(at)
	draw_polygon(polygon, PackedColorArray([tint]), uv, tex)
	draw_set_transform(Vector2.ZERO)
