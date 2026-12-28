extends RefCounted

## У двух приборов одна и та же нить в бою и у приёмника. Рисуем и проверяем
## касание по одной ломаной. Ребро определяется приборами, даже в каскаде.
const THREAD_RADIUS := ResonanceVisualStyle.RESONANCE_GLOW_WIDTH * ResonanceVisualStyle.MAIN_WIDTH_RATIO * 0.5
const CORE_RADIUS := 6.0
const Discharge := preload("res://scripts/resonance/ResonanceDischarge.gd")


static func suppressed(snapshot: Dictionary, point: Vector2) -> bool:
	for zone in snapshot.get("safe_zones", []):
		var r := float(zone.radius)
		if point.distance_squared_to(zone.center) <= r * r:
			return true
	return false


static func _thread(group: Dictionary, phase: float) -> PackedVector2Array:
	var points: Array = group.points
	if points.size() < 2:
		return PackedVector2Array(points)
	var axis: Vector2 = points[1] - points[0]
	var length := axis.length()
	if length < 2.0:
		return PackedVector2Array(points)
	# Нулевая разность фаз фиксирует узел и оба конца восьмёрки на фронтах.
	# Движение идёт вдоль нити. Свободная прецессия уводила её с контактов.
	var center: Vector2 = (points[0] + points[1]) * 0.5
	var seed := DeveloperResonanceGeometry._lissajous_seed(group)
	var unit := axis / length
	var normal := -unit.orthogonal()
	var width := minf(30.0, length * 0.18)
	var path := DeveloperResonanceGeometry._lissajous_curve(center, unit, normal,
			width, length * 0.5, Vector2i(2, 1), 0.0)
	var clock := TAU * phase / GameplayMetronome.T
	var count := path.size() - 1
	for i in count:
		if i % (count >> 2) == 0: continue
		var t := TAU * float(i) / count
		var bend := sin(2.0 * t) * (0.09 * sin(5.0 * t + clock * 1.5 + seed)
			+ 0.07 * sin(17.0 * t - clock * 3.0) + 0.05 * sin(41.0 * t + seed + clock * 5.0))
		path[i] += normal * width * bend
	return path


static func _previous_cores(group: Dictionary) -> Array[Vector2]:
	# В первый кадр после касания два ядра могут разойтись на десятки
	# пикселей. Учтём пройденный за кадр отрезок, без урона от шлейфа.
	var a: Dictionary = group.first
	var b: Dictionary = group.second
	var ra := float(a.get("previous_extent", 0.0))
	var rb := float(b.get("previous_extent", 0.0))
	if minf(ra, rb) <= 0.0:
		return []
	var gap: float = a.origin.distance_to(b.origin) - ra - rb
	if gap > 0.0:
		var closing := float(a.extent) + float(b.extent) - ra - rb
		if closing <= 0.0: return []
		var contact := lerpf(ra, a.extent, gap / closing)
		return [a.origin.move_toward(b.origin, contact)]
	return DeveloperWaveGeometry.circle_circle_intersections(a.origin, ra, b.origin, rb)


static func pair_hits(group: Dictionary, point: Vector2, radius: float, phase: float) -> bool:
	if ResonanceRuntime.pair_side(group).is_empty():
		return false
	if group.has("surface_hit"):
		return group.surface_hit.call(group, point, radius)
	radius += float(group.get("extra_width", 0.0))
	var a := int(group.first.color_index)
	var b := int(group.second.color_index)
	if a == 0 and b == 0:
		# Не включаем внутренность петель, урон даёт только нить.
		var path: PackedVector2Array = group.contact_path if group.has("contact_path") else _thread(group, phase)
		var reach := radius + THREAD_RADIUS
		var distance_sq := reach * reach
		if path.size() == 1:
			return point.distance_squared_to(path[0]) <= distance_sq
		for i in range(1, path.size()):
			if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, path[i-1], path[i])) <= distance_sq:
				return true
		return false
	var reach := radius + (CORE_RADIUS if a + b == 1 else ResonatorGameplayRules.SNAP_STEP)
	for p: Vector2 in group.points:
		if point.distance_squared_to(p) <= reach * reach:
			return true
		if a + b == 1 and not group.get("previous_cores", []).is_empty():
			var last: Array = group.previous_cores
			var start: Vector2 = last[0]
			if last.size() == 2 and p.distance_squared_to(last[1]) < p.distance_squared_to(start):
				start = last[1]
			if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, start, p)) <= reach * reach:
				return true
	return false


static func _paint_pair(model: ResonanceRenderModel, group: Dictionary, phase: float, light: Discharge.LightSpace) -> void:
	var side := ResonanceRuntime.pair_side(group)
	if side.is_empty():
		# Разные стороны не получают совместную атаку.
		return
	var extra := float(group.get("extra_width", 0.0))
	if group.first.color_index == 0 and group.second.color_index == 0:
		var path := _thread(group, phase)
		group.contact_path = path
		if extra > 0.0 and path.size() > 1:
			model.draw_polyline(path, Color("d267ff", .38), (THREAD_RADIUS + extra) * 2.0, true)
		if extra > 0.0:
			for point in group.points:
				model.draw_circle(point, THREAD_RADIUS + extra, Color("dc73ff", .42), true, -1.0, true)
		Discharge.arc(model, group, path, THREAD_RADIUS, phase, light, side == &"enemy")
	else:
		group.previous_cores = _previous_cores(group)
		if extra > 0.0:
			for point in group.points:
				model.draw_circle(point, CORE_RADIUS + extra, Color("9addff", .55), true, -1.0, true)
		Discharge.bolts(model, group, CORE_RADIUS, phase, light, side == &"enemy")


static func build_snapshot(snapshot: Dictionary, arena: Rect2, mark: Callable = Callable()) -> Array[Dictionary]:
	var groups: Dictionary = snapshot.get("groups_by_type", {})
	var glass: Array = groups.get("ss", [])
	var own_glass: bool = not glass.is_empty() and glass[0].has("surface_hit")
	if not groups.has("ff") and not groups.has("fs") and not own_glass:
		return DeveloperResonanceGeometry.build_snapshot(snapshot, arena, mark)
	var base := snapshot.duplicate()
	base.groups_by_type = groups.duplicate()
	if own_glass: base.groups_by_type.erase("ss")
	var pairs := ResonanceRenderModel.new()
	var light := Discharge.LightSpace.new(snapshot.get("safe_zones", []))
	for kind in ["ff", "fs"]:
		base.groups_by_type.erase(kind)
		for group in groups.get(kind, []):
			_paint_pair(pairs, group, snapshot.simulation_age, light)
	var commands := DeveloperResonanceGeometry.build_snapshot(base, arena, mark)
	if mark.is_valid():
		var strokes := pairs.seal()
		var prepared := SafeZoneGeometry.prepare_zones(snapshot.safe_zones)
		var rims: Array[Dictionary] = []
		for stroke in strokes:
			if stroke.type != &"polyline" or stroke.width > 3.0: continue
			var bounds := DeveloperResonanceGeometry._command_bounds(stroke)
			if SafeZoneGeometry.rect_suppressed(prepared, bounds): continue
			if not SafeZoneGeometry.overlaps_rect(prepared, bounds): continue
			var result := SafeZoneGeometry.clip_polyline(stroke.points, prepared, stroke.color, -1, true, false)
			rims.append_array(result.boundaries)
		mark.call(rims)
		commands.append_array(strokes)
	else:
		commands.append_array(DeveloperResonanceGeometry._clip_admitted_resonance_commands(
				pairs.seal(), snapshot.get("safe_zones", [])))
	return commands
