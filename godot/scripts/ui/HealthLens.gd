extends RefCounted

## Дымчатая линза 2.2. Размеры оправы заданы для высоты 24 px.
const BRASS := [Color("614125"), Color("ffe7aa"), Color("c2904c"), Color("503826"), Color("e2b875"), Color("52321a")]
const BEVEL := [Color("231b15"), Color("8c7555"), Color("3d3228"), Color("dab47a")]
const SMOKE := [Color("0d1016"), Color("303839"), Color("11171c"), Color("252f38"), Color("0e1013")]
const PEARL := [Color("7c9f9e"), Color("e4fbfa"), Color("fffef6"), Color("fffbe5"), Color("a0c6ca")]
const AMETHYST := [Color("613871"), Color("ba82d9"), Color("f6dcff"), Color("d9a1f3"), Color("85529c")]
const CRITICAL := [Color("be1c0c"), Color("ff8357"), Color("ffdbb0"), Color("ff5e39"), Color("c63212")]
const GLINT := [Color("ceddec00"), Color("fbffff6b"), Color("ffffff08")]

# Геометрия нарезки не зависит от запаса здоровья. Кэшируем только последний размер.
static var _last_rect := Rect2()
static var _last_ticks := 0
static var _grooves := PackedVector2Array()
static var _reflections := PackedVector2Array()


static func draw(canvas: CanvasItem, rect: Rect2, current: float, maximum: float, boss := false) -> void:
	if not rect.has_area():
		return
	var scale := minf(rect.size.y / 24.0, rect.size.x / 44.0)
	var y := rect.get_center().y
	var left := rect.position.x
	var right := rect.end.x
	var ratio := clampf(current / maximum, 0.0, 1.0) if maximum > 0 else 0.0
	var first := left + 17 * scale
	var span := rect.size.x - 34 * scale
	var ticks := clampi(roundi(maximum), 1, maxi(1, floori(span / (4 * scale))))
	var step := span / ticks
	var rim := Rect2(left + scale, y - 11.6 * scale, rect.size.x - 2 * scale, 23.2 * scale)
	_band(canvas, Rect2(rim.position + Vector2(0, 2 * scale), rim.size), 6 * scale, [Color("08050966"), Color("08050999")])
	_band(canvas, rim, 6 * scale, BRASS, Color("21170f"), 1.45 * scale)
	_band(canvas, rim.grow_individual(-3 * scale, -2 * scale, -3 * scale, -2 * scale), 4 * scale, BEVEL, Color("e5bf7c"), 0.75 * scale)
	var glass := Rect2(left + 12 * scale, y - 8.7 * scale, rect.size.x - 24 * scale, 17.4 * scale)
	_band(canvas, glass, 3.8 * scale, SMOKE, Color("211a15"), 1.7 * scale)
	var inner := glass.grow_individual(-scale, -0.5 * scale, -scale, -0.5 * scale)
	var stop := first + ratio * span
	if ratio > 0:
		var lit := inner
		if ratio < 1:
			lit.size.x = stop - inner.position.x
		var fill := AMETHYST if boss else CRITICAL if ratio <= 0.1 else PEARL
		_band(canvas, lit, 3 * scale, fill, Color.TRANSPARENT, 0, ratio >= 1)
		if ratio < 1:
			var glow := Color("ce9bff") if boss else Color("ff3300") if ratio <= 0.1 else Color("bde8ff")
			for j in 4:
				var width := minf((j + 1) * 2 * scale, inner.end.x - stop - 3 * scale)
				canvas.draw_rect(Rect2(stop, inner.position.y, width, inner.size.y), Color(glow, 0.1))
	if _last_rect != rect or _last_ticks != ticks:
		_cut_glass(rect, ticks, first, step, scale)
	canvas.draw_multiline(_grooves, Color("000e173c"), 0.68 * scale, true)
	canvas.draw_multiline(_reflections, Color("ffffff30"), 0.68 * scale, true)
	_band(canvas, Rect2(inner.position, Vector2(inner.size.x, 7 * scale)), 1.5 * scale, GLINT)
	for i in range(1, ticks):
		var x := first + i * step
		var major := i % 5 == 0
		var top := Vector2(x, y + (-7.7 if major else 4.7) * scale)
		var bottom := Vector2(x, y + 8.5 * scale)
		var offset := Vector2(0.85 * scale, 0)
		canvas.draw_line(top, bottom, Color("302316ce") if major else Color("09171faa"), (1.5 if major else 1.0) * scale, true)
		canvas.draw_line(top + offset, bottom + offset, Color("ffe5aca6") if major else Color("f9ffff7d"), 0.7 * scale, true)
		if major:
			for side in [-1, 1]:
				var a := Vector2(x, y + 10 * side * scale)
				var b := Vector2(x, y + 6 * side * scale)
				canvas.draw_line(a, b, Color("43291d"), 2.2 * scale, true)
				canvas.draw_line(a, b, Color("fbe7ae"), 1.25 * scale, true)
	if ratio > 0 and ratio < 1:
		canvas.draw_line(Vector2(stop, inner.position.y), Vector2(stop, inner.end.y), Color.WHITE, 1.2 * scale, true)
	for x in [left + 8 * scale, right - 8 * scale]:
		var center := Vector2(x, y)
		canvas.draw_circle(center, 4.2 * scale, Color("301e10"), true, -1, true)
		canvas.draw_circle(center, 3.5 * scale, Color("886335"), true, -1, true)
		canvas.draw_circle(center - Vector2.ONE * scale, 2.4 * scale, Color("d6ac6c"), true, -1, true)
		canvas.draw_circle(center - Vector2.ONE * 1.5 * scale, scale, Color("fff4c4"), true, -1, true)
		var slot := Vector2(1.6, -1) * scale
		canvas.draw_line(center - slot, center + slot, Color("432a19"), 1.25 * scale, true)


