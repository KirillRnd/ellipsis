class_name SafeZoneGeometry
extends RefCounted

const EPSILON := 0.0001
const BROADPHASE_CELL_SIZE := ResonatorGameplayRules.WAVE_STEP_DISTANCE / 3.0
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
		var zone: Dictionary = zone_value.duplicate(false)
		zone["radius"] = maxf(0.0, float(zone["radius"]) + amount)
		result.append(zone)
	return result


static func prepare_zones(zones: Array) -> Dictionary:
	var grid := {}
	var centers := PackedVector2Array()
	var radii_squared := PackedFloat64Array()
	for zone_index in range(zones.size()):
		var zone: Dictionary = zones[zone_index]
		var center := Vector2(zone["center"])
		var radius := float(zone["radius"])
		centers.append(center)
		radii_squared.append(radius * radius)
		var first_cell := _cell(center - Vector2(radius, radius))
		var last_cell := _cell(center + Vector2(radius, radius))
		for x in range(first_cell.x, last_cell.x + 1):
			for y in range(first_cell.y, last_cell.y + 1):
				var cell := Vector2i(x, y)
				if not grid.has(cell):
					grid[cell] = PackedInt32Array()
				grid[cell].append(zone_index)
	return {"zones": zones, "grid": grid, "centers": centers, "radii_squared": radii_squared}


static func point_suppressed(point: Vector2, zone_source) -> bool:
	return not _zone_at(point, zone_source).is_empty()


static func overlaps_rect(zone_source, rect: Rect2) -> bool:
	var prepared: Dictionary = zone_source if zone_source is Dictionary else prepare_zones(zone_source)
	var zones: Array = prepared.get("zones", [])
	var grid: Dictionary = prepared.get("grid", {})
	var first_cell := _cell(rect.position)
	var last_cell := _cell(rect.end)
	var seen := {}
	for x in range(first_cell.x, last_cell.x + 1):
		for y in range(first_cell.y, last_cell.y + 1):
			for zone_index_value in grid.get(Vector2i(x, y), []):
				var zone_index := int(zone_index_value)
				if seen.has(zone_index):
					continue
				seen[zone_index] = true
				var zone: Dictionary = zones[zone_index]
				var center := Vector2(zone["center"])
				var closest := Vector2(
					clampf(center.x, rect.position.x, rect.end.x),
					clampf(center.y, rect.position.y, rect.end.y)
				)
				var radius := float(zone["radius"])
				if center.distance_squared_to(closest) <= radius * radius + EPSILON:
					return true
	return false


static func _rect_inside_zone(prepared: Dictionary, rect: Rect2) -> bool:
	var center := rect.get_center()
	var zones: Array = prepared["zones"]
	for zone_index in prepared["grid"].get(_cell(center), PackedInt32Array()):
		var zone: Dictionary = zones[zone_index]
		var offset := (Vector2(zone["center"]) - center).abs() + rect.size * 0.5
		var radius := float(zone["radius"])
		# Strict containment avoids changing boundary/tangency treatment.
		if offset.length_squared() < radius * radius - EPSILON:
			return true
	return false


static func rect_suppressed(prepared: Dictionary, rect: Rect2) -> bool:
	return _rect_inside_zone(prepared, rect)


