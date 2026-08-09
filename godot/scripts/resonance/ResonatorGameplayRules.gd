class_name ResonatorGameplayRules
extends RefCounted

const GAMEPLAY_RESONATOR_LIMIT := 3
const LABORATORY_RESONATOR_LIMIT := 5
const SNAP_STEP := 16.0
const PLACEMENT_MARGIN := 32.0
const LINE_AIM_MIN_DISTANCE := 12.0
const PLACE_HOLD_THRESHOLD := 0.16
const PRY_HOLD_THRESHOLD := 0.16
const RESONATOR_PLACE_COOLDOWN := 0.55
const RESONATOR_VOLLEY_INTERVAL := 2.35 * 0.25
const PRY_SHORT_LIFETIME := 0.72
const PRY_LONG_LIFETIME := 2.70
const PRY_SHORT_MAX_FRONTS := 1
const PRY_LONG_MAX_FRONTS := 3
const PRY_CONTACT_RADIUS := 45.0
const PRY_MIN_GAP_WIDTH := 112.0
const PRY_MAX_GAP_WIDTH := 176.0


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
