class_name ResonatorGameplayRules
extends RefCounted

const GAMEPLAY_RESONATOR_LIMIT := 3
const LABORATORY_RESONATOR_LIMIT := 5
const METRONOME_PERIOD := 0.5875
const WAVE_STEP_DISTANCE := 69.325
const T := METRONOME_PERIOD
const D := WAVE_STEP_DISTANCE
const RESONATOR_EFFECT_RADIUS_STEPS := 3.25
const RESONATOR_EFFECT_RADIUS := RESONATOR_EFFECT_RADIUS_STEPS * WAVE_STEP_DISTANCE
const RESONATOR_WAVE_LIFETIME := RESONATOR_EFFECT_RADIUS_STEPS * METRONOME_PERIOD
const SPIRAL_LONG_MAX_TURNS := RESONATOR_EFFECT_RADIUS_STEPS
const SPIRAL_SHORT_VISIBLE_TURNS := 1.5
const SPIRAL_HEAD_STOP_AGE := RESONATOR_EFFECT_RADIUS_STEPS * METRONOME_PERIOD
const SPIRAL_DRAIN_TIME := SPIRAL_SHORT_VISIBLE_TURNS * METRONOME_PERIOD
const SPIRAL_SHORT_LIFETIME := SPIRAL_HEAD_STOP_AGE + SPIRAL_DRAIN_TIME
const DIRECTIONAL_EFFECT_DEPTH_STEPS := 7.25
const DIRECTIONAL_EFFECT_DEPTH := DIRECTIONAL_EFFECT_DEPTH_STEPS * WAVE_STEP_DISTANCE
const DIRECTIONAL_WAVE_LIFETIME := DIRECTIONAL_EFFECT_DEPTH_STEPS * METRONOME_PERIOD
const INV_SQRT_3 := 0.5773502691896258
const PRY_CONTACT_RADIUS_STEPS := 0.65
const SNAP_STEP := 16.0
const PLACEMENT_MARGIN := 32.0
const LINE_AIM_MIN_DISTANCE := 12.0
const PLACE_HOLD_THRESHOLD := 0.16
const PRY_HOLD_THRESHOLD := 0.16
const RESONATOR_PLACE_COOLDOWN := 0.55
const RESONATOR_VOLLEY_INTERVAL := METRONOME_PERIOD
const AUTOMATIC_RESONATOR_VOLLEY_BEATS := RESONATOR_VOLLEY_INTERVAL / METRONOME_PERIOD
const PRY_SHORT_LIFETIME := 0.72
const PRY_LONG_LIFETIME := 2.70
const PRY_CONTACT_RADIUS := PRY_CONTACT_RADIUS_STEPS * WAVE_STEP_DISTANCE


static func snap_position(point: Vector2, arena: Rect2, margin: float = PLACEMENT_MARGIN) -> Vector2:
	var local := point - arena.position
	var snapped := arena.position + Vector2(
		roundf(local.x / SNAP_STEP) * SNAP_STEP,
		roundf(local.y / SNAP_STEP) * SNAP_STEP
	)
	var usable := arena.grow(-margin)
	return snapped.clamp(usable.position, usable.end - Vector2(0.001, 0.001))


static func replacement_required(queue_size: int, limit: int) -> bool:
	return limit > 0 and queue_size >= limit


static func directional_effect_triangle(angle: float) -> PackedVector2Array:
	var normal := Vector2.from_angle(angle)
	var tangent := Vector2(-normal.y, normal.x)
	var base_center := normal * DIRECTIONAL_EFFECT_DEPTH
	var half_base := DIRECTIONAL_EFFECT_DEPTH * INV_SQRT_3
	return PackedVector2Array([
		Vector2.ZERO,
		base_center + tangent * half_base,
		base_center - tangent * half_base,
	])


static func directional_front_half_width(distance: float) -> float:
	return clampf(distance, 0.0, DIRECTIONAL_EFFECT_DEPTH) * INV_SQRT_3


static func point_in_wave_effect_zone(point: Vector2, wave: Dictionary) -> bool:
	var origin := Vector2(wave["origin"])
	if String(wave["geometry"]) != "line":
		return point.distance_squared_to(origin) <= RESONATOR_EFFECT_RADIUS * RESONATOR_EFFECT_RADIUS + 0.01
	var normal := Vector2.from_angle(float(wave["angle"]))
	var tangent := Vector2(-normal.y, normal.x)
	var offset := point - origin
	var along := offset.dot(normal)
	return (
		along >= -0.01
		and along <= DIRECTIONAL_EFFECT_DEPTH + 0.01
		and absf(offset.dot(tangent)) <= directional_front_half_width(along) + 0.01
	)


static func point_in_resonance_domain(point: Vector2, first: Dictionary, second: Dictionary, arena: Rect2) -> bool:
	return (
		arena.grow(-0.001).has_point(point)
		and point_in_wave_effect_zone(point, first)
		and point_in_wave_effect_zone(point, second)
	)


static func point_suppressed_by_prying_tools(point: Vector2, prying_tools: Array) -> bool:
	for tool_value in prying_tools:
		var tool: Dictionary = tool_value
		if point.distance_squared_to(Vector2(tool["contact"])) <= PRY_CONTACT_RADIUS * PRY_CONTACT_RADIUS:
			return true
	return false


static func placement_request(
	color_index: int,
	pointer_position: Vector2,
	front_angle: float,
	arena: Rect2,
	use_snap: bool,
) -> Dictionary:
	var position := snap_position(pointer_position, arena) if use_snap else pointer_position
	return {
		"color_index": color_index,
		"pointer_position": pointer_position,
		"position": position,
		"front_angle": front_angle,
		"snapped": use_snap,
	}
