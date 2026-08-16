class_name ResonanceGraphGeometry
extends RefCounted

const DELAUNAY_COCIRCULAR_TOLERANCE := 0.08
static func unique_points(groups: Array) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var grid := {}
	const CELL_SIZE := 4.0
	for group in groups:
		for point_value in group["points"]:
			var point: Vector2 = point_value
			var duplicate := false
			var cell := Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))
			for x in range(cell.x - 1, cell.x + 2):
				for y in range(cell.y - 1, cell.y + 2):
					for point_index in grid.get(Vector2i(x, y), []):
						if result[int(point_index)].distance_squared_to(point) < 16.0:
							duplicate = true
							break
					if duplicate: break
				if duplicate: break
			if not duplicate:
				result.append(point)
				if not grid.has(cell): grid[cell] = []
				grid[cell].append(result.size() - 1)
	return result


static func minimum_spanning_graph_edges(points: Array[Vector2], groups: Array) -> Array[Dictionary]:
	var point_metadata := _build_point_metadata(points, groups)
	var result: Array[Dictionary] = []
	if points.size() == 2:
		result.append(_make_proximity_edge(points[0], points[1], point_metadata))
		return result
	for cluster_value in _split_intersection_clouds(points, groups):
		var sparse_cluster: Array[Vector2] = cluster_value
		if sparse_cluster.size() == 2:
			result.append(_make_proximity_edge(sparse_cluster[0], sparse_cluster[1], point_metadata))
	for stage in _guarded_delaunay_stages(points, groups):
		var cluster: Array[Vector2] = stage["points"]
		var all_points: Array[Vector2] = stage["all_points"]
		var triangles: Array[Vector3i] = stage["triangles"]
		var local_step := float(stage["local_step"])
		var circles: Array[Dictionary] = []
		for triangle in triangles:
			circles.append(_circumcircle(all_points[triangle.x], all_points[triangle.y], all_points[triangle.z]))
		var edge_map := {}
		for triangle_index in range(triangles.size()):
			var triangle := triangles[triangle_index]
			for edge in [Vector2i(triangle.x, triangle.y), Vector2i(triangle.y, triangle.z), Vector2i(triangle.x, triangle.z)]:
				if edge.x >= cluster.size() or edge.y >= cluster.size():
					continue
				var key := "%d:%d" % [mini(edge.x, edge.y), maxi(edge.x, edge.y)]
				if not edge_map.has(key):
					edge_map[key] = {"edge": Vector2i(mini(edge.x, edge.y), maxi(edge.x, edge.y)), "triangles": []}
				var edge_data: Dictionary = edge_map[key]
				var attached_triangles: Array = edge_data["triangles"]
				attached_triangles.append(triangle_index)
				edge_data["triangles"] = attached_triangles
				edge_map[key] = edge_data
		for edge_data in edge_map.values():
			var attached: Array = edge_data["triangles"]
			if attached.size() == 2:
				var first_triangle_index := int(attached[0])
				var second_triangle_index := int(attached[1])
				if _triangle_uses_only_real_points(triangles[first_triangle_index], cluster.size()) and _triangle_uses_only_real_points(triangles[second_triangle_index], cluster.size()):
					if _circumcircles_are_equivalent(circles[first_triangle_index], circles[second_triangle_index], local_step):
						continue
			var edge: Vector2i = edge_data["edge"]
			result.append(_make_proximity_edge(cluster[edge.x], cluster[edge.y], point_metadata))
	return _minimum_spanning_forest(result, points)


static func _minimum_spanning_forest(edges: Array[Dictionary], points: Array[Vector2]) -> Array[Dictionary]:
	var sorted_edges := edges.duplicate()
	sorted_edges.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		return Vector2(first["first"]).distance_squared_to(Vector2(first["second"])) < Vector2(second["first"]).distance_squared_to(Vector2(second["second"]))
	)
	var point_indices := {}
	var parents: Array[int] = []
	for index in range(points.size()):
		point_indices[points[index]] = index
		parents.append(index)
	var result: Array[Dictionary] = []
	for edge in sorted_edges:
		var first_index := int(point_indices.get(Vector2(edge["first"]), -1))
		var second_index := int(point_indices.get(Vector2(edge["second"]), -1))
		if first_index < 0 or second_index < 0:
			continue
		var first_root := _disjoint_set_root(parents, first_index)
		var second_root := _disjoint_set_root(parents, second_index)
		if first_root == second_root:
			continue
		parents[second_root] = first_root
		result.append(edge)
	return result


