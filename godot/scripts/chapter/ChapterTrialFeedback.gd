extends RefCounted

## Presentation only. The shared prologue response moves the painting of a
## target, never its position in the simulation. A held collision fires once.
var _remaining := {}
var _contacts := {}


func strike(key: Variant, duration := CombatTargetFeedback.HIT_DURATION) -> void:
	_remaining[key] = duration


func touch(key: Variant, touching: bool) -> bool:
	if not touching:
		_contacts.erase(key)
		return false
	if _contacts.has(key):
		return false
	_contacts[key] = true
	strike(key)
	return true


## Physics and drawing may have different frame rates. Staying flush with
## a stop, including a frame with no physics tick, is still one collision.
func against_stop(key: Variant, x: float, limit: float, closed := true) -> bool:
	var held := _contacts.has(key) and x >= limit - 3.0
	return touch(key, closed and (held or x > limit))


func advance(delta: float) -> void:
	if _remaining.is_empty():
		return
	for key in _remaining.keys():
		_remaining[key] -= delta
		if _remaining[key] <= 0.0:
			_remaining.erase(key)


func left(key: Variant) -> float:
	return _remaining.get(key, 0.0)


func kick(key: Variant) -> Vector2:
	return CombatTargetFeedback.offset(minf(left(key), CombatTargetFeedback.HIT_DURATION))


func tint(key: Variant) -> Color:
	return CombatTargetFeedback.tint(left(key), false, 0.0)


## Preserve the final contact while the adventure view takes over. The
## new room owns the input immediately. Only fading paint continues ticking.
class FieldWindow extends Control:
	const DURATION := 0.36
	var stage := ""
	var elapsed := 0.0
	var board

	func _ready() -> void:
		set_process(false)
		var area := SceneUiContract.STAGE_RECT
		position = area.position
		size = area.size
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func fade(host, last_board) -> void:
		board = last_board
		stage = board.room
		get_child(0).process_mode = Node.PROCESS_MODE_DISABLED
		reparent(host, false)
		host.move_child(self, host.art_space.get_index() + 1)
		set_process(true)
		_check_stage.call_deferred()

	func _check_stage() -> bool:
		var host = get_parent()
		if host.active_id == stage and not is_instance_valid(host.trial) and elapsed < DURATION:
			return true
		hide()
		queue_free()
		return false

	func _process(delta: float) -> void:
		elapsed += delta
		if not _check_stage():
			return
		board.fade_effects(delta)
		board.queue_redraw()
		modulate.a = 1.0 - smoothstep(0.0, DURATION, elapsed)
