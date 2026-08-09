class_name Wave
extends Node2D

signal expired(wave)

const PLAYER_MAX_RADIUS := ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS
const RED_MAX_RADIUS := 425.0
const GOLD_MAX_RADIUS := 430.0
const GOLD_LINE_HALF_LENGTH := 700.0
const SHARED_SPEED := ResonanceCatalog.CIRCLE_FRONT_SPEED
const SHARED_CREST_WIDTH := 14.0

var wave_owner := "enemy"
var wave_kind := "red"
var wave_shape := "circle"
var radius := 0.0
var speed := SHARED_SPEED
var lifetime := 7.0
var max_radius := 900.0
var crest_spacing := 54.0
var crest_width := 12.0
var phase := 0.0
var color := Color.RED
var age := 0.0
var line_direction := Vector2.DOWN
var line_half_length := 720.0
var can_damage_emitters := true
var can_create_resonance := true
var damaged_emitters := {}
var visual_safe_gaps: Array = []


func setup(new_owner: String, new_kind: String, origin: Vector2, config: Dictionary = {}) -> void:
	wave_owner = new_owner
	wave_kind = new_kind
	global_position = origin
	wave_shape = "circle"
	line_direction = Vector2.DOWN
	can_damage_emitters = true
	can_create_resonance = true

	if wave_owner == "player":
		if wave_kind == "blue":
			color = Color(0.24, 0.72, 1.0)
			can_damage_emitters = false
			can_create_resonance = false
		else:
			color = Color(0.44, 0.19, 1.0)
		speed = SHARED_SPEED
		lifetime = ResonatorGameplayRules.RESONATOR_WAVE_LIFETIME
		crest_spacing = 42.0
		crest_width = SHARED_CREST_WIDTH
		max_radius = PLAYER_MAX_RADIUS
		phase = PI
	elif wave_kind == "gold":
		wave_shape = "line"
		color = Color(1.0, 0.78, 0.33)
		speed = SHARED_SPEED
		lifetime = 8.0
		crest_spacing = 70.0
		crest_width = SHARED_CREST_WIDTH
		max_radius = GOLD_MAX_RADIUS
		line_half_length = GOLD_LINE_HALF_LENGTH
		phase = PI * 0.35
	else:
		color = Color(1.0, 0.06, 0.13)
		speed = SHARED_SPEED
		lifetime = 7.2
		crest_spacing = 56.0
		crest_width = SHARED_CREST_WIDTH
		max_radius = RED_MAX_RADIUS
		phase = 0.0

	lifetime = config.get("lifetime", lifetime)
	crest_spacing = config.get("crest_spacing", crest_spacing)
	crest_width = config.get("crest_width", crest_width)
	max_radius = config.get("max_radius", max_radius)
	line_direction = config.get("line_direction", line_direction).normalized()
	line_half_length = config.get("line_half_length", line_half_length)
	can_damage_emitters = config.get("can_damage_emitters", can_damage_emitters)
	can_create_resonance = config.get("can_create_resonance", can_create_resonance)


func _process(delta: float) -> void:
	age += delta
	radius += speed * delta
	if age >= lifetime or radius >= max_radius:
		radius = minf(radius, max_radius)
		expired.emit(self)
		queue_free()
		return
	queue_redraw()


func get_crest_radii() -> Array[float]:
	if radius <= 8.0:
		return []
	return [radius]


func set_visual_safe_gaps(gaps: Array) -> void:
	visual_safe_gaps = gaps.duplicate()
	queue_redraw()


func is_crest_at(global_point: Vector2, margin: float = 0.0) -> bool:
	if wave_shape == "line":
		return _line_crest_at(global_point, margin)

	var distance := global_position.distance_to(global_point)
	if distance > max_radius:
		return false
	for crest_radius in get_crest_radii():
		if absf(distance - crest_radius) <= crest_width * 0.5 + margin:
			return true
	return false


func _line_crest_at(global_point: Vector2, margin: float) -> bool:
	var local := global_point - global_position
	var along := local.dot(line_direction)
	var tangent := Vector2(-line_direction.y, line_direction.x)
	var side := absf(local.dot(tangent))
	if along < 0.0 or along > max_radius or side > line_half_length:
		return false
	return absf(along - radius) <= crest_width * 0.5 + margin


func crest_closeness(global_point: Vector2) -> float:
	if wave_shape == "line":
		var local := global_point - global_position
		var along := local.dot(line_direction)
		return clampf(1.0 - absf(along - radius) / maxf(crest_width, 1.0), 0.0, 1.0)

	var distance := global_position.distance_to(global_point)
	var best := 99999.0
	for crest_radius in get_crest_radii():
		best = minf(best, absf(distance - crest_radius))
	return clampf(1.0 - best / maxf(crest_width, 1.0), 0.0, 1.0)


func _draw() -> void:
	var fade := clampf(1.0 - age / lifetime, 0.0, 1.0)
	var radii := get_crest_radii()
	for crest_index in range(radii.size()):
		var crest_radius: float = radii[crest_index]
		var is_front := crest_index == 0
		var local_alpha := fade * clampf(crest_radius / 90.0, 0.35, 1.0)
		if wave_owner == "enemy":
			_draw_enemy_front(crest_radius, crest_index, is_front, local_alpha)
		else:
			_draw_player_crest(crest_radius, is_front, local_alpha)


