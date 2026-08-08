class_name ResonanceRuntime
extends RefCounted

const MAX_WAVES := 40
const WAVE_SPEED := ResonanceCatalog.GAME_WAVE_SPEED
const WAVE_LIFETIME := 4.8
const PRY_SHORT_LIFETIME := 0.72
const PRY_LONG_LIFETIME := 2.70
const PRY_SHORT_MAX_FRONTS := 1
const PRY_LONG_MAX_FRONTS := 3
const PRY_CONTACT_RADIUS := 45.0
const PRY_MIN_GAP_WIDTH := 112.0
const PRY_MAX_GAP_WIDTH := 176.0

var simulation_age := 0.0
var waves: Array[Dictionary] = []

var _next_wave_id := 1
var _next_volley_index := 1
var _resonance_birth_ages := {}
var _global_resonance_states := {}
var _active_resonance_keys := {}
var _pending_events: Array[Dictionary] = []
var _snapshot := {
	"simulation_age": 0.0,
	"waves": [],
	"groups_by_type": {},
	"persistent_global_states": {},
	"resonance_count": 0,
	"active_types": {},
	"geometry_usec": 0,
}


func advance(delta: float, arena: Rect2) -> void:
	simulation_age += delta
	for wave in waves:
		wave["age"] += delta
		wave["extent"] = wave["age"] * WAVE_SPEED
		_prune_wave_gaps(wave)
	for index in range(waves.size() - 1, -1, -1):
		if not bool(waves[index].get("persistent", false)) and waves[index]["age"] >= WAVE_LIFETIME:
			waves.remove_at(index)
	_rebuild_snapshot(arena)


func fire_volley(sources: Array[Dictionary], cascade_mode: bool = false, initial_age: float = 0.0) -> void:
	var volley_index := _next_volley_index
	_next_volley_index += 1
	for source in sources:
		var spec := ResonanceCatalog.color_spec(int(source["color_index"]))
		var spiral_mode := "short"
		var persistent := false
		if cascade_mode and spec["geometry"] == "spiral":
			if _has_long_spiral(int(source["source_id"])):
				continue
			spiral_mode = "long"
			persistent = true
		waves.append({
			"id": _next_wave_id,
			"volley_index": volley_index,
			"source_id": int(source["source_id"]),
			"color_index": int(source["color_index"]),
			"geometry": spec["geometry"],
			"origin": Vector2(source["origin"]),
			"angle": float(source["angle"]),
			"spiral_mode": spiral_mode,
			"spiral_chirality": 1.0 if cos(float(source["angle"])) >= 0.0 else -1.0,
			"spiral_stop_age": WAVE_LIFETIME - DeveloperWaveGeometry.SPIRAL_SHORT_DRAIN_TIME if spec["geometry"] == "spiral" and spiral_mode == "short" else INF,
			"persistent": persistent,
			"gaps": [],
			"age": initial_age,
			"extent": initial_age * WAVE_SPEED,
		})
		_pending_events.append({
			"type": &"wave_emitted",
			"wave_id": _next_wave_id,
			"source_id": int(source["source_id"]),
			"color_index": int(source["color_index"]),
			"simulation_age": simulation_age,
		})
		_next_wave_id += 1
	_trim_waves()


func apply_prying_tool(contact: Vector2, direction: Vector2, oriented: bool, arena: Rect2) -> int:
	var candidates: Array[Dictionary] = []
	for wave in waves:
		var gap := DeveloperWaveGeometry.make_prying_gap(
			wave,
			contact,
			direction,
			oriented,
			PRY_CONTACT_RADIUS,
			PRY_MIN_GAP_WIDTH,
			PRY_MAX_GAP_WIDTH
		)
		if not gap.is_empty():
			gap["wave"] = wave
			candidates.append(gap)
	candidates.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		return float(first["distance"]) < float(second["distance"])
	)
	var limit := PRY_LONG_MAX_FRONTS if oriented else PRY_SHORT_MAX_FRONTS
	var affected := mini(limit, candidates.size())
	for index in range(affected):
		var candidate := candidates[index]
		var wave: Dictionary = candidate["wave"]
		var gaps: Array = wave.get("gaps", [])
		var gap := {
			"coordinate": candidate["coordinate"],
			"half_width": candidate["half_width"],
			"birth_time": simulation_age,
			"lifetime": PRY_LONG_LIFETIME if oriented else PRY_SHORT_LIFETIME,
		}
		gaps.append(gap)
		wave["gaps"] = gaps
		_pending_events.append({
			"type": &"front_broken",
			"wave_id": int(wave["id"]),
			"contact_point": candidate["contact_point"],
			"oriented": oriented,
			"simulation_age": simulation_age,
		})
	_rebuild_snapshot(arena)
	return affected


func remove_waves_for_source(source_id: int) -> void:
	for index in range(waves.size() - 1, -1, -1):
		if int(waves[index]["source_id"]) == source_id:
			waves.remove_at(index)


