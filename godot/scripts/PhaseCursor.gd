class_name PhaseCursor
extends CanvasLayer

enum InputMode {
	MOUSE,
	GAMEPAD,
	TOUCH,
}

const CURSOR_TEXTURE := preload("res://assets/ui/cursor_phase_compass.png")
const SPIRE := preload("res://assets/ui/compass_spire.png")
const SPIRE_SCALE := 2.45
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

# One of the three existing compass prongs takes a brass point on a passage.
# A close-up ("Z") is an inspection, with no arbitrary direction of travel.
const BEARINGS := {
	&"T": 0.0, &"TR": PI * .25, &"R": PI * .5, &"BR": PI * .75,
	&"B": PI, &"back": PI, &"BL": -PI * .75, &"L": -PI * .5, &"TL": -PI * .25,
}

var _visual: TextureRect
var _hotspot: Panel
var _needle: Node2D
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
	_visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_visual)
	_needle = Node2D.new()
	_needle.name = "Bearing"
	_needle.draw.connect(_draw_needle)
	_visual.add_child(_needle)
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


func set_field_focus(active := false, side := &"") -> void:
	var bearing := side if active and BEARINGS.has(side) else &""
	if _focused == active and _side == bearing:
		return
	_focused = active
	_side = bearing
	_apply_mode(_input_mode)


func _draw_needle() -> void:
	# The socket seats over the rivet in the upper arm. The ring stays open.
	draw_bearing(_needle, Vector2(0,-23-8*(SPIRE_SCALE-1)), 0.0, SPIRE_SCALE)


static func draw_bearing(canvas: CanvasItem, at: Vector2, bearing := 0.0, scale_by := 1.0, shadow := false) -> void:
	# Pointer and the overview of exits use the same brass compass point.
	var ornament := Transform2D(bearing, Vector2.ONE * scale_by, 0.0, at)
	var corners := PackedVector2Array([Vector2(-7,-12),Vector2(7,-12),Vector2(7,12),Vector2(-7,12)])
	var uv := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	if shadow:
		# The needle must read against both dark hulls and sunlit paving.
		var shade := Transform2D(bearing, Vector2.ONE * scale_by * 1.13, 0.0, at + Vector2.DOWN * scale_by)
		canvas.draw_colored_polygon(shade * corners, Color("241324cd"), uv, SPIRE)
	canvas.draw_colored_polygon(ornament * corners, Color.WHITE, uv, SPIRE)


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
		_visual.rotation = BEARINGS[_side] if pointing else 0.0
	_visual.modulate = Color(1.32, 1.09, .76) if focus else Color.WHITE
	_visual.modulate.a = DOCUMENT_OPACITY if _document_cursor_active else 1.0
	_hotspot.visible = false
	# The broad working tip is at the left edge of the source, not its centre.
	_visual.pivot_offset = _visual.size * Vector2(0.012, 0.5) if prying else _visual.size * 0.5
	_visual.scale = Vector2.ONE * (1.08 if focus and not prying else 1.0)
	_needle.visible = pointing
	if pointing:
		_needle.position = _visual.pivot_offset
		_needle.scale = _visual.size / MOUSE_SIZE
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
