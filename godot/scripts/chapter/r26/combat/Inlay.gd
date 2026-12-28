extends Node2D

## Рисунок, фазы атаки и попадание опираются на одни вершины.
## Один залп — одна фигура на пару фронтов. У каждого касания остаётся
## исходный номер пары, чтобы не нанести повторный урон на следующем кадре.
const MASK := preload("res://scripts/chapter/r26/combat/Inlay.gdshader")
const Contact := preload("res://scripts/resonance/ResonanceContact.gd")
const T := GameplayMetronome.T
const FIELD := SceneUiContract.ARENA_RECT
const GAPS := 256
const BLUE := [Color("278ad6"), Color("5282fb"), Color("16c9f4"), Color("88d6eb")]
const FIRE := [Color("af3315"), Color("ef5722"), Color("ca281b"), Color("f99132")]
const PATCH := [
	Vector2(-89, -35), Vector2(-61, -51), Vector2(-31, -42), Vector2(7, -61),
	Vector2(31, -41), Vector2(76, -43), Vector2(97, -21), Vector2(111, 4),
	Vector2(76, 43), Vector2(36, 57), Vector2(5, 39), Vector2(-38, 58),
	Vector2(-67, 45), Vector2(-105, 22), Vector2(-53, 8), Vector2(16, 8),
	Vector2(51, -5), Vector2(-9, -18), Vector2(-95, -2),
]
static var _glass: Array[PackedVector2Array] = []
static var _cracks: Array[PackedVector2Array] = []
static var _glass_colors := PackedColorArray()
static var _glass_uv := PackedVector2Array()
static var _enemy_uv := PackedVector2Array()
var _shapes := {}
var glass_mesh := true
var _spent := {}
var _time := 0.0
var _holes := PackedVector3Array()
var _gold := {}
var capture_radius := 114.0
var retention := 10.0
var stone_floor: Callable


func clear_shapes() -> void:
	_gold.clear()
	_shapes.clear()
	_spent.clear()
	hide()


func _ready() -> void:
	var mask := ShaderMaterial.new()
	mask.shader = MASK
	material = mask
	_holes.resize(GAPS)
	if _glass.is_empty():
		_cut_stone()


static func _cut_stone() -> void:
	# Делоне и двойственная ему диаграмма Вороного строятся один раз.
	var triangles := Geometry2D.triangulate_delaunay(PackedVector2Array(PATCH))
	for i in range(0, triangles.size(), 3):
		_glass.append(PackedVector2Array([PATCH[triangles[i]], PATCH[triangles[i+1]], PATCH[triangles[i+2]]]))
		var color: Color = BLUE[(_glass.size()-1)%4]
		_glass_colors.append_array(PackedColorArray([color,color,color]))
		# Барицентрические координаты для кромок. +2 отделяет стекло
		# от прочей геометрии, у которой UV обычные либо отсутствуют.
		_enemy_uv.append_array(PackedVector2Array([Vector2(2,2), Vector2(3,2), Vector2(2,3)]))
		_glass_uv.append_array(PackedVector2Array([Vector2(2,0), Vector2(3,0), Vector2(2,1)]))
	var hull := Geometry2D.convex_hull(PackedVector2Array(PATCH))
	hull.resize(hull.size() - 1)
	for p in PATCH:
		var cell := hull
		for other in PATCH:
			if p == other:
				continue
			var normal: Vector2 = p - other
			var mid: Vector2 = (p + other) * .5
			var clipped := PackedVector2Array()
			for i in cell.size():
				var a := cell[i-1]
				var b := cell[i]
				var da := (a-mid).dot(normal)
				var db := (b-mid).dot(normal)
				if (da > 0) != (db > 0):
					clipped.append(a.lerp(b, da / (da-db)))
				if db > 0:
					clipped.append(b)
			cell = clipped
		_cracks.append(cell)


func _mask(snapshot: Dictionary) -> void:
	var count := mini(GAPS, snapshot.safe_zones.size())
	for i in count:
		var hole: Dictionary = snapshot.safe_zones[i]
		_holes[i] = Vector3(hole.center.x, hole.center.y, hole.radius * hole.radius)
	if count > 0:
		material.set_shader_parameter("gaps", _holes)
	material.set_shader_parameter("gap_count", count)


