class_name DeveloperResonanceGeometry
extends RefCounted

const INK := Color(0.96, 0.97, 1.0, 0.92)
const CURVE_UNIT := 72.0
const BUSH_INITIAL_COMPLETED_BRANCHES := 1
const YY_LINE_COUNT := 13
const YY_LINE_DELAY := 0.035
const YY_LINE_REVEAL_TIME := 0.10
const YY_PLATEAU_TIME := 0.22
const YY_CYCLE_PERIODS := 2.0
const YY_CYCLE_TIME := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * YY_CYCLE_PERIODS
const YY_FADE_TIME := YY_CYCLE_TIME - YY_PLATEAU_TIME
const YY_CENTER_LENGTH_BOOST := 1.18
const YY_PARENT_HALF_LENGTH := 0.88 * (24.0 + 92.0 * YY_PLATEAU_TIME)
const LISSAJOUS_RATIOS := [Vector2i(2, 1)]
const LISSAJOUS_CYCLE_PERIODS := 2.0
const LISSAJOUS_PRECESSION_PERIODS := 8.0
const LISSAJOUS_CURVE_SEGMENTS := 96
const ACCEPTED_CURVE_MAX_SEGMENTS := 192
const FS_EDGE_RETENTION_PERIODS := 1.0
const GOLDEN_RATIO := 1.61803398875
const KG_FINAL_DIAMETER_TO_CASCADE_SPACING := 0.92
const KG_STAGE_COUNT := 2
const KG_STAGE_TIME := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL
const KG_FINAL_OUTER_RADIUS := ResonanceCatalog.GAME_CASCADE_SPACING * KG_FINAL_DIAMETER_TO_CASCADE_SPACING * 0.5
const KG_BASE_OUTER_RADIUS := KG_FINAL_OUTER_RADIUS / GOLDEN_RATIO
const KG_INNER_RADIUS_RATIOS := [0.60, 0.78]
const KG_STAR_POINTS := 8
const KK_BASE_SEGMENT_HALF_LENGTH_RATIO := 0.14
const DELAUNAY_COCIRCULAR_TOLERANCE := 0.08
const CYAN_ROSETTE_LAYERS := [1, 3]
const CYAN_ROSETTE_SOURCE_LAUNCH_TIMES := [0.00, 0.14, 0.30, 0.48]
const CYAN_ROSETTE_SOURCE_BASE_SPEED := 1.22
const CYAN_ROSETTE_SOURCE_HARMONIC := 6.0
const CYAN_ROSETTE_CURVE_SEGMENTS := 96
const CYAN_ROSETTE_INSET := 0.92
const CYAN_ROSETTE_MIN_RADIUS := 4.0
const CYAN_ROSETTE_ANIMATION_PERIOD := ResonatorGameplayRules.T
const GY_TILE_REVEAL_TIME := 0.13
const GY_TILE_REVEAL_STEPS := 8
const GG_TILE_REVEAL_TIME := 0.13
const GG_TILE_REVEAL_STEPS := 8
const CURVE_DATA = preload("res://scripts/dev/ResonanceCurveData.gd")
static var last_profile: Dictionary = {}


static func build_snapshot(snapshot: Dictionary, arena: Rect2, mark: Callable = Callable()) -> Array[Dictionary]:
	var render_started_usec := Time.get_ticks_usec()
	var wave_model := ResonanceRenderModel.new()
	var safe_zones: Array = snapshot.get("safe_zones", [])
	var prepared_safe_zones := SafeZoneGeometry.prepare_zones(safe_zones)
	var expanded_wave_zone_cache := {}
	var front_cache: Dictionary = snapshot.get("front_points", {})
	var wave_boundaries: Array[Dictionary] = []
	for wave in snapshot.get("waves", []):
		var color: Color = ResonanceCatalog.color_spec(wave["color_index"])["color"]
		var hostile := ResonanceRuntime.wave_side(wave) == &"enemy"
		var layers := ResonanceVisualStyle.hostile_layers(color) if hostile else ResonanceVisualStyle.wave_layers(color)
		var front_points: PackedVector2Array = front_cache.get(int(wave["id"]), PackedVector2Array())
		if front_points.is_empty():
			front_points = DeveloperWaveGeometry.front_points(wave)
		if hostile:
			wave_model.draw_teeth(front_points, color, safe_zones, wave.get("geometry") == "circle")
		# The normal combat path has no safe zones. Avoid running the same large
		# front through the clipper once per brightness layer in that case; the
		# immutable PackedVector2Array can be shared by all three draw commands.
		if safe_zones.is_empty():
			for style in layers:
				wave_model.draw_polyline(front_points, style.color, style.width, true)
			continue
		var nominal_clip := SafeZoneGeometry.clip_polyline(front_points, prepared_safe_zones, color, int(wave["id"]), true, not mark.is_valid())
		wave_boundaries.append_array(nominal_clip["boundaries"])
		# When the canvas has the same circular mask, all three layers can
		# share their original vertices. Keep the two-colour rim unmasked.
		if mark.is_valid():
			for style in layers:
				wave_model.draw_polyline(front_points, style.color, style.width, true)
			continue
		for style in layers:
			var width_key := roundi(float(style["width"]) * 100.0)
			if not expanded_wave_zone_cache.has(width_key):
				var expanded := SafeZoneGeometry.expanded_zones(safe_zones, float(style["width"]) * 0.5)
				expanded_wave_zone_cache[width_key] = SafeZoneGeometry.prepare_zones(expanded)
			var clipped := SafeZoneGeometry.clip_polyline(front_points, expanded_wave_zone_cache[width_key], color, int(wave["id"]), false)
			for points in clipped["visible_segments"]:
				wave_model.draw_polyline(points, style.color, style.width, true)

	var commands := wave_model.seal()
	if mark.is_valid():
		mark.call(wave_boundaries)
	else:
		commands.append_array(SafeZoneGeometry.boundary_commands(wave_boundaries))
	var wave_render_usec := Time.get_ticks_usec() - render_started_usec
	var resonance_build_usec := 0
	var resonance_clip_usec := 0
	var groups_by_type: Dictionary = snapshot.get("groups_by_type", {})
	var phase := float(snapshot.get("simulation_age", 0.0))
	for resonance_id in groups_by_type:
		# Фигуры одного цвета могут состоять из нескольких пар. Даже у
		# двух законных пар разных сторон не должно быть общей решётки.
		var sides := ResonanceRuntime.groups_by_side(groups_by_type[resonance_id])
		for side in sides:
			var groups: Array = sides[side]
			var resonance_model := ResonanceRenderModel.new()
			var resonance_build_started_usec := Time.get_ticks_usec()
			var first_group: Dictionary = groups[0]
			var first_wave: Dictionary = first_group["first"]
			var second_wave: Dictionary = first_group["second"]
			if first_wave["color_index"] == second_wave["color_index"]:
				append_same_color(resonance_model, resonance_id, groups, arena, phase)
			else:
				append_mixed(resonance_model, resonance_id, groups, arena, phase)
			var resonance_commands := _standardize_resonance_strokes(resonance_model.seal(), _unique_resonance_domains(groups), arena, side == &"enemy")
			resonance_build_usec += Time.get_ticks_usec() - resonance_build_started_usec
			var resonance_clip_started_usec := Time.get_ticks_usec()
			commands.append_array(_clip_admitted_resonance_commands(resonance_commands, safe_zones))
			resonance_clip_usec += Time.get_ticks_usec() - resonance_clip_started_usec
	last_profile = {
		"wave_usec": wave_render_usec,
		"resonance_build_usec": resonance_build_usec,
		"resonance_clip_usec": resonance_clip_usec,
	}
	return commands


