class_name GameplayResonator
extends Node2D

var color_index := 0
var sequence_id := 0
var resonator_instance: ResonatorInstance
var front_angle := 0.0
var pulse := 0.0
var effect_radius := 0.0
# Compensate for the framing of a painted room. The gameplay radius and
# the centre of emission remain in field coordinates.
var art_scale := 1.0
var hostile := false
var _sprite: Sprite2D


func configure_instance(instance: ResonatorInstance, new_sequence_id: int, new_front_angle: float) -> void:
	resonator_instance = instance
	color_index = instance.color_index
	sequence_id = new_sequence_id
	front_angle = new_front_angle
	effect_radius = instance.effect_radius()
	var texture := ResonatorVisualCatalog.texture_for_instance(instance)
	if texture != null:
		_sprite = Sprite2D.new()
		_sprite.name = "ResonatorSprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_sprite.texture = texture
		_sprite.scale = ResonatorVisualCatalog.world_scale(texture) * art_scale
		_sprite.rotation = front_angle if String(ResonanceCatalog.color_spec(color_index)["geometry"]) == "line" else 0.0
		_sprite.position = ResonatorVisualCatalog.world_offset(texture).rotated(_sprite.rotation) * art_scale
		add_child(_sprite)
	queue_redraw()


func trigger() -> void:
	pulse = 1.0


func _process(delta: float) -> void:
	pulse = maxf(0.0, pulse - delta * 3.5)
	if is_instance_valid(_sprite):
		if hostile:
			var shine := 1.0 + 0.65 * pulse
			_sprite.self_modulate = Color(shine, shine, shine)
		var pulse_scale := art_scale * (1.0 + pulse * (0.12 * 0.8))
		_sprite.scale = ResonatorVisualCatalog.world_scale(_sprite.texture) * pulse_scale
		_sprite.position = ResonatorVisualCatalog.world_offset(_sprite.texture).rotated(_sprite.rotation) * pulse_scale
	queue_redraw()


func _draw() -> void:
	var spec := ResonanceCatalog.color_spec(color_index)
	var color: Color = spec["color"]
	if hostile:
		# Владелец виден и до первого выстрела. Малый блик привязан
		# к центру кристалла, поэтому не приходится перекрашивать спрайт.
		var size := Vector2.ONE * (112.0 + 74.0 * pulse) * art_scale
		draw_texture_rect(DeveloperResonanceRenderer._soft_light(), Rect2(-size * 0.5, size),
				false, Color(color, 0.77 + 0.23 * pulse))
	_draw_effect_reach(color)
	if is_instance_valid(_sprite):
		if spec["geometry"] == "line":
			var tangent := Vector2.from_angle(front_angle + PI * 0.5)
			draw_line(-tangent * 32.0, tangent * 32.0, Color(color, 0.54), 2.0, true)
		return
	var radius := 19.0 + pulse * 5.0
	draw_circle(Vector2.ZERO, radius + 7.0, Color(color, 0.10))
	draw_circle(Vector2.ZERO, radius, Color(0.018, 0.022, 0.030, 0.98))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, color.lightened(0.25), 3.0, true)
	draw_circle(Vector2.ZERO, 7.0, color)
	draw_string(ThemeDB.fallback_font, Vector2(-12.0, 6.0), spec["symbol"], HORIZONTAL_ALIGNMENT_CENTER, 24.0, 17, Color.WHITE)


func _draw_effect_reach(color: Color) -> void:
	if effect_radius <= 0.0:
		return
	if ResonanceCatalog.color_spec(color_index)["geometry"] == "line":
		var triangle := ResonatorGameplayRules.directional_effect_triangle(front_angle)
		draw_colored_polygon(triangle, Color(color, 0.035))
		var outline := PackedVector2Array([triangle[0], triangle[1], triangle[2], triangle[0]])
		draw_polyline(outline, Color(color.lightened(0.22), 0.24), 2.0, true)
		return
	draw_circle(Vector2.ZERO, effect_radius, Color(color, 0.035))
	draw_arc(Vector2.ZERO, effect_radius, 0.0, TAU, 192, Color(color.lightened(0.22), 0.24), 2.0, true)
