class_name DeveloperWaveGeometry
extends RefCounted

const EPSILON := 0.0001
const SPIRAL_MAX_TURNS := ResonatorGameplayRules.SPIRAL_LONG_MAX_TURNS
const SPIRAL_SHORT_TURNS := ResonatorGameplayRules.SPIRAL_SHORT_VISIBLE_TURNS
const SPIRAL_TURN_SPACING := ResonanceCatalog.GAME_CASCADE_SPACING
const SPIRAL_PITCH := SPIRAL_TURN_SPACING / TAU
const SPIRAL_POINT_CROSSINGS_PER_SOURCE_PER_CASCADE := 1.0
const SPIRAL_OMEGA := TAU * SPIRAL_POINT_CROSSINGS_PER_SOURCE_PER_CASCADE / ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL
const SPIRAL_GROW_TIME := TAU * SPIRAL_MAX_TURNS / SPIRAL_OMEGA
const SPIRAL_SHORT_DRAIN_TIME := ResonatorGameplayRules.SPIRAL_DRAIN_TIME
const SPIRAL_SAMPLES_PER_TURN := 96.0
const INTERSECTION_GRID_CELL_SIZE := ResonatorGameplayRules.WAVE_STEP_DISTANCE * 0.5


static func front_points(wave: Dictionary) -> PackedVector2Array:
	match wave["geometry"]:
		"circle":
			return _circle_points(wave)
		"spiral":
			return _spiral_points(wave)
		"line":
			return _line_points(wave)
	return PackedVector2Array()


static func intersections(first: Dictionary, second: Dictionary) -> Array[Vector2]:
	return intersections_cached(first, second, {}, {})


static func intersections_cached(first: Dictionary, second: Dictionary, front_cache: Dictionary, grid_cache: Dictionary) -> Array[Vector2]:
	if first["source_id"] == second["source_id"]:
		return []
	if first["geometry"] == "circle" and second["geometry"] == "circle":
		return circle_circle_intersections(first["origin"], first["extent"], second["origin"], second["extent"])
	if first["geometry"] == "circle" and second["geometry"] == "line":
		return _circle_segment_intersections(Vector2(first["origin"]), float(first["extent"]), _front_points_cached(second, front_cache))
	if first["geometry"] == "line" and second["geometry"] == "circle":
		return _circle_segment_intersections(Vector2(second["origin"]), float(second["extent"]), _front_points_cached(first, front_cache))
	if first["geometry"] == "line" and second["geometry"] == "line":
		var first_points := _front_points_cached(first, front_cache)
		var second_points := _front_points_cached(second, front_cache)
		if first_points.size() < 2 or second_points.size() < 2:
			return []
		var point = _segment_intersection(first_points[0], first_points[-1], second_points[0], second_points[-1])
		return [] if point == null else [point]
	var first_points := _front_points_cached(first, front_cache)
	var second_points := _front_points_cached(second, front_cache)
	var second_grid := _segment_grid_cached(second, second_points, grid_cache)
	return _polyline_intersections_with_grid(first_points, second_points, second_grid)


static func _front_points_cached(wave: Dictionary, cache: Dictionary) -> PackedVector2Array:
	if not wave.has("id"):
		return front_points(wave)
	var wave_id := int(wave["id"])
	if not cache.has(wave_id):
		cache[wave_id] = front_points(wave)
	return cache[wave_id]


static func _segment_grid_cached(wave: Dictionary, points: PackedVector2Array, cache: Dictionary) -> Dictionary:
	if not wave.has("id"):
		return _segment_grid(points)
	var wave_id := int(wave["id"])
	if not cache.has(wave_id):
		cache[wave_id] = _segment_grid(points)
	return cache[wave_id]


static func front_intersects_circle(wave: Dictionary, center: Vector2, radius: float) -> bool:
	var closest := _closest_front_point(wave, center)
	return not closest.is_empty() and float(closest["distance"]) <= radius