static func _cut_glass(rect: Rect2, ticks: int, first: float, step: float, scale: float) -> void:
	_last_rect = rect
	_last_ticks = ticks
	_grooves.clear()
	_reflections.clear()
	var center := rect.get_center()
	for i in range(ticks * 4 + 1):
		var x := first + i * step * 0.25
		var bend := (x - center.x) / rect.size.x * 5.3 * scale
		var point := Vector2(x - bend, center.y - 8 * scale)
		for j in range(1, 5):
			var t := j * 0.5 - 1
			var next := Vector2(x - bend * t * t, center.y + t * 8 * scale)
			_grooves.append(point)
			_grooves.append(next)
			_reflections.append(point + Vector2(0.7 * scale, 0))
			_reflections.append(next + Vector2(0.7 * scale, 0))
			point = next


## Вертикальный градиент на пластине со скошенными углами.
static func _band(canvas: CanvasItem, rect: Rect2, cut: float, colors: Array, edge := Color.TRANSPARENT, width := 0.0, cut_right := true) -> void:
	var left := rect.position.x
	var right := rect.end.x
	var top := rect.position.y
	var bottom := rect.end.y
	var a := Vector2(left + cut, top)
	var b := Vector2(right - (cut if cut_right else 0), top)
	for i in range(1, colors.size()):
		var y := lerpf(top, bottom, float(i) / (colors.size() - 1))
		var inset := maxf(0, cut - minf(y - top, bottom - y))
		var d := Vector2(left + inset, y)
		var c := Vector2(right - (inset if cut_right else 0), y)
		canvas.draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([colors[i - 1], colors[i - 1], colors[i], colors[i]]), PackedVector2Array())
		a = d
		b = c
	if width > 0:
		canvas.draw_polyline(PackedVector2Array([
			Vector2(left + cut, top), Vector2(right - cut, top), Vector2(right, top + cut),
			Vector2(right, bottom - cut), Vector2(right - cut, bottom), Vector2(left + cut, bottom),
			Vector2(left, bottom - cut), Vector2(left, top + cut), Vector2(left + cut, top)
		]), edge, width, true)
