class_name ResonancePersistentGeometry
extends RefCounted

const GY_TILE_DELAY := 0.05
const GY_REVEAL_MANHATTAN_RADIUS := 2
const GLOBAL_SEED_LEAD_TIME := 0.10
const GG_TILE_EDGE_SCALE := 0.42
const GG_REVEAL_RADIUS_SCALE := 1.18
const GG_TILE_DELAY := 0.055
const FS_EDGE_RETENTION_PERIODS := 1.0
const PENROSE_BUILD_AHEAD_RADIUS := 2.0
const PENROSE_CACHE_GUARD_RADIUS := 8.0
const PENROSE_BELT_OVERLAP := 1.0
const PENROSE_INDEX_CELL_SIZE := 4.0
const INFINITE_PENROSE = preload("res://scripts/dev/InfinitePenroseGrid.gd")


static func advance(
	groups_by_type: Dictionary,
	persistent_states: Dictionary,
	arena: Rect2,
	simulation_age: float,
) -> void:
	if groups_by_type.has("fs"):
		_advance_fs_edges(groups_by_type["fs"], persistent_states["fs"], simulation_age)
	elif persistent_states.has("fs"):
		_prune_fs_edges(persistent_states["fs"], simulation_age)
	if groups_by_type.has("gy"):
		_advance_rhombic_grid(groups_by_type["gy"], persistent_states["gy"], simulation_age)
	if groups_by_type.has("gold_gold"):
		_advance_penrose_grid(groups_by_type["gold_gold"], persistent_states["gold_gold"], arena, simulation_age)
	elif persistent_states.has("gold_gold"):
		var state: Dictionary = persistent_states["gold_gold"]
		if state.has("tile_edge"):
			_ensure_infinite_penrose_tiles(state, arena, _global_grid_origin(state, simulation_age))


static func _advance_fs_edges(groups: Array, state: Dictionary, simulation_age: float) -> void:
	var points := ResonanceGraphGeometry.unique_points(groups)
	var current_edges := ResonanceGraphGeometry.minimum_spanning_graph_edges(points, groups)
	var history := state.get("fs_edges", {}) as Dictionary
	for edge in current_edges:
		var key := String(edge["key"])
		var stored := history.get(key, {}) as Dictionary
		if stored.is_empty():
			stored["birth_time"] = simulation_age - float(edge["age"])
			stored["first"] = edge["first"]
			stored["second"] = edge["second"]
			stored["seed"] = edge["seed"]
		stored["last_seen"] = simulation_age
		history[key] = stored
	state["fs_edges"] = history
	_prune_fs_edges(state, simulation_age)


static func _prune_fs_edges(state: Dictionary, simulation_age: float) -> void:
	var history := state.get("fs_edges", {}) as Dictionary
	var retention := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * FS_EDGE_RETENTION_PERIODS
	for key in history.keys():
		var edge := history[key] as Dictionary
		if simulation_age - float(edge["last_seen"]) >= retention:
			history.erase(key)
	state["fs_edges"] = history


