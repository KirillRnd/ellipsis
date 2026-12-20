class_name ResonanceRenderModel
extends RefCounted

var _commands: Array[Dictionary] = []
var _sealed := false
var wave_texture := false
var wave_texture_frequency := 0.72
var _last_wave_points := PackedVector2Array()
var _last_textured_points := PackedVector2Array()
var _last_grain := PackedFloat32Array()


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
	if wave_texture:
		if points != _last_wave_points:
			_last_wave_points = points
			_last_textured_points = PackedVector2Array()
			_last_grain = PackedFloat32Array()
			for i in range(1, points.size()):
				var steps := maxi(1, ceili(points[i-1].distance_to(points[i]) / 4.0))
				for step in range(steps): _last_textured_points.append(points[i-1].lerp(points[i], float(step)/steps))
			if not points.is_empty(): _last_textured_points.append(points[-1])
			for point in _last_textured_points:
				_last_grain.append(0.82 + 0.32 * sin((point.x + point.y * 0.67) * wave_texture_frequency) * sin((point.x * 0.26 - point.y * 0.51) * wave_texture_frequency))
		var colors := PackedColorArray()
		for grain in _last_grain:
			# Continuous grain: never alter the front geometry or punch alpha holes.
			colors.append(Color(color.r * grain, color.g * grain, color.b * grain, color.a))
		parameters["points"] = _last_textured_points
		parameters["colors"] = colors
	if batchable:
		parameters["batchable"] = true
	if domain_admitted:
		parameters["domain_admitted"] = true
	_append_figure_origin(parameters, figure_origin)
	_append(&"polyline", parameters)


func draw_fading_stroke(points: PackedVector2Array, color: Color, width: float) -> void:
	var colors := PackedColorArray()
	for i in points.size():
		colors.append(Color(color, color.a * smoothstep(0.0, 1.0, float(i) / (points.size() - 1))))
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
