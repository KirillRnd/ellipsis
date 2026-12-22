class_name ResonatorPortrait
extends Control

const OUTLINE_SCRIPT := preload("res://scripts/adventure/AdventureSpriteOutline.gd")

var texture: Texture2D:
	set(value):
		texture = value
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if value in ResonatorVisualCatalog.TRAINING_TEXTURES else TEXTURE_FILTER_PARENT_NODE
		_sync_hover_glow()
		queue_redraw()
var keypoint_span := 72.0:
	set(value):
		keypoint_span = value
		_sync_hover_glow()
		queue_redraw()
var tint := Color.WHITE:
	set(value):
		tint = value
		queue_redraw()
var hover_glow_color := Color(0.44, 0.19, 1.0, 0.96):
	set(value):
		hover_glow_color = value
		_sync_hover_glow()
var hovered := false:
	set(value):
		hovered = value
		_sync_hover_glow()

var _hover_glow: Node2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_glow = OUTLINE_SCRIPT.new()
	_hover_glow.name = "HoverGlow"
	add_child(_hover_glow)
	_sync_hover_glow()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_sync_hover_glow()


func _draw() -> void:
	if texture == null:
		return
	draw_texture_rect(
		texture,
		ResonatorVisualCatalog.rect_for_keypoint_span(texture, size * 0.5, keypoint_span),
		false,
		tint
	)


func set_hovered(active: bool) -> void:
	hovered = active


func _sync_hover_glow() -> void:
	if not is_instance_valid(_hover_glow):
		return
	if texture == null or not hovered:
		_hover_glow.clear()
		return
	_hover_glow.configure(
		texture,
		ResonatorVisualCatalog.rect_for_keypoint_span(texture, size * 0.5, keypoint_span),
		hover_glow_color,
		4.0,
	)