static func _disjoint_set_root(parents: Array[int], index: int) -> int:
	var root := index
	while parents[root] != root:
		root = parents[root]
	while parents[index] != index:
		var parent := parents[index]
		parents[index] = root
		index = parent
	return root


static func _make_proximity_edge(first: Vector2, second: Vector2, point_metadata: Dictionary) -> Dictionary:
	var first_metadata: Dictionary = point_metadata.get(first, {})
	var second_metadata: Dictionary = point_metadata.get(second, {})
	var first_seed := int(first_metadata.get("seed", 0))
	var second_seed := int(second_metadata.get("seed", 0))
	var identities := [String(first_metadata.get("identity", "")), String(second_metadata.get("identity", ""))]
	identities.sort()
	return {
		"first": first,
		"second": second,
		"age": minf(float(first_metadata.get("age", 0.0)), float(second_metadata.get("age", 0.0))),
		"seed": mini(first_seed, second_seed) * 97 + maxi(first_seed, second_seed) * 53,
		"key": "%s|%s" % [identities[0], identities[1]],
	}


static func _build_point_metadata(points: Array[Vector2], groups: Array) -> Dictionary:
	const CELL_SIZE := 4.0
	var metadata := {}
	var point_grid := {}
	for point_index in range(points.size()):
		var point := points[point_index]
		metadata[point] = {"age": 0.0, "seed": 0, "seed_found": false, "identity": ""}
		var cell := Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))
		if not point_grid.has(cell): point_grid[cell] = []
		point_grid[cell].append(point_index)
	for group in groups:
		var first: Dictionary = group["first"]
		var second: Dictionary = group["second"]
		var group_age := float(group.get("effect_age", 0.0))
		var group_seed := _lissajous_seed(group)
		var origin_first := Vector2(first["origin"])
		var origin_second := Vector2(second["origin"])
		var midpoint := (origin_first + origin_second) * 0.5
		var axis := origin_second - origin_first
		var resonance_key := String(group.get("resonance_key", "%d:%d" % [int(first.get("id", 0)), int(second.get("id", 0))]))
		for point_value in group["points"]:
			var raw_point := Vector2(point_value)
			var cell := Vector2i(floori(raw_point.x / CELL_SIZE), floori(raw_point.y / CELL_SIZE))
			var best_index := -1
			var best_distance := 16.0
			for x in range(cell.x - 1, cell.x + 2):
				for y in range(cell.y - 1, cell.y + 2):
					for point_index in point_grid.get(Vector2i(x, y), []):
						var distance := points[int(point_index)].distance_squared_to(raw_point)
						if distance < best_distance:
							best_distance = distance
							best_index = int(point_index)
			if best_index < 0: continue
			var point := points[best_index]
			var item: Dictionary = metadata[point]
			item["age"] = maxf(float(item["age"]), group_age)
			if not bool(item["seed_found"]) or group_seed < int(item["seed"]):
				item["seed"] = group_seed
				item["seed_found"] = true
			var side := 1 if axis.cross(raw_point - midpoint) >= 0.0 else 0
			var identity := "%s:%d" % [resonance_key, side]
			if String(item["identity"]).is_empty() or identity.naturalnocasecmp_to(String(item["identity"])) < 0:
				item["identity"] = identity
	return metadata


