class_name ResonanceRenderModel
extends RefCounted

var _commands: Array[Dictionary] = []
var _sealed := false
var _tooth_exclusion := {}
static var _gradients := {}


func draw_polyline(points: PackedVector2Array, color: Color, width: float = -1.0, antialiased: bool = false, figure_origin: Variant = null, batchable: bool = false, domain_admitted: bool = false) -> void:
	var parameters := {
		# Render geometry is immutable after append. Sharing the packed buffer
		# avoids copying long accepted curves once per figure before the three
		# visual stroke layers are even produced.
		"points": points,
		"color": color,
		"width": width,
		"antialiased": antialiased,
	}
	if batchable:
		parameters["batchable"] = true
	if domain_admitted:
		parameters["domain_admitted"] = true
	_append_figure_origin(parameters, figure_origin)
	_append(&"polyline", parameters)


# Тёмные косые зубцы не подменяют линию контакта. На кольце их шаг
# привязан к углу, чтобы насечка не бежала по окружности при расширении.
func draw_teeth(path: PackedVector2Array, color: Color, zones: Array, radial := false) -> void:
	if path.size() < 2:
		return
	# Один снимок — один набор пробоин. Штрих со всей толщиной
	# умещается в 13 px. Не рисуем у него собственные края разрыва.
	if not zones.is_empty() and _tooth_exclusion.is_empty():
		_tooth_exclusion = SafeZoneGeometry.prepare_zones(SafeZoneGeometry.expanded_zones(zones, 13.0))
	var teeth := PackedVector2Array()
	var glints := PackedVector2Array()
	var spacing := 23.0
	if radial:
		var step := path[0].distance_to(path[1])
		spacing = step * (4 if step < 8.0 else 2 if step < 16.0 else 1)
		if spacing < 10.0: return
	var offset := spacing * 0.5
	for i in range(1, path.size()):
		var d := path[i] - path[i-1]
		var length := d.length()
		if length < 0.001: continue
		while offset < length:
			var u := d / length
			var at := path[i-1] + u * offset
			offset += spacing
			if not _tooth_exclusion.is_empty() and SafeZoneGeometry.point_suppressed(at, _tooth_exclusion): continue
			var barb := u.orthogonal() * 8.5 + u * 5.0
			teeth.append(at - barb)
			teeth.append(at + barb)
			glints.append(at - barb * 0.84)
			glints.append(at + barb * 0.84)
		offset -= length
	if not teeth.is_empty():
		_append(&"multiline", {"points": teeth, "color": Color(ResonanceVisualStyle.HOSTILE_RIM, color.a),
				"width": 5.4, "antialiased": true, "visual_role": &"hostile_teeth"})
		_append(&"multiline", {"points": glints, "color": color.lightened(0.52),
				"width": 1.9, "antialiased": true, "visual_role": &"hostile_teeth"})


func draw_fading_stroke(points: PackedVector2Array, color: Color, width: float) -> void:
	# У молний шесть постоянных цветов и не более 17 точек. Поворот
	# следа не меняет яркость в его вершинах. Буфер после выдачи неизменен.
	var by_length: Dictionary = _gradients.get_or_add(color, {})
	var count := points.size()
	if not by_length.has(count):
		var gradient := PackedColorArray()
		for i in count:
			gradient.append(Color(color, color.a * smoothstep(0.0, 1.0, float(i) / (count - 1))))
		by_length[count] = gradient
	var colors: PackedColorArray = by_length[count]
	_append(&"polyline", {"points": points, "colors": colors, "width": width,
			"color": Color(color, color.a * 0.5), "antialiased": true})


func draw_multiline(points: PackedVector2Array, color: Color, width: float = -1.0, antialiased: bool = false, domain_admitted: bool = false) -> void:
	_append(&"multiline", {
		"points": points,
		"color": color,
		"width": width,
		"antialiased": antialiased,
		"domain_admitted": domain_admitted,
		"batchable": true,
	})


func draw_circle(
	position: Vector2,
	radius: float,
	color: Color,
	filled: bool = true,
	width: float = -1.0,
	antialiased: bool = false,
	visual_role: StringName = &"",
	figure_origin: Variant = null,
) -> void:
	var parameters := {
		"position": position,
		"radius": radius,
		"color": color,
		"filled": filled,
		"width": width,
		"antialiased": antialiased,
	}
	if not visual_role.is_empty():
		parameters["visual_role"] = visual_role
	_append_figure_origin(parameters, figure_origin)
	_append(&"circle", parameters)


func draw_line(
	from: Vector2,
	to: Vector2,
	color: Color,
	width: float = -1.0,
	antialiased: bool = false,
	figure_origin: Variant = null,
	batchable: bool = false,
	domain_admitted: bool = false,
) -> void:
	var parameters := {
		"from": from,
		"to": to,
		"color": color,
		"width": width,
		"antialiased": antialiased,
	}
	if batchable:
		parameters["batchable"] = true
	if domain_admitted:
		parameters["domain_admitted"] = true
	_append_figure_origin(parameters, figure_origin)
	_append(&"line", parameters)


func draw_arc(
	center: Vector2,
	radius: float,
	start_angle: float,
	end_angle: float,
	point_count: int,
	color: Color,
	width: float = -1.0,
	antialiased: bool = false,
	figure_origin: Variant = null,
) -> void:
	var parameters := {
		"center": center,
		"radius": radius,
		"start_angle": start_angle,
		"end_angle": end_angle,
		"point_count": point_count,
		"color": color,
		"width": width,
		"antialiased": antialiased,
	}
	_append_figure_origin(parameters, figure_origin)
	_append(&"arc", parameters)


func seal() -> Array[Dictionary]:
	_sealed = true
	# Commands and their packed geometry become immutable after sealing.
	# Keep a separate command array, but do not clone every point buffer.
	return _commands.duplicate(false)


func _append(command_type: StringName, parameters: Dictionary) -> void:
	assert(not _sealed, "A sealed resonance render model is immutable")
	parameters["type"] = command_type
	_commands.append(parameters)


func _append_figure_origin(parameters: Dictionary, figure_origin: Variant) -> void:
	if figure_origin != null:
		parameters["figure_origin"] = Vector2(figure_origin)
