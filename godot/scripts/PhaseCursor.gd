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
const TINE := [Vector2(-27,-72), Vector2(27,-72), Vector2(27,-3), Vector2(11,-3),
	Vector2(11,14), Vector2(-11,14), Vector2(-11,-3), Vector2(-27,-3)]
const BRONZE := Color(1.32, 1.09, .76)
const LIP := Color("180f1be8")
const RELIEF := [Vector2(7,-3), Vector2(-7,-3), Vector2(0,8), Vector2.ZERO]

# A close-up ("Z") is an inspection, with no arbitrary direction of travel.
const BEARINGS := {
	&"T": 0.0, &"TR": PI * .25, &"R": PI * .5, &"BR": PI * .75,
	&"B": PI, &"back": PI, &"BL": -PI * .75, &"L": -PI * .5, &"TL": -PI * .25,
}

var _visual: TextureRect
var _hotspot: Panel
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
	# The compass's open center receives a precise, contrast-backed UI hotspot.
	# It is a separate control so the marker stays solid while the compass fades.
	_hotspot = Panel.new()
	_hotspot.name = "DocumentHotspot"
	_hotspot.size = Vector2(3,3)
	_hotspot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marker := StyleBoxFlat.new()
	marker.bg_color = Color(1.0,0.96,0.84)
	marker.border_color = Color(0.08,0.07,0.05)
	marker.set_border_width_all(1)
	marker.set_corner_radius_all(2)
	_hotspot.add_theme_stylebox_override("panel",marker)
	_hotspot.visible = false
	add_child(_hotspot)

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
		_fold = minf(1.0, _fold + delta * 10.0)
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


static func route_bearing(route: Dictionary) -> float:
	# Clockwise from the top of the painting, as on the compass itself.
	if route.has("angle"): return deg_to_rad(float(route.angle))
	return BEARINGS.get(route.side, 0.0)


func set_field_focus(active := false, side := &"", opened := false, angle := INF) -> void:
	var direction := side if active and BEARINGS.has(side) else &""
	var bearing := angle if is_finite(angle) else float(BEARINGS.get(direction, 0.0))
	opened = active and direction.is_empty() and opened
	if _focused == active and _side == direction and _opened == opened and _bearing == bearing:
		return
	_focused = active
	_side = direction
	_bearing = bearing
	_opened = opened
	_apply_mode(_input_mode)


func _draw_needle() -> void:
	# Both side arms swing past the open ring and lock onto the upper tine.
	# Only the ring moves into register. The actual click never moves.
	var t := ease(_fold, .45)
	var hinge := Transform2D(0.0, Vector2.DOWN * 26 * (1.0 - t))
	_draw_bearing(_needle, hinge, t, true)


func _draw_iris() -> void:
	# The three brass shoes slide apart. Each tine folds at its own rivet.
	# Sample the painted compass directly so the colour and wear stay intact.
	var t := ease(_opening, .4)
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
			var shade := Transform2D(0.0, offset)
			_iris.draw_colored_polygon(shade*folded, Color("1a1011ec"), source*tine, CURSOR_TEXTURE)
			_iris.draw_colored_polygon(shade*shoe, Color("1a1011ec"), source*ring, CURSOR_TEXTURE)
		_iris.draw_colored_polygon(folded, Color.WHITE, source*tine, CURSOR_TEXTURE)
		_iris.draw_colored_polygon(shoe, Color.WHITE, source*ring, CURSOR_TEXTURE)


static func draw_bearing(canvas: CanvasItem, at: Vector2, bearing: float, scale_by: float) -> void:
	# Tab repeats the locked head, centred at each exit without a second reticle.
	var size := Vector2.ONE * (MOUSE_SIZE * 1.2 * scale_by) / CURSOR_TEXTURE.get_size()
	_draw_bearing(canvas, Transform2D(bearing, size, 0.0, at), 1.0, false)