func update_shapes(groups: Dictionary, snapshot: Dictionary) -> void:
	_time = snapshot.simulation_age / T
	for key in _spent.keys():
		if _time >= _spent[key]:
			_spent.erase(key)
	for kind in ["kk", "ss", "yy", "gold_gold"]:
		for pair in groups.get(kind, []):
			if pair.first.source_id == pair.second.source_id:
				continue
			if kind == "yy":
				var outward := ResonanceRuntime.DIRECTIONAL_WAVE_LIFETIME
				if (float(pair.first.age) <= outward) == (float(pair.second.age) <= outward):
					continue
			var free := false
			for p in pair.points:
				if not Contact.suppressed(snapshot, p):
					free = true
					break
			if not free:
				continue
			if kind == "gold_gold":
				_gold_light(pair)
				continue
			var key: String = pair.resonance_key
			if not _shapes.has(key):
				# Волны могут ещё пересекаться после угасания вспышки.
				# Новый раскол или веер требует хотя бы одного нового фронта.
				if not kind == "ss":
					if _spent.has(key):
						continue
					var left := minf(pair.first.lifetime - pair.first.age, pair.second.lifetime - pair.second.age)
					_spent[key] = _time + left / T + .05
				var s: Dictionary = pair.duplicate()
				s.birth = _time
				s.cells = []
				s.origin = Vector2(pair.points[0]).lerp(pair.points.back(), .5)
				s.angle = Vector2(pair.first.origin).angle_to_point(pair.second.origin) + PI * .5
				s.kind = kind
				s.surface_hit = contains
				s.hostile = ResonanceRuntime.pair_side(pair) == &"enemy"
				s.span = 0.0
				s.rays = PackedVector2Array()
				_shapes[key] = s
			var shape: Dictionary = _shapes[key]
			shape.last = _time
			shape.span = maxf(shape.span, Vector2(pair.points[0]).distance_to(pair.points.back()) * .5)
	for key in _shapes.keys():
		var s: Dictionary = _shapes[key]
		var age := _time - float(s.birth)
		var glass: bool = s.kind == "ss"
		var fan: bool = s.kind == "yy"
		var elapsed := _time - float(s.last)
		if (glass and elapsed > .58) or (not glass and age > (1.24 if fan else 1.42)):
			_shapes.erase(key)
			continue
		s.age = age
		if fan:
			_fan(s)
		else:
			_patch(s, glass, elapsed)
		if s.live:
			snapshot.groups_by_type.get_or_add(s.kind, []).append(s)
	_gold_step(snapshot)
	visible = not _shapes.is_empty() or not _gold.is_empty()
	if visible:
		_mask(snapshot)
		queue_redraw()


func _patch(s: Dictionary, glass: bool, elapsed: float) -> void:
	var age: float = s.age
	s.live = elapsed < .31 if glass else age >= .83 and age <= 1.13
	s.fade = 1.0 - (smoothstep(.31, .58, elapsed) if glass else smoothstep(1.13, 1.42, age))
	var extent := clampf(s.span / 105.0, .13, 2.15) if glass else 1.22
	var size := Vector2(extent, .42 + .48 * smoothstep(0, .71, age) if glass else 1.10)
	if glass and s.has("extra_width"):
		size += Vector2(s.extra_width / 105.0, s.extra_width / 55.0)
	if s.get("size", Vector2.ZERO) == size and age > .69:
		return
	s.size = size
	var basis := Transform2D(s.angle, size, 0.0, s.origin)
	var cells := _glass if glass else _cracks
	s.cells = []
	for cell in cells:
		var center := (cell[0] + cell[1] + cell[2]) / 3.0
		if not glass and center.length() > 19 + 169 * age:
			continue
		s.cells.append(basis * cell)


func _fan(s: Dictionary) -> void:
	# Лучи обеих половин расходятся в такт. Безопасное место
	# между соседними нитями определяется теми же отрезками.
	var age: float = s.age
	s.live = age > .27 and age < 1.03
	s.fade = 1.0 - smoothstep(1.03, 1.24, age)
	var length := 192 * smoothstep(0, .53, age)
	s.rays.clear()
	for i in range(-6, 7):
		var axis := Vector2.from_angle(s.angle + i * .135) * length
		s.rays.append(s.origin - axis)
		s.rays.append(s.origin + axis)


func contains(group: Dictionary, p: Vector2, radius: float) -> bool:
	if group.kind == "yy":
		for i in range(0, group.rays.size(), 2):
			var q := Geometry2D.get_closest_point_to_segment(p, group.rays[i], group.rays[i+1])
			if q.distance_to(p) < 2.0 + minf(radius, 3.0):
				return true
		return false
	for cell in group.cells:
		if Geometry2D.is_point_in_polygon(p, cell):
			return true
		if radius <= 7.0:
			continue
		for i in cell.size():
			var nearest := Geometry2D.get_closest_point_to_segment(p, cell[i-1], cell[i])
			if p.distance_to(nearest) <= radius:
				return true
	return false


