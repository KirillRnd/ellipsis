class_name PhaseCursor
extends CanvasLayer

enum InputMode {
	MOUSE,
	GAMEPAD,
	TOUCH,
}

const CURSOR_TEXTURE := preload("res://assets/ui/cursor_phase_compass.png")
const PRYING_TOOL_TEXTURE := preload("res://assets/items/steel_crossbar_topdown.png")
const MOUSE_SIZE := 54.0
const GAMEPAD_SIZE := 68.0
const TOUCH_SIZE := 78.0
const ITEM_SCALE := 0.84
const DOCUMENT_SIZE := MOUSE_SIZE
const DOCUMENT_OPACITY := 1.0
const PRYING_MOUSE_LENGTH := 132.0
const PRYING_GAMEPAD_LENGTH := 148.0
const PRYING_TOUCH_LENGTH := 164.0
const GAMEPAD_SPEED := 720.0
const TOUCH_MOUSE_GRACE := 0.18
const CURSOR_LAYER := 2000

# Coordinates in the painted compass, relative to the joint of its upper tine.
const SHOE := [Vector2(-56,-7), Vector2(56,-7), Vector2(56,22.67), Vector2(0,55), Vector2(-56,22.67)]
const BRONZE := Color(1.32, 1.09, .76)

# tools/build_cursor_transitions.cjs bakes the two approved folds from CURSOR_TEXTURE.
# Each set starts after the neutral pose. All cells share the same click anchor.
const TRANSITIONS := preload("res://assets/ui/cursor_transitions.png")
const FOLD_FRAMES := 32
const COLUMNS := 8
const CELL := Vector2(112, 112)
const ANCHOR := Vector2(56, 72)
const SOURCE_SCALE := 0.3125
const FOLD_TIME := 0.208
const LOCKED_SCALE := 1.08
const TAB_SCALE := 1.2

# A close-up ("Z") is an inspection, with no arbitrary direction of travel.
const BEARINGS := {
	&"T": 0.0, &"TR": PI * .25, &"R": PI * .5, &"BR": PI * .75,
	&"B": PI, &"back": PI, &"BL": -PI * .75, &"L": -PI * .5, &"TL": -PI * .25,
}

var _visual: TextureRect
var _item_sprite: TextureRect
var _needle: Node2D
var _iris: Node2D
var _opened := false
var _opening := 0.0
var _fold := 0.0
var _bearing := 0.0
var _focused := false
var _side := &""
var _pointer_position := Vector2.ZERO
var _input_mode := InputMode.MOUSE
var _touch_active := false
var _touch_mouse_grace_left := 0.0
var _prying_tool_active := false
var _document_cursor_active := false


func _ready() -> void:
	# The phase cursor must remain readable above modal windows and every HUD layer.
	layer = CURSOR_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("phase_cursor")

	# Separate siblings keep the item's colour, size and position independent
	# of the compass opening, turning into an arrow or highlighting a target.
	_item_sprite = TextureRect.new()
	_item_sprite.name = "HeldItem"
	_item_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_item_sprite)

	_visual = TextureRect.new()
	_visual.name = "Visual"
	_visual.texture = CURSOR_TEXTURE
	_visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_visual.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_visual)
	_needle = Node2D.new()
	_needle.name = "Bearing"
	_needle.draw.connect(_draw_needle)
	_visual.add_child(_needle)
	_iris = Node2D.new()
	_iris.name = "OpenCompass"
	_iris.draw.connect(_draw_iris)
	_visual.add_child(_iris)

	var viewport_size := get_viewport().get_visible_rect().size
	_pointer_position = get_viewport().get_mouse_position()
	if not Rect2(Vector2.ZERO, viewport_size).has_point(_pointer_position):
		_pointer_position = viewport_size * 0.5
	_apply_mode(InputMode.MOUSE)
	_update_visual_position()
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


func _exit_tree() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and is_inside_tree():
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch_active = event.pressed
		_touch_mouse_grace_left = TOUCH_MOUSE_GRACE
		_set_pointer_position(event.position)
		_apply_mode(InputMode.TOUCH)
	elif event is InputEventScreenDrag:
		_touch_active = true
		_touch_mouse_grace_left = TOUCH_MOUSE_GRACE
		_set_pointer_position(event.position)
		_apply_mode(InputMode.TOUCH)
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		if _touch_active or _touch_mouse_grace_left > 0.0:
			return
		_set_pointer_position(event.position)
		_apply_mode(InputMode.MOUSE)


func _process(delta: float) -> void:
	_touch_mouse_grace_left = maxf(0.0, _touch_mouse_grace_left - delta)
	var gamepad_direction := Input.get_vector(
		"cursor_left",
		"cursor_right",
		"cursor_up",
		"cursor_down"
	)
	if gamepad_direction.length_squared() > 0.01:
		_apply_mode(InputMode.GAMEPAD)
		_set_pointer_position(_pointer_position + gamepad_direction * GAMEPAD_SPEED * delta)
	if _is_document_open() != _document_cursor_active:
		_apply_mode(_input_mode)
	if _iris.visible and _opening < 1.0:
		_opening = minf(1.0, _opening + delta * 10.0)
		_iris.queue_redraw()
	if _needle.visible and _fold < 1.0:
		_fold = minf(1.0, _fold + delta / FOLD_TIME)
		_visual.rotation = _bearing * _turn(_fold)
		_needle.queue_redraw()