static func _standardize_resonance_strokes(source_commands: Array[Dictionary], domains: Variant = null, arena: Rect2 = Rect2(), hostile := false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for command in source_commands:
		# Domain admission depends on the figure, not its three brightness layers.
		# Check the source command once without adding metadata to draw commands.
		if domains != null and not bool(command.get("domain_admitted", false)) and not _resonance_figure_allowed(_command_figure_origin(command), domains, arena):
			continue
		var command_type := StringName(command.get("type", &""))
		var is_stroke := command_type in [&"polyline", &"multiline", &"line", &"arc"]
		if command_type == &"circle":
			is_stroke = not bool(command.get("filled", true))
		if not is_stroke:
			result.append(command)
			continue
		var source_color := Color(command["color"])
		var layers := ResonanceVisualStyle.hostile_layers(source_color) if hostile else ResonanceVisualStyle.resonance_layers(source_color)
		for layer in layers:
			# Stroke layers are immutable and can share their (often large)
			# PackedVector2Array. A deep copy here multiplied spiral/rosette
			# allocation volume by the brightness-layer count every frame.
			var styled := command.duplicate(false)
			styled["color"] = layer["color"]
			styled["width"] = layer["width"]
			styled["visual_role"] = &"resonance_stroke"
			result.append(styled)
	return result


# Preserve the isolated clipper entry point used by existing geometry tests.
static func _clip_resonance_commands(source_commands: Array[Dictionary], groups: Array, safe_zones: Array, arena: Rect2) -> Array[Dictionary]:
	var admitted: Array[Dictionary] = []
	var domains := _unique_resonance_domains(groups)
	for command in source_commands:
		if bool(command.get("domain_admitted", false)) or _resonance_figure_allowed(_command_figure_origin(command), domains, arena):
			admitted.append(command)
	return _clip_admitted_resonance_commands(admitted, safe_zones)


static func _clip_admitted_resonance_commands(source_commands: Array[Dictionary], safe_zones: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var zone_cache := {
		0: SafeZoneGeometry.prepare_zones(safe_zones),
	}
	# Source figures were admitted before expanding their stroke layers.
	for command in source_commands:
		if safe_zones.is_empty() or command.get("visual_role") == &"hostile_teeth":
			result.append(command)
			continue
		var command_bounds := _command_bounds(command).grow(maxf(0.0, float(command.get("width", 0.0))) * 0.5)
		if not SafeZoneGeometry.overlaps_rect(zone_cache[0], command_bounds):
			result.append(command)
			continue
		# If even the stroke's enclosing rectangle is strictly inside one circle,
		# every segment is hidden and cannot create a boundary. Skip the per-edge
		# clipper; partial intersections keep their original precise path.
		if SafeZoneGeometry.rect_suppressed(zone_cache[0], command_bounds):
			continue
		match StringName(command.get("type", &"")):
			&"multiline":
				result.append_array(_clip_multiline(command["points"], command, safe_zones, true, zone_cache))
			&"polyline":
				result.append_array(_clip_polyline(command["points"], command, safe_zones, true, zone_cache))
			&"line":
				result.append_array(_clip_polyline(PackedVector2Array([command["from"], command["to"]]), command, safe_zones, true, zone_cache))
			&"arc":
				var arc_points := PackedVector2Array()
				var point_count := maxi(2, int(command["point_count"]))
				for index in range(point_count + 1):
					var ratio := float(index) / float(point_count)
					var angle := lerpf(float(command["start_angle"]), float(command["end_angle"]), ratio)
					arc_points.append(Vector2(command["center"]) + Vector2.from_angle(angle) * float(command["radius"]))
				result.append_array(_clip_polyline(arc_points, command, safe_zones, true, zone_cache))
			&"circle":
				if bool(command["filled"]):
					result.append_array(_clip_filled_circle(command, safe_zones, zone_cache))
				else:
					var circle_points := PackedVector2Array()
					for index in range(65):
						circle_points.append(Vector2(command["position"]) + Vector2.from_angle(TAU * float(index) / 64.0) * float(command["radius"]))
					result.append_array(_clip_polyline(circle_points, command, safe_zones, true, zone_cache))
	return _batch_multilines(_deduplicate_safe_zone_boundaries(result))


static func _command_bounds(command: Dictionary) -> Rect2:
	match StringName(command.get("type", &"")):
		&"line":
			return Rect2(Vector2(command["from"]), Vector2.ZERO).expand(Vector2(command["to"]))
		&"arc":
			var arc_radius := float(command["radius"])
			return Rect2(Vector2(command["center"]) - Vector2(arc_radius, arc_radius), Vector2(arc_radius, arc_radius) * 2.0)
		&"circle":
			var circle_radius := float(command["radius"])
			return Rect2(Vector2(command["position"]) - Vector2(circle_radius, circle_radius), Vector2(circle_radius, circle_radius) * 2.0)
		&"polyline", &"multiline":
			var points: PackedVector2Array = command["points"]
			if points.is_empty():
				return Rect2()
			var bounds := Rect2(points[0], Vector2.ZERO)
			for index in range(1, points.size()):
				bounds = bounds.expand(points[index])
			return bounds
	return Rect2(_command_figure_origin(command), Vector2.ZERO)


static func _unique_resonance_domains(groups: Array) -> Array[Dictionary]:
	# A cascade produces many wave pairs, but every volley from the same two
	# resonators has the same gameplay domain. Admission therefore only needs
	# one representative pair per source pair.
	var result: Array[Dictionary] = []
	var seen := {}
	for group_value in groups:
		var group: Dictionary = group_value
		var first: Dictionary = group["first"]
		var second: Dictionary = group["second"]
		if not first.has("source_id") or not second.has("source_id"):
			result.append(group)
			continue
		var first_id := int(first["source_id"])
		var second_id := int(second["source_id"])
		var key := Vector2i(mini(first_id, second_id), maxi(first_id, second_id))
		if seen.has(key):
			continue
		seen[key] = true
		result.append(group)
	return result


static func _deduplicate_safe_zone_boundaries(commands: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for command in commands:
		if not bool(command.get("safe_zone_boundary", false)):
			result.append(command)
			continue
		var center := Vector2(command["center"])
		var key := "%d:%d:%d:%d:%d:%d" % [
			roundi(center.x * 10.0),
			roundi(center.y * 10.0),
			roundi(float(command["radius"]) * 10.0),
			roundi(float(command["start_angle"]) * 1000.0),
			roundi(float(command["end_angle"]) * 1000.0),
			roundi(float(command["width"]) * 100.0),
		]
		if seen.has(key):
			continue
		seen[key] = true
		result.append(command)
	return result


static func _batch_multilines(commands: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var batches := {}
	for command in commands:
		var command_type := StringName(command.get("type", &""))
		if command_type not in [&"polyline", &"line"] or not bool(command.get("batchable", false)):
			result.append(command)
			continue
		var color := Color(command["color"])
		var key := "%d:%d:%d" % [color.to_rgba32(), roundi(float(command["width"]) * 100.0), int(bool(command["antialiased"]))]
		if not batches.has(key):
			batches[key] = {
				"type": &"multiline",
				"points": PackedVector2Array(),
				"color": color,
				"width": command["width"],
				"antialiased": command["antialiased"],
				"visual_role": command.get("visual_role", &""),
			}
		var points: PackedVector2Array = command["points"] if command_type == &"polyline" else PackedVector2Array([command["from"], command["to"]])
		var batch: Dictionary = batches[key]
		var segments: PackedVector2Array = batch["points"]
		for index in range(points.size() - 1):
			segments.append(points[index])
			segments.append(points[index + 1])
		batch["points"] = segments
	for batch in batches.values():
		result.append(batch)
	return result


static func _clip_polyline(points: PackedVector2Array, style: Dictionary, safe_zones: Array, add_boundaries: bool = true, zone_cache: Dictionary = {}) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if points.size() < 2:
		return result
	var stroke_width := maxf(0.0, float(style["width"]))
	var width_key := roundi(stroke_width * 1000000.0)
	if not zone_cache.has(width_key):
		var expanded_zones := SafeZoneGeometry.expanded_zones(safe_zones, stroke_width * 0.5)
		zone_cache[width_key] = SafeZoneGeometry.prepare_zones(expanded_zones)
	var clipped := SafeZoneGeometry.clip_polyline(points, zone_cache[width_key], Color(style["color"]), -1, false)
	for visible_points in clipped["visible_segments"]:
		_append_clipped_polyline(result, visible_points, style)
	if add_boundaries and float(style["width"]) <= 3.0:
		var nominal := SafeZoneGeometry.clip_polyline(points, zone_cache[0], Color(style["color"]))
		result.append_array(SafeZoneGeometry.boundary_commands(nominal["boundaries"]))
	return result


static func _clip_multiline(points: PackedVector2Array, style: Dictionary, safe_zones: Array, add_boundaries: bool = true, zone_cache: Dictionary = {}) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if points.size() < 2:
		return result
	var stroke_width := maxf(0.0, float(style["width"]))
	var width_key := roundi(stroke_width * 1000000.0)
	if not zone_cache.has(width_key):
		var expanded_zones := SafeZoneGeometry.expanded_zones(safe_zones, stroke_width * 0.5)
		zone_cache[width_key] = SafeZoneGeometry.prepare_zones(expanded_zones)
	var clipped := SafeZoneGeometry.clip_multiline(points, zone_cache[width_key], Color(style["color"]), -1, false)
	for visible_points in clipped["visible_segments"]:
		_append_clipped_polyline(result, visible_points, style)
	if add_boundaries and float(style["width"]) <= 3.0:
		var nominal := SafeZoneGeometry.clip_multiline(points, zone_cache[0], Color(style["color"]))
		result.append_array(SafeZoneGeometry.boundary_commands(nominal["boundaries"]))
	return result


static func _append_clipped_polyline(result: Array[Dictionary], points: PackedVector2Array, style: Dictionary) -> void:
	if points.size() < 2:
		return
	var command := {
		"type": &"polyline",
		"points": points,
		"color": style["color"],
		"width": style["width"],
		"antialiased": style["antialiased"],
	}
	if style.has("visual_role"):
		command["visual_role"] = style["visual_role"]
	if style.has("figure_origin"):
		command["figure_origin"] = style["figure_origin"]
	if style.has("batchable"):
		command["batchable"] = style["batchable"]
	result.append(command)


static func _clip_filled_circle(command: Dictionary, safe_zones: Array, zone_cache: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var center := Vector2(command["position"])
	var radius := float(command["radius"])
	var y := -radius
	while y <= radius + 0.01:
		var half_width := sqrt(maxf(0.0, radius * radius - y * y))
		var scanline := PackedVector2Array([center + Vector2(-half_width, y), center + Vector2(half_width, y)])
		var style := command.duplicate(false)
		style["width"] = 1.25
		result.append_array(_clip_polyline(scanline, style, safe_zones, false, zone_cache))
		y += 1.0
	return result


static func _command_figure_origin(command: Dictionary) -> Vector2:
	if command.has("figure_origin"):
		return Vector2(command["figure_origin"])
	match StringName(command.get("type", &"")):
		&"line":
			return (Vector2(command["from"]) + Vector2(command["to"])) * 0.5
		&"arc":
			return Vector2(command["center"])
		&"circle":
			return Vector2(command["position"])
		&"polyline":
			var points: PackedVector2Array = command["points"]
			var center := Vector2.ZERO
			for point in points:
				center += point
			return center / maxf(float(points.size()), 1.0)
	return Vector2.ZERO


static func _resonance_figure_allowed(origin: Vector2, groups: Array, arena: Rect2) -> bool:
	for group_value in groups:
		var group: Dictionary = group_value
		if ResonatorGameplayRules.point_in_resonance_domain(origin, group["first"], group["second"], arena):
			return true
	return false


static func append_same_color(model: ResonanceRenderModel, resonance_id: String, groups: Array, arena: Rect2, phase: float) -> void:
	match resonance_id:
		"ff":
			_append_lissajous_groups(model, groups, phase)
		"ss":
			_append_guarded_delaunay_edges(model, _unique_points(groups), groups, _group_color(groups))
		"gg":
			_append_rosettes(model, groups, phase)
		"zz":
			_append_gielis_leaves(model, groups, phase)
		"yy":
			_append_sector_fans(model, groups)
		"gold_gold":
			_append_penrose_tiles(model, groups, arena)
		"kk":
			_append_guarded_voronoi(model, _unique_points(groups), groups, _group_color(groups))


static func append_mixed(model: ResonanceRenderModel, resonance_id: String, groups: Array, arena: Rect2, phase: float) -> void:
	match resonance_id:
		"fs":
			_append_lissajous_projections(model, groups, phase)
		"sg":
			_append_delaunay_circumcircles(model, _unique_points(groups), groups, ResonanceCatalog.resonance_color(1, 2))
		"zg":
			_append_radial_fourier(model, groups, phase)
		"yz":
			_append_branching_bushes(model, groups)
		"gy":
			_append_rhombic_grids(model, groups, arena)
		"kg":
			_append_inflation_stars(model, groups, phase)


static func append_persistent_global(model: ResonanceRenderModel, resonance_id: String, state: Dictionary, arena: Rect2, simulation_age: float) -> void:
	match resonance_id:
		"fs":
			_append_persistent_lissajous_projections(model, state, simulation_age)
		"gy":
			_render_rhombic_grid(model, state, arena, simulation_age)
		"gold_gold":
			_render_penrose_grid(model, state, arena, simulation_age)


static func _append_lissajous_groups(model: ResonanceRenderModel, groups: Array, _phase: float) -> void:
	var points := ResonanceGraphGeometry.unique_points(groups)
	for edge in ResonanceGraphGeometry.minimum_spanning_graph_edges(points, groups):
		var first: Vector2 = edge["first"]
		var second: Vector2 = edge["second"]
		var center := (first + second) * 0.5
		var axis := second - first
		var distance := axis.length()
		if distance < 2.0:
			continue
		axis /= distance
		var perpendicular := Vector2(-axis.y, axis.x)
		var longitudinal := minf(30.0, distance * 0.18)
		var transverse := distance * 0.44
		var seed := int(edge["seed"])
		var ratio := _lissajous_ratio_from_seed(seed)
		var age := float(edge["age"])
		var reveal := _smoothstep(age / ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL)
		var precession := _lissajous_precession_from_seed(age, seed)
		var color := ResonanceCatalog.resonance_color(0, 0)
		var curve := _lissajous_curve(center, axis, perpendicular, longitudinal, transverse, ratio, precession)
		model.draw_polyline(curve, Color(color, reveal), 1.0, true, center)


static func _append_guarded_delaunay_edges(model: ResonanceRenderModel, points: Array[Vector2], groups: Array, color: Color) -> void:
	var stages := _guarded_delaunay_stages(points, groups)
	if stages.is_empty():
		for edge in ResonanceGraphGeometry.minimum_spanning_graph_edges(points, groups):
			model.draw_line(edge["first"], edge["second"], Color(color, 0.72), 2.0, true, null, true)
		return
	for stage in stages:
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
			model.draw_line(cluster[edge.x], cluster[edge.y], Color(color, 0.72), 2.0, true, null, true)


static func _append_lissajous_projections(model: ResonanceRenderModel, groups: Array, _phase: float) -> void:
	var state: Dictionary = {}
	if not groups.is_empty():
		state = groups[0].get("global_state", {}) as Dictionary
	if state.is_empty():
		var points := ResonanceGraphGeometry.unique_points(groups)
		for edge in ResonanceGraphGeometry.minimum_spanning_graph_edges(points, groups):
			_append_lissajous_projection_edge(model, edge, float(edge["age"]), 1.0)
		return
	var simulation_age := float(groups[0].get("simulation_age", 0.0))
	_append_persistent_lissajous_projections(model, state, simulation_age)


static func _append_lissajous_projection_edge(model: ResonanceRenderModel, edge: Dictionary, age: float, alpha: float) -> void:
	var first: Vector2 = edge["first"]
	var second: Vector2 = edge["second"]
	var axis := second - first
	var distance := axis.length()
	if distance < 2.0 or alpha <= 0.0:
		return
	axis /= distance
	var center := (first + second) * 0.5
	var seed := int(edge["seed"])
	var ratio := _lissajous_ratio_from_seed(seed)
	var reveal := _smoothstep(age / ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL)
	var clock := _lissajous_clock_from_seed(age, seed)
	var precession := _lissajous_precession_from_seed(age, seed)
	var coordinate := _lissajous_fast_coordinate(ratio, clock, precession)
	var half_length := distance * 0.5 * reveal
	var color := ResonanceCatalog.resonance_color(0, 1)
	var runner := center + axis * half_length * coordinate
	model.draw_circle(runner, 7.5, Color(color.lightened(0.25), 0.24 * alpha), true, -1.0, false, &"resonance_effect", runner)
	model.draw_circle(runner, 4.5, Color(INK, INK.a * alpha), true, -1.0, false, &"resonance_effect", runner)


static func _append_persistent_lissajous_projections(model: ResonanceRenderModel, state: Dictionary, simulation_age: float) -> void:
	var history := state.get("fs_edges", {}) as Dictionary
	for key in history:
		var edge := history[key] as Dictionary
		var time_since_seen := maxf(0.0, simulation_age - float(edge["last_seen"]))
		var alpha := _fs_history_alpha(time_since_seen)
		var age := maxf(0.0, simulation_age - float(edge["birth_time"]))
		_append_lissajous_projection_edge(model, edge, age, alpha)


static func _fs_history_alpha(time_since_seen: float) -> float:
	var retention := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * FS_EDGE_RETENTION_PERIODS
	return 1.0 - _smoothstep(time_since_seen / retention)


static func _lissajous_seed(group: Dictionary) -> int:
	var first: Dictionary = group["first"]
	var second: Dictionary = group["second"]
	var first_volley := mini(int(first.get("volley_index", 0)), int(second.get("volley_index", 0)))
	var second_volley := maxi(int(first.get("volley_index", 0)), int(second.get("volley_index", 0)))
	var first_source := mini(int(first.get("source_id", 0)), int(second.get("source_id", 0)))
	var second_source := maxi(int(first.get("source_id", 0)), int(second.get("source_id", 0)))
	return first_volley * 97 + second_volley * 53 + first_source * 29 + second_source * 17


static func _lissajous_ratio(group: Dictionary) -> Vector2i:
	return _lissajous_ratio_from_seed(_lissajous_seed(group))


static func _lissajous_ratio_from_seed(seed: int) -> Vector2i:
	return Vector2i(LISSAJOUS_RATIOS[posmod(seed, LISSAJOUS_RATIOS.size())])


static func _lissajous_phase_offset(group: Dictionary) -> float:
	return _lissajous_phase_offset_from_seed(_lissajous_seed(group))


static func _lissajous_phase_offset_from_seed(seed: int) -> float:
	return TAU * float(posmod(seed * 73, 360)) / 360.0


static func _lissajous_clock(age: float, group: Dictionary) -> float:
	return _lissajous_clock_from_seed(age, _lissajous_seed(group))


static func _lissajous_clock_from_seed(age: float, seed: int) -> float:
	var period := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * LISSAJOUS_CYCLE_PERIODS
	return TAU * age / period + _lissajous_phase_offset_from_seed(seed)


static func _lissajous_precession(age: float, group: Dictionary) -> float:
	return _lissajous_precession_from_seed(age, _lissajous_seed(group))


static func _lissajous_precession_from_seed(age: float, seed: int) -> float:
	var period := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * LISSAJOUS_PRECESSION_PERIODS
	return TAU * age / period + _lissajous_phase_offset_from_seed(seed) * 0.5


static func _lissajous_fast_coordinate(ratio: Vector2i, t: float, precession: float) -> float:
	return sin(float(ratio.x) * t + precession)


static func _lissajous_position(center: Vector2, axis: Vector2, perpendicular: Vector2, longitudinal: float, transverse: float, ratio: Vector2i, t: float, precession: float) -> Vector2:
	var fast_coordinate := _lissajous_fast_coordinate(ratio, t, precession)
	var slow_coordinate := sin(float(ratio.y) * t)
	return center + perpendicular * longitudinal * fast_coordinate + axis * transverse * slow_coordinate


static func _lissajous_curve(center: Vector2, axis: Vector2, perpendicular: Vector2, longitudinal: float, transverse: float, ratio: Vector2i, precession: float) -> PackedVector2Array:
	var curve := PackedVector2Array()
	for index in range(LISSAJOUS_CURVE_SEGMENTS + 1):
		var t := TAU * float(index) / float(LISSAJOUS_CURVE_SEGMENTS)
		curve.append(_lissajous_position(center, axis, perpendicular, longitudinal, transverse, ratio, t, precession))
	return curve


static func _append_delaunay_circumcircles(model: ResonanceRenderModel, points: Array[Vector2], groups: Array, color: Color) -> void:
	var source_distance := 320.0
	if not groups.is_empty():
		source_distance = Vector2(groups[0]["first"]["origin"]).distance_to(Vector2(groups[0]["second"]["origin"]))
	var radius_limit := source_distance * 0.55 # accepted limit 2.2 for sources four units apart
	var stages := _guarded_delaunay_stages(points, groups)
	if stages.is_empty():
		for edge in ResonanceGraphGeometry.minimum_spanning_graph_edges(points, groups):
			var first := Vector2(edge["first"])
			var second := Vector2(edge["second"])
			var radius := first.distance_to(second) * 0.5
			if radius > 0.5 and radius <= radius_limit:
				var source := (first + second) * 0.5
				model.draw_arc(source, radius, 0.0, TAU, 72, Color(color, 0.55), 1.6, true, source)
		return
	for stage in stages:
		var cluster: Array[Vector2] = stage["points"]
		var local_step := float(stage["local_step"])
		var accepted_circles: Array[Dictionary] = []
		for triangle in stage["triangles"]:
			if triangle.x >= cluster.size() or triangle.y >= cluster.size() or triangle.z >= cluster.size():
				continue
			var circle := _circumcircle(cluster[triangle.x], cluster[triangle.y], cluster[triangle.z])
			if circle.is_empty():
				continue
			var radius := sqrt(float(circle["radius_sq"]))
			if radius > radius_limit:
				continue
			var duplicate := false
			for accepted in accepted_circles:
				if _circumcircles_are_equivalent(circle, accepted, local_step):
					duplicate = true
					break
			if duplicate:
				continue
			accepted_circles.append(circle)
			var source := (cluster[triangle.x] + cluster[triangle.y] + cluster[triangle.z]) / 3.0
			model.draw_arc(circle["center"], radius, 0.0, TAU, 72, Color(color, 0.55), 1.6, true, source)


static func _append_radial_fourier(model: ResonanceRenderModel, groups: Array, phase: float) -> void:
	var master: PackedVector2Array = CURVE_DATA.radial_master()
	var smooth: PackedVector2Array = CURVE_DATA.radial_smooth()
	var scales := [0.58, 0.86, 1.15]
	var maturities := [0.30, 0.58, 1.00]
	for group in groups:
		var first: Dictionary = group["first"]
		var second: Dictionary = group["second"]
		var green_wave: Dictionary = first if first["color_index"] == 3 else second
		var color := ResonanceCatalog.resonance_color(2, 3)
		for point_value in group["points"]:
			var point: Vector2 = point_value
			var spiral_parameter := point.distance_to(Vector2(green_wave["origin"])) / DeveloperWaveGeometry.SPIRAL_PITCH
			var stages := clampi(int(spiral_parameter / PI) + 1, 1, 3)
			var orientation := (point - Vector2(green_wave["origin"])).angle() - PI * 0.5
			for stage in range(stages):
				var curve := _placed_stage_curve(master, smooth, maturities[stage], point, scales[stage] * CURVE_UNIT, orientation, 1.0)
				model.draw_polyline(curve, Color(color.lightened(stage * 0.07), 0.64 + stage * 0.15), 1.55 + stage * 0.28, true, point, false, true)


static func _append_branching_bushes(model: ResonanceRenderModel, groups: Array) -> void:
	var color := ResonanceCatalog.resonance_color(3, 4)
	var segments := _build_local_bush()
	for group in groups:
		var first: Dictionary = group["first"]
		var second: Dictionary = group["second"]
		var green_wave: Dictionary = first if first["color_index"] == 3 else second
		var yellow_wave: Dictionary = first if first["color_index"] == 4 else second
		var source_axis := Vector2(yellow_wave["origin"]) - Vector2(green_wave["origin"])
		var rotation := float(yellow_wave["angle"]) + PI # turn the complete bush 180 degrees along the yellow line
		var age := float(group.get("effect_age", 0.0)) + float(BUSH_INITIAL_COMPLETED_BRANCHES) * ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL
		for point_value in group["points"]:
			var point: Vector2 = point_value
			var side := 1.0 if source_axis.cross(point - Vector2(green_wave["origin"])) >= 0.0 else -1.0
			for segment in segments:
				var progress := clampf((age - float(segment["birth"])) / float(segment["growth_duration"]), 0.0, 1.0)
				if progress <= 0.0:
					continue
				var local_a: Vector2 = segment["start"]
				var local_b: Vector2 = local_a.lerp(Vector2(segment["end"]), _smoothstep(progress))
				local_a.y *= side
				local_b.y *= side
				var a := point + (local_a * 43.2).rotated(rotation)
				var b := point + (local_b * 43.2).rotated(rotation)
				model.draw_line(a, b, Color(color, 0.86), 1.8, true, point, true, true)


static func _append_rhombic_grids(model: ResonanceRenderModel, groups: Array, _arena: Rect2) -> void:
	if groups.is_empty() or not groups[0].has("global_state"):
		return
	var state: Dictionary = groups[0]["global_state"]
	var simulation_age := float(groups[0]["simulation_age"])
	_render_rhombic_grid(model, state, _arena, simulation_age)


static func _render_rhombic_grid(model: ResonanceRenderModel, state: Dictionary, arena: Rect2, simulation_age: float) -> void:
	if not state.has("u"):
		return
	var origin := _global_grid_origin(state, simulation_age)
	var u: Vector2 = state["u"]
	var v: Vector2 = state["v"]
	var color := ResonanceCatalog.resonance_color(4, 5)
	for tile_key in state["tile_births"]:
		var birth := float(state["tile_births"][tile_key])
		if simulation_age < birth:
			continue
		var coordinate: Vector2i = state["tile_coordinates"].get(tile_key, Vector2i.ZERO)
		var offset: Vector2 = state["tile_offsets"].get(tile_key, Vector2.ZERO)
		var p0 := origin + offset + float(coordinate.x) * u + float(coordinate.y) * v
		var center := p0 + 0.5 * (u + v)
		if not arena.grow(48.0).has_point(center):
			continue
		# Quantized reveal frames are visually indistinguishable at 60 Hz and
		# let all tiles on the same animation frame share one multiline draw.
		var alpha := snappedf(_smoothstep((simulation_age - birth) / GY_TILE_REVEAL_TIME), 1.0 / float(GY_TILE_REVEAL_STEPS))
		var tile := PackedVector2Array([p0, p0 + u, p0 + u + v, p0 + v, p0])
		model.draw_polyline(tile, Color(color, 0.76 * alpha), 1.65, true, center, true, true)


static func _global_grid_origin(state: Dictionary, simulation_age: float) -> Vector2:
	return Vector2(state["anchor"]) + Vector2(state.get("grid_velocity", Vector2.ZERO)) * (simulation_age - float(state["birth_time"]))


static func _build_local_bush() -> Array[Dictionary]:
	var shoots := {}
	shoots["M1"] = _build_shoot(Vector2.ZERO, 90.0, Vector2(0.00, 1.00), 6, 0.96, 0.0, 0.70, 1.5, 0)
	shoots["M2"] = _build_shoot(shoots["M1"]["points"][1], shoots["M1"]["angles"][0], Vector2(-0.32, 0.80), 4, 0.82, 34.0, 0.65, 2.5, 0)
	shoots["M3"] = _build_shoot(shoots["M1"]["points"][2], shoots["M1"]["angles"][1], Vector2(0.31, 0.79), 4, 0.82, -32.0, 0.65, 2.5, 1)
	shoots["M4"] = _build_shoot(shoots["M2"]["points"][1], shoots["M2"]["angles"][0], Vector2(-0.56, 0.56), 3, 0.76, 24.0, 0.65, 3.0, 1)
	shoots["M5"] = _build_shoot(shoots["M3"]["points"][1], shoots["M3"]["angles"][0], Vector2(0.55, 0.62), 3, 0.76, -24.0, 0.65, 3.0, 0)
	var result: Array[Dictionary] = []
	var branch_names := ["M1", "M2", "M3", "M4", "M5"]
	for branch_index in range(branch_names.size()):
		var name: String = branch_names[branch_index]
		var branch_segments: Array = shoots[name]["segments"]
		var segment_duration := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL / float(branch_segments.size())
		for index in range(branch_segments.size()):
			var segment: Dictionary = shoots[name]["segments"][index]
			segment["birth"] = (float(branch_index) * ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL) + float(index) * segment_duration
			segment["growth_duration"] = segment_duration
			segment["branch_index"] = branch_index
			result.append(segment)
	return result


static func _build_shoot(start: Vector2, parent_angle: float, target: Vector2, count: int, ratio: float, split_angle: float, steering: float, alternation: float, phase: int) -> Dictionary:
	var points: Array[Vector2] = [start]
	var angles: Array[float] = []
	var segments: Array[Dictionary] = []
	var first_length := start.distance_to(target) * (1.0 - ratio) / (1.0 - pow(ratio, count))
	var angle := parent_angle + split_angle
	for index in range(count):
		if index > 0:
			var desired := rad_to_deg((target - points[-1]).angle())
			angle += steering * wrapf(desired - angle, -180.0, 180.0) + alternation * (-1.0 if (index + phase) % 2 else 1.0)
		var length := first_length * pow(ratio, index)
		var next := points[-1] + Vector2.from_angle(deg_to_rad(angle)) * length
		if (target - points[-1]).dot(next - points[-1]) <= 0.0:
			angle = rad_to_deg((target - points[-1]).angle())
			next = points[-1] + Vector2.from_angle(deg_to_rad(angle)) * length
		segments.append({"start": points[-1], "end": next})
		points.append(next)
		angles.append(angle)
	return {"points": points, "angles": angles, "segments": segments}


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


static func _point_segment_distance(point: Vector2, a: Vector2, b: Vector2) -> float:
	var edge := b - a
	if edge.length_squared() < 0.0001:
		return point.distance_to(a)
	var t := clampf((point - a).dot(edge) / edge.length_squared(), 0.0, 1.0)
	return point.distance_to(a + edge * t)


static func _append_inflation_stars(model: ResonanceRenderModel, groups: Array, phase: float) -> void:
	var color := ResonanceCatalog.resonance_color(5, 6)
	for group in groups:
		var first: Dictionary = group["first"]
		var second: Dictionary = group["second"]
		var age := minf(float(first["age"]), float(second["age"]))
		var distance_scale := float(first.get("distance_scale", 1.0))
		var stages := clampi(int(age / KG_STAGE_TIME) + 1, 1, KG_STAGE_COUNT)
		for point_value in group["points"]:
			var point: Vector2 = point_value
			for stage in range(stages):
				var outer_radius := KG_BASE_OUTER_RADIUS * distance_scale * pow(GOLDEN_RATIO, stage)
				var inner_radius := outer_radius * float(KG_INNER_RADIUS_RATIOS[stage])
				var star := _inflation_star_polygon(point, outer_radius, inner_radius, -PI * 0.5 + phase * 0.025)
				model.draw_polyline(star, Color(color.lightened(stage * 0.10), 0.68 + stage * 0.20), 1.5, true, point, false, true)


static func _inflation_star_polygon(center: Vector2, outer_radius: float, inner_radius: float, orientation: float) -> PackedVector2Array:
	var star := PackedVector2Array()
	for vertex in range(KG_STAR_POINTS * 2 + 1):
		var angle := orientation + PI * float(vertex) / float(KG_STAR_POINTS)
		var radius := outer_radius if vertex % 2 == 0 else inner_radius
		star.append(center + Vector2.from_angle(angle) * radius)
	return star


static func _append_rosettes(model: ResonanceRenderModel, groups: Array, _phase: float) -> void:
	var points := _unique_points(groups)
	var point_ages := _unique_point_effect_ages(points, groups)
	var color := ResonanceCatalog.color_spec(2)["color"] as Color
	var inner_layer := int(CYAN_ROSETTE_LAYERS[0])
	var outer_layer := int(CYAN_ROSETTE_LAYERS[1])
	var inner_final_age := 1.0 - float(CYAN_ROSETTE_SOURCE_LAUNCH_TIMES[inner_layer])
	var inner_final_params := _cyan_rosette_front_params(inner_final_age, inner_layer)
	var inner_color := Color(color.lightened(0.08 * inner_layer), 0.58 + 0.10 * inner_layer)
	var stages := _guarded_delaunay_stages(points, groups)
	if stages.is_empty():
		for edge in ResonanceGraphGeometry.minimum_spanning_graph_edges(points, groups):
			var first := Vector2(edge["first"])
			var second := Vector2(edge["second"])
			var base := first.distance_to(second) * 0.5 * CYAN_ROSETTE_INSET
			var age := minf(float(point_ages.get(first, 0.0)), float(point_ages.get(second, 0.0)))
			_append_cyan_rosette_growth(model, (first + second) * 0.5, base, age, color, inner_layer, outer_layer, inner_final_params, inner_color)
		return
	for stage in stages:
		var cluster: Array[Vector2] = stage["points"]
		var triangles: Array[Vector3i] = stage["triangles"]
		for triangle in triangles:
			if not _triangle_uses_only_real_points(triangle, cluster.size()):
				continue
			var first := cluster[triangle.x]
			var second := cluster[triangle.y]
			var third := cluster[triangle.z]
			var incircle := _triangle_incircle(first, second, third)
			if incircle.is_empty():
				continue
			var base := float(incircle["radius"]) * CYAN_ROSETTE_INSET
			if base < CYAN_ROSETTE_MIN_RADIUS:
				continue
			var center: Vector2 = incircle["center"]
			var age := minf(float(point_ages.get(first, 0.0)), minf(float(point_ages.get(second, 0.0)), float(point_ages.get(third, 0.0))))
			_append_cyan_rosette_growth(model, center, base, age, color, inner_layer, outer_layer, inner_final_params, inner_color)


static func _append_cyan_rosette_growth(model: ResonanceRenderModel, center: Vector2, base: float, age: float, color: Color, inner_layer: int, outer_layer: int, inner_final_params: Vector4, inner_color: Color) -> void:
	if base < CYAN_ROSETTE_MIN_RADIUS:
		return
	var first_period := _cyan_rosette_period_progress(age, 0)
	var second_period := _cyan_rosette_period_progress(age, 1)
	if first_period <= 0.0:
		return
	if second_period <= 0.0:
		var first_profile := _cyan_rosette_profile(inner_layer, first_period)
		_append_cyan_rosette_profile(model, center, base * 0.5 * first_period, first_profile, inner_color)
		return
	var transition := second_period
	var outer_age := transition * (1.0 - float(CYAN_ROSETTE_SOURCE_LAUNCH_TIMES[outer_layer]))
	var outer_params := _cyan_rosette_front_params(outer_age, outer_layer)
	var expanded_params := inner_final_params.lerp(outer_params, transition)
	var expanded_profile := _cyan_rosette_profile_from_params(expanded_params)
	var expanded_lightening := lerpf(0.08 * inner_layer, 0.08 * outer_layer, transition)
	var expanded_alpha := lerpf(0.58 + 0.10 * inner_layer, 0.58 + 0.10 * outer_layer, transition)
	var expanded_color := Color(color.lightened(expanded_lightening), expanded_alpha)
	var shared_rotation := _cyan_rosette_profile_rotation(expanded_profile)
	_append_cyan_rosette_profile(model, center, base * lerpf(0.5, 1.0, transition), expanded_profile, expanded_color, shared_rotation)
	var new_inner_profile := _cyan_rosette_profile(inner_layer, second_period)
	_append_cyan_rosette_profile(model, center, base * 0.5 * second_period, new_inner_profile, inner_color, shared_rotation)


static func _cyan_rosette_period_progress(age: float, growth_step: int) -> float:
	# The accepted G/G growth advances exactly once per shared metronome beat.
	var period := CYAN_ROSETTE_ANIMATION_PERIOD
	return _smoothstep((age - float(growth_step) * period) / period)


static func _cyan_rosette_front_params(source_age: float, layer: int) -> Vector4:
	var launch := float(CYAN_ROSETTE_SOURCE_LAUNCH_TIMES[layer])
	var age01 := clampf(source_age / (1.0 - launch), 0.0, 1.0)
	var growth := _smoothstep(age01)
	var radius := 0.18 + CYAN_ROSETTE_SOURCE_BASE_SPEED * source_age
	var a := (0.06 + 0.08 * float(layer)) * growth
	var b := (0.02 + 0.03 * float(layer)) * growth
	var phi := 0.7 * source_age + 0.35 * float(layer)
	return Vector4(radius, a, b, phi)


static func _cyan_rosette_radius(theta: float, params: Vector4) -> float:
	return params.x + params.y * cos(CYAN_ROSETTE_SOURCE_HARMONIC * theta + params.w) + params.z * cos(2.0 * CYAN_ROSETTE_SOURCE_HARMONIC * theta + 0.5 * params.w)


static func _cyan_rosette_profile(layer: int, progress: float) -> PackedFloat32Array:
	var source_age := clampf(progress, 0.0, 1.0) * (1.0 - float(CYAN_ROSETTE_SOURCE_LAUNCH_TIMES[layer]))
	var params := _cyan_rosette_front_params(source_age, layer)
	return _cyan_rosette_profile_from_params(params)


static func _cyan_rosette_profile_from_params(params: Vector4) -> PackedFloat32Array:
	var profile := PackedFloat32Array()
	for index in range(CYAN_ROSETTE_CURVE_SEGMENTS + 1):
		var theta := TAU * float(index) / float(CYAN_ROSETTE_CURVE_SEGMENTS)
		profile.append(_cyan_rosette_radius(theta, params))
	return profile


static func _cyan_rosette_profile_rotation(profile: PackedFloat32Array) -> float:
	var peak_index := 0
	var peak_radius := -INF
	for index in range(profile.size() - 1):
		if profile[index] > peak_radius:
			peak_radius = profile[index]
			peak_index = index
	return PI * 0.5 - TAU * float(peak_index) / float(CYAN_ROSETTE_CURVE_SEGMENTS)


static func _append_cyan_rosette_profile(model: ResonanceRenderModel, center: Vector2, envelope_radius: float, profile: PackedFloat32Array, color: Color, rotation_override: float = INF) -> void:
	if envelope_radius <= 0.0 or profile.is_empty():
		return
	var peak_radius := -INF
	for index in range(profile.size() - 1):
		if profile[index] > peak_radius:
			peak_radius = profile[index]
	if peak_radius <= 0.001:
		return
	var rotation := _cyan_rosette_profile_rotation(profile) if is_inf(rotation_override) else rotation_override
	var curve := PackedVector2Array()
	for index in range(profile.size()):
		var theta := TAU * float(index) / float(CYAN_ROSETTE_CURVE_SEGMENTS)
		curve.append(center + Vector2.from_angle(theta + rotation) * envelope_radius * profile[index] / peak_radius)
	model.draw_polyline(curve, color, 2.0, true, center)


static func _append_gielis_leaves(model: ResonanceRenderModel, groups: Array, phase: float) -> void:
	var master: PackedVector2Array = CURVE_DATA.gielis_master()
	var smooth: PackedVector2Array = CURVE_DATA.gielis_smooth()
	var scales := [0.72, 1.02, 1.31, 1.60]
	var maturities := [0.30, 0.56, 0.80, 1.00]
	for group in groups:
		var first_wave: Dictionary = group["first"]
		var second_wave: Dictionary = group["second"]
		var axis: Vector2 = second_wave["origin"] - first_wave["origin"]
		var axis_angle := axis.angle()
		var age := minf(float(first_wave["age"]), float(second_wave["age"]))
		var stages := clampi(int(age / 0.5) + 1, 1, 4)
		for point_value in group["points"]:
			var point: Vector2 = point_value
			var side := 1.0 if axis.cross(point - Vector2(first_wave["origin"])) >= 0.0 else -1.0
			for stage in range(stages):
				var curve := _placed_stage_curve(master, smooth, maturities[stage], point, scales[stage] * CURVE_UNIT, axis_angle, side)
				var green := ResonanceCatalog.color_spec(3)["color"] as Color
				model.draw_polyline(curve, Color(green.lightened(0.08 * stage), 0.62 + stage * 0.11), 1.48 + stage * 0.22, true, point, false, true)


static func _placed_stage_curve(master: PackedVector2Array, smooth: PackedVector2Array, maturity: float, center: Vector2, scale: float, rotation: float, y_sign: float) -> PackedVector2Array:
	var curve := PackedVector2Array()
	var blend := _smoothstep(maturity)
	var step := maxi(1, ceili(float(master.size() - 1) / float(ACCEPTED_CURVE_MAX_SEGMENTS)))
	for index in range(0, master.size(), step):
		var local := smooth[index].lerp(master[index], blend)
		local.y *= y_sign
		curve.append(center + (local * scale).rotated(rotation))
	if master.size() > 1 and (master.size() - 1) % step != 0:
		var local := smooth[-1].lerp(master[-1], blend)
		local.y *= y_sign
		curve.append(center + (local * scale).rotated(rotation))
	return curve


static func _smoothstep(value: float) -> float:
	var x := clampf(value, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func _append_sector_fans(model: ResonanceRenderModel, groups: Array) -> void:
	for group in groups:
		var first_wave: Dictionary = group["first"]
		var second_wave: Dictionary = group["second"]
		var first_is_a := int(first_wave["source_id"]) < int(second_wave["source_id"])
		var wave_a: Dictionary = first_wave if first_is_a else second_wave
		var wave_b: Dictionary = second_wave if first_is_a else first_wave
		var first_angle := float(wave_a["angle"]) + PI * 0.5
		var second_angle := float(wave_b["angle"]) + PI * 0.5
		if _yy_reverse_sweep(wave_a, wave_b):
			var swap_angle := first_angle
			first_angle = second_angle
			second_angle = swap_angle
		var effect_age := float(group.get("effect_age", 0.0))
		var age := fposmod(effect_age, YY_CYCLE_TIME)
		var appear := _smoothstep(age / YY_PLATEAU_TIME)
		var fade := 1.0 - _smoothstep((age - YY_PLATEAU_TIME) / YY_FADE_TIME) if age > YY_PLATEAU_TIME else 1.0
		var global_alpha := appear * fade
		if global_alpha <= 0.0:
			continue
		var yellow := ResonanceCatalog.color_spec(4)["color"] as Color
		# Draw and animate an independent fan at every current geometric intersection.
		var fan_segments := PackedVector2Array()
		for point_value in group["points"]:
			var point: Vector2 = point_value
			for line_index in range(YY_LINE_COUNT):
				var local_age := age - float(line_index) * YY_LINE_DELAY
				if local_age <= 0.0:
					continue
				var ratio := float(line_index) / float(YY_LINE_COUNT - 1)
				var angle := lerp_angle(first_angle, second_angle, ratio)
				var direction := Vector2.from_angle(angle)
				var local_alpha := _smoothstep(local_age / YY_LINE_REVEAL_TIME) * fade
				var center_peak := 1.0 + (YY_CENTER_LENGTH_BOOST - 1.0) * (1.0 - absf(2.0 * ratio - 1.0))
				var half_length := YY_PARENT_HALF_LENGTH * center_peak * local_alpha
				fan_segments.append(point - direction * half_length)
				fan_segments.append(point + direction * half_length)
		if not fan_segments.is_empty():
			model.draw_multiline(fan_segments, Color(yellow.lightened(0.24), 0.92 * global_alpha), 2.4, true, true)


static func _yy_reverse_sweep(wave_a: Dictionary, wave_b: Dictionary) -> bool:
	return (int(wave_a.get("volley_index", 0)) + int(wave_b.get("volley_index", 0))) % 2 != 0


static func _append_penrose_tiles(model: ResonanceRenderModel, groups: Array, arena: Rect2) -> void:
	if groups.is_empty() or not groups[0].has("global_state"):
		return
	var state: Dictionary = groups[0]["global_state"]
	var simulation_age := float(groups[0]["simulation_age"])
	_render_penrose_grid(model, state, arena, simulation_age)


static func _render_penrose_grid(model: ResonanceRenderModel, state: Dictionary, arena: Rect2, simulation_age: float) -> void:
	if not state.has("tile_edge"):
		return
	var origin := _global_grid_origin(state, simulation_age)
	var tile_edge := float(state["tile_edge"])
	var base_angle := float(state["base_angle"])
	if not state.has("penrose_tiles"):
		return
	var local_tiles: Dictionary = state["penrose_tiles"]
	var gold := ResonanceCatalog.color_spec(5)["color"] as Color
	var visible_keys: Array = _visible_penrose_keys(state, arena, origin, tile_edge, base_angle)
	for tile_key in visible_keys:
		if not state["tile_births"].has(tile_key):
			continue
		if not local_tiles.has(tile_key):
			continue
		var birth := float(state["tile_births"][tile_key])
		if simulation_age < birth:
			continue
		var world := PackedVector2Array()
		var center := Vector2.ZERO
		for local_point in local_tiles[tile_key]:
			var transformed := origin + (Vector2(local_point) * tile_edge).rotated(base_angle)
			world.append(transformed)
			center += transformed
		center /= float(maxi(world.size(), 1))
		if not arena.grow(48.0).has_point(center):
			continue
		var alpha := snappedf(_smoothstep((simulation_age - birth) / GG_TILE_REVEAL_TIME), 1.0 / float(GG_TILE_REVEAL_STEPS))
		world.append(world[0])
		model.draw_polyline(world, Color(gold.lightened(0.14), 0.82 * alpha), 1.75, true, center, true, true)


static func _visible_penrose_keys(state: Dictionary, arena: Rect2, origin: Vector2, tile_edge: float, base_angle: float) -> Array:
	if not state.has("penrose_tile_grid") or tile_edge <= 0.001:
		return state.get("tile_births", {}).keys()
	const INDEX_CELL_SIZE := 4.0
	var local_center := ((arena.get_center() - origin) / tile_edge).rotated(-base_angle)
	var local_radius := arena.size.length() * 0.5 / tile_edge + 3.0
	var center_cell := Vector2i(floori(local_center.x / INDEX_CELL_SIZE), floori(local_center.y / INDEX_CELL_SIZE))
	var cell_radius := ceili(local_radius / INDEX_CELL_SIZE) + 1
	var grid: Dictionary = state["penrose_tile_grid"]
	var result: Array = []
	for x in range(center_cell.x - cell_radius, center_cell.x + cell_radius + 1):
		for y in range(center_cell.y - cell_radius, center_cell.y + cell_radius + 1):
			result.append_array(grid.get(Vector2i(x, y), []))
	return result


static func _append_guarded_voronoi(model: ResonanceRenderModel, points: Array[Vector2], groups: Array, color: Color) -> void:
	if points.size() < 2:
		return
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
	if points.size() == 2 and upper.size() == 1 and lower.size() == 1:
		var first_site := points[0]
		var second_site := points[1]
		var midpoint := (first_site + second_site) * 0.5
		var segment := _base_voronoi_segment(midpoint, origin_a, origin_b)
		if segment.size() == 2:
			model.draw_line(segment[0], segment[1], Color(color.lightened(0.18), 0.72), 1.5, true, midpoint, true)
		return
	for cluster in [upper, lower]:
		_append_guarded_cluster(model, cluster, origin_a, origin_b, axis, baseline, color)


static func _append_guarded_cluster(model: ResonanceRenderModel, cluster: Array[Vector2], origin_a: Vector2, origin_b: Vector2, axis: Vector2, baseline: Vector2, color: Color) -> void:
	if cluster.size() < 2:
		return
	var local_step := _median_nearest_distance(cluster)
	if local_step < 1.0:
		local_step = 12.0
	var guards := _build_guard_ring(cluster, local_step)
	var all_points: Array[Vector2] = cluster.duplicate()
	all_points.append_array(guards)
	var packed := PackedVector2Array(all_points)
	var indices := Geometry2D.triangulate_delaunay(packed)
	var triangles: Array[Vector3i] = []
	var centers: Array[Vector2] = []
	var circles: Array[Dictionary] = []
	for offset in range(0, indices.size(), 3):
		var triangle := Vector3i(indices[offset], indices[offset + 1], indices[offset + 2])
		var circle := _circumcircle(all_points[triangle.x], all_points[triangle.y], all_points[triangle.z])
		if circle.is_empty():
			continue
		triangles.append(triangle)
		centers.append(circle["center"])
		circles.append(circle)
	var edge_map := {}
	for triangle_index in range(triangles.size()):
		var triangle := triangles[triangle_index]
		for edge in [Vector2i(triangle.x, triangle.y), Vector2i(triangle.y, triangle.z), Vector2i(triangle.z, triangle.x)]:
			var key := "%d:%d" % [mini(edge.x, edge.y), maxi(edge.x, edge.y)]
			if not edge_map.has(key):
				edge_map[key] = []
			edge_map[key].append({"triangle": triangle_index, "edge": edge})
	var source_distance := origin_a.distance_to(origin_b)
	for attached in edge_map.values():
		if attached.size() != 2:
			continue
		var edge: Vector2i = attached[0]["edge"]
		if edge.x >= cluster.size() and edge.y >= cluster.size():
			continue
		var first_triangle_index := int(attached[0]["triangle"])
		var second_triangle_index := int(attached[1]["triangle"])
		if _triangle_uses_only_real_points(triangles[first_triangle_index], cluster.size()) and _triangle_uses_only_real_points(triangles[second_triangle_index], cluster.size()):
			if _circumcircles_are_equivalent(circles[first_triangle_index], circles[second_triangle_index], local_step):
				continue
		var a: Vector2 = centers[first_triangle_index]
		var b: Vector2 = centers[second_triangle_index]
		if a.distance_to(b) > 2.9 * local_step:
			continue
		var direction := b - a
		var midpoint := (a + b) * 0.5
		if absf(direction.normalized().cross(axis)) < 0.22 and absf((midpoint - baseline).cross(axis)) < source_distance * 0.03515625:
			continue
		var clearance := source_distance * 0.109375
		if _point_segment_distance(origin_a, a, b) < clearance or _point_segment_distance(origin_b, a, b) < clearance:
			continue
		model.draw_line(a, b, Color(color.lightened(0.18), 0.72), 1.5, true, null, true)


static func _base_voronoi_segment(midpoint: Vector2, origin_a: Vector2, origin_b: Vector2) -> PackedVector2Array:
	var source_axis := origin_b - origin_a
	if source_axis.length_squared() <= 0.0001:
		return PackedVector2Array()
	var half_segment := source_axis * KK_BASE_SEGMENT_HALF_LENGTH_RATIO
	return PackedVector2Array([midpoint - half_segment, midpoint + half_segment])


static func _delaunay_edges(points: Array[Vector2]) -> Array[Vector2i]:
	var edge_map := {}
	for triangle in _delaunay_triangles(points):
		for edge in [Vector2i(triangle.x, triangle.y), Vector2i(triangle.y, triangle.z), Vector2i(triangle.x, triangle.z)]:
			var key := "%d:%d" % [mini(edge.x, edge.y), maxi(edge.x, edge.y)]
			edge_map[key] = Vector2i(mini(edge.x, edge.y), maxi(edge.x, edge.y))
	var result: Array[Vector2i] = []
	for edge in edge_map.values():
		result.append(edge)
	return result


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


static func _triangle_incircle(a: Vector2, b: Vector2, c: Vector2) -> Dictionary:
	var opposite_a := b.distance_to(c)
	var opposite_b := a.distance_to(c)
	var opposite_c := a.distance_to(b)
	var perimeter := opposite_a + opposite_b + opposite_c
	var double_area := absf((b - a).cross(c - a))
	if perimeter < 0.001 or double_area < 0.001:
		return {}
	var center := (a * opposite_a + b * opposite_b + c * opposite_c) / perimeter
	return {"center": center, "radius": double_area / perimeter}


static func _circumcircles_are_equivalent(first: Dictionary, second: Dictionary, local_step: float) -> bool:
	if first.is_empty() or second.is_empty():
		return false
	var tolerance := maxf(1.0, local_step * DELAUNAY_COCIRCULAR_TOLERANCE)
	var center_distance := Vector2(first["center"]).distance_to(Vector2(second["center"]))
	var radius_difference := absf(sqrt(float(first["radius_sq"])) - sqrt(float(second["radius_sq"])))
	return center_distance <= tolerance and radius_difference <= tolerance


static func _triangle_uses_only_real_points(triangle: Vector3i, real_point_count: int) -> bool:
	return triangle.x < real_point_count and triangle.y < real_point_count and triangle.z < real_point_count


static func _unique_points(groups: Array) -> Array[Vector2]:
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
					if duplicate:
						break
				if duplicate:
					break
			if not duplicate:
				result.append(point)
				if not grid.has(cell):
					grid[cell] = []
				grid[cell].append(result.size() - 1)
	return result


static func _unique_point_effect_ages(points: Array[Vector2], groups: Array) -> Dictionary:
	var ages := {}
	var point_grid := {}
	const CELL_SIZE := 4.0
	for point_index in range(points.size()):
		var point := points[point_index]
		var cell := Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))
		if not point_grid.has(cell):
			point_grid[cell] = []
		point_grid[cell].append(point_index)
		ages[point] = 0.0
	for group in groups:
		var group_age := float(group.get("effect_age", 0.0))
		for point_value in group["points"]:
			var raw_point := Vector2(point_value)
			var cell := Vector2i(floori(raw_point.x / CELL_SIZE), floori(raw_point.y / CELL_SIZE))
			for x in range(cell.x - 1, cell.x + 2):
				for y in range(cell.y - 1, cell.y + 2):
					for point_index in point_grid.get(Vector2i(x, y), []):
						var unique_point := points[int(point_index)]
						if unique_point.distance_squared_to(raw_point) < 16.0:
							ages[unique_point] = maxf(float(ages[unique_point]), group_age)
	return ages


static func _group_color(groups: Array) -> Color:
	if groups.is_empty():
		return Color.WHITE
	var first: Dictionary = groups[0]["first"]
	return ResonanceCatalog.resonance_color(first["color_index"], first["color_index"])


static func _minimum_group_age(groups: Array) -> float:
	var age := INF
	for group in groups:
		var first: Dictionary = group["first"]
		var second: Dictionary = group["second"]
		age = minf(age, minf(float(first["age"]), float(second["age"])))
	return 0.0 if is_inf(age) else age
