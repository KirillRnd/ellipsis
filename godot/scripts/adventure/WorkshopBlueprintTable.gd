extends AdventureItem

const GLOW := preload("res://scripts/ui/AlphaMaskGlow.gd")
var _paper_contour := PackedVector2Array([Vector2(358,384), Vector2(432,379), Vector2(491,402), Vector2(448,410), Vector2(420,404), Vector2(400,398), Vector2(373,401)])
var _paper_glow: TextureRect

func configure(item_definition: AdventureItemDefinition, initial_state: StringName, initial_enabled: bool = true, initial_visible: bool = true) -> void:
	super.configure(item_definition, initial_state, initial_enabled, initial_visible)
	var mask := Image.create(int(definition.rect.size.x), int(definition.rect.size.y), false, Image.FORMAT_RGBA8)
	mask.fill(Color.TRANSPARENT)
	# Paper already painted on WORKSHOP: only its visible contour emits light.
	for y in range(mask.get_height()):
		for x in range(mask.get_width()):
			if Geometry2D.is_point_in_polygon(definition.rect.position + Vector2(x+0.5,y+0.5), _paper_contour):
				mask.set_pixel(x,y,Color.WHITE)
	_paper_glow = GLOW.new()
	_paper_glow.size = definition.rect.size
	_paper_glow.configure(ImageTexture.create_from_image(mask), Color(1.0,0.88,0.48,0.96), 2.0, 0.08)
	add_child(_paper_glow)
	_paper_glow.set_glow_active(false)

func hit_test(world_point: Vector2) -> bool:
	if not interaction_enabled or not visible: return false
	# The painted paper projects beyond the tabletop's upper edge. Use its glow
	# contour for interaction too, retaining the rest of the natural tabletop.
	return super.hit_test(world_point) or Geometry2D.is_point_in_polygon(to_local(world_point) + definition.rect.position, _paper_contour)

func set_hovered(next_hovered: bool) -> void:
	super.set_hovered(next_hovered)
	if _paper_glow != null: _paper_glow.set_glow_active(next_hovered)

func _draw() -> void:
	pass