static func _closest_front_point(wave: Dictionary, target: Vector2) -> Dictionary:
	var points := front_points(wave)
	var result := {}
	var best_distance_sq := INF
	for index in range(points.size() - 1):
		var first := points[index]
		var second := points[index + 1]
		var edge := second - first
		var ratio := 0.0
		if edge.length_squared() > EPSILON:
			ratio = clampf((target - first).dot(edge) / edge.length_squared(), 0.0, 1.0)
		var closest := first + edge * ratio
		var distance_sq := target.distance_squared_to(closest)
		if distance_sq < best_distance_sq:
			best_distance_sq = distance_sq
			result = {
				"point": closest,
				"tangent": edge.normalized(),
				"distance": sqrt(distance_sq),
			}
	return result


static func circle_circle_intersections(c0: Vector2, r0: float, c1: Vector2, r1: float) -> Array[Vector2]:
	var delta := c1 - c0
	var distance := delta.length()
	if distance <= EPSILON or distance > r0 + r1 or distance < absf(r0 - r1):
		return []
	var along := (r0 * r0 - r1 * r1 + distance * distance) / (2.0 * distance)
	var height_sq := r0 * r0 - along * along
	if height_sq < -EPSILON:
		return []
	var midpoint := c0 + delta * (along / distance)
	if height_sq <= EPSILON:
		return [midpoint]
	var perpendicular := Vector2(-delta.y, delta.x) / distance * sqrt(maxf(height_sq, 0.0))
	return [midpoint + perpendicular, midpoint - perpendicular]


static func polyline_intersections(first: PackedVector2Array, second: PackedVector2Array) -> Array[Vector2]:
	if first.size() < 2 or second.size() < 2:
		return []
	return _polyline_intersections_with_grid(first, second, _segment_grid(second))


static func _polyline_intersections_with_grid(first: PackedVector2Array, second: PackedVector2Array, second_grid: Dictionary) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in range(first.size() - 1):
		var candidate_indices: Array[int] = []
		var seen_candidates := {}
		for cell in _segment_cells(first[i], first[i + 1]):
			for segment_index in second_grid.get(cell, []):
				if seen_candidates.has(segment_index):
					continue
				seen_candidates[segment_index] = true
				candidate_indices.append(segment_index)
		for j in candidate_indices:
			var point = _segment_intersection(first[i], first[i + 1], second[j], second[j + 1])
			if point == null:
				continue
			var duplicate := false
			for existing in result:
				if existing.distance_squared_to(point) < 9.0:
					duplicate = true
					break
			if not duplicate:
				result.append(point)
	return result


static func _circle_segment_intersections(center: Vector2, radius: float, segment: PackedVector2Array) -> Array[Vector2]:
	if segment.size() < 2 or radius <= EPSILON:
		return []
	var first := segment[0]
	var delta := segment[-1] - first
	var a := delta.dot(delta)
	if a <= EPSILON:
		return []
	var offset := first - center
	var b := 2.0 * offset.dot(delta)
	var c := offset.dot(offset) - radius * radius
	var discriminant := b * b - 4.0 * a * c
	if discriminant < -EPSILON:
		return []
	if discriminant <= EPSILON:
		var tangent_t := -b / (2.0 * a)
		return [first + delta * tangent_t] if tangent_t >= 0.0 and tangent_t <= 1.0 else []
	var root := sqrt(maxf(discriminant, 0.0))
	var first_t := (-b - root) / (2.0 * a)
	var second_t := (-b + root) / (2.0 * a)
	var result: Array[Vector2] = []
	if first_t >= 0.0 and first_t <= 1.0:
		result.append(first + delta * first_t)
	if second_t >= 0.0 and second_t <= 1.0 and absf(second_t - first_t) > EPSILON:
		result.append(first + delta * second_t)
	return result


static func _segment_grid(points: PackedVector2Array) -> Dictionary:
	var grid := {}
	for index in range(points.size() - 1):
		for cell in _segment_cells(points[index], points[index + 1]):
			if not grid.has(cell):
				grid[cell] = []
			grid[cell].append(index)
	return grid


