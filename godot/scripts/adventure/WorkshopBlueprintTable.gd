extends AdventureItem

const PAPER_CONTOUR := [
	Vector2(358, 384), Vector2(432, 379), Vector2(491, 402), Vector2(448, 410),
	Vector2(420, 404), Vector2(400, 398), Vector2(373, 401),
]
var _paper_contour: PackedVector2Array
var _paper_glow: TextureRect

func configure(item_definition: AdventureItemDefinition, initial_state: StringName, initial_enabled: bool = true, initial_visible: bool = true) -> void:
	super.configure(item_definition, initial_state, initial_enabled, initial_visible)
	# The paper is painted into the original workshop plate. Project its
	# silhouette into table-local space for both the glow and the hit test.
	var projection := SceneUiContract.fit_art(SceneUiContract.VIEW_RECT, SceneUiContract.STAGE_RECT)
	projection.origin -= definition.rect.position
	_paper_contour = projection * PackedVector2Array(PAPER_CONTOUR)
	var mask := Focus.mask(_paper_contour, Rect2(Vector2.ZERO, definition.rect.size))
	_paper_glow = Focus.Glow.new()
	_paper_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_paper_glow.size = definition.rect.size
	Focus.painted(_paper_glow, mask, 2.0)
	add_child(_paper_glow)
	_paper_glow.set_glow_active(false)

func hit_test(world_point: Vector2) -> bool:
	if not interaction_enabled or not visible: return false
	# The painted paper projects beyond the tabletop's upper edge. Use its glow
	# contour for interaction too, retaining the rest of the natural tabletop.
	return super.hit_test(world_point) or Geometry2D.is_point_in_polygon(to_local(world_point), _paper_contour)

func set_hovered(next_hovered: bool) -> void:
	super.set_hovered(next_hovered)
	if _paper_glow != null: _paper_glow.set_glow_active(next_hovered)

func _draw() -> void:
	pass
