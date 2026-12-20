extends AdventureItem
## Markers on the painting still receive the same wave and pointer tests as sprites.
var hint := false

func interact() -> Dictionary:
	return _result("", false, &"use")

func apply_prying_tool() -> Dictionary:
	return _result("", definition.pry_action != &"", &"tool")

func _sync_hover_outline() -> void:
	if definition.kind == &"npc":
		super._sync_hover_outline()

func _draw() -> void:
	if definition.item_id == &"chart":
		# Same chart as the actual document, lying flat on the receding table.
		var s := current_rect().size
		var points := PackedVector2Array([s*Vector2(.03,.25),s*Vector2(.75,.02),
			s*Vector2(.99,.66),s*Vector2(.16,.98)])
		var uv := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
		draw_colored_polygon(points,Color(.89,.84,.78),uv,definition.texture)
	elif definition.texture != null:
		super._draw()
	if not hint or not interaction_enabled or str(definition.item_id) in ["target0","target1","target2","crane_hook","load","table_plan"]: return
	var at := current_rect().size * 0.5
	if definition.effects.has("bearing"):
		PhaseCursor.draw_bearing(self, at, deg_to_rad(definition.effects.bearing), 0.9)
	elif not hovered:
		draw_circle(at, 8.0, Color("341d16ce"))
		draw_arc(at, 6.5, 0, TAU, 24, Focus.LIGHT, 2.0, true)
		draw_circle(at, 2.0, Color.WHITE)