func get_world_position() -> Vector2:
	var inverse_canvas := get_viewport().get_canvas_transform().affine_inverse()
	return inverse_canvas * _pointer_position


func get_input_mode() -> InputMode:
	return _input_mode


func set_prying_tool_active(active: bool) -> void:
	if _prying_tool_active == active:
		return
	_prying_tool_active = active
	_apply_mode(_input_mode)


func is_prying_tool_active() -> bool:
	return _prying_tool_active


func set_held_item(texture: Texture2D) -> void:
	if _item_sprite.texture == texture: return
	_item_sprite.texture = texture
	_apply_mode(_input_mode)


static func route_bearing(route: Dictionary) -> float:
	# Clockwise from the top of the painting, as on the compass itself.
	if route.has("angle"): return deg_to_rad(float(route.angle))
	return BEARINGS.get(route.side, 0.0)


func set_field_focus(active := false, side := &"", opened := false, angle := INF) -> void:
	var direction := side if active and (side == &"arena" or BEARINGS.has(side)) else &""
	var bearing := angle if is_finite(angle) else float(BEARINGS.get(direction, 0.0))
	opened = active and direction.is_empty() and opened
	if _focused == active and _side == direction and _opened == opened and _bearing == bearing:
		return
	_focused = active
	if _side != direction or _bearing != bearing:
		_fold = 0.0
		_needle.queue_redraw()
	_side = direction
	_bearing = bearing
	_opened = opened
	_apply_mode(_input_mode)


func _draw_needle() -> void:
	# Rotation is already on the live cursor's parent, around the click.
	draw_transition(_needle, Vector2.ZERO, 0.0, _side == &"arena", 1.0, _fold)


func _draw_iris() -> void:
	_draw_open(_iris, Transform2D.IDENTITY, ease(_opening, .4), Color.WHITE)


static func _draw_open(canvas: CanvasItem, pose: Transform2D, t: float, ink: Color) -> void:
	# The three brass shoes slide apart. Each tine folds at its own rivet.
	# Sample the painted compass directly so the colour and wear stay intact.
	var ring := PackedVector2Array(SHOE)
	var tine := PackedVector2Array([Vector2(-27,-84), Vector2(27,-84), Vector2(27,-4), Vector2(-27,-4)])
	var uv := Transform2D(0.0, Vector2.ONE / CURSOR_TEXTURE.get_size(), 0.0, Vector2.ZERO)
	for i in 3:
		var axis := i * TAU / 3.0
		var radial := Vector2.UP.rotated(axis)
		var source := uv * Transform2D(axis, Vector2(128,154) + radial * 55)
		var pivot := Vector2(0,26*(1.0-t)) + radial * (55 + 21*t)
		var folded := Transform2D(axis+.79*t,pivot)*tine
		var shoe := Transform2D(axis,pivot)*ring
		# A dark lip keeps the gold readable on a polished brass instrument.
		for offset in [Vector2(-6,-2), Vector2(6,-2), Vector2(0,8)]:
			var shade := pose * Transform2D(0.0, offset)
			canvas.draw_colored_polygon(shade*folded, Color("1a1011ec"), source*tine, CURSOR_TEXTURE)
			canvas.draw_colored_polygon(shade*shoe, Color("1a1011ec"), source*ring, CURSOR_TEXTURE)
		canvas.draw_colored_polygon(pose*folded, ink, source*tine, CURSOR_TEXTURE)
		canvas.draw_colored_polygon(pose*shoe, ink, source*ring, CURSOR_TEXTURE)


static func _turn(progress: float) -> float:
	return smoothstep(0.0, 1.0, progress)


static func transition_cell(arena: bool, progress: float) -> Rect2:
	var frame := clampi(roundi(progress * FOLD_FRAMES), 1, FOLD_FRAMES) - 1
	if arena: frame += FOLD_FRAMES
	return Rect2(Vector2(frame % COLUMNS, floori(float(frame) / COLUMNS)) * CELL, CELL)


# Hover, Tab and both prologue lessons share the atlas, anchor, size and timing.
static func draw_transition(canvas: CanvasItem, at: Vector2, bearing: float, arena: bool,
		scale_by := 1.0, progress := 1.0) -> void:
	var turn := _turn(progress)
	var size := MOUSE_SIZE * scale_by * lerpf(1.0, LOCKED_SCALE, turn)
	if progress <= 0.0:
		canvas.draw_texture_rect(CURSOR_TEXTURE, Rect2(at - Vector2.ONE * size * 0.5, Vector2.ONE * size), false)
		return
	var unit := size / (CURSOR_TEXTURE.get_width() * SOURCE_SCALE)
	canvas.draw_set_transform(at, bearing * turn)
	canvas.draw_texture_rect_region(TRANSITIONS, Rect2(-ANCHOR * unit, CELL * unit), transition_cell(arena, progress))
	canvas.draw_set_transform(Vector2.ZERO)


