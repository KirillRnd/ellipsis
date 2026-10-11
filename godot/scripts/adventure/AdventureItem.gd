class_name AdventureItem
extends Node2D

signal state_changed(item_id: StringName, state: StringName)

const ADVENTURE_SPRITE_OUTLINE_SCRIPT := preload("res://scripts/adventure/AdventureSpriteOutline.gd")
const CombatTargetFeedback := preload("res://scripts/adventure/CombatTargetFeedback.gd")

var definition: AdventureItemDefinition
var state: StringName = &"default"
var hovered := false
var interaction_enabled := true
var last_resonance_impact := 1.0
var _sprite_outline: Node2D
var _target_hit_left := 0.0
var _target_defeat_left := 0.0
var _feedback_sprite: Sprite2D


func _process(delta: float) -> void:
	if not definition.health_bar:
		return
	_target_hit_left = maxf(0.0, _target_hit_left - delta)
	_target_defeat_left = maxf(0.0, _target_defeat_left - delta)
	queue_redraw()


func configure(
	item_definition: AdventureItemDefinition,
	initial_state: StringName,
	initial_enabled: bool = true,
	initial_visible: bool = true,
) -> void:
	definition = item_definition
	name = String(definition.item_id)
	z_index = definition.z_layer
	state = initial_state
	interaction_enabled = initial_enabled
	visible = initial_visible
	_sprite_outline = ADVENTURE_SPRITE_OUTLINE_SCRIPT.new()
	add_child(_sprite_outline)
	if definition.health_bar:
		_feedback_sprite = Sprite2D.new()
		_feedback_sprite.centered = false
		_feedback_sprite.material = CombatTargetFeedback.flash_material()
		add_child(_feedback_sprite)
	_sync_state_geometry()
	queue_redraw()


func hit_test(world_point: Vector2) -> bool:
	if not interaction_enabled or not visible:
		return false
	var local_point := to_local(world_point)
	if _uses_interaction_quad():
		return Geometry2D.is_point_in_polygon(local_point, definition.interaction_quad)
	return Rect2(Vector2.ZERO, current_rect().size).has_point(local_point)


func interaction_radius() -> float:
	if _uses_interaction_quad():
		var center := _quad_center()
		var radius := 0.0
		for point in definition.interaction_quad:
			radius = maxf(radius, center.distance_to(point))
		return radius
	return maxf(current_rect().size.x, current_rect().size.y) * 0.5


func center_position() -> Vector2:
	if _uses_interaction_quad():
		return to_global(_quad_center())
	return to_global(current_rect().size * 0.5)


func current_rect() -> Rect2:
	return definition.state_rects.get(state, definition.rect) as Rect2


func set_interaction_enabled(enabled: bool) -> void:
	interaction_enabled = enabled
	if not interaction_enabled:
		set_hovered(false)


func set_runtime_visible(is_visible: bool) -> void:
	visible = is_visible
	if not visible:
		set_hovered(false)


func set_hovered(next_hovered: bool) -> void:
	if hovered == next_hovered:
		return
	hovered = next_hovered
	_sync_hover_outline()
	queue_redraw()


func set_state(next_state: StringName) -> void:
	if state == next_state:
		return
	state = next_state
	if definition.health_bar and next_state in [&"activated", &"broken"]:
		_target_hit_left = CombatTargetFeedback.HIT_DURATION
		_target_defeat_left = CombatTargetFeedback.DEFEAT_DURATION
	_sync_state_geometry()
	state_changed.emit(definition.item_id, state)
	queue_redraw()


func interact() -> Dictionary:
	if definition.kind == &"door" and state == &"open":
		return _result("Проход открыт.", false, &"transition_requested")
	if definition.effects.has("inspect"):
		return _effect_result("inspect", definition.inspect_text)
	return _result(definition.inspect_text)


func apply_prying_tool() -> Dictionary:
	if definition.pry_action.is_empty():
		return _result(definition.unavailable_text)
	if state in [&"broken", &"open", &"moved"]:
		return _result("Здесь Ковырялка уже сделала всё возможное.")
	var next_state: StringName = {
		&"break": &"broken",
		&"open": &"open",
		&"move": &"moved",
		&"pry": &"moved",
		&"lift": &"moved",
		&"wedge": &"open",
	}.get(definition.pry_action, &"changed")
	set_state(next_state)
	var result := _result(definition.pry_text, true, &"pried")
	var effect: Dictionary = definition.effects.get("pry", {})
	result["text"] = String(effect.get("text", result["text"]))
	result["event"] = StringName(effect.get("event", result["event"]))
	result["set_states"] = effect.get("set_states", {}).duplicate(true)
	result["set_enabled"] = effect.get("set_enabled", {}).duplicate(true)
	result["set_visible"] = effect.get("set_visible", {}).duplicate(true)
	result["acquire_items"] = effect.get("acquire_items", []).duplicate()
	result["discover_secrets"] = effect.get("discover_secrets", []).duplicate()
	result["payload"] = effect.get("payload", {}).duplicate(true)
	result["modifier_event"] = &"prying_success"
	return result