static func clip_polyline(
	points: PackedVector2Array,
	zone_source,
	protected_color: Color,
	protected_wave_id: int = -1,
	collect_boundaries: bool = true,
	collect_segments: bool = true,
) -> Dictionary:
	var visible_segments: Array[PackedVector2Array] = []
	var boundaries: Array[Dictionary] = []
	if points.size() < 2:
		return {"visible_segments": visible_segments, "boundaries": boundaries}
	var prepared: Dictionary = zone_source if zone_source is Dictionary else prepare_zones(zone_source)
	var zones: Array = prepared.get("zones", [])
	var grid: Dictionary = prepared.get("grid", {})
	var centers: PackedVector2Array = prepared["centers"]
	var radii_squared: PackedFloat64Array = prepared["radii_squared"]
	if zones.is_empty():
		if collect_segments: visible_segments.append(points.duplicate())
		return {"visible_segments": visible_segments, "boundaries": boundaries}

	var current := PackedVector2Array()
	var previous_visible := false
	var initialized := false
	var seen_zones := PackedInt32Array()
	seen_zones.resize(zones.size())
	var zone_stamp := 0
	var cached_first_cell := Vector2i(2147483647, 2147483647)
	var cached_last_cell := cached_first_cell
	var candidates := PackedInt32Array()
	var skip_until := 0
	var hidden_center := Vector2.ZERO
	var hidden_radius_squared := -1.0
	for edge_index in range(points.size() - 1):
		if edge_index < skip_until:
			continue
		var first := points[edge_index]
		var second := points[edge_index + 1]
		var delta := second - first
		if delta.length_squared() <= EPSILON:
			continue
		if initialized and not previous_visible and hidden_radius_squared >= 0.0:
			if first.distance_squared_to(hidden_center) < hidden_radius_squared and second.distance_squared_to(hidden_center) < hidden_radius_squared:
				# Reuse the covering circle from the preceding hidden interval.
				# Convexity guarantees this edge cannot create a boundary.
				continue
		# Reject a short run against circles in one broadphase query. Curves
		# outside the suppressed area retain their original vertices verbatim.
		if edge_index % 8 == 0:
			var chunk_end := mini(edge_index + 8, points.size() - 1)
			var chunk_bounds := Rect2(points[edge_index], Vector2.ZERO)
			var regular := true
			for point_index in range(edge_index + 1, chunk_end + 1):
				chunk_bounds = chunk_bounds.expand(points[point_index])
				if points[point_index].distance_squared_to(points[point_index - 1]) <= EPSILON:
					regular = false
			if regular and (not initialized or not previous_visible) and _rect_inside_zone(prepared, chunk_bounds):
				previous_visible = false
				initialized = true
				skip_until = chunk_end
				continue
			if regular and (not initialized or previous_visible) and not overlaps_rect(prepared, chunk_bounds):
				if not collect_segments:
					previous_visible = true
					initialized = true
					skip_until = chunk_end
					continue
				if current.is_empty() or not current[-1].is_equal_approx(points[edge_index]):
					current.append(points[edge_index])
				for point_index in range(edge_index + 1, chunk_end + 1):
					# Preserve floating-point endpoint rounding of the old clipper.
					var from := points[point_index - 1].lerp(points[point_index], 0.0)
					if not current[-1].is_equal_approx(from):
						current.append(from)
					current.append(points[point_index - 1].lerp(points[point_index], 1.0))
				previous_visible = true
				initialized = true
				skip_until = chunk_end
				continue
		if initialized and not previous_visible:
			var covering_zone := _zone_at(first, prepared)
			if not covering_zone.is_empty():
				var covering_center := Vector2(covering_zone["center"])
				var covering_radius := float(covering_zone["radius"])
				var interior_squared := covering_radius * covering_radius - EPSILON
				hidden_center = covering_center
				hidden_radius_squared = interior_squared
				if first.distance_squared_to(covering_center) < interior_squared and second.distance_squared_to(covering_center) < interior_squared:
					# A circle is convex: the whole edge is hidden, irrespective
					# of intersections with other overlapping suppression zones.
					continue
		var minimum := Vector2(minf(first.x, second.x), minf(first.y, second.y))
		var maximum := Vector2(maxf(first.x, second.x), maxf(first.y, second.y))
		var first_cell := _cell(minimum)
		var last_cell := _cell(maximum)
		# Adjacent short curve edges usually visit the same cells. Keep their
		# ordered candidate list, without changing circle intersection arithmetic.
		if first_cell != cached_first_cell or last_cell != cached_last_cell:
			candidates = PackedInt32Array()
			zone_stamp += 1
			for x in range(first_cell.x, last_cell.x + 1):
				for y in range(first_cell.y, last_cell.y + 1):
					for zone_index_value in grid.get(Vector2i(x, y), []):
						var zone_index := int(zone_index_value)
						if seen_zones[zone_index] != zone_stamp:
							seen_zones[zone_index] = zone_stamp
							candidates.append(zone_index)
			cached_first_cell = first_cell
			cached_last_cell = last_cell
		if candidates.is_empty() and (not initialized or previous_visible):
			# No circle can affect this edge. Keep precisely the same endpoints
			# as the interval path, without allocating/sorting parameter arrays.
			if collect_segments:
				if current.is_empty() or not current[-1].is_equal_approx(first):
					current.append(first)
				current.append(first.lerp(second, 1.0))
			previous_visible = true
			initialized = true
			continue
		# В режиме одной кромки чаще всего весь отрезок находится по
		# одну сторону пробоин. Экономим запрос к сетке при
		# отсутствии пересечений, сам расчёт корней остаётся прежним.
		var parameters: Array[float] = [0.0, 1.0]
		var a := delta.dot(delta)
		var hidden := false
		var middle := Vector2.ZERO if collect_segments else first.lerp(second, .5)
		for zone_index in candidates:
			# Keep the original quadratic arithmetic and parameter order, but do
			# not allocate a temporary root array or recompute the edge per circle.
			var offset := first - centers[zone_index]
			if not collect_segments:
				var r2 := radii_squared[zone_index]
				if middle.distance_squared_to(centers[zone_index]) <= r2 + EPSILON:
					hidden = true
					if offset.length_squared() < r2 - EPSILON and second.distance_squared_to(centers[zone_index]) < r2 - EPSILON:
						hidden_center = centers[zone_index]
						hidden_radius_squared = r2 - EPSILON
						parameters.resize(2)
						break
			var b := 2.0 * offset.dot(delta)
			var c := offset.dot(offset) - radii_squared[zone_index]
			var discriminant := b * b - 4.0 * a * c
			if discriminant <= EPSILON:
				continue
			var root := sqrt(discriminant)
			var first_t := (-b - root) / (2.0 * a)
			var second_t := (-b + root) / (2.0 * a)
			if first_t > EPSILON and first_t < 1.0 - EPSILON:
				parameters.append(first_t)
			if second_t > EPSILON and second_t < 1.0 - EPSILON:
				parameters.append(second_t)
		if not collect_segments and parameters.size() == 2 and (not initialized or previous_visible != hidden):
			previous_visible = not hidden
			initialized = true
			continue
		var unique_parameters: Array[float] = parameters
		if parameters.size() > 2:
			parameters.sort()
			unique_parameters = []
			for parameter in parameters:
				var clamped := clampf(parameter, 0.0, 1.0)
				if unique_parameters.is_empty() or absf(clamped - unique_parameters[-1]) > EPSILON:
					unique_parameters.append(clamped)
		for interval_index in range(unique_parameters.size() - 1):
			var start_t := unique_parameters[interval_index]
			var end_t := unique_parameters[interval_index + 1]
			if end_t - start_t <= EPSILON:
				continue
			var from := first.lerp(second, start_t)
			var to := first.lerp(second, end_t)
			var midpoint := first.lerp(second, (start_t + end_t) * 0.5)
			var midpoint_zone := _zone_at(midpoint, prepared)
			var visible := midpoint_zone.is_empty()
			if not visible:
				hidden_center = Vector2(midpoint_zone["center"])
				var hidden_radius := float(midpoint_zone["radius"])
				hidden_radius_squared = hidden_radius * hidden_radius - EPSILON
			if collect_boundaries and initialized and visible != previous_visible:
				var tangent := delta.normalized()
				var safe_direction := tangent if previous_visible else -tangent
				var safe_zone := _boundary_zone(from, safe_direction, prepared)
				boundaries.append({
					"position": from,
					"safe_direction": safe_direction,
					"safe_zone_center": Vector2(safe_zone["center"]),
					"safe_zone_radius": float(safe_zone["radius"]),
					"protected_color": protected_color,
					"safe_zone_color": _zone_color_for_wave(safe_zone, protected_wave_id),
				})
			if not collect_segments:
				previous_visible = visible
				initialized = true
				continue
			if visible:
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


