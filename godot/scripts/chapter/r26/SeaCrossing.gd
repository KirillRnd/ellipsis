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
var heading := ""
var _caption := Caption.new()
var _verse := -1
var _phoneme := 0
var _onsets := PackedFloat32Array()
var _aligned_lights := false
var _lit := false
var _wash: AudioStreamPlayer


func setup() -> void:
	super.setup()
	channel = [origin.x,704.0]
	_caption.heading = heading
	_caption.singing = song == "11"
	game.add_child(_caption)
	water_tint = Color("fff3dc") if _caption.singing else Color("b2c7ee")
	sunset = 0.72 if _caption.singing else 0.0
	if song == "12":
		# При пропуске поле исчезает сразу. Оставляем звуку время затихнуть.
		_wash = AudioStreamPlayer.new()
		_wash.stream = preload("res://assets/audio/sfx/grey_crossing.ogg")
		_wash.bus = &"SFX"
		_wash.volume_db = -17.5
		game.get_parent().add_child(_wash)
		_wash.play()


func _notification(what: int) -> void:
	# Внутриигровое меню отключает только ветвь испытания.
	if is_instance_valid(_wash):
		if what == NOTIFICATION_DISABLED: _wash.stream_paused = true
		if what == NOTIFICATION_ENABLED: _wash.stream_paused = false


func _exit_tree() -> void:
	if not is_instance_valid(_wash) or not _wash.is_inside_tree(): return
	var fade := _wash.create_tween()
	fade.tween_property(_wash, "volume_linear", db_to_linear(-80.0), 0.14)
	fade.tween_callback(_wash.queue_free)


func _describe() -> void:
	pass


func _harbour_gate(row: int) -> bool:
	return row==0


func _has_marker(row: int, side: int) -> bool:
	return row==0 or side > 0


func _foam_y(i: int) -> float:
	return WATERLINE + (beat - (FIRST if i==0 else LAST)) * RATE


func update_board(delta: float) -> void:
	var turn := smoothstep(TURN, LAST - 0.6, beat)
	player.position.x = lerpf(origin.x, float(channel.back()), turn)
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


func _draw_reef(i: int, y: float) -> void:
	_draw_rocks(i, y, 150.0, _lit or i==0)


func _draw() -> void:
	super._draw()
	if _caption.singing: return
	# В №12 лодка берёт створ по двум огням, которые остаются за кормой.
	var apart := 115.0 * (1.0 - smoothstep(1.0, TURN, beat))
	for j in 2:
		var p := Vector2(origin.x - 156 + (apart if j else -apart), _foam_y(1) + 286 - j*94)
		if p.y >= AREA.position.y-30 and p.y <= AREA.end.y+30:
			_draw_signal(p,1 if j else -1,false,1.0 if _aligned_lights else 0.0)


class Caption extends Control:
	const Menu := preload("res://scripts/ui/MenuSkin.gd")
	var heading := ""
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
		var font := Menu.Type.face()
		var ink := Menu.Surface.ink(id)
		var outline := Menu.Surface.PALE_EDGE if id == "coral" else Menu.Surface.DARK_EDGE
		draw_string_outline(font, Vector2(82, 50), heading, HORIZONTAL_ALIGNMENT_LEFT, 450, 24, 2, outline)
		draw_string(font, Vector2(82, 50), heading, HORIZONTAL_ALIGNMENT_LEFT, 450, 24, ink)
		if not line.is_empty():
			var bounds := SceneUiContract.CONTEXT_RECT
			Menu.paint(self, bounds, id, 5)
			draw_string(font, Vector2(bounds.position.x, 691), line, HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, 19, Menu.PAPER)
