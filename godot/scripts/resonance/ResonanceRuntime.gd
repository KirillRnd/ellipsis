class_name ResonanceRuntime
extends RefCounted

const MAX_WAVES := 40
const RADIAL_WAVE_LIFETIME := ResonatorGameplayRules.RESONATOR_WAVE_LIFETIME
const DIRECTIONAL_WAVE_LIFETIME := ResonatorGameplayRules.DIRECTIONAL_WAVE_LIFETIME
const SHORT_SPIRAL_LIFETIME := ResonatorGameplayRules.SPIRAL_SHORT_LIFETIME
const PRY_SHORT_LIFETIME := ResonatorGameplayRules.PRY_SHORT_LIFETIME
const PRY_LONG_LIFETIME := ResonatorGameplayRules.PRY_LONG_LIFETIME
const PRY_CONTACT_RADIUS := ResonatorGameplayRules.PRY_CONTACT_RADIUS

var simulation_age := 0.0
var distance_scale := 1.0
var _project_fs: bool
var waves: Array[Dictionary] = []
var prying_tools: Array[Dictionary] = []

var _next_wave_id := 1
var _next_volley_index := 1
var _states_by_side := {}
var _active_resonance_keys := {}
var _pending_events: Array[Dictionary] = []
var _snapshot := {
	"simulation_age": 0.0,
	"waves": [],
	"prying_tools": [],
	"safe_zones": [],
	"groups_by_type": {},
	"persistent_global_states": {},
	"resonance_count": 0,
	"active_types": {},
	"geometry_usec": 0,
}


func _init(project_fs := true) -> void:
	_project_fs = project_fs


func advance(delta: float, arena: Rect2) -> void:
	simulation_age += delta
	for wave in waves:
		wave["previous_extent"] = wave["extent"]
		wave["age"] += delta
		wave["extent"] = _front_extent(wave)
	for index in range(waves.size() - 1, -1, -1):
		if not bool(waves[index].get("persistent", false)) and waves[index]["age"] >= waves[index]["lifetime"]:
			waves.remove_at(index)
	for index in range(prying_tools.size() - 1, -1, -1):
		var tool: Dictionary = prying_tools[index]
		tool["age"] = float(tool["age"]) + delta
		if float(tool["age"]) >= float(tool["lifetime"]):
			prying_tools.remove_at(index)
			continue
		_apply_prying_tool_state(tool)
	_rebuild_snapshot(arena)


func fire_volley(sources: Array[Dictionary], cascade_mode: bool = false, initial_age: float = 0.0) -> void:
	var volley_index := _next_volley_index
	_next_volley_index += 1
	for source in sources:
		var spec := ResonanceCatalog.color_spec(int(source["color_index"]))
		var spiral_mode := "short"
		var persistent := false
		if cascade_mode and spec["geometry"] == "spiral":
			if _has_long_spiral(source):
				continue
			if _promote_latest_short_spiral(source):
				continue
			spiral_mode = "long"
			persistent = true
		var lifetime := RADIAL_WAVE_LIFETIME
		if spec["geometry"] == "spiral":
			lifetime = SHORT_SPIRAL_LIFETIME
		elif spec["geometry"] == "line":
			lifetime = DIRECTIONAL_WAVE_LIFETIME
		elif source.has("effect_radius"):
			# Shorter reach changes only when the front expires. The distance
			# scale also affects speed and must remain shared across sources.
			lifetime = float(source.effect_radius) / ResonanceCatalog.CIRCLE_FRONT_SPEED
		var wave := {
			"id": _next_wave_id,
			"volley_index": volley_index,
			"source_id": int(source["source_id"]),
			"resonator_instance_id": StringName(source.get("resonator_instance_id", &"")),
			"color_index": int(source["color_index"]),
			"geometry": spec["geometry"],
			"origin": Vector2(source["origin"]),
			"angle": float(source["angle"]),
			"owner": StringName(source.get("owner", &"neutral")),
			"spiral_mode": spiral_mode,
			"spiral_chirality": -1.0 if spiral_mode == "long" else (1.0 if cos(float(source["angle"])) >= 0.0 else -1.0),
			"spiral_stop_age": ResonatorGameplayRules.SPIRAL_HEAD_STOP_AGE if spec["geometry"] == "spiral" and spiral_mode == "short" else INF,
			"persistent": persistent,
			"distance_scale": distance_scale,
			"lifetime": lifetime,
			"age": initial_age,
			"extent": _initial_front_extent(initial_age, spec["geometry"], spiral_mode, distance_scale),
		}
		if source.has("effect_radius"):
			wave["effect_radius"] = source.effect_radius
		if source.has("gap_half_angle"):
			wave["gap_half_angle"] = source.gap_half_angle
		waves.append(wave)
		_pending_events.append({
			"type": &"wave_emitted",
			"side": wave_side(wave),
			"wave_id": _next_wave_id,
			"source_id": int(source["source_id"]),
			"color_index": int(source["color_index"]),
			"simulation_age": simulation_age,
		})
		_next_wave_id += 1
	_trim_waves()


