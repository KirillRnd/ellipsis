class_name ResonatorQueueStrip
extends Control

var next_caption := "СЛЕД."

const Surface := preload("res://scripts/ui/HudSurface.gd")

const TRIANGLE_SIDE := 92.0
const TRIANGLE_HEIGHT := 79.674337
const TRIANGLE_POINTS: Array[Vector2] = [
	Vector2(74.0, 28.0),
	Vector2(120.0, 28.0 + TRIANGLE_HEIGHT),
	Vector2(28.0, 28.0 + TRIANGLE_HEIGHT),
]
const MINIATURE_KEYPOINT_SPAN := 54.0

var _cycle_entries: Array[Dictionary] = []
var _queue_entries: Array[Dictionary] = []
var _active_index := 0
var _replacement_source_id := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Surface.watch(self, queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SceneUiContract.ACTION_QUEUE_RECT.size
	size = custom_minimum_size


func set_cycle(
	cycle_entries: Array[Dictionary],
	active_index: int,
	queue_entries: Array[Dictionary],
	replacement_source_id: int = -1,
) -> void:
	# Entries are render snapshots and never mutated by the strip. Shallow
	# copies retain ownership without cloning texture-bearing dictionaries.
	_cycle_entries = cycle_entries.duplicate(false)
	_queue_entries = queue_entries.duplicate(false)
	_active_index = posmod(active_index, maxi(1, _cycle_entries.size()))
	_replacement_source_id = replacement_source_id
	visible = not _cycle_entries.is_empty()
	queue_redraw()


func set_queue(entries: Array[Dictionary], limit: int, replacement_source_id: int = -1) -> void:
	var fallback: Array[Dictionary] = entries.duplicate(false)
	while fallback.size() < limit:
		fallback.append({})
	set_cycle(fallback, 0, entries, replacement_source_id)


func _draw() -> void:
	if _cycle_entries.is_empty():
		return
	_draw_blueprint_edges()
	for display_index in range(3):
		var point: Vector2 = TRIANGLE_POINTS[display_index]
		var entry: Dictionary = _display_entry(display_index)
		_draw_vertex(point, entry, display_index == 0)


func _draw_blueprint_edges() -> void:
	for index in range(3):
		var first: Vector2 = TRIANGLE_POINTS[index]
		var second: Vector2 = TRIANGLE_POINTS[(index + 1) % 3]
		var first_entry: Dictionary = _display_entry(index)
		var second_entry: Dictionary = _display_entry((index + 1) % 3)
		var first_color := Color(first_entry.get("color", Color(0.34, 0.36, 0.40)))
		var second_color := Color(second_entry.get("color", Color(0.34, 0.36, 0.40)))
		var middle: Vector2 = first.lerp(second, 0.5)
		_draw_static_wave(first, middle, first_color)
		_draw_static_wave(middle, second, second_color)


func _draw_static_wave(first: Vector2, second: Vector2, color: Color) -> void:
	for layer in ResonanceVisualStyle.wave_layers(Color(color, 0.82), 0.75):
		draw_line(first, second, layer["color"], layer["width"], true)


func _draw_vertex(point: Vector2, entry: Dictionary, is_next: bool) -> void:
	var instance_id := StringName(entry.get("resonator_instance_id", &""))
	var occupied := not entry.is_empty() and not instance_id.is_empty()
	var color := Color(entry.get("color", Color(0.34, 0.36, 0.40)))
	var source_id := _queue_source_id(instance_id) if occupied else -1
	var is_placed := source_id != -1
	var is_oldest := is_placed and source_id == _replacement_source_id
	var fill := Color(0.025, 0.030, 0.040, 0.94)
	if is_placed:
		fill = Color(color, 0.22)
	draw_circle(point, 26.0, fill)
	var outline := Color(0.96, 0.65, 0.25, 1.0) if is_oldest else Color(0.95, 0.90, 0.68, 1.0) if is_next else Color(color, 0.92) if occupied else Color(0.35, 0.37, 0.42, 0.84)
	draw_arc(point, 26.0, 0.0, TAU, 40, outline, 3.0 if is_next or is_oldest else 2.0, true)
	if not occupied:
		return
	var texture: Texture2D = entry.get("texture")
	if texture != null:
		var icon := ResonatorVisualCatalog.rect_for_keypoint_span(texture, point, MINIATURE_KEYPOINT_SPAN)
		if texture == ResonatorVisualCatalog.VIOLET_PLATFORM_TEXTURE:
			# In the queue only, keep the full torn plank clear of the Blueprint caption.
			icon = Rect2(point - Vector2(29,29),Vector2(58,58))
		draw_texture_rect(texture, icon, false, Color.WHITE)
	else:
		draw_string(ThemeDB.fallback_font, point + Vector2(-8.0, 6.0), String(entry.get("symbol", "?")), HORIZONTAL_ALIGNMENT_CENTER, 16.0, 16, Color.WHITE)
	if is_next:
		var id := Surface.current(self)
		var caption := "NEXT" if TranslationServer.get_locale().begins_with("en") else next_caption
		var at := point + Vector2(-23.0, -32.0)
		draw_string_outline(ThemeDB.fallback_font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, 46, 11, 2, Surface.PALE_EDGE if id == "coral" else Surface.DARK_EDGE)
		draw_string(ThemeDB.fallback_font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, 46, 11, Surface.ink(id))


func _display_entry(display_index: int) -> Dictionary:
	if display_index >= _cycle_entries.size():
		return {}
	var entry_index := (_active_index + display_index) % _cycle_entries.size()
	return _cycle_entries[entry_index]


func _queue_source_id(instance_id: StringName) -> int:
	for entry in _queue_entries:
		if StringName(entry.get("resonator_instance_id", &"")) == instance_id:
			return int(entry.get("source_id", -1))
	return -1