func apply_wave(wave: Dictionary) -> Dictionary:
	if not definition.effects.has("wave"):
		return {}
	if definition.health_bar:
		_target_hit_left = CombatTargetFeedback.HIT_DURATION
		queue_redraw()
	if definition.required_wave_color >= 0 and int(wave.get("color_index", -1)) != definition.required_wave_color:
		return {}
	return _effect_result("wave", "Предмет отвечает на волну.")


func apply_resonance(resonance_id: StringName, impact_multiplier: float = 1.0) -> Dictionary:
	if definition.required_resonance.is_empty() or resonance_id != definition.required_resonance:
		return {}
	if state == &"activated":
		return {}
	set_state(&"activated")
	last_resonance_impact = maxf(1.0, impact_multiplier)
	var result := _effect_result("resonance", definition.resonance_text)
	result["modifier_event"] = &"resonance_hit"
	result["payload"]["impact_multiplier"] = last_resonance_impact
	if last_resonance_impact > 1.0:
		result["text"] = "%s  Усилитель: %.2f×." % [result["text"], last_resonance_impact]
	return result


func _effect_result(effect_name: String, fallback_text: String) -> Dictionary:
	var effect: Dictionary = definition.effects.get(effect_name, {})
	var result := _result(String(effect.get("text", fallback_text)), true, StringName(effect.get("event", effect_name)))
	result["set_states"] = effect.get("set_states", {}).duplicate(true)
	result["set_enabled"] = effect.get("set_enabled", {}).duplicate(true)
	result["set_visible"] = effect.get("set_visible", {}).duplicate(true)
	result["acquire_items"] = effect.get("acquire_items", []).duplicate()
	result["discover_secrets"] = effect.get("discover_secrets", []).duplicate()
	result["payload"] = effect.get("payload", {}).duplicate(true)
	return result


func _result(text: String, changed: bool = false, event: StringName = &"") -> Dictionary:
	return {
		"handled": true,
		"item_id": definition.item_id,
		"text": text,
		"changed": changed,
		"event": event,
		"modifier_event": &"",
		"set_states": {},
		"set_enabled": {},
		"set_visible": {},
		"acquire_items": [],
		"discover_secrets": [],
		"payload": {},
	}


func _draw() -> void:
	var size := current_rect().size
	var fill := Color("59646a")
	var outline := Color("252c30")
	if state in [&"open", &"activated", &"broken", &"moved"]:
		fill = Color("698b70")
	if hovered:
		outline = Color("fff0a6")
	_draw_ground_shadow(size)
	var active_texture: Texture2D = definition.state_textures.get(state, definition.texture) as Texture2D
	if active_texture != null:
		var texture_rect := _contained_texture_rect(active_texture, size)
		if ResonatorVisualCatalog.has_keypoint_profile(active_texture):
			texture_rect = ResonatorVisualCatalog.rect_for_keypoint_span(active_texture, size * 0.5, minf(size.x, size.y) * 0.84)
		var tint := Color.WHITE
		if definition.health_bar:
			texture_rect.position += CombatTargetFeedback.offset(_target_hit_left)
			tint = CombatTargetFeedback.tint(_target_hit_left, state in [&"activated", &"broken"], _target_defeat_left)
		if is_instance_valid(_feedback_sprite):
			_feedback_sprite.texture = active_texture
			_feedback_sprite.position = texture_rect.position
			_feedback_sprite.scale = texture_rect.size / active_texture.get_size()
			_feedback_sprite.modulate = tint
			CombatTargetFeedback.update_flash(_feedback_sprite.material as ShaderMaterial, _target_hit_left)
		else:
			draw_texture_rect(active_texture, texture_rect, false, tint)
		if hovered and definition.kind == &"door":
			_draw_hover_outline(size, outline)
		_draw_health_bar(size)
		return
	if definition.kind == &"door" and not hovered:
		return
	if definition.kind == &"door" and _uses_interaction_quad():
		_draw_hover_outline(size, outline)
		return
	match definition.kind:
		&"door":
			_draw_door(size, fill, outline)
		&"mechanism":
			_draw_mechanism(size, fill, outline)
		&"npc":
			_draw_npc(size, fill, outline)
		&"barrier":
			_draw_barrier(size, fill, outline)
		_:
			draw_rect(Rect2(Vector2.ZERO, size), fill, true)
			draw_rect(Rect2(Vector2.ZERO, size), outline, false, 3.0)
	_draw_health_bar(size)