static func _advance_rhombic_grid(groups: Array, state: Dictionary, simulation_age: float) -> void:
	if groups.is_empty():
		return
	var first: Dictionary = groups[0]["first"]
	var second: Dictionary = groups[0]["second"]
	var gold_wave: Dictionary = first if first["color_index"] == 5 else second
	var yellow_wave: Dictionary = first if first["color_index"] == 4 else second
	if not state.has("grid_velocity"):
		var normal_gold := Vector2.from_angle(float(gold_wave["angle"]))
		var normal_yellow := Vector2.from_angle(float(yellow_wave["angle"]))
		var spacing := ResonanceCatalog.GAME_CASCADE_SPACING * float(first.get("distance_scale", 1.0))
		var step_gold := _solve_normal_system(normal_gold, normal_yellow, Vector2(spacing, 0.0))
		var step_yellow := _solve_normal_system(normal_gold, normal_yellow, Vector2(0.0, spacing))
		state["grid_velocity"] = _solve_normal_system(
			normal_gold,
			normal_yellow,
			Vector2(ResonanceCatalog.LINE_FRONT_NORMAL_SPEED, ResonanceCatalog.LINE_FRONT_NORMAL_SPEED) * float(first.get("distance_scale", 1.0))
		)
		state["u"] = step_yellow / 3.0
		state["v"] = step_gold / 3.0
	var origin := _global_grid_origin(state, simulation_age)
	var u: Vector2 = state["u"]
	var v: Vector2 = state["v"]
	if absf(u.cross(v)) <= 0.001:
		return
	for group in groups:
		var pair_key: String = group["resonance_key"]
		var local := _update_pair_local_position(state, pair_key, group["points"], origin)
		var seed := _nearest_lattice_vertex(local, u, v)
		var group_first: Dictionary = group["first"]
		var group_second: Dictionary = group["second"]
		var first_source := int(group_first.get("source_id", group_first.get("id", 0)))
		var second_source := int(group_second.get("source_id", group_second.get("id", 0)))
		var source_pair := Vector2i(mini(first_source, second_source), maxi(first_source, second_source))
		var reveal_key := "%d:%d|%d:%d" % [source_pair.x, source_pair.y, seed.x, seed.y]
		if bool(state["scheduled_pairs"].get(reveal_key, false)):
			continue
		state["scheduled_pairs"][reveal_key] = true
		var candidates: Array[Dictionary] = []
		for di in range(-GY_REVEAL_MANHATTAN_RADIUS, GY_REVEAL_MANHATTAN_RADIUS + 1):
			for dj in range(-GY_REVEAL_MANHATTAN_RADIUS, GY_REVEAL_MANHATTAN_RADIUS + 1):
				var shell: int = absi(di) + absi(dj)
				if shell > GY_REVEAL_MANHATTAN_RADIUS:
					continue
				candidates.append({
					"coordinate": seed + Vector2i(di, dj),
					"shell": shell,
					"angle": atan2(float(dj), float(di)) if di != 0 or dj != 0 else -PI,
				})
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["shell"]) < int(b["shell"]) or (int(a["shell"]) == int(b["shell"]) and float(a["angle"]) < float(b["angle"]))
		)
		var pair_birth := simulation_age - float(group.get("effect_age", 0.0))
		for order in range(candidates.size()):
			var coordinate: Vector2i = candidates[order]["coordinate"]
			var tile_key := "%d:%d" % [coordinate.x, coordinate.y]
			var scheduled := pair_birth + float(order) * GY_TILE_DELAY
			if coordinate == seed:
				scheduled = pair_birth - GLOBAL_SEED_LEAD_TIME
			state["tile_births"][tile_key] = minf(float(state["tile_births"].get(tile_key, INF)), scheduled)
			state["tile_coordinates"][tile_key] = coordinate
			state["tile_offsets"][tile_key] = Vector2.ZERO


