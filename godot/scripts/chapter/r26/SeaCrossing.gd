extends "res://scripts/chapter/r26/SeaWater.gd"

## №11 и №12 занимают один и тот же кадр. За румпелем преемница.
## На сцене нет ручного управления лодкой, столкновений и счётчика гряд.
const VERSES := [
	[&"tiu", "Преемница", "Мыс за мысом, глаз за глазом…"],
	[&"varn", "С берега", "Третью пену пропусти!"],
	[&"tiu", "Преемница", "Ветер в щёку, вёсла в воду!"],
]
const TURN := 3.75
const LAST := 8.5
const LINE_BEATS := 2.5
var _caption := Caption.new()
var _verse := -1
var _phoneme := 0
var _onsets := PackedFloat32Array()
var _aligned_lights := false
var _lit := false


func setup() -> void:
	super.setup()
	channel = [704.0]
	_caption.singing = song == "11"
	game.add_child(_caption)
	water_tint = Color("fff3dc") if _caption.singing else Color("b2c7ee")
	sunset = 0.72 if _caption.singing else 0.0


func _describe() -> void:
	pass


func _foam_y(_i: int) -> float:
	return WATERLINE + (beat - LAST) * RATE


func update_board(delta: float) -> void:
	var turn := smoothstep(TURN, LAST - 0.6, beat)
	player.position.x = lerpf(origin.x, float(channel[0]), turn)
	player.position.y = WATERLINE + 2.3 * sin(beat * PI)
	lean = 0.32 * sin(turn * PI)
	drift = 8.0 * sin(beat * PI)
	foam_shift += delta * drift
	beacon = smoothstep(LAST - 3.0, LAST, beat)
	if _caption.singing:
		_sing()
	elif not _aligned_lights and beat >= TURN:
		_aligned_lights = true
		game.sound.emit("glass")
	if not _lit and beat >= LAST - 2.6:
		_lit = true
		game.sound.emit("receiver")
	if beat >= LAST + 1.4:
		game.finish()


func singing() -> bool:
	return _caption.singing and not _caption.line.is_empty()


func _sing() -> void:
	var line := floori(beat / LINE_BEATS)
	if line >= VERSES.size():
		_caption.line = ""
		return
	var voice: Dictionary = InterludeOverlay.VOICE_PROFILES[VERSES[line][0]]
	if line != _verse:
		_verse = line
		_phoneme = 0
		_onsets = _phrase(VERSES[line][2], voice)
		_caption.line = "%s     «%s»" % [VERSES[line][1], VERSES[line][2]]
	var elapsed := GameplayMetronome.seconds(beat - line * LINE_BEATS)
	if _phoneme >= _onsets.size() or elapsed < _onsets[_phoneme]:
		return
	while _phoneme < _onsets.size() and elapsed >= _onsets[_phoneme]:
		_phoneme += 1
	var audio := get_node_or_null("/root/Audio") as AudioRuntime
	if audio != null:
		audio.play_global(voice.event)


# Субтитр виден целиком. В самой фразе сохраняем паузы и расстояние
# между фонемами собеседника с причала. На пробелах голос молчит.
static func _phrase(text: String, voice: Dictionary) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var t := 0.0
	var left := 0
	for ch in text:
		if InterludeOverlay.PUNCTUATION_PAUSES.has(ch):
			t += InterludeOverlay.PUNCTUATION_PAUSES[ch]
			left = 0
		elif not ch.strip_edges().is_empty():
			if left == 0:
				result.append(t)
				left = voice.step
			left -= 1
		t += 1.0 / voice.speed
	return result


func _draw() -> void:
	super._draw()
	if _caption.singing:
		return
	# С кормы два огня постепенно выстраиваются в одну линию.
	var apart := 115.0 * (1.0 - smoothstep(0.0, TURN, beat))
	var along := 144.0 + beat * 66.0
	for j in 2:
		var p := Vector2(origin.x - 128 + (apart if j else -apart), along - 148 + j * 105)
		if p.y < AREA.position.y - 42 or p.y > AREA.end.y + 42:
			continue
		draw_texture_rect_region(FIXTURES, Rect2(p - Vector2(17, 7), Vector2(34, 48)), Rect2(429, 380, 232, 327))
		_glow(p, GOLD, 0.82 if _aligned_lights else 0.54, 59 if _aligned_lights else 33)


func _draw_reef(i: int, y: float) -> void:
	_draw_rocks(i, y, 150.0, _lit)
	if _lit:
		for side in [-1, 1]:
			_glow(Vector2(channel[0] + side * 150, y - 19), GOLD, 0.83, 40)


class Caption extends Control:
	const Menu := preload("res://scripts/ui/MenuSkin.gd")
	const TrialHud := preload("res://scripts/chapter/TrialHud.gd")
	var singing := false
	var line := "":
		set(value):
			if line != value:
				line = value
				queue_redraw()

	func _ready() -> void:
		size = SceneUiContract.VIEW_RECT.size
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		Menu.Surface.watch(self, queue_redraw)

	func _draw() -> void:
		var id := Menu.Surface.current(self)
		var heading := "Последняя песня" if singing else "По створу мысов"
		var font := Menu.Type.face()
		var ink := Menu.Surface.ink(id)
		var outline := Menu.Surface.PALE_EDGE if id == "coral" else Menu.Surface.DARK_EDGE
		draw_string_outline(font, Vector2(82, 50), heading, HORIZONTAL_ALIGNMENT_LEFT, 800, 24, 2, outline)
		draw_string(font, Vector2(82, 50), heading, HORIZONTAL_ALIGNMENT_LEFT, 800, 24, ink)
		var rect := TrialHud.EXIT
		Menu.Plate.paint(self, rect, rect.has_point(get_local_mouse_position()))
		draw_string(font, Vector2(rect.position.x, 46), "Пропустить", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 17, Menu.GOLD)
		if not line.is_empty():
			var bounds := SceneUiContract.CONTEXT_RECT
			Menu.paint(self, bounds, id, 5)
			draw_string(font, Vector2(bounds.position.x, 691), line, HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, 19, Menu.PAPER)