func _draw() -> void:
	for tile in _gold.values():
		_draw_tile(tile)
	for s in _shapes.values():
		if s.kind == "yy":
			draw_multiline(s.rays, Color(Color("bb6e0d"), .7 * s.fade), 5, true)
			draw_multiline(s.rays, Color(Color("fff76d"), s.fade * (1 if s.live else .52)), 2, true)
			continue
		var glass: bool = s.kind == "ss"
		if glass and glass_mesh:
			_glass_patch(s)
			continue
		var colors := BLUE if glass else FIRE
		var edges := PackedVector2Array()
		for i in s.cells.size():
			var cell: PackedVector2Array = s.cells[i]
			var color: Color = colors[i % 4]
			if glass:
				color.a = .58
			elif s.live:
				color = color.lerp(Color("ffec90"), .64)
				color.a = .90
			else:
				color.a = .16 + .34 * smoothstep(0, .82, s.age)
			color.a *= s.fade
			draw_colored_polygon(cell, color)
			for j in cell.size():
				edges.append(cell[j-1])
				edges.append(cell[j])
		if not edges.is_empty():
			var dark := Color("102664") if glass else Color("981511")
			var light := Color("99f8ff") if glass else Color("ffe06a")
			draw_multiline(edges, Color(dark, .68 * s.fade), 3.6 if s.hostile else 2.2, true)
			draw_multiline(edges, Color(light, .84 * s.fade), 1.35, true)


func _glass_patch(s:Dictionary) -> void:
	var points := PackedVector2Array()
	for cell in s.cells:
		points.append_array(cell)
	if points.is_empty(): return
	# Цвет прозрачного стекла и двухцветную кромку смешиваем в шейдере.
	var colors := _glass_colors
	if s.fade < 1.0:
		var opacity := float(s.fade)
		for i in colors.size():
			colors[i].a = opacity
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),
			PackedInt32Array(), points, colors, _enemy_uv if s.hostile else _glass_uv)


# Узор неподвижен в координатах зала. Пересечение зажигает ближние
# плитки, новый залп может разогреть уже закрепившиеся.
const TILE := 49.0
static var _mosaic: Array[Dictionary] = []


func _gold_light(pair: Dictionary) -> void:
	if _mosaic.is_empty():
		var base := FIELD.get_center()
		for tile in InfinitePenroseGrid.tiles_around(Vector2.ZERO, 13).values():
			var poly := PackedVector2Array()
			var center := Vector2.ZERO
			for p in tile:
				var pos: Vector2 = base + p * TILE
				poly.append(pos)
				center += pos * .25
			if FIELD.grow(TILE).has_point(center):
				_mosaic.append({"center": center, "poly": poly})
	var key: String = pair.resonance_key
	for seed in pair.points:
		for i in _mosaic.size():
			var tile := _mosaic[i]
			var distance := Vector2(seed).distance_to(tile.center)
			if distance > capture_radius:
				continue
			if stone_floor.is_valid() and not stone_floor.call(tile.center):
				continue
			if _gold.has(i) and (_gold[i].key == key or _time - float(_gold[i].lit) < 1.33):
				continue
			var shape := pair.duplicate()
			shape.cells = [tile.poly]
			shape.kind = "gold_gold"
			_gold[i] = {"shape": shape, "key": key, "lit": _time + distance * .003, "laid": _gold.has(i),
					"center": tile.center, "poly": tile.poly}


func _gold_step(snapshot: Dictionary) -> void:
	for i in _gold.keys():
		var tile: Dictionary = _gold[i]
		var age := _time - float(tile.lit)
		if age > retention:
			_gold.erase(i)
			continue
		tile.age = age
		tile.active = age > .74 and age < 1.32
		if tile.active:
			snapshot.groups_by_type.get_or_add("gold_gold", []).append(tile.shape)


func _draw_tile(tile: Dictionary) -> void:
	if tile.age < 0 and not tile.laid:
		return
	var edge: PackedVector2Array = tile.poly.duplicate()
	edge.append(edge[0])
	var fade := 1.0 - smoothstep(retention - 3.0, retention, tile.age)
	if tile.age >= .74 or tile.laid:
		var fill := Color("ffe89e") if tile.active else Color("c48c39")
		fill.a = fade * (.97 if tile.active else .83)
		draw_colored_polygon(tile.poly, fill)
	draw_polyline(edge, Color(Color("714510"), fade), 3, true)
	var hot: bool = tile.age >= 0 and tile.age < .74
	draw_polyline(edge, Color(Color("fff794" if hot else "ffde89"), fade), 2.3 if hot else 1.45, true)