static func _advance_penrose_grid(groups: Array, state: Dictionary, arena: Rect2, simulation_age: float) -> void:
	if groups.is_empty():
		return
	var first: Dictionary = groups[0]["first"]
	var second: Dictionary = groups[0]["second"]
	if not state.has("grid_velocity"):
		var normal_a := Vector2.from_angle(float(first["angle"]))
		var normal_b := Vector2.from_angle(float(second["angle"]))
		var spacing := ResonanceCatalog.GAME_CASCADE_SPACING * float(first.get("distance_scale", 1.0))
		var step_a := _solve_normal_system(normal_a, normal_b, Vector2(spacing, 0.0))
		var step_b := _solve_normal_system(normal_a, normal_b, Vector2(0.0, spacing))
		var typical_step := sqrt(step_a.length() * step_b.length())
		var tangent_a := Vector2(-normal_a.y, normal_a.x)
		var tangent_b := Vector2(-normal_b.y, normal_b.x)
		state["grid_velocity"] = _solve_normal_system(
			normal_a,
			normal_b,
			Vector2(ResonanceCatalog.LINE_FRONT_NORMAL_SPEED, ResonanceCatalog.LINE_FRONT_NORMAL_SPEED) * float(first.get("distance_scale", 1.0))
		)
		state["typical_step"] = typical_step
		state["tile_edge"] = GG_TILE_EDGE_SCALE * typical_step
		state["base_angle"] = _interpolate_unoriented_angle(tangent_a.angle(), tangent_b.angle())
	var origin := _global_grid_origin(state, simulation_age)
	var tile_edge := float(state["tile_edge"])
	var base_angle := float(state["base_angle"])
	var reveal_radius := GG_REVEAL_RADIUS_SCALE * float(state["typical_step"])
	_ensure_infinite_penrose_tiles(state, arena, origin)
	var local_tiles: Dictionary = state["penrose_tiles"]
	for group in groups:
		var pair_key: String = group["resonance_key"]
		var local := _update_pair_local_position(state, pair_key, group["points"], origin)
		if bool(state["scheduled_pairs"].get(pair_key, false)):
			continue
		state["scheduled_pairs"][pair_key] = true
		var candidates: Array[Dictionary] = []
		var nearest_key := ""
		var nearest_distance := INF
		var nearby_keys := _penrose_tile_keys_near(state, local, tile_edge, base_angle, reveal_radius)
		for tile_key in nearby_keys:
			var local_center := Vector2(state["penrose_tile_centers"][tile_key])
			var center := (local_center * tile_edge).rotated(base_angle)
			var distance := center.distance_to(local)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest_key = tile_key
			if distance <= reveal_radius:
				var offset := center - local
				candidates.append({"key": tile_key, "distance": distance, "angle": offset.angle()})
		var nearest_included := false
		for candidate in candidates:
			if String(candidate["key"]) == nearest_key:
				nearest_included = true
				break
		if not nearest_key.is_empty() and not nearest_included:
			var nearest_center := _penrose_tile_center(local_tiles[nearest_key], tile_edge, base_angle)
			candidates.append({
				"key": nearest_key,
				"distance": nearest_distance,
				"angle": (nearest_center - local).angle(),
			})
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["distance"]) < float(b["distance"]) or (is_equal_approx(float(a["distance"]), float(b["distance"])) and float(a["angle"]) < float(b["angle"]))
		)
		var pair_birth := simulation_age - float(group.get("effect_age", 0.0))
		for order in range(candidates.size()):
			var tile_key := String(candidates[order]["key"])
			var scheduled := pair_birth + float(order) * GG_TILE_DELAY
			if tile_key == nearest_key:
				scheduled = pair_birth - GLOBAL_SEED_LEAD_TIME
			state["tile_births"][tile_key] = minf(float(state["tile_births"].get(tile_key, INF)), scheduled)


static func _global_grid_origin(state: Dictionary, simulation_age: float) -> Vector2:
	return Vector2(state["anchor"]) + Vector2(state.get("grid_velocity", Vector2.ZERO)) * (simulation_age - float(state["birth_time"]))


static func _update_pair_local_position(state: Dictionary, pair_key: String, points: Array, origin: Vector2) -> Vector2:
	var sample := Vector2.ZERO
	for point in points:
		sample += Vector2(point) - origin
	sample /= float(maxi(1, points.size()))
	var count := int(state["pair_sample_counts"].get(pair_key, 0))
	var previous := Vector2(state["pair_local_positions"].get(pair_key, sample))
	var averaged := (previous * float(count) + sample) / float(count + 1)
	state["pair_local_positions"][pair_key] = averaged
	state["pair_sample_counts"][pair_key] = count + 1
	return averaged


static func _nearest_lattice_vertex(local: Vector2, u: Vector2, v: Vector2) -> Vector2i:
	var determinant := u.cross(v)
	var approximate := Vector2(local.cross(v) / determinant, u.cross(local) / determinant)
	var base := Vector2i(roundi(approximate.x), roundi(approximate.y))
	var best := base
	var best_distance := INF
	for di in range(-1, 2):
		for dj in range(-1, 2):
			var candidate := Vector2i(base.x + di, base.y + dj)
			var distance := local.distance_squared_to(float(candidate.x) * u + float(candidate.y) * v)
			if distance < best_distance:
				best_distance = distance
				best = candidate
	return best


static func _lattice_vertex_offset(local: Vector2, coordinate: Vector2i, u: Vector2, v: Vector2) -> Vector2:
	return local - float(coordinate.x) * u - float(coordinate.y) * v