static func draw_marker(canvas: CanvasItem, at: Vector2, bearing: float, arena: bool, scale_by: float) -> void:
	draw_transition(canvas, at, bearing, arena, scale_by * TAB_SCALE / LOCKED_SCALE)


static func draw_example(canvas: CanvasItem, at: Vector2, mode: StringName, progress: float) -> void:
	if mode == &"open":
		var size := Vector2.ONE * MOUSE_SIZE * 1.08 / CURSOR_TEXTURE.get_size()
		_draw_open(canvas, Transform2D(0.0, size, 0.0, at), ease(clampf(progress, 0.0, 1.0), .45), BRONZE)
	else:
		canvas.draw_texture_rect(CURSOR_TEXTURE, Rect2(at - Vector2.ONE * MOUSE_SIZE * .5, Vector2.ONE * MOUSE_SIZE), false)


func _set_pointer_position(value: Vector2) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	_pointer_position = value.clamp(Vector2.ZERO, viewport_size)
	_update_visual_position()


func _apply_mode(mode: InputMode) -> void:
	_input_mode = mode
	_document_cursor_active = _is_document_open()
	var display_size := MOUSE_SIZE
	var prying_length := PRYING_MOUSE_LENGTH
	match _input_mode:
		InputMode.GAMEPAD:
			display_size = GAMEPAD_SIZE
			prying_length = PRYING_GAMEPAD_LENGTH
		InputMode.TOUCH:
			display_size = TOUCH_SIZE
			prying_length = PRYING_TOUCH_LENGTH
	_item_sprite.visible = _item_sprite.texture != null and not _document_cursor_active
	if _item_sprite.visible:
		var item_size := _item_sprite.texture.get_size()
		_item_sprite.size = item_size * (display_size * ITEM_SCALE / maxf(item_size.x, item_size.y))
	var focus := _focused and not _document_cursor_active
	var pointing := focus and not _side.is_empty()
	var prying := _prying_tool_active and not _document_cursor_active and not pointing and not _item_sprite.visible
	if prying:
		var source_size := PRYING_TOOL_TEXTURE.get_size()
		_visual.texture = PRYING_TOOL_TEXTURE
		_visual.size = Vector2(prying_length, prying_length * source_size.y / source_size.x)
		_visual.rotation = deg_to_rad(45.0)
	else:
		_visual.texture = CURSOR_TEXTURE
		_visual.size = Vector2.ONE * (DOCUMENT_SIZE if _document_cursor_active else display_size)
		_visual.rotation = _bearing * _turn(_fold) if pointing else 0.0
	# Both route finishes already contain the painted metal. Tint only ordinary focus.
	_visual.modulate = BRONZE if focus and not pointing else Color.WHITE
	_visual.modulate.a = DOCUMENT_OPACITY if _document_cursor_active else 1.0
	# The broad working tip is at the left edge of the source, not its centre.
	_visual.pivot_offset = _visual.size * Vector2(0.012, 0.5) if prying else _visual.size * 0.5
	_visual.scale = Vector2.ONE * (1.08 if focus and not prying and not pointing else 1.0)
	if pointing and not _needle.visible:
		_needle.queue_redraw()
	_needle.visible = pointing
	_iris.visible = _opened and focus and not prying
	_visual.self_modulate = Color.TRANSPARENT if _iris.visible or pointing else Color.WHITE
	if _iris.visible:
		_iris.position = _visual.pivot_offset
		_iris.scale = _visual.size / CURSOR_TEXTURE.get_size()
	else:
		_opening = 0.0
	if pointing:
		_needle.position = _visual.pivot_offset
		_needle.scale = _visual.size / MOUSE_SIZE
	else:
		_fold = 0.0
	_update_visual_position()


func _update_visual_position() -> void:
	if not is_instance_valid(_visual):
		return
	_visual.position = _pointer_position - _visual.pivot_offset
	if _item_sprite.visible:
		# Keep the full ring clear even when it opens over a tiny socket.
		var bounds := get_viewport().get_visible_rect()
		var offset := _visual.size * Vector2(1.0 if _needle.visible else 0.67, 0.20)
		if _pointer_position.x + offset.x + _item_sprite.size.x > bounds.end.x:
			offset.x = -offset.x - _item_sprite.size.x
		_item_sprite.position = (_pointer_position + offset).clamp(bounds.position, bounds.end - _item_sprite.size)


func _is_document_open() -> bool:
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if is_instance_valid(settings) and (settings._document_open or settings._is_open):
		return true
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	return scene_ui != null and (bool(scene_ui._overlay_states.get(SceneUiContract.OverlayType.INTERLUDE, false)) or bool(scene_ui._overlay_states.get(SceneUiContract.OverlayType.TUTORIAL, false)))