static func _segment_cells(first: Vector2, second: Vector2) -> Array[Vector2i]:
	var minimum := Vector2(minf(first.x, second.x), minf(first.y, second.y))
	var maximum := Vector2(maxf(first.x, second.x), maxf(first.y, second.y))
	var first_cell := Vector2i(floori(minimum.x / INTERSECTION_GRID_CELL_SIZE), floori(minimum.y / INTERSECTION_GRID_CELL_SIZE))
	var last_cell := Vector2i(floori(maximum.x / INTERSECTION_GRID_CELL_SIZE), floori(maximum.y / INTERSECTION_GRID_CELL_SIZE))
	var cells: Array[Vector2i] = []
	for x in range(first_cell.x, last_cell.x + 1):
		for y in range(first_cell.y, last_cell.y + 1):
			cells.append(Vector2i(x, y))
	return cells


static func _segment_intersection(p: Vector2, p2: Vector2, q: Vector2, q2: Vector2):
	var r := p2 - p
	var s := q2 - q
	var denominator := r.cross(s)
	if absf(denominator) <= EPSILON:
		return null
	var qp := q - p
	var t := qp.cross(s) / denominator
	var u := qp.cross(r) / denominator
	if t < 0.0 or t > 1.0 or u < 0.0 or u > 1.0:
		return null
	return p + r * t


static func _circle_points(wave: Dictionary) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(65):
		var angle := TAU * float(i) / 64.0
		points.append(wave["origin"] + Vector2.from_angle(angle) * wave["extent"])
	return points


static func _spiral_points(wave: Dictionary) -> PackedVector2Array:
	var points := PackedVector2Array()
	var age := maxf(float(wave["age"]), 0.0)
	var mode: String = wave.get("spiral_mode", "short")
	# A promoted long spiral retains the short launch's chirality so the input
	# transition is geometrically invisible. Direct long cascades receive the
	# canonical mirrored Y-up-to-Y-down chirality from the runtime.
	var chirality := float(wave.get("spiral_chirality", -1.0 if mode in ["long", "long_drain"] else 1.0))
	var live_head := SPIRAL_OMEGA * age
	var head: float
	var tail: float
	var phase_head: float
	if mode == "long":
		head = minf(live_head, TAU * SPIRAL_MAX_TURNS)
		tail = 0.0
		phase_head = live_head
	elif mode == "long_drain":
		head = float(wave["spiral_release_head"])
		var drain_progress := SPIRAL_OMEGA * maxf(0.0, age - float(wave["spiral_release_age"]))
		tail = minf(head, drain_progress)
		phase_head = float(wave["spiral_release_phase"]) + tail
	else:
		var stop_age := float(wave.get("spiral_stop_age", INF))
		if age <= stop_age:
			head = live_head
			tail = maxf(0.0, head - TAU * SPIRAL_SHORT_TURNS)
			phase_head = head
		else:
			head = SPIRAL_OMEGA * stop_age
			var tail_at_stop := maxf(0.0, head - TAU * SPIRAL_SHORT_TURNS)
			tail = minf(head, tail_at_stop + SPIRAL_OMEGA * (age - stop_age))
			# Keep the drain phase continuous, then compensate the moving tail
			# instead of the stopped head. The tail travels on one straight ray
			# while the remaining spiral rotates and its head follows the boundary.
			phase_head = head + (tail - tail_at_stop)
	var theta_span := head - tail
	if theta_span <= EPSILON:
		return points
	var visible_turns := theta_span / TAU
	var sample_count := maxi(2, ceili(visible_turns * SPIRAL_SAMPLES_PER_TURN))
	var rotation := float(wave["angle"]) - chirality * phase_head
	for i in range(sample_count + 1):
		var theta := tail + theta_span * float(i) / float(sample_count)
		var radius := SPIRAL_PITCH * theta
		var angle := chirality * theta + rotation
		points.append(Vector2(wave["origin"]) + Vector2.from_angle(angle) * radius)
	return points


static func _line_points(wave: Dictionary) -> PackedVector2Array:
	var normal := Vector2.from_angle(wave["angle"])
	var tangent := Vector2(-normal.y, normal.x)
	var extent := minf(float(wave["extent"]), ResonatorGameplayRules.DIRECTIONAL_EFFECT_DEPTH)
	var center: Vector2 = wave["origin"] + normal * extent
	var half_width := ResonatorGameplayRules.directional_front_half_width(extent)
	return PackedVector2Array([center - tangent * half_width, center + tangent * half_width])