func _front_extent(wave: Dictionary) -> float:
	var wave_distance_scale := float(wave.get("distance_scale", 1.0))
	if String(wave["geometry"]) == "spiral" and String(wave.get("spiral_mode", "short")) == "long_drain":
		return float(wave.get("spiral_release_head", 0.0)) / DeveloperWaveGeometry.SPIRAL_OMEGA * ResonanceCatalog.SPIRAL_HEAD_RADIAL_SPEED * wave_distance_scale
	return _initial_front_extent(float(wave["age"]), String(wave["geometry"]), String(wave.get("spiral_mode", "short")), wave_distance_scale)


func _initial_front_extent(age: float, geometry: String, spiral_mode: String, wave_distance_scale: float = 1.0) -> float:
	match geometry:
		"circle":
			return age * ResonanceCatalog.CIRCLE_FRONT_SPEED * wave_distance_scale
		"line":
			return age * ResonanceCatalog.LINE_FRONT_NORMAL_SPEED * wave_distance_scale
		"spiral":
			var head_age := minf(age, DeveloperWaveGeometry.SPIRAL_GROW_TIME if spiral_mode == "long" else ResonatorGameplayRules.SPIRAL_HEAD_STOP_AGE)
			return head_age * ResonanceCatalog.SPIRAL_HEAD_RADIAL_SPEED * wave_distance_scale
	return 0.0


func apply_prying_tool(contact: Vector2, long_deployment: bool, arena: Rect2) -> int:
	var tool := _make_prying_tool_state(contact, long_deployment)
	var affected := _apply_prying_tool_state(tool)
	_rebuild_snapshot(arena)
	return affected


func deploy_prying_tool(contact: Vector2, long_deployment: bool, arena: Rect2) -> int:
	prying_tools.clear()
	var tool := _make_prying_tool_state(contact, long_deployment)
	prying_tools.append(tool)
	var affected := _apply_prying_tool_state(tool)
	_rebuild_snapshot(arena)
	return affected


func clear_prying_tools() -> void:
	prying_tools.clear()


func _make_prying_tool_state(contact: Vector2, long_deployment: bool) -> Dictionary:
	return {
		"contact": contact,
		"long_deployment": long_deployment,
		"age": 0.0,
		"lifetime": PRY_LONG_LIFETIME if long_deployment else PRY_SHORT_LIFETIME,
		"processed_wave_ids": {},
	}


func _apply_prying_tool_state(tool: Dictionary) -> int:
	var processed := tool["processed_wave_ids"] as Dictionary
	var affected := 0
	for wave in waves:
		if processed.has(int(wave["id"])):
			continue
		if not DeveloperWaveGeometry.front_intersects_circle(wave, Vector2(tool["contact"]), PRY_CONTACT_RADIUS * distance_scale):
			continue
		processed[int(wave["id"])] = true
		affected += 1
		_pending_events.append({
			"type": &"front_broken",
			"wave_id": int(wave["id"]),
			"contact_point": Vector2(tool["contact"]),
			"long_deployment": bool(tool["long_deployment"]),
			"simulation_age": simulation_age,
		})
	return affected


func remove_waves_for_source(source_id: int) -> void:
	for index in range(waves.size() - 1, -1, -1):
		if int(waves[index]["source_id"]) == source_id:
			waves.remove_at(index)


func remove_persistent_waves(owner: StringName = &"") -> void:
	for wave in waves:
		if not owner.is_empty() and wave.owner != owner:
			continue
		if not bool(wave.get("persistent", false)) or String(wave.get("spiral_mode", "")) != "long":
			continue
		var release_head := minf(DeveloperWaveGeometry.SPIRAL_OMEGA * float(wave["age"]), TAU * DeveloperWaveGeometry.SPIRAL_MAX_TURNS)
		wave["persistent"] = false
		wave["spiral_mode"] = "long_drain"
		wave["spiral_release_age"] = float(wave["age"])
		wave["spiral_release_head"] = release_head
		wave["spiral_release_phase"] = DeveloperWaveGeometry.SPIRAL_OMEGA * float(wave["age"])
		wave["lifetime"] = float(wave["age"]) + release_head / DeveloperWaveGeometry.SPIRAL_OMEGA