func _draw_health_bar(size: Vector2) -> void:
	if not definition.health_bar:
		return
	var width := 54.0
	var height := 5.0
	var ratio := 0.0 if state == &"activated" else 1.0
	var background := Rect2(Vector2((size.x - width) * 0.5, -13.0), Vector2(width, height))
	draw_rect(background, Color(0.02, 0.015, 0.025, 0.85))
	draw_rect(Rect2(background.position, Vector2(width * ratio, height)), Color(0.26, 0.78, 1.0, 0.90))
	draw_rect(background, Color(0.82, 0.92, 1.0, 0.55), false, 1.0)


func _draw_ground_shadow(size: Vector2) -> void:
	if not definition.grounded:
		return
	var center := Vector2(size.x * 0.5, size.y - 2.0)
	var radius := Vector2(size.x * 0.30, maxf(4.0, size.y * 0.035))
	var shadow := PackedVector2Array()
	for index in range(24):
		var angle := TAU * float(index) / 24.0
		shadow.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	draw_colored_polygon(shadow, Color(0.03, 0.025, 0.035, 0.30))


func _uses_interaction_quad() -> bool:
	return definition.interaction_quad.size() == 4 and current_rect() == definition.rect


func _quad_center() -> Vector2:
	var center := Vector2.ZERO
	for point in definition.interaction_quad:
		center += point
	return center / float(definition.interaction_quad.size())


func _draw_hover_outline(size: Vector2, color: Color) -> void:
	var outline := PackedVector2Array()
	if _uses_interaction_quad():
		outline = definition.interaction_quad.duplicate()
	else:
		outline = PackedVector2Array([
			Vector2.ZERO,
			Vector2(size.x, 0.0),
			size,
			Vector2(0.0, size.y),
		])
	outline.append(outline[0])
	draw_polyline(outline, color, 3.0, true)


func _contained_texture_rect(texture: Texture2D, bounds_size: Vector2) -> Rect2:
	var texture_size := texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return Rect2(Vector2.ZERO, bounds_size)
	var scale_factor := minf(bounds_size.x / texture_size.x, bounds_size.y / texture_size.y)
	var draw_size := texture_size * scale_factor
	var origin := (bounds_size - draw_size) * 0.5
	if definition.grounded:
		origin.y = bounds_size.y - draw_size.y
	return Rect2(origin, draw_size)


func _draw_door(size: Vector2, fill: Color, outline: Color) -> void:
	if state == &"open":
		draw_rect(Rect2(Vector2.ZERO, size), Color("dce8df", 0.72), false, 4.0)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(fill, 0.18), true)
		draw_rect(Rect2(Vector2.ZERO, size), outline, false, 6.0)
		draw_circle(Vector2(size.x * 0.78, size.y * 0.55), 6.0, outline)


func _draw_mechanism(size: Vector2, fill: Color, outline: Color) -> void:
	var center := size * 0.5
	draw_circle(center, minf(size.x, size.y) * 0.46, fill)
	draw_arc(center, minf(size.x, size.y) * 0.46, 0.0, TAU, 32, outline, 4.0, true)
	draw_circle(center, 10.0, Color("e1d55d") if state == &"activated" else outline)


func _draw_npc(size: Vector2, fill: Color, outline: Color) -> void:
	var center_x := size.x * 0.5
	draw_circle(Vector2(center_x, size.y * 0.22), size.x * 0.20, fill)
	draw_rect(Rect2(Vector2(size.x * 0.22, size.y * 0.40), Vector2(size.x * 0.56, size.y * 0.52)), fill, true)
	draw_line(Vector2(center_x, size.y * 0.40), Vector2(center_x, size.y * 0.92), outline, 3.0)


func _draw_barrier(size: Vector2, fill: Color, outline: Color) -> void:
	if state in [&"broken", &"moved"]:
		draw_line(Vector2(0.0, size.y), Vector2(size.x * 0.65, size.y * 0.55), outline, 8.0, true)
		draw_line(Vector2(size.x * 0.40, size.y), Vector2(size.x, size.y * 0.72), outline, 8.0, true)
		return
	for x in range(8, int(size.x), 24):
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), fill, 9.0, true)
	draw_rect(Rect2(Vector2.ZERO, size), outline, false, 4.0)


func _sync_state_geometry() -> void:
	position = current_rect().position
	_sync_hover_outline()


func _sync_hover_outline() -> void:
	if not is_instance_valid(_sprite_outline) or definition == null:
		return
	var active_texture: Texture2D = definition.state_textures.get(state, definition.texture) as Texture2D
	if not hovered or active_texture == null or definition.kind == &"door" or (definition.health_bar and state in [&"activated", &"broken"]):
		_sprite_outline.clear()
		return
	var size := current_rect().size
	var texture_rect := _contained_texture_rect(active_texture, size)
	if ResonatorVisualCatalog.has_keypoint_profile(active_texture):
		texture_rect = ResonatorVisualCatalog.rect_for_keypoint_span(active_texture, size * 0.5, minf(size.x, size.y) * 0.84)
	_sprite_outline.configure(active_texture, texture_rect, Color("fff0a6", 0.95), 3.5)