static func clip_multiline(
	points: PackedVector2Array,
	zone_source,
	protected_color: Color,
	protected_wave_id: int = -1,
	collect_boundaries: bool = true,
) -> Dictionary:
	var visible_segments: Array[PackedVector2Array] = []
	var boundaries: Array[Dictionary] = []
	if points.size() < 2:
		return {"visible_segments": visible_segments, "boundaries": boundaries}
	var prepared: Dictionary = zone_source if zone_source is Dictionary else prepare_zones(zone_source)
	var zones: Array = prepared.get("zones", [])
	var grid: Dictionary = prepared.get("grid", {})
	var centers: PackedVector2Array = prepared["centers"]
	var radii_squared: PackedFloat64Array = prepared["radii_squared"]
	if zones.is_empty():
		for edge_index in range(0, points.size() - 1, 2):
			visible_segments.append(PackedVector2Array([points[edge_index], points[edge_index + 1]]))
		return {"visible_segments": visible_segments, "boundaries": boundaries}

	# Multilines contain independent two-point segments. Clip them in one pass so
	# the zone stamp table and prepared grid are reused instead of allocating a
	# temporary input array and result dictionary for every segment.
	var seen_zones := PackedInt32Array()
	seen_zones.resize(zones.size())
	var zone_stamp := 0
	for edge_index in range(0, points.size() - 1, 2):
		var first := points[edge_index]
		var second := points[edge_index + 1]
		var delta := second - first
		if delta.length_squared() <= EPSILON:
			continue
		var tangent := delta.normalized()
		var a := delta.dot(delta)
		var parameters: Array[float] = [0.0, 1.0]
		zone_stamp += 1
		var minimum := Vector2(minf(first.x, second.x), minf(first.y, second.y))
		var maximum := Vector2(maxf(first.x, second.x), maxf(first.y, second.y))
		var first_cell := _cell(minimum)
		var last_cell := _cell(maximum)
		for x in range(first_cell.x, last_cell.x + 1):
			for y in range(first_cell.y, last_cell.y + 1):
				for zone_index_value in grid.get(Vector2i(x, y), []):
					var zone_index := int(zone_index_value)
					if seen_zones[zone_index] == zone_stamp:
						continue
					seen_zones[zone_index] = zone_stamp
					var offset := first - centers[zone_index]
					var b := 2.0 * offset.dot(delta)
					var c := offset.dot(offset) - radii_squared[zone_index]
					var discriminant := b * b - 4.0 * a * c
					if discriminant <= EPSILON:
						continue
					var root := sqrt(discriminant)
					var first_t := (-b - root) / (2.0 * a)
					var second_t := (-b + root) / (2.0 * a)
					if first_t > EPSILON and first_t < 1.0 - EPSILON:
						parameters.append(first_t)
					if second_t > EPSILON and second_t < 1.0 - EPSILON:
						parameters.append(second_t)
		parameters.sort()
		var unique_parameters: Array[float] = []
		for parameter in parameters:
			var clamped := clampf(parameter, 0.0, 1.0)
			if unique_parameters.is_empty() or absf(clamped - unique_parameters[-1]) > EPSILON:
				unique_parameters.append(clamped)
		var previous_visible := false
		var initialized := false
		for interval_index in range(unique_parameters.size() - 1):
			var start_t := unique_parameters[interval_index]
			var end_t := unique_parameters[interval_index + 1]
			if end_t - start_t <= EPSILON:
				continue
			var from := first.lerp(second, start_t)
			var to := first.lerp(second, end_t)
			var midpoint := first.lerp(second, (start_t + end_t) * 0.5)
			var visible := not point_suppressed(midpoint, prepared)
			if collect_boundaries and initialized and visible != previous_visible:
				var safe_direction := tangent if previous_visible else -tangent
				var safe_zone := _boundary_zone(from, safe_direction, prepared)
				boundaries.append({
					"position": from,
					"safe_direction": safe_direction,
					"safe_zone_center": Vector2(safe_zone["center"]),
					"safe_zone_radius": float(safe_zone["radius"]),
					"protected_color": protected_color,
					"safe_zone_color": _zone_color_for_wave(safe_zone, protected_wave_id),
				})
			if visible:
				visible_segments.append(PackedVector2Array([from, to]))
			previous_visible = visible
			initialized = true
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