func clear() -> void:
	_finish_persistent_async_work()
	simulation_age = 0.0
	waves.clear()
	prying_tools.clear()
	_states_by_side.clear()
	_active_resonance_keys.clear()
	_pending_events.clear()
	_next_volley_index = 1
	_snapshot = {
		"simulation_age": 0.0,
		"waves": waves,
		"prying_tools": prying_tools,
		"safe_zones": [],
		"groups_by_type": {},
		"persistent_global_states": {},
		"resonance_count": 0,
		"active_types": {},
		"geometry_usec": 0,
	}


func finish_async_work() -> void:
	_finish_persistent_async_work()


func _finish_persistent_async_work() -> void:
	for states: Dictionary in _states_by_side.values():
		for state_value in states.values():
			ResonancePersistentGeometry.finish_async_work(state_value)


func snapshot() -> Dictionary:
	return _snapshot


func drain_events() -> Array[Dictionary]:
	var result := _pending_events
	_pending_events = []
	return result


func rebuild_snapshot(arena: Rect2) -> void:
	_rebuild_snapshot(arena)


## Крон и мирные механизмы на стороне игрока. Учебные образцы без
## владельца работают друг с другом в лаборатории, в бою к игроку не примыкают.
static func wave_side(wave: Dictionary) -> StringName:
	var owner := StringName(wave.get("owner", &"neutral"))
	return &"player" if owner == &"ally" or owner == &"environment" else owner


static func pair_side(group: Dictionary) -> StringName:
	var side := wave_side(group.first)
	return side if side == wave_side(group.second) else &""


static func groups_by_side(groups: Array) -> Dictionary:
	var result := {}
	for group in groups:
		var side := pair_side(group)
		if not side.is_empty():
			result.get_or_add(side, []).append(group)
	return result


static func _can_resonate(first: Dictionary, second: Dictionary) -> bool:
	return wave_side(first) == wave_side(second) \
			and ResonanceCatalog.can_resonate(first.color_index, second.color_index)


func _rebuild_snapshot(arena: Rect2) -> void:
	var started_usec := Time.get_ticks_usec()
	var front_cache := {}
	var intersection_grid_cache := {}
	var safe_zone_started_usec := Time.get_ticks_usec()
	var safe_zones := _build_safe_zones(arena, front_cache, intersection_grid_cache)
	var safe_zone_usec := Time.get_ticks_usec() - safe_zone_started_usec
	var resonance_count := 0
	var active_types := {}
	var groups_by_type := {}
	var next_active_keys := {}
	for first_index in range(waves.size()):
		var first := waves[first_index]
		for second_index in range(first_index + 1, waves.size()):
			var second := waves[second_index]
			if not _can_resonate(first, second):
				continue
			var resonance := ResonanceCatalog.resonance_spec(first["color_index"], second["color_index"])
			if resonance.is_empty():
				continue
			var visible_points: Array[Vector2] = []
			# Safe Zones are local render/gameplay masks. They do not delete the
			# whole resonance pair outside their exact world-space circles.
			for point in DeveloperWaveGeometry.intersections_cached(first, second, front_cache, intersection_grid_cache):
				if not ResonatorGameplayRules.point_in_resonance_domain(point, first, second, arena):
					continue
				resonance_count += 1
				active_types[resonance["id"]] = true
				visible_points.append(point)
			if visible_points.is_empty():
				continue
			var resonance_id: String = resonance["id"]
			var resonance_key := "%s:%d:%d" % [resonance_id, first["id"], second["id"]]
			var pair_age := minf(float(first["age"]), float(second["age"]))
			var active: Dictionary = _active_resonance_keys.get(resonance_key, {})
			if active.is_empty():
				active = {"id": resonance_id, "side": wave_side(first), "birth": pair_age}
				_pending_events.append({
					"type": &"resonance_started",
					"side": active.side,
					"resonance_id": resonance_id,
					"resonance_key": resonance_key,
					"points": visible_points.duplicate(),
					"simulation_age": simulation_age,
				})
			next_active_keys[resonance_key] = active
			if not groups_by_type.has(resonance_id):
				groups_by_type[resonance_id] = []
			groups_by_type[resonance_id].append({
				"points": visible_points,
				"first": first,
				"second": second,
				"resonance": resonance,
				"resonance_key": resonance_key,
				"effect_age": maxf(0.0, pair_age - float(active.birth)),
			})
	for resonance_key in _active_resonance_keys:
		if not next_active_keys.has(resonance_key):
			_pending_events.append({
				"type": &"resonance_ended",
				"side": _active_resonance_keys[resonance_key].side,
				"resonance_id": _active_resonance_keys[resonance_key].id,
				"resonance_key": resonance_key,
				"simulation_age": simulation_age,
			})
	_active_resonance_keys = next_active_keys

	_advance_projections(groups_by_type, arena)
	# The visual layer consumes the exact same fronts as the geometry layer.
	# Materialize missing fronts once instead of tessellating circles and
	# spirals for a second time during render-model construction.
	for wave in waves:
		var wave_id := int(wave["id"])
		if not front_cache.has(wave_id):
			front_cache[wave_id] = DeveloperWaveGeometry.front_points(wave)

	_snapshot = {
		"simulation_age": simulation_age,
		"waves": waves,
		"front_points": front_cache,
		"prying_tools": prying_tools,
		"safe_zones": safe_zones,
		"groups_by_type": groups_by_type,
		"persistent_global_states": _states_by_side.values()[0] if _states_by_side.size() == 1 else {},
		"resonance_count": resonance_count,
		"active_types": active_types,
		"safe_zone_usec": safe_zone_usec,
		"geometry_usec": Time.get_ticks_usec() - started_usec,
	}


