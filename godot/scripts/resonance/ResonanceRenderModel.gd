class_name ResonanceRenderModel
extends RefCounted

var _commands: Array[Dictionary] = []
var _sealed := false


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