func _draw_enemy_front(crest_radius: float, _crest_index: int, is_front: bool, local_alpha: float) -> void:
	if wave_shape == "line":
		_draw_enemy_line_front(crest_radius, is_front, local_alpha)
	else:
		_draw_circle_crest(crest_radius, is_front, local_alpha)


func _draw_circle_crest(crest_radius: float, is_front: bool, local_alpha: float) -> void:
	var glow_color := color
	glow_color.a = (0.10 if is_front else 0.05) * local_alpha
	var line_color := color
	line_color.a = (0.78 if is_front else 0.42) * local_alpha
	var core_color := _crest_core_color(local_alpha, is_front)

	_draw_circle_layer(crest_radius, glow_color, crest_width * 2.0)
	_draw_circle_layer(crest_radius, line_color, crest_width * 0.85)
	_draw_circle_layer(crest_radius, core_color, 2.0)


func _draw_enemy_line_front(crest_radius: float, is_front: bool, local_alpha: float) -> void:
	var center := line_direction * crest_radius
	var tangent := Vector2(-line_direction.y, line_direction.x)
	var start := center - tangent * line_half_length
	var end := center + tangent * line_half_length
	var glow_color := color
	glow_color.a = (0.10 if is_front else 0.05) * local_alpha
	var line_color := color
	line_color.a = (0.78 if is_front else 0.42) * local_alpha
	var core_color := _crest_core_color(local_alpha, is_front)

	_draw_line_layer(start, end, tangent, glow_color, crest_width * 2.0)
	_draw_line_layer(start, end, tangent, line_color, crest_width * 0.85)
	_draw_line_layer(start, end, tangent, core_color, 2.0)


func _draw_circle_layer(crest_radius: float, layer_color: Color, width: float) -> void:
	for interval in _visible_circle_intervals(crest_radius, width * 0.5):
		var start_angle: float = interval.x
		var end_angle: float = interval.y
		var point_count := maxi(2, int(ceil((end_angle - start_angle) / TAU * 160.0)))
		draw_arc(Vector2.ZERO, crest_radius, start_angle, end_angle, point_count, layer_color, width, true)


func _draw_line_layer(start: Vector2, end: Vector2, tangent: Vector2, layer_color: Color, width: float) -> void:
	for interval in _visible_line_intervals(width * 0.5):
		var from := start + tangent * (float(interval.x) + line_half_length)
		var to := start + tangent * (float(interval.y) + line_half_length)
		draw_line(from, to, layer_color, width, true)


func _visible_circle_intervals(crest_radius: float, margin: float) -> Array[Vector2]:
	var blocked: Array[Vector2] = []
	var angle_margin := margin / maxf(crest_radius, 1.0)
	for gap_value in visual_safe_gaps:
		var gap: Dictionary = gap_value
		if gap.get("shape", "") != "circle":
			continue
		var start := float(gap["start"]) - angle_margin
		var end := float(gap["end"]) + angle_margin
		if end - start >= TAU:
			return []
		while start < 0.0:
			start += TAU
			end += TAU
		while start >= TAU:
			start -= TAU
			end -= TAU
		if end <= TAU:
			blocked.append(Vector2(start, end))
		else:
			blocked.append(Vector2(start, TAU))
			blocked.append(Vector2(0.0, end - TAU))
	return _interval_complement(blocked, 0.0, TAU)


func _visible_line_intervals(margin: float) -> Array[Vector2]:
	var blocked: Array[Vector2] = []
	for gap_value in visual_safe_gaps:
		var gap: Dictionary = gap_value
		if gap.get("shape", "") != "line":
			continue
		blocked.append(Vector2(
			clampf(float(gap["start"]) - margin, -line_half_length, line_half_length),
			clampf(float(gap["end"]) + margin, -line_half_length, line_half_length),
		))
	return _interval_complement(blocked, -line_half_length, line_half_length)


func _interval_complement(blocked: Array[Vector2], lower: float, upper: float) -> Array[Vector2]:
	if blocked.is_empty():
		return [Vector2(lower, upper)]
	blocked.sort_custom(func(first: Vector2, second: Vector2): return first.x < second.x)
	var visible: Array[Vector2] = []
	var cursor := lower
	for interval in blocked:
		var start := clampf(interval.x, lower, upper)
		var end := clampf(interval.y, lower, upper)
		if start > cursor:
			visible.append(Vector2(cursor, start))
		cursor = maxf(cursor, end)
	if cursor < upper:
		visible.append(Vector2(cursor, upper))
	return visible


func _draw_player_crest(crest_radius: float, is_front: bool, local_alpha: float) -> void:
	_draw_circle_crest(crest_radius, is_front, local_alpha)


func _crest_core_color(local_alpha: float, is_front: bool) -> Color:
	var core_color := color.lerp(Color.WHITE, 0.68)
	core_color.a = (0.42 if is_front else 0.20) * local_alpha
	return core_color