static func _point_resonance_identity(point: Vector2, groups: Array) -> String:
	var identity := ""
	for group in groups:
		for point_value in group["points"]:
			if point.distance_squared_to(Vector2(point_value)) >= 16.0:
				continue
			var first: Dictionary = group["first"]
			var second: Dictionary = group["second"]
			var origin_first := Vector2(first["origin"])
			var origin_second := Vector2(second["origin"])
			var side := 1 if (origin_second - origin_first).cross(point - (origin_first + origin_second) * 0.5) >= 0.0 else 0
			var resonance_key := String(group.get("resonance_key", "%d:%d" % [int(first.get("id", 0)), int(second.get("id", 0))]))
			var candidate := "%s:%d" % [resonance_key, side]
			if identity.is_empty() or candidate.naturalnocasecmp_to(identity) < 0:
				identity = candidate
	return identity


static func _point_lissajous_seed(point: Vector2, groups: Array) -> int:
	var seed := 0
	var found := false
	for group in groups:
		for point_value in group["points"]:
			if point.distance_squared_to(Vector2(point_value)) >= 16.0:
				continue
			var candidate := _lissajous_seed(group)
			if not found or candidate < seed:
				seed = candidate
				found = true
	return seed


static func _lissajous_seed(group: Dictionary) -> int:
	var first: Dictionary = group["first"]
	var second: Dictionary = group["second"]
	var first_volley := mini(int(first.get("volley_index", 0)), int(second.get("volley_index", 0)))
	var second_volley := maxi(int(first.get("volley_index", 0)), int(second.get("volley_index", 0)))
	var first_source := mini(int(first.get("source_id", 0)), int(second.get("source_id", 0)))
	var second_source := maxi(int(first.get("source_id", 0)), int(second.get("source_id", 0)))
	return first_volley * 97 + second_volley * 53 + first_source * 29 + second_source * 17


static func _guarded_delaunay_stages(points: Array[Vector2], groups: Array) -> Array[Dictionary]:
	var stages: Array[Dictionary] = []
	for cluster_value in _split_intersection_clouds(points, groups):
		var cluster: Array[Vector2] = cluster_value
		if cluster.size() < 3:
			continue
		var local_step := _median_nearest_distance(cluster)
		if local_step < 1.0:
			local_step = 12.0
		var all_points: Array[Vector2] = cluster.duplicate()
		all_points.append_array(_build_guard_ring(cluster, local_step))
		stages.append({
			"points": cluster,
			"all_points": all_points,
			"triangles": _delaunay_triangles(all_points),
			"local_step": local_step,
		})
	return stages


static func _split_intersection_clouds(points: Array[Vector2], groups: Array) -> Array:
	if groups.is_empty():
		return [points]
	var origin_a := Vector2(groups[0]["first"]["origin"])
	var origin_b := Vector2(groups[0]["second"]["origin"])
	var axis := (origin_b - origin_a).normalized()
	var baseline := (origin_a + origin_b) * 0.5
	var upper: Array[Vector2] = []
	var lower: Array[Vector2] = []
	for point in points:
		if axis.cross(point - baseline) >= 0.0:
			upper.append(point)
		else:
			lower.append(point)
	return [upper, lower]


static func _median_nearest_distance(points: Array[Vector2]) -> float:
	var nearest: Array[float] = []
	for index in range(points.size()):
		var distance := INF
		for other in range(points.size()):
			if index != other:
				distance = minf(distance, points[index].distance_to(points[other]))
		if not is_inf(distance):
			nearest.append(distance)
	nearest.sort()
	if nearest.is_empty():
		return 0.0
	return nearest[floori(float(nearest.size()) * 0.5)]


static func _build_guard_ring(cluster: Array[Vector2], local_step: float) -> Array[Vector2]:
	var hull := _convex_hull(cluster)
	var guards: Array[Vector2] = []
	var distance := 1.45 * local_step
	var edge_step := 0.95 * local_step
	if hull.size() == 1:
		for index in range(6):
			guards.append(hull[0] + Vector2.from_angle(TAU * float(index) / 6.0) * distance)
		return guards
	for index in range(hull.size()):
		var previous: Vector2 = hull[(index - 1 + hull.size()) % hull.size()]
		var current: Vector2 = hull[index]
		var next: Vector2 = hull[(index + 1) % hull.size()]
		var incoming := (current - previous).normalized()
		var outgoing := (next - current).normalized()
		var normal_in := Vector2(incoming.y, -incoming.x)
		var normal_out := Vector2(outgoing.y, -outgoing.x)
		var bisector := (normal_in + normal_out).normalized()
		if bisector.length_squared() < 0.001:
			bisector = (current - _average_points(hull)).normalized()
		guards.append(current + bisector * distance)
	for index in range(hull.size()):
		var a: Vector2 = hull[index]
		var b: Vector2 = hull[(index + 1) % hull.size()]
		var edge := b - a
		var inner_count := maxi(0, int(floor(edge.length() / edge_step)) - 1)
		var outward := Vector2(edge.y, -edge.x).normalized()
		for inner in range(inner_count):
			var ratio := float(inner + 1) / float(inner_count + 1)
			guards.append(a.lerp(b, ratio) + outward * distance)
	return guards


