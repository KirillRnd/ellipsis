class_name DeveloperResonator
extends Node2D

const NEUTRAL_COLOR := Color(0.58, 0.61, 0.66)

var color_index := 0
var sequence_id := 0
var resonator_instance: ResonatorInstance
var front_angle := 0.0
var pulse := 0.0
var effect_radius := 0.0
var neutral_visual := false
var show_orientation := false


func configure(new_color_index: int, new_sequence_id: int, new_front_angle: float) -> void:
	configure_instance(
		ResonatorInstance.new(StringName("dev-%d" % new_sequence_id), new_color_index),
		new_sequence_id,
		new_front_angle
	)


func configure_instance(instance: ResonatorInstance, new_sequence_id: int, new_front_angle: float) -> void:
	neutral_visual = false
	show_orientation = false
	resonator_instance = instance
	color_index = instance.color_index
	sequence_id = new_sequence_id
	front_angle = new_front_angle
	effect_radius = ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS
	queue_redraw()


func configure_neutral(new_front_angle: float = 0.0, oriented: bool = false) -> void:
	neutral_visual = true
	front_angle = new_front_angle
	effect_radius = ResonatorGameplayRules.PRY_CONTACT_RADIUS
	show_orientation = oriented
	queue_redraw()


func trigger() -> void:
	pulse = 1.0


func _process(delta: float) -> void:
	pulse = maxf(0.0, pulse - delta * 3.5)
	queue_redraw()


func _draw() -> void:
	var spec := {} if neutral_visual else ResonanceCatalog.color_spec(color_index)
	var color: Color = NEUTRAL_COLOR if neutral_visual else spec["color"]
	_draw_effect_reach(color)
	var radius := 19.0 + pulse * 5.0
	draw_circle(Vector2.ZERO, radius + 7.0, Color(color, 0.10))
	draw_circle(Vector2.ZERO, radius, Color(0.018, 0.022, 0.030, 0.98))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, color.lightened(0.25), 3.0, true)
	draw_circle(Vector2.ZERO, 7.0, color)
	if not neutral_visual:
		draw_string(ThemeDB.fallback_font, Vector2(-12.0, 6.0), spec["symbol"], HORIZONTAL_ALIGNMENT_CENTER, 24.0, 17, Color.WHITE)
	if show_orientation or (not neutral_visual and spec["geometry"] == "line"):
		var tangent := Vector2.from_angle(front_angle + PI * 0.5)
		draw_line(-tangent * 28.0, tangent * 28.0, Color(color, 0.72), 2.0, true)


func _draw_effect_reach(color: Color) -> void:
	if effect_radius <= 0.0:
		return
	if neutral_visual:
		draw_circle(Vector2.ZERO, effect_radius, Color(0.55, 0.56, 0.58, 0.055))
		draw_arc(Vector2.ZERO, effect_radius, 0.0, TAU, 64, Color(0.66, 0.67, 0.69, 0.46), 2.0, true)
		return
	if ResonanceCatalog.color_spec(color_index)["geometry"] == "line":
		var triangle := ResonatorGameplayRules.directional_effect_triangle(front_angle)
		draw_colored_polygon(triangle, Color(color, 0.035))
		var outline := PackedVector2Array([triangle[0], triangle[1], triangle[2], triangle[0]])
		draw_polyline(outline, Color(color.lightened(0.22), 0.24), 2.0, true)
		return
	draw_circle(Vector2.ZERO, effect_radius, Color(color, 0.035))
	draw_arc(Vector2.ZERO, effect_radius, 0.0, TAU, 192, Color(color.lightened(0.22), 0.24), 2.0, true)