static func _draw_bearing(canvas: CanvasItem, pose: Transform2D, t: float, cursor: bool) -> void:
	# Shape and UVs come from the same painted pieces as the open compass.
	var uv := Transform2D(0.0, Vector2.ONE / CURSOR_TEXTURE.get_size(), 0.0, Vector2.ZERO)
	var tine := PackedVector2Array(TINE)
	var metal := uv * Transform2D(0.0, Vector2(128,99)) * tine
	var base := Vector2(0,-55 if cursor else 64)
	var hinge := base + Vector2.UP * 110 * t
	var stem := Transform2D(0.0, Vector2(1,1+.6*t), 0.0, base)
	var joint := Vector2.UP.rotated(TAU/3) * 55
	joint = joint.lerp(hinge + Vector2(14,3), t)
	joint.x += 145*t*(1-t) # Clear the ring while the arms swing upwards.
	var arm := Transform2D(lerpf(TAU/3, PI-.64, t), Vector2(1+.12*t,1+.73*t), 0.0, joint)
	var nose := tine.duplicate()
	nose[0].x = -7
	nose[1].x = 7
	var cap := Transform2D(0.0, Vector2(1.23,.84) * t, 0.0, hinge + Vector2.DOWN*8)
	for offset in RELIEF:
		var ink := LIP if offset != Vector2.ZERO else (Color.WHITE if cursor else BRONZE)
		var xform := pose * Transform2D(0.0, offset)
		if cursor:
			for i in 3:
				var angle := i * TAU / 3.0
				var shoe := Transform2D(angle, Vector2.UP.rotated(angle)*55) * PackedVector2Array(SHOE)
				var source := uv * Transform2D(0.0,Vector2(128,154)) * shoe
				canvas.draw_colored_polygon(xform * shoe, ink, source, CURSOR_TEXTURE)
		canvas.draw_colored_polygon(xform * stem * tine, ink, metal, CURSOR_TEXTURE)
		canvas.draw_colored_polygon(xform * arm * tine, ink, metal, CURSOR_TEXTURE)
		canvas.draw_colored_polygon(xform * Transform2D.FLIP_X * arm * tine, ink, metal, CURSOR_TEXTURE)
		if t > 0.0:
			canvas.draw_colored_polygon(xform * cap * nose, ink, metal, CURSOR_TEXTURE)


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
	var focus := _focused and not _document_cursor_active
	var pointing := focus and not _side.is_empty()
	var prying := _prying_tool_active and not _document_cursor_active and not pointing
	if prying:
		var source_size := PRYING_TOOL_TEXTURE.get_size()
		_visual.texture = PRYING_TOOL_TEXTURE
		_visual.size = Vector2(prying_length, prying_length * source_size.y / source_size.x)
		_visual.rotation = deg_to_rad(45.0)
	else:
		_visual.texture = CURSOR_TEXTURE
		_visual.size = Vector2.ONE * (DOCUMENT_SIZE if _document_cursor_active else display_size)
		_visual.rotation = _bearing if pointing else 0.0
	_visual.modulate = BRONZE if focus else Color.WHITE
	_visual.modulate.a = DOCUMENT_OPACITY if _document_cursor_active else 1.0
	_hotspot.visible = false
	# The broad working tip is at the left edge of the source, not its centre.
	_visual.pivot_offset = _visual.size * Vector2(0.012, 0.5) if prying else _visual.size * 0.5
	_visual.scale = Vector2.ONE * (1.08 if focus and not prying else 1.0)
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
		_needle.scale = _visual.size / CURSOR_TEXTURE.get_size()
	else:
		_fold = 0.0
	_update_visual_position()


func _update_visual_position() -> void:
	if not is_instance_valid(_visual):
		return
	_visual.position = _pointer_position - _visual.pivot_offset
	_hotspot.position = _pointer_position - _hotspot.size * 0.5

func _is_document_open() -> bool:
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if is_instance_valid(settings) and (settings._document_open or settings._is_open):
		return true
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	return scene_ui != null and (bool(scene_ui._overlay_states.get(SceneUiContract.OverlayType.INTERLUDE, false)) or bool(scene_ui._overlay_states.get(SceneUiContract.OverlayType.TUTORIAL, false)))
