class_name SafeZoneGeometry
extends RefCounted

const EPSILON := 0.0001
const LEGACY_BOUNDARY_HALF_LENGTH := 28.0
const BOUNDARY_HALF_LENGTH := LEGACY_BOUNDARY_HALF_LENGTH / 3.0
const BOUNDARY_GLOW_WIDTH := ResonanceVisualStyle.WAVE_GLOW_WIDTH * 0.5
const BOUNDARY_LINE_WIDTH := ResonanceVisualStyle.WAVE_GLOW_WIDTH * ResonanceVisualStyle.MAIN_WIDTH_RATIO * 0.5
const BOUNDARY_CORE_WIDTH := ResonanceVisualStyle.CORE_WIDTH * 0.5


static func make_zone(
	id: String,
	center: Vector2,
	radius: float,
	color: Color,
	source_kind: String,
	wave_colors: Dictionary = {},
) -> Dictionary:
	return {
		"id": id,
		"center": center,
		"radius": radius,
		"color": color,
		"source_kind": source_kind,
		"wave_colors": wave_colors.duplicate(),
	}


static func expanded_zones(zones: Array, amount: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for zone_value in zones:
		var zone: Dictionary = zone_value.duplicate(true)
		zone["radius"] = maxf(0.0, float(zone["radius"]) + amount)
		result.append(zone)
	return result


static func point_suppressed(point: Vector2, zones: Array) -> bool:
	return not _zone_at(point, zones).is_empty()


static func clip_polyline(
	points: PackedVector2Array,
	zones: Array,
	protected_color: Color,
	protected_wave_id: int = -1,
) -> Dictionary:
	var visible_segments: Array[PackedVector2Array] = []
	var boundaries: Array[Dictionary] = []
	if points.size() < 2:
		return {"visible_segments": visible_segments, "boundaries": boundaries}
	if zones.is_empty():
		visible_segments.append(points.duplicate())
		return {"visible_segments": visible_segments, "boundaries": boundaries}

	var parts: Array[Dictionary] = []
	for edge_index in range(points.size() - 1):
		var first := points[edge_index]
		var second := points[edge_index + 1]
		var delta := second - first
		if delta.length_squared() <= EPSILON:
			continue
		var parameters: Array[float] = [0.0, 1.0]
		for zone_value in zones:
			var zone: Dictionary = zone_value
			parameters.append_array(_segment_circle_roots(first, second, Vector2(zone["center"]), float(zone["radius"])))
		parameters.sort()
		var unique_parameters: Array[float] = []
		for parameter in parameters:
			var clamped := clampf(parameter, 0.0, 1.0)
			if unique_parameters.is_empty() or absf(clamped - unique_parameters[-1]) > EPSILON:
				unique_parameters.append(clamped)
		for interval_index in range(unique_parameters.size() - 1):
			var start_t := unique_parameters[interval_index]
			var end_t := unique_parameters[interval_index + 1]
			if end_t - start_t <= EPSILON:
				continue
			var midpoint := first.lerp(second, (start_t + end_t) * 0.5)
			parts.append({
				"from": first.lerp(second, start_t),
				"to": first.lerp(second, end_t),
				"tangent": delta.normalized(),
				"visible": not point_suppressed(midpoint, zones),
			})

	var current := PackedVector2Array()
	var previous_visible := false
	var initialized := false
	for part in parts:
		var visible := bool(part["visible"])
		if initialized and visible != previous_visible:
			var boundary_position := Vector2(part["from"])
			var tangent := Vector2(part["tangent"])
			var safe_direction := tangent if previous_visible else -tangent
			var safe_zone := _zone_at(boundary_position + safe_direction * 0.05, zones)
			boundaries.append({
				"position": boundary_position,
				"safe_direction": safe_direction,
				"safe_zone_center": Vector2(safe_zone["center"]),
				"safe_zone_radius": float(safe_zone["radius"]),
				"protected_color": protected_color,
				"safe_zone_color": _zone_color_for_wave(safe_zone, protected_wave_id),
			})
		if visible:
			var from := Vector2(part["from"])
			var to := Vector2(part["to"])
			if current.is_empty():
				current.append(from)
			elif not current[-1].is_equal_approx(from):
				current.append(from)
			current.append(to)
		elif current.size() >= 2:
			visible_segments.append(current)
			current = PackedVector2Array()
		previous_visible = visible
		initialized = true
	if current.size() >= 2:
		visible_segments.append(current)
	return {"visible_segments": visible_segments, "boundaries": boundaries}


static func boundary_commands(boundaries: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for boundary_value in boundaries:
		var boundary: Dictionary = boundary_value
		_append_boundary_half(result, boundary, 1.0, Color(boundary["protected_color"]))
		_append_boundary_half(result, boundary, -1.0, Color(boundary["safe_zone_color"]))
	return result


static func _append_boundary_half(result: Array[Dictionary], boundary: Dictionary, radius_sign: float, base_color: Color) -> void:
	var alpha := maxf(base_color.a, 0.01)
	var glow := base_color
	glow.a = 0.10 * alpha
	var line := base_color
	line.a = 0.78 * alpha
	var core := base_color.lerp(Color.WHITE, 0.68)
	core.a = 0.42 * alpha
	_append_boundary_layer(result, boundary, radius_sign, glow, BOUNDARY_GLOW_WIDTH)
	_append_boundary_layer(result, boundary, radius_sign, line, BOUNDARY_LINE_WIDTH)
	_append_boundary_layer(result, boundary, radius_sign, core, BOUNDARY_CORE_WIDTH)


static func _append_boundary_layer(result: Array[Dictionary], boundary: Dictionary, radius_sign: float, color: Color, width: float) -> void:
	var zone_center := Vector2(boundary["safe_zone_center"])
	var zone_radius := float(boundary["safe_zone_radius"])
	var center_angle := (Vector2(boundary["position"]) - zone_center).angle()
	var half_angle := BOUNDARY_HALF_LENGTH / maxf(zone_radius, EPSILON)
	result.append({
		"type": &"arc",
		"center": zone_center,
		"radius": maxf(EPSILON, zone_radius + radius_sign * width * 0.5),
		"start_angle": center_angle - half_angle,
		"end_angle": center_angle + half_angle,
		"point_count": 8,
		"color": color,
		"width": width,
		"antialiased": true,
		"safe_zone_boundary": true,
	})


static func _segment_circle_roots(first: Vector2, second: Vector2, center: Vector2, radius: float) -> Array[float]:
	var delta := second - first
	var offset := first - center
	var a := delta.dot(delta)
	if a <= EPSILON:
		return []
	var b := 2.0 * offset.dot(delta)
	var c := offset.dot(offset) - radius * radius
	var discriminant := b * b - 4.0 * a * c
	if discriminant <= EPSILON:
		return []
	var root := sqrt(discriminant)
	var result: Array[float] = []
	var first_t := (-b - root) / (2.0 * a)
	var second_t := (-b + root) / (2.0 * a)
	if first_t > EPSILON and first_t < 1.0 - EPSILON:
		result.append(first_t)
	if second_t > EPSILON and second_t < 1.0 - EPSILON:
		result.append(second_t)
	return result


static func _zone_at(point: Vector2, zones: Array) -> Dictionary:
	for zone_value in zones:
		var zone: Dictionary = zone_value
		var radius := float(zone["radius"])
		if point.distance_squared_to(Vector2(zone["center"])) <= radius * radius + EPSILON:
			return zone
	return {}


static func _zone_color_for_wave(zone: Dictionary, protected_wave_id: int) -> Color:
	if zone.is_empty():
		return Color(0.56, 0.57, 0.58)
	var wave_colors: Dictionary = zone.get("wave_colors", {})
	if wave_colors.has(protected_wave_id):
		return Color(wave_colors[protected_wave_id])
	return Color(zone.get("color", Color(0.56, 0.57, 0.58)))
