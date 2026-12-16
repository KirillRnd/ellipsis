extends Control
## Painted below the native button, so keyboard, focus and mouse behavior stay native.
const BRASS := Color("dfbb7a")
const SHADOW := Color("281a10")
const Type := preload("res://scripts/ui/UiTypography.gd")


static func decorate(button: Button) -> void:
	button.add_theme_font_override("font", Type.face(700))
	var plate := new()
	plate.name = "Bronze"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.show_behind_parent = true
	button.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", Color("f4daa1"))
	button.add_theme_color_override("font_hover_color", Color("fff5cf"))
	button.add_theme_color_override("font_pressed_color", BRASS)
	button.add_theme_color_override("font_outline_color", Color("2c1b10"))
	button.add_theme_constant_override("outline_size", 3)
	button.add_theme_font_size_override("font_size", 18)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for event in [button.mouse_entered, button.mouse_exited, button.button_down, button.button_up, button.focus_entered, button.focus_exited]:
		event.connect(plate.queue_redraw)


func _draw() -> void:
	var button := get_parent() as Button
	paint(self, Rect2(Vector2.ZERO, size), button.is_hovered() or button.has_focus(), button.is_pressed())


static func paint(canvas: CanvasItem, bounds: Rect2, hot := false, down := false) -> void:
	var rect := bounds.grow_individual(-2, -1, -2, -1)
	if down:
		rect.position.y += 1
	var outer := _bevel(rect, 7.0)
	var shadow := _bevel(Rect2(rect.position + Vector2(1, 2), rect.size), 7.0)
	canvas.draw_polyline(shadow, Color("0d070660"), 4.0, true)
	canvas.draw_colored_polygon(outer, SHADOW)
	canvas.draw_polyline(outer, SHADOW, 2.0, true)
	var middle := _bevel(rect.grow(-1.5), 6.0)
	canvas.draw_polyline(middle, Color("ffdf9a") if hot else Color("ad854d"), 2.5, true)
	var face := _bevel(rect.grow(-3), 5.0)
	var colors := PackedColorArray()
	for point in face:
		var ratio := (point.y - rect.position.y) / rect.size.y
		var shade := Color("856441").lerp(Color("281f18"), ratio)
		colors.append(shade.lightened(0.12) if hot and not down else shade)
	canvas.draw_polygon(face, colors)
	canvas.draw_polyline(_bevel(rect.grow(-4.5), 4.5), Color("e2be829b"), 1.0, true)
	canvas.draw_line(rect.position + Vector2(8, 1), Vector2(rect.end.x - 8, rect.position.y + 1), Color("ffe9ab"), 1.5, true)
	for x in [rect.position.x + 9, rect.end.x - 9]:
		for y in [rect.position.y + 9, rect.end.y - 9]:
			var p := Vector2(x, y)
			canvas.draw_circle(p, 2.5, SHADOW, true, -1, true)
			canvas.draw_circle(p, 1.7, Color("ae824c"), true, -1, true)
			canvas.draw_circle(p - Vector2(0.6, 0.6), 0.8, Color("fff0ba"), true, -1, true)


static func _bevel(box: Rect2, cut: float) -> PackedVector2Array:
	var a := box.position
	var b := box.end
	var dx := Vector2(cut, 0)
	var dy := Vector2(0, cut)
	return PackedVector2Array([
		a+dx, Vector2(b.x-cut, a.y), Vector2(b.x, a.y+cut), b-dy, b-dx,
		Vector2(a.x+cut, b.y), Vector2(a.x, b.y-cut), a+dy, a+dx
	])