func _advance_projections(groups_by_type: Dictionary, arena: Rect2) -> void:
	# Нельзя соединить общим графом или сеткой две законные пары
	# противников. Проекция Ф/С используется только в лаборатории.
	var by_side := {}
	for kind in groups_by_type:
		if kind not in ["gy", "gold_gold"] and not (_project_fs and kind == "fs"):
			continue
		var split := groups_by_side(groups_by_type[kind])
		for side in split:
			var groups: Array = split[side]
			var states: Dictionary = _states_by_side.get_or_add(side, {})
			if not states.has(kind):
				states[kind] = {
					"resonance_id": kind,
					"birth_time": simulation_age,
					"anchor": Vector2(groups[0]["points"][0]),
					"tile_births": {},
					"tile_coordinates": {},
					"tile_offsets": {},
					"pair_local_positions": {},
					"pair_sample_counts": {},
					"scheduled_pairs": {},
					"fs_edges": {},
				}
			for group in groups:
				group["global_state"] = states[kind]
				group["simulation_age"] = simulation_age
			by_side.get_or_add(side, {})[kind] = groups
	for side in _states_by_side:
		ResonancePersistentGeometry.advance(by_side.get(side, {}), _states_by_side[side], arena, simulation_age)


func _matches_spiral(wave: Dictionary, source: Dictionary) -> bool:
	return wave.geometry == "spiral" and wave.source_id == source.source_id \
			and wave.owner == source.get("owner", &"neutral")


func _has_long_spiral(source: Dictionary) -> bool:
	for wave in waves:
		if _matches_spiral(wave, source) and wave.get("spiral_mode", "") == "long":
			return true
	return false


func _promote_latest_short_spiral(source: Dictionary) -> bool:
	for index in range(waves.size() - 1, -1, -1):
		var wave: Dictionary = waves[index]
		if not _matches_spiral(wave, source) or String(wave.get("spiral_mode", "")) != "short":
			continue
		wave["spiral_mode"] = "long"
		wave["spiral_stop_age"] = INF
		wave["persistent"] = true
		return true
	return false


func _build_safe_zones(arena: Rect2, front_cache: Dictionary = {}, intersection_grid_cache: Dictionary = {}) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for tool_index in range(prying_tools.size()):
		var tool: Dictionary = prying_tools[tool_index]
		result.append(SafeZoneGeometry.make_zone(
			"prying:%d" % tool_index,
			Vector2(tool["contact"]),
			PRY_CONTACT_RADIUS * distance_scale,
			Color(0.56, 0.57, 0.58),
			"prying_tool"
		))
	for first_index in range(waves.size()):
		var first: Dictionary = waves[first_index]
		for second_index in range(first_index + 1, waves.size()):
			var second: Dictionary = waves[second_index]
			if first.source_id == second.source_id and first.owner == second.owner:
				continue
			if _can_resonate(first, second):
				continue
			var first_color: Color = ResonanceCatalog.color_spec(int(first["color_index"]))["color"]
			var second_color: Color = ResonanceCatalog.color_spec(int(second["color_index"]))["color"]
			var intersection_index := 0
			for point in DeveloperWaveGeometry.intersections_cached(first, second, front_cache, intersection_grid_cache):
				if not ResonatorGameplayRules.point_in_resonance_domain(point, first, second, arena):
					continue
				result.append(SafeZoneGeometry.make_zone(
					"incompatible:%d:%d:%d" % [int(first["id"]), int(second["id"]), intersection_index],
					point,
					PRY_CONTACT_RADIUS * distance_scale,
					first_color.lerp(second_color, 0.5),
					"incompatible_intersection",
					{int(first["id"]): second_color, int(second["id"]): first_color}
				))
				intersection_index += 1
	return result


func _trim_waves() -> void:
	while waves.size() > MAX_WAVES:
		var removable := -1
		for index in range(waves.size()):
			if not bool(waves[index].get("persistent", false)):
				removable = index
				break
		if removable < 0:
			break
		waves.remove_at(removable)
