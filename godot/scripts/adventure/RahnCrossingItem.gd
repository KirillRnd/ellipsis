extends AdventureItem

var alpha_mask: BitMap


func configure(item_definition: AdventureItemDefinition, initial_state: StringName, initial_enabled: bool = true, initial_visible: bool = true) -> void:
	super.configure(item_definition, initial_state, initial_enabled, initial_visible)
	if definition.texture != null:
		alpha_mask = BitMap.new()
		alpha_mask.create_from_image_alpha(definition.texture.get_image(), 0.08)


func hit_test(world_point: Vector2) -> bool:
	if not super.hit_test(world_point):
		return false
	if alpha_mask == null or definition.kind == &"door":
		return true
	var drawn := _contained_texture_rect(definition.texture, current_rect().size)
	var point := to_local(world_point)
	if not drawn.has_point(point):
		return false
	var uv := (point - drawn.position) / drawn.size
	var pixel := Vector2i(uv * Vector2(alpha_mask.get_size()))
	return alpha_mask.get_bitv(pixel)


func interact() -> Dictionary:
	return _request(&"inspect")


func apply_prying_tool() -> Dictionary:
	return _request(&"pry")


func apply_resonance(resonance_id: StringName, _impact_multiplier: float = 1.0) -> Dictionary:
	if definition.item_id != &"drive" or resonance_id != &"ff":
		return {}
	return _request(&"resonance")


func _request(action: StringName) -> Dictionary:
	var result := _result("", false, &"crossing.object")
	result["payload"] = {"action": action}
	return result


func _draw() -> void:
	# Missing production art never becomes a painted placeholder rectangle.
	if definition.texture == null:
		return
	super._draw()