static func _solve_normal_system(first: Vector2, second: Vector2, rhs: Vector2) -> Vector2:
	var determinant := first.cross(second)
	if absf(determinant) < 0.001:
		return Vector2.ZERO
	return Vector2(
		(rhs.x * second.y - first.y * rhs.y) / determinant,
		(first.x * rhs.y - rhs.x * second.x) / determinant
	)


static func _interpolate_unoriented_angle(first: float, second: float) -> float:
	var difference := fposmod(second - first + PI * 0.5, PI) - PI * 0.5
	return first + 0.5 * difference


static func _ensure_infinite_penrose_tiles(state: Dictionary, arena: Rect2, origin: Vector2) -> void:
	var tile_edge := float(state["tile_edge"])
	var base_angle := float(state["base_angle"])
	var local_center := ((arena.get_center() - origin) / tile_edge).rotated(-base_angle)
	var visible_radius := arena.size.length() * 0.5 / tile_edge + 6.0
	var window_radius := visible_radius + PENROSE_CACHE_GUARD_RADIUS
	_poll_penrose_window_build(state)
	var cached_center := Vector2(state.get("penrose_cache_center", Vector2(INF, INF)))
	if not state.has("penrose_tiles"):
		# The first figure must still appear immediately. Subsequent moving
		# windows use the incremental background pipeline below.
		state["penrose_cache_center"] = local_center
		state["penrose_cache_radius"] = window_radius
		state["penrose_tiles"] = INFINITE_PENROSE.tiles_around(local_center, window_radius)
		var initial_index := _build_penrose_spatial_index(state["penrose_tiles"])
		state["penrose_tile_centers"] = initial_index["centers"]
		state["penrose_tile_grid"] = initial_index["grid"]
		return
	var drift := cached_center.distance_to(local_center)
	if drift <= PENROSE_BUILD_AHEAD_RADIUS or state.has("penrose_build_thread"):
		return
	_start_penrose_window_build(state, local_center, window_radius)


static func _start_penrose_window_build(state: Dictionary, center: Vector2, radius: float) -> void:
	state["penrose_build_center"] = center
	state["penrose_build_radius"] = radius
	state["penrose_build_exclude_center"] = Vector2(state["penrose_cache_center"])
	state["penrose_build_exclude_radius"] = maxf(0.0, float(state.get("penrose_cache_radius", radius)) - PENROSE_BELT_OVERLAP)
	state["penrose_build_pair_index"] = 0
	state["penrose_build_tiles"] = state["penrose_tiles"].duplicate(false)
	_start_next_penrose_chunk(state)


static func _start_next_penrose_chunk(state: Dictionary) -> void:
	var pair_index := int(state["penrose_build_pair_index"])
	var thread := Thread.new()
	var error := thread.start(_build_penrose_chunk.bind(
		state["penrose_build_tiles"],
		Vector2(state["penrose_build_center"]),
		float(state["penrose_build_radius"]),
		pair_index,
		Vector2(state["penrose_build_exclude_center"]),
		float(state["penrose_build_exclude_radius"]),
	))
	if error != OK:
		_cancel_penrose_window_build(state)
		return
	state["penrose_build_thread"] = thread


static func _build_penrose_chunk(
	accumulated: Dictionary,
	center: Vector2,
	radius: float,
	pair_index: int,
	exclude_center: Vector2,
	exclude_radius: float,
) -> Dictionary:
	# This dictionary is private build state. Copying, belt generation, merging,
	# and final pruning all remain outside the main thread.
	var result := accumulated.duplicate(false)
	result.merge(INFINITE_PENROSE.tiles_around_family_pair(
		center, radius, pair_index, exclude_center, exclude_radius
	), true)
	if pair_index == INFINITE_PENROSE.FAMILY_PAIRS.size() - 1:
		var completed := _penrose_tiles_inside(result, center, radius)
		var index := _build_penrose_spatial_index(completed)
		return {
			"completed": true,
			"tiles": completed,
			"centers": index["centers"],
			"grid": index["grid"],
		}
	return result


