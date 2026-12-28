extends RefCounted

## Свет вокруг рабочей нити Ф/Ф и двух ядер Ф/С. Сама геометрия касания
## приходит из ResonanceContact. Ореолы, искры и шлейфы не поражают цели.
const T := GameplayMetronome.T
const D := ResonatorGameplayRules.WAVE_STEP_DISTANCE


## В одном снимке радиус Ковырялки и всех пробоин одинаков, поэтому
## для ореола достаточно найти ближайший центр. На случай зон другого
## размера оставлен общий расчёт. 0.7 учитывает углы текстуры ореола.
class LightSpace:
	var zones: Array
	var centers := PackedVector2Array()
	var radius := 0.0
	var _radii := {}

	func _init(holes: Array) -> void:
		zones = holes
		if zones.is_empty(): return
		radius = zones[0].radius
		for zone in zones:
			if zone.radius != radius:
				centers.clear()
				return
			centers.append(zone.center)

	func available(p: Vector2) -> float:
		if zones.is_empty(): return INF
		var distance := INF
		if centers.is_empty():
			for zone in zones:
				distance = minf(distance, p.distance_to(zone.center) - float(zone.radius))
			return distance * .7
		var limit := radius * radius
		for other: Vector2 in centers:
			distance = minf(distance, p.distance_squared_to(other))
			if distance <= limit: return 0.0
		return (sqrt(distance) - radius) * .7

	func radii(wave: Dictionary) -> PackedFloat64Array:
		# В отражении после разворота радиус убывает. Те же 16 срезов
		# одной волны участвуют в нескольких пересечениях с другими.
		var key := int(wave.get("id", -1))
		if _radii.has(key): return _radii[key]
		var values := PackedFloat64Array()
		var now := float(wave.age)
		var turn := float(wave.get("turnaround", INF))
		for i in range(1,17):
			var age := now - GameplayMetronome.T * i / 16.0
			var time := minf(age, 2.0 * turn - age)
			values.append(time * ResonanceCatalog.CIRCLE_FRONT_SPEED * float(wave.distance_scale))
		if key >= 0: _radii[key] = values
		return values


static func _light(model: ResonanceRenderModel, p: Vector2, radius: float, color: Color, space: float) -> void:
	radius = minf(radius, space)
	if radius > 1.0:
		model.draw_circle(p, radius, color, true, -1.0, false, &"soft_light")


static func arc(model: ResonanceRenderModel, group: Dictionary, path: PackedVector2Array,
		radius: float, phase: float, light: LightSpace, hostile := false) -> void:
	var pulse := sin(TAU * phase / T * 3.0)
	if path.size() > 1:
		model.draw_polyline(path, Color("6311f7", 0.13), 23.0, true)
		if hostile:
			model.draw_teeth(path, Color("b931ff"), light.zones)
			model.draw_polyline(path, ResonanceVisualStyle.HOSTILE_RIM, 11.0, true)
		else:
			model.draw_polyline(path, Color("8812ff", 0.32), 13.0, true)
		model.draw_polyline(path, Color("b931ff", 0.62), 7.0, true)
		model.draw_polyline(path, Color("e195ff"), 2.0 * radius, true)
		model.draw_polyline(path, Color("fff7ff"), 1.6 + 0.25 * pulse, true)
		# Всполохи бегут от узла по обеим петлям.
		var count := path.size() - 1
		if count >= 4:
			var progress := fposmod(group.effect_age * 2.0 / T, 1.0)
			var j := roundi(progress * count * 0.25)
			var intensity := sin(PI * progress)
			for index in [j, count - j, (count >> 1) + j, (count >> 1) - j]:
				_light(model, path[index], 16.0, Color("ffe6ff", intensity * 0.72), light.available(path[index]))
			_light(model, path[0], 24.0, Color("fffaff", 0.62), light.available(path[0]))
	for p in group.points:
		var space := light.available(p)
		_light(model, p, 30.0 + 2.0 * pulse, Color("bf54ff", 0.93), space)
		_light(model, p, 13.0, Color("fff5ff"), space)
		model.draw_circle(p, radius, Color.WHITE, true, -1.0, true)


static func _trail(group: Dictionary, p: Vector2, light: LightSpace) -> PackedVector2Array:
	# Восстанавливаем именно предыдущие пересечения кругов. Для одновременного
	# залпа след прямой, при встрече с работающим источником изгибается.
	var a: Dictionary = group.first
	var b: Dictionary = group.second
	var before: Array = group.previous_cores
	var first := light.radii(a)
	var second := light.radii(b)
	var trail := PackedVector2Array([p])
	var remaining := D
	for i in 16:
		var points := DeveloperWaveGeometry.circle_circle_intersections(
				a.origin, first[i], b.origin, second[i])
		if points.is_empty():
			if i == 0 and before.size() == 1 and p.distance_squared_to(before[0]) > 0.1:
				trail.append(before[0])
			break
		var last := trail[-1]
		var next := points[0]
		if points.size() > 1 and last.distance_squared_to(points[1]) < last.distance_squared_to(next):
			next = points[1]
		var length := last.distance_to(next)
		if length >= remaining:
			trail.append(last.move_toward(next, remaining))
			break
		trail.append(next)
		remaining -= length
	trail.reverse()
	return trail


static func bolts(model: ResonanceRenderModel, group: Dictionary, radius: float, phase: float, light: LightSpace, hostile := false) -> void:
	var pulse := sin(TAU * phase / T * 2.0)
	if group.previous_cores.size() == 1:
		_light(model, group.previous_cores[0], 24.0, Color("f5edff"), light.available(group.previous_cores[0]))
	for p: Vector2 in group.points:
		var trail := _trail(group, p, light)
		if trail.size() >= 2:
			var lateral := trail[-2].direction_to(p).orthogonal()
			# Разворачиваем цветные кромки к их источникам на обоих концах.
			var violet: Vector2 = group.first.origin if group.first.color_index == 0 else group.second.origin
			if lateral.dot(violet - p) > 0.0: lateral = -lateral
			var left := PackedVector2Array()
			var right := PackedVector2Array()
			for i in trail.size():
				var f := float(i) / (trail.size() - 1)
				var w := sin(f * PI) * (6.0 + 1.0 * pulse)
				left.append(trail[i] - w * lateral)
				right.append(trail[i] + w * lateral)
			if hostile:
				model.draw_fading_stroke(trail, ResonanceVisualStyle.HOSTILE_RIM, 23.0)
				model.draw_teeth(trail, Color("26caff"), light.zones)
			else:
				model.draw_fading_stroke(trail, Color("3910e6", .58), 21.0)
			model.draw_fading_stroke(left, Color("cc52ff"), 6.0)
			model.draw_fading_stroke(right, Color("26caff"), 6.0)
			model.draw_fading_stroke(trail, Color("def9ff"), 4.0)
			# Короткий блик поперёк курса — виден и в самом начале разлёта.
			for signum in [-1, 1]:
				var glint: Vector2 = lateral * signum * (23.0 + 2.0 * pulse)
				model.draw_fading_stroke(PackedVector2Array([p + glint, p + glint * 0.45, p]), Color("bcfaff"), 1.4)
		var space := light.available(p)
		_light(model, p, 49.0 + 3.0 * pulse, Color("4621f8"), space)
		_light(model, p, 31.0, Color("25d8ff"), space)
		_light(model, p, 18.0, Color("dcffff"), space)
		model.draw_circle(p, radius, Color("f5ffff"), true, -1.0, true)
