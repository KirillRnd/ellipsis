class_name ResonatorPortrait
extends Control

var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
var keypoint_span := 72.0:
	set(value):
		keypoint_span = value
		queue_redraw()
var tint := Color.WHITE:
	set(value):
		tint = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if texture == null:
		return
	draw_texture_rect(
		texture,
		ResonatorVisualCatalog.rect_for_keypoint_span(texture, size * 0.5, keypoint_span),
		false,
		tint
	)
