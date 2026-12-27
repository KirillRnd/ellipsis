extends "res://scripts/chapter/r26/combat/Legion.gd"

const HALL := preload("res://assets/chapter/r26/combat/observatory.png")
const STRAIT := preload("res://assets/chapter/r26/combat/strait.png")
const SHIPS := preload("res://assets/chapter/r26/combat/convoy.png")
const OBSCURA := preload("res://scripts/chapter/r26/combat/Strait.gdshader")
const GLASS := Vector2(585, 352)
const RADII := Vector2(371, 223)
const SEA_DOOR := Vector2(1007, 219)
const LAST_BEAT := 30.0
const LEAVES := [
	[Vector2(909,127), Vector2(918,62), Vector2(923,52), Vector2(933,45), Vector2(944,43), Vector2(937,150)],
	[Vector2(965,171), Vector2(980,99), Vector2(977,77), Vector2(966,56), Vector2(956,44), Vector2(944,43), Vector2(937,150)]
]

var projection := ShaderMaterial.new()
var turn := 0.0
var recalled := false
var halted := false
var cron := Vector2.ZERO
var last_ray := -7.0
var opening := 0.0
var approach := "g"
var bearing := Vector2.ZERO
var shields := 0


func setup() -> void:
	layout(HALL, Vector2(588, 522), SEA_DOOR, [])
	opened = false
	var stone := Sprite2D.new()
	stone.texture = HALL
	stone.scale = AREA.size / HALL.get_size()
	stone.position = AREA.get_center()
	stone.show_behind_parent = true
	add_child(stone)
	projection.shader = OBSCURA
	projection.set_shader_parameter("convoy", SHIPS)
	var strait := Sprite2D.new()
	strait.texture = STRAIT
	strait.position = GLASS
	strait.scale = RADII * 2.0 / STRAIT.get_size()
	strait.material = projection
	strait.show_behind_parent = true
	add_child(strait)
	# Освещённый камень загораживает картину, но не людей.
	field.inlay.reparent(self)
	field.inlay.stone_floor = on_ground
	field.inlay.retention = 15.0
	if "fight:o" in game.facts:
		approach = "o"
		arrive(Vector2(801, 329), Vector2.LEFT)
		knight.next = 2.32
	elif "fight:s" in game.facts:
		approach = "s"
		arrive(Vector2(427, 271), Vector2.DOWN)
		knight.next = 1.21
	else:
		arrive(Vector2(588, 237), Vector2.DOWN)
		knight.next = 1.0
	knight.side = &"enemy"
	bearing = Vector2(knight.p)
	turn = ((bearing - GLASS) / Vector2(212, 134)).angle()


func on_ground(point: Vector2) -> bool:
	var relative := (point - GLASS) / (RADII + Vector2(29, 11))
	return relative.length_squared() <= 1.0


func update_board(delta: float) -> void:
	walk()
	projection.set_shader_parameter("beat", beat)
	if beat >= LAST_BEAT:
		_intervene(delta)
		return
	# Несколько ходов, выученных у моста, повторяются с другой стороны.
	if approach == "s" and beat >= 2.35 and not recalled:
		recalled = true
		hud.hint("«Поперечина…»", GOLD)
		knight.next = 4.47
		game.sound.emit("latch")
	var pause := approach == "s" and beat >= 2.35 and beat < 4.47
	var pace := smoothstep(5, 27, beat)
	var sign_turn := -1.0 if beat >= 11 and beat < 19 else 1.0
	if not pause and beat > 1.33:
		turn += delta * sign_turn * (.44 + .34 * pace)
	var route := GLASS.lerp(player.position, .24) + Vector2(225 * cos(turn), 146 * sin(turn))
	bearing = bearing.move_toward(route, 0.0 if pause else 132 * delta)
	var aim := player.position
	if not pause and beat > 4 and int(knight.shots) % 3 != 0:
		aim += player.velocity.limit_length(204) * (.53 + .34 * pace)
	if approach == "o" and beat < 1.04:
		aim = GLASS + Vector2(0, -141).lerp(player.position - GLASS, smoothstep(.18, 1.04, beat))
	advance_to(bearing, aim, 136, delta)
	if pause:
		knight.charge = .95
	field.inlay.capture_radius = 108.0 + pace * 54.0
	if beat >= knight.next:
		cross_lamps(2.36 if beat < 10 else (1.87 if beat < 19 else 1.47))
	var impact: int = field.impact(knight.p, 34, knight.marks)
	if impact > 0 and beat - last_ray >= .32:
		last_ray = beat
		shields += 1
		game.sound.emit("weight" if impact >= 6 else "stone")
		feedback.strike(knight.id)


func _intervene(delta: float) -> void:
	var age := beat - LAST_BEAT
	if not halted:
		halted = true
		knight.next = INF
		field.clear_waves()
		game.sound.emit("latch")
	opening = smoothstep(.0, .92, age)
	advance_to(knight.p, SEA_DOOR, 0, delta)
	cron = SEA_DOOR.lerp(Vector2(873, 304), smoothstep(.59, 2.1, age))
	if not opened and age >= .91:
		opened = true
		game.sound.emit("enter")
	if age > 2.76:
		game.finish()


func _draw() -> void:
	if beat > LAST_BEAT - 2.35:
		var glint := smoothstep(LAST_BEAT - 2.35, LAST_BEAT, beat)
		Surf.glow(self, SEA_DOOR - Vector2(0, 27), Vector2(37, 155), Color(ICE, glint), .09)
	if opening > 0.0:
		_door()
		if beat > LAST_BEAT + .59:
			paint_cron(cron, cron.direction_to(knight.p), beat < LAST_BEAT + 2.1, false)
	paint_knight()
	var response := 1.0 - smoothstep(.0, .36, beat - last_ray)
	if response > 0.0:
		Surf.glow(self, knight.p, Vector2.ONE * 119, Color(Color("fffbd3"), response))
		var direction := Vector2(knight.facing).angle()
		draw_arc(knight.p, 49 + 13 * response, direction - 1.3, direction + 1.3, 32, Color(GOLD, response), 3, true)
	super._draw()


func _door() -> void:
	# У каждой створки своя петля. Текстура снята прямо с синей двери
	# зала, чтобы избежать смены ракурса при возвращении в Adventure.
	var source_size := Vector2(1021, 575)
	for leaf in LEAVES:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var panel := PackedVector2Array()
		var hinge := Vector2(leaf[0])
		for p in leaf:
			var ratio := Vector2(p) / source_size
			uv.append(ratio)
			points.append(AREA.position + AREA.size * ratio)
			var local := Vector2(p) - hinge
			var distance := absf(local.x + local.y * .086)
			var shift := Vector2(-1, .32) if hinge.x < 930 else Vector2(.53, 1.27)
			panel.append(points[-1] + shift * distance * opening * .82)
		draw_colored_polygon(points, Color("f5edc7"))
		draw_polygon(panel, PackedColorArray([Color.WHITE]), uv, HALL)
	var beam := SEA_DOOR.lerp(GLASS, .23)
	Surf.glow(self, beam, Vector2(441, 132), Color(Color("fff6b8"), opening * .93), -.52)
	Surf.glow(self, SEA_DOOR - Vector2(0, 30), Vector2(109, 143), Color(Color("fffbdf"), opening))
