class_name AbilitySlot
extends Control

const FILL_RECT := Rect2(8.0, 8.0, 76.0, 76.0)
const CAPTION_RECT := Rect2(2.0, 88.0, 88.0, 18.0)
const CAPTION_FONT_SIZE := 11
const COUNTER_RECT := Rect2(38.0, 2.0, 42.0, 24.0)
const COUNTER_FONT_SIZE := 15
const COUNTER_CAPTION_RECT := Rect2(8.0, 66.0, 76.0, 16.0)
const COUNTER_CAPTION_FONT_SIZE := 10

var _prompt: Texture2D
var _item: Texture2D
var _item_symbol := ""
var _kind := ""
var _caption := ""
var _prompt_text := ""
var _counter := ""
var _counter_caption := ""
var _readiness := 0.0
var _enabled := false


func _ready() -> void:
	custom_minimum_size = Vector2(92.0, 108.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(prompt: Texture2D, item: Texture2D, kind: String, caption: String) -> void:
	_prompt = prompt
	_item = item
	_kind = kind
	_caption = caption
	queue_redraw()


func set_state(readiness: float, enabled: bool, counter: String = "") -> void:
	_readiness = clampf(readiness, 0.0, 1.0)
	_enabled = enabled
	_counter = counter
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


func set_counter_caption(caption: String) -> void:
	if _counter_caption == caption:
		return
	_counter_caption = caption
	queue_redraw()


func set_prompt_text(prompt_text: String) -> void:
	_prompt_text = prompt_text
	queue_redraw()


func set_prompt(prompt: Texture2D, fallback_text: String = "") -> void:
	_prompt = prompt
	_prompt_text = "" if prompt != null else fallback_text
	queue_redraw()


func _draw() -> void:
	draw_rect(FILL_RECT, Color(0.025, 0.030, 0.040, 0.94), true)
	if _readiness > 0.001:
		draw_colored_polygon(_clockwise_fill_polygon(_readiness), _fill_color())
	var border_color := Color(0.78, 0.82, 0.86, 0.95) if _enabled else Color(0.34, 0.36, 0.39, 0.9)
	draw_rect(FILL_RECT, border_color, false, 2.0)

	if _kind == "wave":
		_draw_wave_fragment()
	elif is_instance_valid(_item):
		var item_rect := _contain_texture_rect(_item, Rect2(22.0, 18.0, 56.0, 62.0))
		draw_texture_rect(_item, item_rect, false, Color(1.0, 1.0, 1.0, 0.95 if _enabled else 0.34))
	elif not _item_symbol.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(8, 60), _item_symbol, HORIZONTAL_ALIGNMENT_CENTER, 76, 26, Color(1, 1, 1, 0.95 if _enabled else 0.34))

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
		draw_texture_rect(_prompt, Rect2(2.0, 1.0, 30.0, 30.0), false)
	if not _counter.is_empty():
		var counter_y := 21.0
		if not _prompt_text.is_empty() and (not _prompt_lines().is_empty()) and ThemeDB.fallback_font.get_string_size(_prompt_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > 32.0:
			counter_y = _prompt_lines().size() * 14.0 + 22.0
			draw_rect(Rect2(COUNTER_RECT.position.x, counter_y - 17.0, COUNTER_RECT.size.x, 21.0), Color(0.025, 0.03, 0.04, 0.96), true)
		draw_string(
			ThemeDB.fallback_font,
			Vector2(COUNTER_RECT.position.x, counter_y),
			_counter,
			HORIZONTAL_ALIGNMENT_RIGHT,
			COUNTER_RECT.size.x,
			COUNTER_FONT_SIZE,
			Color.WHITE if _enabled else Color(0.55, 0.55, 0.58)
		)
		if not _counter_caption.is_empty():
			draw_string(
				ThemeDB.fallback_font,
				Vector2(COUNTER_CAPTION_RECT.position.x, 80.0),
				_counter_caption,
				HORIZONTAL_ALIGNMENT_CENTER,
				COUNTER_CAPTION_RECT.size.x,
				COUNTER_CAPTION_FONT_SIZE,
				Color(0.90, 0.92, 0.94) if _enabled else Color(0.55, 0.55, 0.58)
			)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(CAPTION_RECT.position.x, 103.0),
		_caption,
		HORIZONTAL_ALIGNMENT_CENTER,
		CAPTION_RECT.size.x,
		CAPTION_FONT_SIZE,
		Color(0.90, 0.92, 0.94) if _enabled else Color(0.45, 0.46, 0.49)
	)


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


func _draw_wave_fragment() -> void:
	var color := Color(0.77, 0.30, 1.0, 0.96) if _enabled else Color(0.38, 0.30, 0.42, 0.7)
	draw_arc(Vector2(49.0, 51.0), 24.0, -2.35, 0.45, 26, color, 7.0, true)
	draw_arc(Vector2(49.0, 51.0), 15.0, -2.35, 0.45, 20, color.lightened(0.18), 3.0, true)
