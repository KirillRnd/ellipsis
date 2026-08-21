class_name MapDocument
extends RefCounted

const TARGET_NORMALIZED_RECT := Rect2(0.345, 0.695, 0.125, 0.245)

var target_required := false


func target_rect(rendered_rect: Rect2) -> Rect2:
	if not rendered_rect.has_area():
		return Rect2()
	return Rect2(
		rendered_rect.position + TARGET_NORMALIZED_RECT.position * rendered_rect.size,
		TARGET_NORMALIZED_RECT.size * rendered_rect.size,
	)


func consume_pointer(event: InputEvent, rendered_rect: Rect2) -> bool:
	if not target_required or not event is InputEventMouseButton:
		return false
	if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return false
	if not target_rect(rendered_rect).has_point(event.position):
		return false
	target_required = false
	return true
