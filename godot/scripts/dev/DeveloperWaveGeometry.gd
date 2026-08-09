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
	if first["source_id"] == second["source_id"]:
		return []
	var candidates: Array[Vector2]
	if first["geometry"] == "circle" and second["geometry"] == "circle":
		candidates = circle_circle_intersections(first["origin"], first["extent"], second["origin"], second["extent"])
	else:
		candidates = polyline_intersections(front_points(first), front_points(second))
	var result: Array[Vector2] = []
	for point in candidates:
		if front_exists_at(first, point) and front_exists_at(second, point):
			result.append(point)
	return result


static func visible_front_segments(wave: Dictionary) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	var current := PackedVector2Array()
	for point in front_points(wave):
		if front_exists_at(wave, point):
			current.append(point)
		elif current.size() >= 2:
			result.append(current)
			current = PackedVector2Array()
		else:
			current = PackedVector2Array()
	if current.size() >= 2:
		result.append(current)
	return result


static func make_prying_gap(
	wave: Dictionary,
	contact: Vector2,
	placement_direction: Vector2,
	oriented: bool,
	contact_radius: float,
	min_width: float,
	max_width: float,
) -> Dictionary:
	var closest := _closest_front_point(wave, contact)
	if closest.is_empty() or float(closest["distance"]) > contact_radius:
		return {}
	var tangent := Vector2(closest["tangent"])
	var width := min_width
	if oriented and tangent.length_squared() > EPSILON:
		width = lerpf(min_width, max_width, absf(placement_direction.normalized().dot(tangent)))
	return {
		"coordinate": _front_coordinate(wave, Vector2(closest["point"])),
		"half_width": width * 0.5,
		"contact_point": Vector2(closest["point"]),
		"distance": float(closest["distance"]),
	}


static func front_exists_at(wave: Dictionary, point: Vector2) -> bool:
	var coordinate := _front_coordinate(wave, point)
	for gap_value in wave.get("gaps", []):
		var gap: Dictionary = gap_value
		if _front_coordinate_distance(wave, coordinate, float(gap["coordinate"])) <= float(gap["half_width"]):
			return false
	return true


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


static func _front_coordinate(wave: Dictionary, point: Vector2) -> float:
	match String(wave["geometry"]):
		"circle":
			return fposmod((point - Vector2(wave["origin"])).angle(), TAU)
		"line":
			var normal := Vector2.from_angle(float(wave["angle"]))
			var tangent := Vector2(-normal.y, normal.x)
			var center := Vector2(wave["origin"]) + normal * float(wave["extent"])
			return (point - center).dot(tangent)
		"spiral":
			return point.distance_to(Vector2(wave["origin"])) / SPIRAL_PITCH
	return 0.0


static func _front_coordinate_distance(wave: Dictionary, first: float, second: float) -> float:
	match String(wave["geometry"]):
		"circle":
			var angle_distance := absf(fposmod(first - second + PI, TAU) - PI)
			return angle_distance * maxf(float(wave["extent"]), EPSILON)
		"spiral":
			var average_theta := 0.5 * (first + second)
			return absf(first - second) * SPIRAL_PITCH * sqrt(1.0 + average_theta * average_theta)
	return absf(first - second)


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
	var result: Array[Vector2] = []
	if first.size() < 2 or second.size() < 2:
		return result
	for i in range(first.size() - 1):
		for j in range(second.size() - 1):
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
