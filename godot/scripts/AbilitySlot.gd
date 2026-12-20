class_name AbilitySlot
extends Control

const Surface := preload("res://scripts/ui/HudSurface.gd")
const Volley := preload("res://assets/ui/volley.png")

const FILL_RECT := Rect2(8.0, 8.0, 76.0, 76.0)
const CAPTION_RECT := Rect2(2.0, 88.0, 88.0, 18.0)
const CAPTION_FONT_SIZE := 11
const LENS_RECT := Rect2(17, 20, 64, 64)
# The two grooves and inner edge of the frame in volley.png, in texture coordinates.
const GLASS_CORNER := Vector2(0.102, 0.903)
const GLASS_RADII := [Vector2(0.350, 0.388), Vector2(0.575, 0.620), Vector2(0.766, 0.790)]
const NO_QUEUE := -1

var _prompt: Texture2D
var _item: Texture2D
var _item_symbol := ""
var _kind := ""
var _caption := ""
var _prompt_text := ""
var _lit_segments := NO_QUEUE
var _readiness := 0.0
var _enabled := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Surface.watch(self, queue_redraw)
	custom_minimum_size = Vector2(92.0, 108.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(prompt: Texture2D, item: Texture2D, kind: String, caption: String) -> void:
	_prompt = prompt
	_item = item
	_kind = kind
	_caption = caption
	queue_redraw()


func set_state(readiness: float, enabled: bool, placed: int = NO_QUEUE) -> void:
	var lit := clampi(placed, NO_QUEUE, GLASS_RADII.size())
	if _readiness == readiness and _enabled == enabled and _lit_segments == lit:
		return
	_readiness = clampf(readiness, 0.0, 1.0)
	_enabled = enabled
	_lit_segments = lit
	queue_redraw()


func set_item_texture(texture: Texture2D, fallback_symbol: String = "") -> void:
	if _item == texture and _item_symbol == fallback_symbol:
		return
	_item = texture
	_item_symbol = fallback_symbol
	queue_redraw()


func set_caption(caption: String) -> void:
	if _caption == caption:
		return
	_caption = caption
	queue_redraw()


func set_prompt_text(prompt_text: String) -> void:
	_prompt_text = prompt_text
	queue_redraw()


func set_prompt(prompt: Texture2D, fallback_text: String = "") -> void:
	_prompt = prompt
	_prompt_text = "" if prompt != null else fallback_text
	queue_redraw()


func _draw() -> void:
	var id := Surface.current(self)
	var ink := Surface.ink(id)
	var edge := Surface.PALE_EDGE if id == "coral" else Surface.DARK_EDGE
	if not _enabled:
		ink.a = 0.78
	# Only show the clockwise sweep while the tool is recharging.
	if _readiness > 0.001 and _readiness < 0.999:
		draw_colored_polygon(_clockwise_fill_polygon(_readiness), Color(_fill_color(), 0.32))
		draw_arc(FILL_RECT.get_center(), 38, -PI/2, -PI/2 + TAU*_readiness, 48, ink, 2.5, true)

	if _kind == "wave":
		_draw_volley()
	elif is_instance_valid(_item):
		var item_rect := _contain_texture_rect(_item, Rect2(15, 11, 62, 72))
		var shadow := Color("180f0ace")
		if id != "coral" and _kind == "crossbar":
			shadow = Color("fff0d6ad")
		draw_texture_rect(_item, Rect2(item_rect.position + Vector2(1, 2), item_rect.size), false, shadow)
		draw_texture_rect(_item, item_rect, false, Color(1.0, 1.0, 1.0, 1.0 if _enabled else 0.53))
	elif not _item_symbol.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(8, 60), _item_symbol, HORIZONTAL_ALIGNMENT_CENTER, 76, 26, ink)

	if not _prompt_text.is_empty():
		var lines := _prompt_lines()
		var wide := lines.size() > 1 or ThemeDB.fallback_font.get_string_size(_prompt_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > 32.0
		var width := 88.0 if wide else 34.0
		var height := lines.size() * 14.0 + 4.0 if wide else 30.0
		draw_rect(Rect2(2.0, 1.0, width, height), Color(0.025, 0.03, 0.04, 0.96), true)
		draw_rect(Rect2(2.0, 1.0, width, height), Color(0.82, 0.86, 0.92, 0.92), false, 1.0)
		for i in range(lines.size()):
			draw_string(ThemeDB.fallback_font, Vector2(3.0, 14.0 + i * 14.0 if wide else 21.0), lines[i], HORIZONTAL_ALIGNMENT_CENTER, width - 2.0, 11, Color.WHITE)
	elif is_instance_valid(_prompt):
		var prompt_rect := Rect2(0, 3, 25, 25)
		if id == "coral":
			# White keycaps and the hollow E need dark ink on the pale coral.
			for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
				draw_texture_rect(_prompt, Rect2(prompt_rect.position + offset, prompt_rect.size), false, Color("2c1b13da"))
		draw_texture_rect(_prompt, prompt_rect, false)
	_caption_text(CAPTION_RECT, 102, _caption, CAPTION_FONT_SIZE, ink, edge)


func _draw_volley() -> void:
	draw_texture_rect(Volley, Rect2(LENS_RECT.position + Vector2(1, 2), LENS_RECT.size), false, Color("170d1ab0"))
	# The boat uses this control as a signal, with no placed resonators.
	if _lit_segments == NO_QUEUE:
		draw_texture_rect(Volley, LENS_RECT, false, Color.WHITE if _enabled else Color("ccc0ced4"))
		return
	draw_texture_rect(Volley, LENS_RECT, false)
	# Cover the uneven painted joint under the metal lip when the glass is dark.
	_draw_glass(GLASS_RADII[-1] + Vector2(0.022, 0.022), Color("505e70"))
	if _lit_segments > 0:
		_draw_glass(GLASS_RADII[_lit_segments - 1], Color(1.16, 1.31, 1.27))


func _draw_glass(radius: Vector2, tint: Color) -> void:
	# Sample the same painted glass up to the selected groove. Keep the rim untouched.
	var uv := PackedVector2Array([GLASS_CORNER])
	for i in 25:
		uv.append(GLASS_CORNER + Vector2.from_angle(-PI * 0.5 * i / 24.0) * radius)
	var transform := Transform2D(0.0, LENS_RECT.size, 0.0, LENS_RECT.position)
	draw_colored_polygon(transform * uv, tint, uv, Volley)


func _caption_text(box: Rect2, y: float, value: String, px: int, ink: Color, edge: Color) -> void:
	var at := Vector2(box.position.x, y)
	draw_string_outline(ThemeDB.fallback_font, at, value, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, px, 2, edge)
	draw_string(ThemeDB.fallback_font, at, value, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, px, ink)


func _prompt_lines() -> Array[String]:
	return InputPromptCatalog.prompt_lines(_prompt_text, 84.0, 11)


func _clockwise_fill_polygon(progress: float) -> PackedVector2Array:
	var center := FILL_RECT.get_center()
	var points := PackedVector2Array([center, Vector2(center.x, FILL_RECT.position.y)])
	var end_angle := -PI * 0.5 + TAU * progress
	var corner_angles := [-PI * 0.25, PI * 0.25, PI * 0.75, PI * 1.25]
	for angle in corner_angles:
		if angle < end_angle - 0.0001:
			points.append(_ray_to_square(center, Vector2.from_angle(angle)))
	points.append(_ray_to_square(center, Vector2.from_angle(end_angle)))
	return points


func _ray_to_square(center: Vector2, direction: Vector2) -> Vector2:
	var half_size := FILL_RECT.size * 0.5
	var x_scale := INF if absf(direction.x) < 0.0001 else half_size.x / absf(direction.x)
	var y_scale := INF if absf(direction.y) < 0.0001 else half_size.y / absf(direction.y)
	return center + direction * minf(x_scale, y_scale)


func _fill_color() -> Color:
	if not _enabled:
		return Color(0.14, 0.15, 0.17, 0.72)
	if _kind == "wave":
		return Color(0.35, 0.10, 0.58, 0.86)
	if _kind == "resonator":
		return Color(0.25, 0.12, 0.43, 0.86)
	return Color(0.30, 0.32, 0.35, 0.92)


func _contain_texture_rect(texture: Texture2D, bounds: Rect2) -> Rect2:
	var texture_size := texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return bounds
	var scale_factor := minf(bounds.size.x / texture_size.x, bounds.size.y / texture_size.y)
	var draw_size := texture_size * scale_factor
	return Rect2(bounds.get_center() - draw_size * 0.5, draw_size)
