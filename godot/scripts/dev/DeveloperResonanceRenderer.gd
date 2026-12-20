class_name DeveloperResonanceRenderer
extends RefCounted

static var _light: GradientTexture2D


static func _soft_light() -> GradientTexture2D:
	if not _light:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.13, 0.33, 0.60, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(Color.WHITE, 0.8), Color(Color.WHITE, 0.36),
				Color(Color.WHITE, 0.1), Color(Color.WHITE, 0.0)])
		_light = GradientTexture2D.new()
		_light.width = 96
		_light.height = 96
		_light.fill = GradientTexture2D.FILL_RADIAL
		_light.fill_from = Vector2(0.5, 0.5)
		_light.fill_to = Vector2(1.0, 0.5)
		_light.gradient = gradient
	return _light


static func draw(canvas: CanvasItem, commands: Array[Dictionary]) -> void:
	for command in commands:
		match StringName(command.get("type", &"")):
			&"multiline":
				canvas.draw_multiline(
					command["points"],
					command["color"],
					float(command["width"]),
					bool(command["antialiased"])
				)
			&"polyline":
				if command.has("colors"):
					canvas.draw_polyline_colors(command["points"], command["colors"], float(command["width"]), bool(command["antialiased"]))
					continue
				canvas.draw_polyline(
					command["points"],
					command["color"],
					float(command["width"]),
					bool(command["antialiased"])
				)
			&"circle":
				if command.get("visual_role") == &"soft_light":
					var radius := Vector2.ONE * float(command.radius)
					canvas.draw_texture_rect(_soft_light(), Rect2(command.position - radius, radius * 2.0), false, command.color)
					continue
				canvas.draw_circle(
					command["position"],
					float(command["radius"]),
					command["color"],
					bool(command["filled"]),
					float(command["width"]),
					bool(command["antialiased"])
				)
			&"line":
				canvas.draw_line(
					command["from"],
					command["to"],
					command["color"],
					float(command["width"]),
					bool(command["antialiased"])
				)
			&"arc":
				canvas.draw_arc(
					command["center"],
					float(command["radius"]),
					float(command["start_angle"]),
					float(command["end_angle"]),
					int(command["point_count"]),
					command["color"],
					float(command["width"]),
					bool(command["antialiased"])
				)
