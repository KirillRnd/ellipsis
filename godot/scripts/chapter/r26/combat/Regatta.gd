extends "res://scripts/chapter/r26/SeaWater.gd"

const River := preload("res://scripts/chapter/r26/combat/RiverCourse.gd")
const Shore := preload("res://scripts/chapter/r26/combat/RaceBanks.gd")
const OAR := preload("res://assets/chapter/r26/azure/wharf_boat.png")
const COLORLESS := preload("res://assets/actors/colorless/colorless_crossbar_empty_hands_two_state_sheet.png")
const STEEL := preload("res://assets/items/steel_crossbar_topdown.png")
const BLADE := Rect2(31, 611, 1314, 198)
const NOSE_Y := WATERLINE - 49.0
const STEP := 1.0 / 120.0
const PERIOD := GameplayMetronome.T

var section := 0
var branch := 0
var landscape: Texture2D
var row := River.START
var speed := 0.0
var sideways := 0.0
var stroke := .0
var opening := .0
var receiver := false
var first_wave := false
var swept := false
var shore := Shore.new()


func setup() -> void:
	section = floori((int(game.rules.first_gate) - 1) / 7.0)
	landscape = load(River.STRIPS[section])
	channel = River.GATES[section]
	origin = Vector2(586, WATERLINE)
	player.set_movement_bounds(Rect2(AREA.position.x, WATERLINE, AREA.size.x, 0))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hud.title = "Гонка Проводников   ·   " + str(game.rules.title)
	shore.section = section


func _describe() -> void:
	hud.reefs = channel.size()
	hud.passed = index
	hud.helm = lean
	hud.current = drift


func _foam_y(i: int) -> float:
	return WATERLINE + (channel[i].y - row) * River.SCALE


func _width() -> float:
	return River.HALFWAY[section]


func _buoy_offset() -> float:
	return _width() + 29.0


func _gate(i: int, arm: int) -> Vector2:
	return Vector2(River.abscissa(section, i, arm), _foam_y(i))


func _cross_current(at: float) -> float:
	var surge := sin(at * .060 + section) * (26.0 + 8.0 * section)
	match section:
		0:
			if at < 487 and at > 338: surge -= sin(PI * (at - 338) / 149.0) * 55
		1:
			if branch != 0: surge += sin((at - 173) * .037) * 31 * branch
		2:
			if at > 170: surge += sin((at - 135) * .041) * 53
	return surge


func _glide(delta: float, steer: float, pull: float) -> void:
	var pace: float = River.PACE[section]
	if branch != 0:
		pace *= 1.25 if branch == 1 else .82
	stroke += delta * TAU / PERIOD * (1.0 + pull * .28)
	var drive := (1.0 + maxf(0, pull) * .26 + minf(0, pull) * .43)
	drive *= 1.0 - absf(steer) * .086
	var ahead := pace * (drive + cos(stroke) * .126)
	# Пока приёмник не поднял лопасть, течение гасится перед затвором.
	if section == 2 and index == 6 and opening < .75:
		ahead *= 1.0 - smoothstep(288, 377, _foam_y(6))
	speed = lerpf(speed, ahead, 1.0 - exp(-delta * 5.2))
	drift = _cross_current(row)
	sideways = lerpf(sideways, steer * 232, 1.0 - exp(-delta * 8.6))
	lean = lerpf(lean, sideways / 693.0 + drift * .0012, 1.0 - exp(-delta * 9.0))
	foam_shift += delta * drift
	row -= delta * speed / River.SCALE
	if section == 1:
		if row <= 472 and row > 135 and branch == 0:
			branch = -1 if player.position.x < 581 else 1
		if row < 135: branch = 0
	var water := River.river(section, row, branch)
	var intended := player.position.x + (sideways + drift) * delta
	var actual := clampf(intended, water.x + 29.0, water.y - 29.0)
	var contact := not is_equal_approx(actual, intended)
	if feedback.touch(&"bank", contact):
		scrape_side = signf(intended - actual)
		game.sound.emit("wood")
		speed *= .61
	if contact:
		speed *= exp(-delta * 2.8)
		sideways *= exp(-delta * 25)
	player.position.x = actual


func update_board(delta: float) -> void:
	var steer := Input.get_axis("move_left", "move_right")
	var pull := Input.get_axis("move_down", "move_up")
	var left := delta
	# Внутри кадра считаем время до пересечения линии носом, а не до
	# следующего кадра. Ускоренная и обычная гребля проходят те же ворота.
	while left > .000001:
		var step := minf(STEP, left)
		var before := _foam_y(index)
		var x := player.position.x
		_glide(step, steer, pull)
		left -= step
		var point := _gate(index, branch)
		if point.y < NOSE_Y: continue
		var part := clampf((NOSE_Y - before) / maxf(.000001, point.y - before), .0, 1.0)
		var crossing := lerpf(x, player.position.x, part) + sin(lean) * 49.0
		if absf(crossing - point.x) > _width() or (section == 2 and index == 6 and not receiver):
			feedback.strike(&"player")
			game.fail("Пропущен створ №%d" % (int(game.rules.first_gate) + index))
			return
		feedback.strike(index, .65)
		game.sound.emit("receiver")
		index += 1
		hud.passed = index
		if index == channel.size():
			var after := left + step * (1.0 - part)
			game.finish_at(game.clock.elapsed_seconds - after)
			return
	if section == 2 and index == 6:
		_last_beacon(delta)
	if section == 0 and index == 4 and not swept and row < 301:
		swept = true
		hud.hint("«Связной! Эй, сюда!»", ICE)
	shore.step(self, delta)


