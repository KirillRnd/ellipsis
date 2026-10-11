class_name ExitGate
extends Sprite2D

const SOURCE_OPENING_WIDTH := 360.0
var _passage_visual: Sprite2D
var _closed_passage: Texture2D
var _open_passage: Texture2D


func use_passage_textures(closed: Texture2D, opened: Texture2D, source_opening_width: float, source_anchor: Vector2) -> void:
	_closed_passage = closed
	_open_passage = opened
	# Keep the root transform and its existing walls exactly as configured.
	# Only the drawing follows the artist's source opening and anchor.
	texture = null
	hframes = 1
	_passage_visual = Sprite2D.new()
	_passage_visual.name = "ProloguePassage"
	_passage_visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_passage_visual.texture = closed
	var drawing_scale := SOURCE_OPENING_WIDTH / source_opening_width
	_passage_visual.scale = Vector2.ONE * drawing_scale
	_passage_visual.position = (closed.get_size() * 0.5 - source_anchor) * drawing_scale
	add_child(_passage_visual)


func configure(door_rect: Rect2) -> void:
	var uniform_scale := door_rect.size.x / SOURCE_OPENING_WIDTH
	global_position = Vector2(door_rect.get_center().x, door_rect.position.y)
	scale = Vector2.ONE * uniform_scale


func set_open(is_open: bool) -> void:
	if is_instance_valid(_passage_visual):
		_passage_visual.texture = _open_passage if is_open else _closed_passage
	else:
		frame = 1 if is_open else 0
