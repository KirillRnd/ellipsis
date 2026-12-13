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

var channel: Array
var song: String
var misses := 0
var reflector := false
var next_wave := 0.0
var marks := {}
var lean := 0.0
var foam_shift := 0.0
var drift := 0.0


func setup() -> void:
	origin = Vector2(584, WATERLINE)
	player.set_movement_bounds(Rect2(264, WATERLINE, 743, 0))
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
	_describe()


func _until(i: int) -> float:
	return FIRST + i * INTERVAL - beat


func _foam_y(i: int) -> float:
	return WATERLINE - _until(i) * RATE


func _width() -> float:
	return (80.0 if song == "" else 66.0) + (14.0 if reflector else 0.0)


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
			var buoy := Vector2(x + side * _width(), y)
			if field.impact(buoy, 20, marks) > 0:
				reflector = true
				success(buoy, "На вехах вспыхнули огни. Держитесь светлой воды.")
				break
	if y >= WATERLINE:
		if absf(player.position.x - x) <= _width():
			success(player.position)
		else:
			misses += 1
			player.take_hit(10)
			hud.hint("Судно задело камни! Пробоин %d из 3" % misses, RED)
			if misses == 3:
				return
		index += 1
		if index == channel.size():
			game.finish()
			return
	_describe()


func _draw() -> void:
	for i in 58:
		var y := 84 + fposmod(i * 97 + beat * RATE, 568)
		var x := 80 + fposmod(i * 281 + foam_shift, 1012)
		var wake := Vector2(drift * 0.30, 21)
		draw_line(Vector2(x, y), Vector2(x, y) + wake, Color("d3f8ff70"), 2, true)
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
			tag(Vector2(x, y - 52), "Отпустите румпель!" if _surge() else "Третью пену пропусти!", GOLD, 17)
		elif song == "":
			route(Vector2(x, y + 34), Vector2(x, y - 34))
	for side in [-1, 1]:
		var edge: float = x + side * half
		for j in 28:
			var px: float = edge + side * (26 + 35 * j)
			if px > 1118 or px < 50:
				break
			var h := 10 + 7 * sin(j * 3.73 + i)
			var p := Vector2(px, y + 6 * cos(j * 1.34 + i))
			var rock := PackedVector2Array([p + Vector2(-21, 6), p + Vector2(-14, -h),
				p + Vector2(8, -h-4), p + Vector2(21, 9), p + Vector2(-5, 12)])
			draw_colored_polygon(rock, Color("303947"))
			draw_colored_polygon(PackedVector2Array([rock[0], rock[1], rock[2], p]), Color("706b70"))
			draw_arc(p, 20 + 3 * sin(j + beat * PI), 0.1, PI - 0.1, 10, Color("d3f8ffb0"), 4, true)
		var buoy := Vector2(edge, y)
		if reflector:
			draw_circle(buoy, 29, Color("ffe6a760"))
		draw_texture_rect_region(FIXTURES, Rect2(buoy - Vector2(17, 27), Vector2(34, 48)), Rect2(429, 380, 232, 327))
		if reflector:
			draw_circle(buoy - Vector2(0, 19), 6, GOLD)


func _draw_boat() -> void:
	var p := player.position
	if "float" in flags:
		var cork := p + Vector2(_current(beat + 0.7) * 0.52, -92)
		draw_line(p, cork, GOLD, 2, true)
		draw_circle(cork, 9, INK)
		draw_circle(cork, 7, GOLD)
		draw_circle(cork - Vector2(2, 3), 3, WHITE)
	draw_set_transform(p, lean)
	for side in [-1, 1]:
		for j in 3:
			var a := Vector2(side * (18 + j * 2), 8 + j * 11)
			draw_line(a, a + Vector2(side * 32, 99), Color("dcf5fc77"), 4 - j, true)
	var hull := PackedVector2Array([Vector2(0, -55), Vector2(23, -22), Vector2(18, 35),
		Vector2(-18, 35), Vector2(-23, -22), Vector2(0, -55)])
	draw_colored_polygon(hull, Color("704328"))
	draw_polyline(hull, INK, 7, true)
	draw_polyline(hull, GOLD, 3, true)
	for side in [-1, 1]:
		var oar := Vector2(side * 48, 21 + 18 * sin(beat * TAU))
		draw_line(Vector2(side * 12, 12), oar, Color("e1ac6f"), 4, true)
		draw_line(oar, oar + Vector2(side * 13, 5), Color("eed297"), 8, true)
	draw_line(Vector2(-34, -13), Vector2(34, -13), INK, 4)
	draw_colored_polygon(PackedVector2Array([Vector2(-30, -12), Vector2(30, -12), Vector2(20, 10), Vector2(-20, 10)]), Color("cba2e5"))
	draw_line(Vector2(0, -14), Vector2(0, 25), INK, 4)
	draw_set_transform(Vector2.ZERO)
