class_name DeveloperResonanceRenderer
extends RefCounted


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
