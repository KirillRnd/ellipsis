class_name ExitGate
extends Sprite2D

const SOURCE_OPENING_WIDTH := 360.0
var _passage_visual: Sprite2D
var _closed_passage: Texture2D
var _open_passage: Texture2D
var _passage_depth := -1.0
var _closed_curtain: CollisionShape2D


func use_passage_textures(closed: Texture2D, opened: Texture2D, source_opening_width: float, source_anchor: Vector2, source_ground_y: float = -1.0) -> void:
	_closed_passage = closed
	_open_passage = opened
	# Optional ground contact fits physical walls to the fabric footprint.
	# Shared legacy gates retain their original geometry.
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
	if source_ground_y >= 0.0:
		_passage_depth = (source_ground_y - source_anchor.y) * drawing_scale
		for wall_name in ["LeftWall", "RightWall"]:
			var wall := get_node(wall_name) as StaticBody2D
			wall.position.y = _passage_depth * 0.5
			var collision := wall.get_node("CollisionShape2D") as CollisionShape2D
			var shape := collision.shape.duplicate() as RectangleShape2D
			shape.size.y = _passage_depth
			collision.shape = shape
		var curtain := StaticBody2D.new()
		curtain.name = "ClosedCurtain"
		curtain.position.y = _passage_depth
		_closed_curtain = CollisionShape2D.new()
		var curtain_shape := RectangleShape2D.new()
		curtain_shape.size = Vector2(SOURCE_OPENING_WIDTH, 20.0)
		_closed_curtain.shape = curtain_shape
		curtain.add_child(_closed_curtain)
		add_child(curtain)


func configure(door_rect: Rect2) -> void:
	var uniform_scale := door_rect.size.x / SOURCE_OPENING_WIDTH
	global_position = Vector2(door_rect.get_center().x, door_rect.position.y)
	scale = Vector2.ONE * uniform_scale


func set_passage_active(active: bool) -> void:
	visible = active
	for child in get_children():
		if child is StaticBody2D:
			child.collision_layer = 1 if active else 0
			child.collision_mask = 1 if active else 0


func set_open(is_open: bool) -> void:
	if is_instance_valid(_closed_curtain):
		_closed_curtain.set_deferred("disabled", is_open)
	if is_instance_valid(_passage_visual):
		_passage_visual.texture = _open_passage if is_open else _closed_passage
	else:
		frame = 1 if is_open else 0
