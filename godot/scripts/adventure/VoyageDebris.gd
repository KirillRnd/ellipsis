extends Node2D

## The same fragments that pass the house during the flight, crossing the deck
## at head height. A pass starts and ends outside the camera, never on a player.
const START := Vector2(214, 535)
const IMPACT := 5
const ARRIVAL := 2.5
const FALL_BEATS := 1.25
const TOOL := Vector2(760, 285)
const GRASP := 57.0
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const FALLING := preload("res://assets/items/steel_crossbar_interlude.png")
const LODGED := preload("res://assets/items/kovyryalka_driven.png")
const SKY := preload("res://assets/prologue/flight/sky.png")
const REEFS := preload("res://assets/prologue/flight/reefs.png")
const ROCK := Rect2(1406, 669, 115, 133)
const CHIP := Rect2(1338, 801, 94, 71)
const STONE := Rect2(1050, 685, 82, 74)
const SHADOW := Color(0.095, 0.05, 0.055, 0.45)

# x at mid-deck, lateral drift per pixel, crossing time and initial phase in beats.
# The lodged tool rests in the gap between the last two passes.
const COURSES := [
	Vector4(360, 0.18, 5.5, 2.45),
	Vector4(515, 0.14, 4.5, 0.62),
	Vector4(690, 0.21, 5.0, 4.90),
	Vector4(847, 0.15, 5.5, 4.42),
]
const WIDTHS := [73.0, 115.0, 90.0, 123.0]
const SPINS := [-0.71, 0.40, 0.54, -0.32]

var _air := Node2D.new()
var _beat := 0.0
var _last_player := START
var collected := false
var _lift_at := -1.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_air.z_index = 2
	_air.draw.connect(_draw_air)
	add_child(_air)


func landed() -> bool:
	return not collected and _beat >= ARRIVAL + FALL_BEATS


func within_reach(at: Vector2) -> bool:
	return landed() and at.distance_squared_to(TOOL) <= GRASP * GRASP


func collect() -> void:
	collected = true
	_lift_at = _beat


func _position(course: Vector4, beat: float) -> Vector2:
	var y := 980.0 * fposmod(beat + course.w, course.z) / course.z - 130.0
	return Vector2(course.x + course.y * (y - 360.0), y)


func advance(beat: float, player: PlayerController, live: bool) -> bool:
	var at := player.global_position
	var hp := player.hit_points
	if live and not player.is_invulnerable():
		for i in COURSES.size():
			var before := _position(COURSES[i], _beat)
			var now := _position(COURSES[i], beat)
			# Test relative movement, including a dash on a slow frame. A new
			# pass wrapping from bottom to top must never sweep the whole deck.
			if now.y < before.y: continue
			var nearest := Geometry2D.get_closest_point_to_segment(
					Vector2.ZERO, before - _last_player, now - at)
			if nearest.length() <= 16.0 + 0.30 * WIDTHS[i]:
				player.take_hit(IMPACT)
				break
	_beat = beat
	_last_player = at
	queue_redraw()
	_air.queue_redraw()
	return player.hit_points < hp


func _draw() -> void:
	if not collected and _beat >= ARRIVAL:
		if landed(): _draw_lodged()
		else: _draw_falling(true)
	_fragments(true)


func _draw_air() -> void:
	_fragments(false)
	if _lift_at >= 0.0:
		var t := (_beat - _lift_at) / 0.5
		if t < 1.0:
			var center := TOOL.lerp(_last_player, smoothstep(0.0, 1.0, t)) + Vector2.UP * sin(PI * t) * 55.0
			_paint(_air, FALLING, Rect2(Vector2.ZERO, FALLING.get_size()), center, lerpf(83, 44, t),
					-0.18 + 0.55 * t, Color(1.4, 1.3, 1.2, 1.0 - smoothstep(0.58, 1.0, t)))
			_air.draw_set_transform(Vector2.ZERO)
	elif not collected and _beat >= ARRIVAL and not landed():
		_draw_falling(false)


func _draw_falling(shade: bool) -> void:
	var t := (_beat - ARRIVAL) / FALL_BEATS
	var center := Vector2(686, -80).lerp(TOOL, t)
	var angle := (t - 1.0) * TAU * 1.2 - 0.19
	var offset := Vector2(8, 24 + 70 * (1.0 - t)) if shade else Vector2.ZERO
	_paint(self if shade else _air, FALLING, Rect2(Vector2.ZERO, FALLING.get_size()),
			center + offset, lerpf(111, 87, t), angle, SHADOW if shade else Color.WHITE)
	if not shade:
		_air.draw_set_transform(Vector2.ZERO)


func _draw_lodged() -> void:
	var elapsed := _beat - ARRIVAL - FALL_BEATS
	var wobble := 0.20 * sin(35.0 * elapsed) * exp(-8.0 * elapsed)
	var rect := Rect2(Vector2.ZERO, LODGED.get_size())
	var flash := pow(maxf(0, cos(elapsed * PI)), 8.0)
	var pivot := TOOL + Vector2(-14, 33)
	var center := pivot + (TOOL - pivot).rotated(wobble)
	_paint(self, LODGED, rect, center + Vector2(9, 6), 69, wobble + 0.16, SHADOW)
	_paint(self, LODGED, rect, center, 69, wobble, Color(1.3, 1.28, 1.25))
	draw_set_transform(Vector2.ZERO)
	var edge := center + Vector2(12, -43).rotated(wobble)
	Surf.glow(self, edge, Vector2(75, 12), Color(1, 0.91, 0.68, flash), 0.43)
	Surf.glow(self, edge, Vector2(27, 38), Color(1, 0.99, 0.93, flash))


func _fragments(shade: bool) -> void:
	var layer: Node2D = self if shade else _air
	var tint := SHADOW if shade else Color.WHITE
	for i in COURSES.size():
		var course: Vector4 = COURSES[i]
		var center := _position(course, _beat)
		var angle: float = i + SPINS[i] * _beat
		var offset := Vector2(6, 17) if shade else Vector2.ZERO
		# A pair of chips trails the main fragment, showing the direction
		# of travel even before the first full crossing.
		var tail: Vector2 = center - Vector2(course.y, 1) * WIDTHS[i] * 0.64
		_paint(layer, SKY, CHIP, tail + Vector2(12, 0) + offset, 20, -angle, tint)
		_paint(layer, SKY, STONE, tail + Vector2(-14, -17) + offset, 11, angle, tint)
		if i % 2 == 0:
			_paint(layer, SKY, ROCK if i == 0 else STONE, center + offset, WIDTHS[i], angle, tint)
		else:
			var cell := REEFS.get_size() / Vector2(3, 2)
			var region := Rect2(cell * (Vector2(1, 0) if i == 1 else Vector2(2, 1)), cell).grow(-2)
			_paint(layer, REEFS, region, center + offset, WIDTHS[i], angle, tint)
	layer.draw_set_transform(Vector2.ZERO)


func _paint(layer: Node2D, atlas: Texture2D, region: Rect2, at: Vector2, width: float,
		angle: float, tint: Color) -> void:
	var extent := region.size * (width / region.size.x)
	layer.draw_set_transform(at, angle)
	layer.draw_texture_rect_region(atlas, Rect2(-extent * 0.5, extent), region, tint)