static func _boundary_zone(point: Vector2, direction: Vector2, prepared: Dictionary) -> Dictionary:
	# При почти касательном пересечении скрытая хорда может быть короче
	# 0,05 пикселя. Проба тогда уже снаружи. Сам переход видимости
	# гарантирует наличие хотя бы одной зоны, берём ближайшую кромку.
	var found := _zone_at(point + direction * .05, prepared)
	if found.is_empty():
		var distance := INF
		for zone in prepared.zones:
			var gap := absf(point.distance_to(zone.center) - float(zone.radius))
			if gap < distance:
				found = zone
				distance = gap
	return found


static func _zone_at(point: Vector2, zone_source) -> Dictionary:
	var prepared: Dictionary = zone_source if zone_source is Dictionary else prepare_zones(zone_source)
	var zones: Array = prepared.get("zones", [])
	var grid: Dictionary = prepared.get("grid", {})
	var centers: PackedVector2Array = prepared["centers"]
	var radii_squared: PackedFloat64Array = prepared["radii_squared"]
	for zone_index in grid.get(_cell(point), PackedInt32Array()):
		if point.distance_squared_to(centers[zone_index]) <= radii_squared[zone_index] + EPSILON:
			return zones[zone_index]
	return {}


static func _cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / BROADPHASE_CELL_SIZE), floori(point.y / BROADPHASE_CELL_SIZE))


static func _zone_color_for_wave(zone: Dictionary, protected_wave_id: int) -> Color:
	if zone.is_empty():
		return Color(0.56, 0.57, 0.58)
	var wave_colors: Dictionary = zone.get("wave_colors", {})
	if wave_colors.has(protected_wave_id):
		return Color(wave_colors[protected_wave_id])
	return Color(zone.get("color", Color(0.56, 0.57, 0.58)))
