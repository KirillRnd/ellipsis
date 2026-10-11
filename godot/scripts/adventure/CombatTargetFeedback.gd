class_name CombatTargetFeedback
extends RefCounted

const HIT_DURATION := 0.24
const DEFEAT_DURATION := 0.35

static func offset(hit_left: float) -> Vector2:
	return Vector2(sin((HIT_DURATION - hit_left) * TAU * 18.0) * 4.0 * (hit_left / HIT_DURATION), 0.0) if hit_left > 0.0 else Vector2.ZERO

static func tint(hit_left: float, defeated: bool, defeat_left: float) -> Color:
	# A finishing hit keeps its original warm tint before turning grey.
	if hit_left > 0.0:
		return Color(1.0, 0.55, 0.45, defeat_left / DEFEAT_DURATION if defeated else 1.0)
	if defeated:
		return Color(0.65, 0.55, 0.55, defeat_left / DEFEAT_DURATION)
	return Color.WHITE