func _last_beacon(delta: float) -> void:
	if receiver:
		opening = move_toward(opening, 1.0, delta * 2.39)
		return
	var end := _gate(6, 0)
	if end.y < 17: return
	var bulb := end + Vector2(_buoy_offset(), -8)
	if not first_wave or beat >= next_wave:
		# Волну даёт погружение весла. Из лодки нельзя стрелять.
		var tip := _tip(1)
		var source := player.position + tip.rotated(lean)
		field.fire_external(field.devices[0].color_index, source, &"oar", 0.0, &"player")
		game.sound.emit("fire" if field.devices[0].color_index == 0 else "wave")
		next_wave = beat + 1.0
		first_wave = true
	if field.wave_hits(bulb, 26.0, marks) > 0:
		receiver = true
		game.sound.emit("latch")


func _draw() -> void:
	var upper := Vector2(AREA.position.x, WATERLINE - row * River.SCALE)
	draw_texture_rect(landscape, Rect2(upper, Vector2(AREA.size.x, 699 * River.SCALE)), false)
	_ripples()
	shore.paint(self)
	for i in channel.size():
		var at := _gate(i, branch)
		if at.y < AREA.position.y - 82 or at.y > AREA.end.y + 105: continue
		_gate_lights(i, at)
		if section == 1 and branch == 0 and River.LEFT_CHANNEL.has(i):
			_gate_lights(i, _gate(i, -1))
	_draw_boat()


func _ripples() -> void:
	for i in 28:
		var y := fposmod(i * 83.3 + beat * 149.0, AREA.size.y)
		var height := row + (AREA.position.y + y - WATERLINE) / River.SCALE
		var side := 1 if i % 2 == 0 else -1
		var water := River.river(section, height, side)
		var x := lerpf(water.x + 14, water.y - 14, fposmod(.63 * i + .05 * sin(beat * 1.3), 1.0))
		var flow := _cross_current(height)
		var angle := Vector2(flow, 134).angle()
		var tint := Color("e1fdff", (.25 + .09 * cos(beat * 3.6 + i)) * sin(PI * y / AREA.size.y))
		Surf.paint(self, Surf.SPRAY, Surf.GLINT, Vector2(x, y + AREA.position.y),
				Vector2(57 + i % 11, 12 + i % 9), tint, angle, i % 3 == 0)


func _gate_lights(i: int, p: Vector2) -> void:
	var power := 1.0 if i == index else .41
	var passed := i < index
	var finish := section == 2 and i == 6
	var offset := _buoy_offset()
	for side in [-1, 1]:
		var post := p + Vector2(offset * side, 0)
		var after := feedback.left(i)
		var ring := Vector2(65, 26) * (1 + after)
		Surf.paint(self, Surf.SPRAY, Surf.RINGS, post + Vector2(0, 14), ring, Color(WHITE, .6 + .4 * after))
		_draw_signal(post, side, finish, .15 if passed else power)
		if passed:
			_glow(post + Vector2(0, -18), LIT, .56 + after, 38 + after * 45)
	if not finish: return
	var base := p + Vector2(offset, -7)
	var angle := opening * 1.47
	var arm := Vector2(-offset * 2, 0).rotated(angle)
	Surf.paint(self, OAR, BLADE, base + arm * .5, Vector2(arm.length(), 25), Color.WHITE, angle, true)
	Surf.paint(self, OAR, Rect2(1483, 591, 262, 273), base, Vector2.ONE * 43)
	_glow(base, LIT if receiver else ICE, .82, 57 if receiver else 34)


func _tip(side: int) -> Vector2:
	var turn := side * (sin(stroke) * .54 - .028 * side * sideways / 50.0)
	return Vector2(22 * side, 2) + Vector2(53 * side, 0).rotated(turn)


func _draw_boat() -> void:
	var p := player.position + feedback.kick(&"player")
	var trail := p + Vector2(0, 66).rotated(lean)
	var wake := clampf(speed / 206.0, 0.0, 1.0)
	Surf.paint(self, Surf.SPRAY, Surf.WAKE, trail, Vector2(106, 146 + wake * 48), Color(WHITE, .33 + wake * .55), lean)
	if feedback.left(&"bank") > 0:
		Surf.paint(self, Surf.SPRAY, Surf.SPLASH, p + Vector2(32 * scrape_side, 0),
				Vector2(89, 39), Color.WHITE, scrape_side * 1.12)
	var hull: Texture2D = hud.skiff
	var extent := Vector2(51, 128)
	Surf.paint(self, hull, Rect2(Vector2.ZERO, hull.get_size()), p + Vector2(-3, 5), extent, Color("082039ab"), lean)
	Surf.paint(self, hull, Rect2(Vector2.ZERO, hull.get_size()), p, extent, feedback.tint(&"player"), lean)
	var swing := sin(stroke)
	var waist := p + Vector2(0, -12 - swing * 11).rotated(lean)
	Surf.paint(self, COLORLESS, Rect2(0, 0, 256, 256), waist, Vector2.ONE * 53, Color.WHITE, lean + PI)
	for side in [-1, 1]:
		var pin := Vector2(side * 22, 2)
		var tip := _tip(side)
		var edge := (tip - pin).normalized()
		var hand := pin - edge * 17
		var angle := (tip - pin).angle() + lean
		var water := p + tip.rotated(lean)
		Surf.paint(self, OAR, BLADE, p + ((tip + hand) * .5).rotated(lean), Vector2(76, 11), Color.WHITE, angle)
		var foam := maxf(0, cos(stroke)) * wake
		Surf.paint(self, Surf.SPRAY, Surf.SPLASH, water, Vector2(45, 22), Color(WHITE, foam), angle)
	var bar := p + Vector2(12, -34).rotated(lean)
	Surf.paint(self, STEEL, Rect2(Vector2.ZERO, STEEL.get_size()), bar, Vector2(47, 7), Color.WHITE, 1.63 + lean)
