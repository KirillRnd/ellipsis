extends RefCounted

## У двух приборов одна и та же нить в бою и у приёмника. Рисуем и проверяем
## касание по одной ломаной. Ребро определяется приборами, даже в каскаде.
const THREAD_RADIUS := ResonanceVisualStyle.RESONANCE_GLOW_WIDTH * ResonanceVisualStyle.MAIN_WIDTH_RATIO * 0.5
const CORE_RADIUS := 6.0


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
	# Сохраняем фигуру Лиссажу 2:1. У самой точки встречи петли ещё
	# не раскрыты. При разлёте поперечная амплитуда ограничена одним шагом.
	var center: Vector2 = (points[0] + points[1]) * 0.5
	var seed := DeveloperResonanceGeometry._lissajous_seed(group)
	var age := float(group.get("effect_age", phase))
	var precession := DeveloperResonanceGeometry._lissajous_precession_from_seed(age, seed)
	var unit := axis / length
	return DeveloperResonanceGeometry._lissajous_curve(center, unit, -unit.orthogonal(),
			minf(30.0, length * 0.18), length * 0.5, Vector2i(2, 1), precession)


static func pair_hits(group: Dictionary, point: Vector2, radius: float, phase: float) -> bool:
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
	for p in group.points:
		if point.distance_squared_to(p) <= reach * reach:
			return true
	return false


static func _paint_pair(model: ResonanceRenderModel, group: Dictionary, phase: float) -> void:
	var enemy: bool = group.first.owner == &"enemy"
	if enemy != (group.second.owner == &"enemy"):
		# Разные стороны не получают совместную атаку.
		return
	var color := ResonanceCatalog.resonance_color(group.first.color_index, group.second.color_index)
	if group.first.color_index == 0 and group.second.color_index == 0:
		var path := _thread(group, phase)
		group.contact_path = path
		if path.size() > 1:
			for layer in ResonanceVisualStyle.resonance_layers(color):
				model.draw_polyline(path, layer.color, layer.width, true)
			return
	# В начале разряда и в ядрах Ф/С видна сама точка встречи, даже когда
	# вторая точка за пределами кадра. След направлен по касательной к пути.
	for p: Vector2 in group.points:
		var v: Vector2 = (group.first.origin.direction_to(p) + group.second.origin.direction_to(p)).normalized()
		for layer in ResonanceVisualStyle.resonance_layers(color):
			model.draw_line(p - 18.0 * v, p, layer.color, layer.width, true)
		model.draw_circle(p, 12.0, Color(color, 0.42), true, -1.0, true)
		model.draw_circle(p, CORE_RADIUS, Color("fff5ef"), true, -1.0, true)


static func build_snapshot(snapshot: Dictionary, arena: Rect2) -> Array[Dictionary]:
	var groups: Dictionary = snapshot.get("groups_by_type", {})
	if not groups.has("ff") and not groups.has("fs"):
		return DeveloperResonanceGeometry.build_snapshot(snapshot, arena)
	var base := snapshot.duplicate()
	base.groups_by_type = groups.duplicate()
	var pairs := ResonanceRenderModel.new()
	for kind in ["ff", "fs"]:
		base.groups_by_type.erase(kind)
		for group in groups.get(kind, []):
			_paint_pair(pairs, group, snapshot.simulation_age)
	var commands := DeveloperResonanceGeometry.build_snapshot(base, arena)
	commands.append_array(DeveloperResonanceGeometry._clip_admitted_resonance_commands(
			pairs.seal(), snapshot.get("safe_zones", [])))
	return commands