static func _convex_hull(points: Array[Vector2]) -> Array[Vector2]:
	var sorted := points.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x or (is_equal_approx(a.x, b.x) and a.y < b.y))
	if sorted.size() <= 2:
		return sorted
	var lower: Array[Vector2] = []
	for point in sorted:
		while lower.size() >= 2 and (lower[-1] - lower[-2]).cross(point - lower[-1]) <= 0.0001:
			lower.pop_back()
		lower.append(point)
	var upper: Array[Vector2] = []
	for index in range(sorted.size() - 1, -1, -1):
		var point: Vector2 = sorted[index]
		while upper.size() >= 2 and (upper[-1] - upper[-2]).cross(point - upper[-1]) <= 0.0001:
			upper.pop_back()
		upper.append(point)
	lower.pop_back()
	upper.pop_back()
	lower.append_array(upper)
	return lower


static func _average_points(points: Array[Vector2]) -> Vector2:
	var result := Vector2.ZERO
	for point in points:
		result += point
	return result / maxf(float(points.size()), 1.0)


static func _delaunay_triangles(points: Array[Vector2]) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	if points.size() < 3:
		return result
	var indices := Geometry2D.triangulate_delaunay(PackedVector2Array(points))
	for offset in range(0, indices.size(), 3):
		result.append(Vector3i(indices[offset], indices[offset + 1], indices[offset + 2]))
	return result


static func _circumcircle(a: Vector2, b: Vector2, c: Vector2) -> Dictionary:
	var denominator := 2.0 * (a.x * (b.y - c.y) + b.x * (c.y - a.y) + c.x * (a.y - b.y))
	if absf(denominator) < 0.001:
		return {}
	var a_sq := a.length_squared()
	var b_sq := b.length_squared()
	var c_sq := c.length_squared()
	var center := Vector2(
		(a_sq * (b.y - c.y) + b_sq * (c.y - a.y) + c_sq * (a.y - b.y)) / denominator,
		(a_sq * (c.x - b.x) + b_sq * (a.x - c.x) + c_sq * (b.x - a.x)) / denominator,
	)
	return {"center": center, "radius_sq": center.distance_squared_to(a)}


static func _circumcircles_are_equivalent(first: Dictionary, second: Dictionary, local_step: float) -> bool:
	if first.is_empty() or second.is_empty():
		return false
	var tolerance := maxf(1.0, local_step * DELAUNAY_COCIRCULAR_TOLERANCE)
	var center_distance := Vector2(first["center"]).distance_to(Vector2(second["center"]))
	var radius_difference := absf(sqrt(float(first["radius_sq"])) - sqrt(float(second["radius_sq"])))
	return center_distance <= tolerance and radius_difference <= tolerance


static func _triangle_uses_only_real_points(triangle: Vector3i, real_point_count: int) -> bool:
	return triangle.x < real_point_count and triangle.y < real_point_count and triangle.z < real_point_count


static func _unique_point_effect_ages(points: Array[Vector2], groups: Array) -> Dictionary:
	var ages := {}
	for point in points:
		var age := 0.0
		for group in groups:
			var group_age := float(group.get("effect_age", 0.0))
			for point_value in group["points"]:
				if point.distance_squared_to(Vector2(point_value)) < 16.0:
					age = maxf(age, group_age)
		ages[point] = age
	return ages
