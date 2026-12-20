extends AdventureItem
## The field handles waves. ChapterFocus reads the painted geometry for hit tests.

func interact() -> Dictionary:
	return _result("", false, &"use")

func apply_prying_tool() -> Dictionary:
	return _result("", definition.pry_action != &"", &"tool")

func _sync_hover_outline() -> void:
	if definition.kind == &"npc":
		super._sync_hover_outline()

func painted_shape() -> PackedVector2Array:
	if definition.item_id == &"chart":
		var s := current_rect().size
		return PackedVector2Array([s*Vector2(.03,.25),s*Vector2(.75,.02),
			s*Vector2(.99,.66),s*Vector2(.16,.98)])
	return PackedVector2Array()

func _draw() -> void:
	if definition.item_id == &"chart":
		# Same chart as the actual document, lying flat on the receding table.
		var uv := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
		draw_colored_polygon(painted_shape(),Color(.89,.84,.78),uv,definition.texture)
	elif definition.texture != null:
		super._draw()
