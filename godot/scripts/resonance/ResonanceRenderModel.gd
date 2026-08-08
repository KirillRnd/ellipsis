class_name ResonanceRenderModel
extends RefCounted

var _commands: Array[Dictionary] = []
var _sealed := false


func draw_polyline(points: PackedVector2Array, color: Color, width: float = -1.0, antialiased: bool = false) -> void:
	_append(&"polyline", {
		"points": points.duplicate(),
		"color": color,
		"width": width,
		"antialiased": antialiased,
	})


func draw_circle(
	position: Vector2,
	radius: float,
	color: Color,
	filled: bool = true,
	width: float = -1.0,
	antialiased: bool = false,
) -> void:
	_append(&"circle", {
		"position": position,
		"radius": radius,
		"color": color,
		"filled": filled,
		"width": width,
		"antialiased": antialiased,
	})


func draw_line(
	from: Vector2,
	to: Vector2,
	color: Color,
	width: float = -1.0,
	antialiased: bool = false,
) -> void:
	_append(&"line", {
		"from": from,
		"to": to,
		"color": color,
		"width": width,
		"antialiased": antialiased,
	})


func draw_arc(
	center: Vector2,
	radius: float,
	start_angle: float,
	end_angle: float,
	point_count: int,
	color: Color,
	width: float = -1.0,
	antialiased: bool = false,
) -> void:
	_append(&"arc", {
		"center": center,
		"radius": radius,
		"start_angle": start_angle,
		"end_angle": end_angle,
		"point_count": point_count,
		"color": color,
		"width": width,
		"antialiased": antialiased,
	})


func seal() -> Array[Dictionary]:
	_sealed = true
	return _commands.duplicate(true)


func _append(command_type: StringName, parameters: Dictionary) -> void:
	assert(not _sealed, "A sealed resonance render model is immutable")
	parameters["type"] = command_type
	_commands.append(parameters)