func remove_persistent_waves() -> void:
	for index in range(waves.size() - 1, -1, -1):
		if bool(waves[index].get("persistent", false)):
			waves.remove_at(index)


func clear() -> void:
	simulation_age = 0.0
	waves.clear()
	_resonance_birth_ages.clear()
	_global_resonance_states.clear()
	_active_resonance_keys.clear()
	_pending_events.clear()
	_next_volley_index = 1
	_snapshot = {
		"simulation_age": 0.0,
		"waves": waves,
		"groups_by_type": {},
		"persistent_global_states": _global_resonance_states,
		"resonance_count": 0,
		"active_types": {},
		"geometry_usec": 0,
	}


func snapshot() -> Dictionary:
	return _snapshot


func drain_events() -> Array[Dictionary]:
	var result := _pending_events
	_pending_events = []
	return result


func rebuild_snapshot(arena: Rect2) -> void:
	_rebuild_snapshot(arena)


func _rebuild_snapshot(arena: Rect2) -> void:
	var started_usec := Time.get_ticks_usec()
	var resonance_count := 0
	var active_types := {}
	var groups_by_type := {}
	var next_active_keys := {}
	for first_index in range(waves.size()):
		var first := waves[first_index]
		for second_index in range(first_index + 1, waves.size()):
			var second := waves[second_index]
			if not ResonanceCatalog.can_resonate(first["color_index"], second["color_index"]):
				continue
			var resonance := ResonanceCatalog.resonance_spec(first["color_index"], second["color_index"])
			if resonance.is_empty():
				continue
			var visible_points: Array[Vector2] = []
			for point in DeveloperWaveGeometry.intersections(first, second):
				if not arena.grow(-3.0).has_point(point):
					continue
				resonance_count += 1
				active_types[resonance["id"]] = true
				visible_points.append(point)
			if visible_points.is_empty():
				continue
			var resonance_id: String = resonance["id"]
			var resonance_key := "%s:%d:%d" % [resonance_id, first["id"], second["id"]]
			var pair_age := minf(float(first["age"]), float(second["age"]))
			if not _resonance_birth_ages.has(resonance_key):
				_resonance_birth_ages[resonance_key] = pair_age
				_pending_events.append({
					"type": &"resonance_started",
					"resonance_id": resonance_id,
					"resonance_key": resonance_key,
					"points": visible_points.duplicate(),
					"simulation_age": simulation_age,
				})
			next_active_keys[resonance_key] = resonance_id
			if not groups_by_type.has(resonance_id):
				groups_by_type[resonance_id] = []
			groups_by_type[resonance_id].append({
				"points": visible_points,
				"first": first,
				"second": second,
				"resonance": resonance,
				"resonance_key": resonance_key,
				"effect_age": maxf(0.0, pair_age - float(_resonance_birth_ages[resonance_key])),
			})
	for resonance_key in _active_resonance_keys:
		if not next_active_keys.has(resonance_key):
			_pending_events.append({
				"type": &"resonance_ended",
				"resonance_id": _active_resonance_keys[resonance_key],
				"resonance_key": resonance_key,
				"simulation_age": simulation_age,
			})
	for resonance_key in _resonance_birth_ages.keys():
		if not next_active_keys.has(resonance_key):
			_resonance_birth_ages.erase(resonance_key)
	_active_resonance_keys = next_active_keys

	for resonance_id in groups_by_type:
		if not resonance_id in ["fs", "gy", "gold_gold"]:
			continue
		var groups: Array = groups_by_type[resonance_id]
		var global_state := _global_resonance_states.get(resonance_id, {}) as Dictionary
		if global_state.is_empty():
			global_state = {
				"resonance_id": resonance_id,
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
			_global_resonance_states[resonance_id] = global_state
		for group in groups:
			group["global_state"] = global_state
			group["simulation_age"] = simulation_age
	ResonancePersistentGeometry.advance(
		groups_by_type,
		_global_resonance_states,
		arena,
		simulation_age
	)

	_snapshot = {
		"simulation_age": simulation_age,
		"waves": waves,
		"groups_by_type": groups_by_type,
		"persistent_global_states": _global_resonance_states,
		"resonance_count": resonance_count,
		"active_types": active_types,
		"geometry_usec": Time.get_ticks_usec() - started_usec,
	}


func _has_long_spiral(source_id: int) -> bool:
	for wave in waves:
		if int(wave["source_id"]) == source_id and wave.get("spiral_mode", "") == "long":
			return true
	return false


func _prune_wave_gaps(wave: Dictionary) -> void:
	var gaps: Array = wave.get("gaps", [])
	for index in range(gaps.size() - 1, -1, -1):
		var gap: Dictionary = gaps[index]
		if simulation_age - float(gap["birth_time"]) >= float(gap["lifetime"]):
			gaps.remove_at(index)
	wave["gaps"] = gaps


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