static func _poll_penrose_window_build(state: Dictionary) -> void:
	if not state.has("penrose_build_thread"):
		return
	var thread: Thread = state["penrose_build_thread"]
	if thread.is_alive():
		return
	var chunk = thread.wait_to_finish()
	state.erase("penrose_build_thread")
	if chunk is Dictionary and bool(chunk.get("completed", false)):
		state["penrose_build_result"] = chunk
	elif chunk is Dictionary:
		state["penrose_build_tiles"] = chunk
	state["penrose_build_pair_index"] = int(state["penrose_build_pair_index"]) + 1
	if int(state["penrose_build_pair_index"]) < INFINITE_PENROSE.FAMILY_PAIRS.size():
		_start_next_penrose_chunk(state)
		return
	var center := Vector2(state["penrose_build_center"])
	var radius := float(state["penrose_build_radius"])
	# Atomic publication: render code sees either the complete old window or
	# the complete new one, never a partially generated belt.
	var completed: Dictionary = state["penrose_build_result"]
	state["penrose_tiles"] = completed["tiles"]
	state["penrose_tile_centers"] = completed["centers"]
	state["penrose_tile_grid"] = completed["grid"]
	state["penrose_cache_center"] = center
	state["penrose_cache_radius"] = radius
	_clear_penrose_build_metadata(state)


static func _penrose_tiles_inside(source: Dictionary, center: Vector2, radius: float) -> Dictionary:
	var result := {}
	var radius_squared := radius * radius
	for tile_key in source:
		var tile: PackedVector2Array = source[tile_key]
		var tile_center := Vector2.ZERO
		for point in tile:
			tile_center += point
		tile_center /= float(maxi(tile.size(), 1))
		if tile_center.distance_squared_to(center) <= radius_squared:
			result[tile_key] = tile
	return result


static func _build_penrose_spatial_index(tiles: Dictionary) -> Dictionary:
	var centers := {}
	var grid := {}
	for tile_key in tiles:
		var tile: PackedVector2Array = tiles[tile_key]
		var center := Vector2.ZERO
		for point in tile:
			center += point
		center /= float(maxi(tile.size(), 1))
		centers[tile_key] = center
		var cell := Vector2i(floori(center.x / PENROSE_INDEX_CELL_SIZE), floori(center.y / PENROSE_INDEX_CELL_SIZE))
		if not grid.has(cell):
			grid[cell] = []
		grid[cell].append(tile_key)
	return {"centers": centers, "grid": grid}


static func _penrose_tile_keys_near(state: Dictionary, target: Vector2, tile_edge: float, base_angle: float, radius: float) -> Array:
	var local_target := (target / tile_edge).rotated(-base_angle)
	var local_radius := radius / tile_edge
	var grid: Dictionary = state["penrose_tile_grid"]
	var cell_radius := ceili(local_radius / PENROSE_INDEX_CELL_SIZE) + 1
	var center_cell := Vector2i(floori(local_target.x / PENROSE_INDEX_CELL_SIZE), floori(local_target.y / PENROSE_INDEX_CELL_SIZE))
	var result: Array = []
	for x in range(center_cell.x - cell_radius, center_cell.x + cell_radius + 1):
		for y in range(center_cell.y - cell_radius, center_cell.y + cell_radius + 1):
			result.append_array(grid.get(Vector2i(x, y), []))
	return result


static func finish_async_work(state: Dictionary) -> void:
	if state.has("penrose_build_thread"):
		var thread: Thread = state["penrose_build_thread"]
		if thread.is_started():
			thread.wait_to_finish()
	_cancel_penrose_window_build(state)


static func _cancel_penrose_window_build(state: Dictionary) -> void:
	state.erase("penrose_build_thread")
	_clear_penrose_build_metadata(state)


static func _clear_penrose_build_metadata(state: Dictionary) -> void:
	for key in [
		"penrose_build_center", "penrose_build_radius", "penrose_build_exclude_center",
		"penrose_build_exclude_radius", "penrose_build_pair_index", "penrose_build_tiles",
		"penrose_build_result",
	]:
		state.erase(key)


static func _penrose_tile_center(local_tile: PackedVector2Array, tile_edge: float, base_angle: float) -> Vector2:
	var center := Vector2.ZERO
	for local_point in local_tile:
		center += (Vector2(local_point) * tile_edge).rotated(base_angle)
	return center / float(local_tile.size())
