class_name ResonatorQueueStrip
extends Control

const SLOT_SIZE := Vector2(84.0, 38.0)
const SLOT_GAP := 8.0

var _entries: Array[Dictionary] = []
var _limit := 0
var _replacement_source_id := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(292.0, 42.0)


func set_queue(entries: Array[Dictionary], limit: int, replacement_source_id: int = -1) -> void:
	_entries = entries.duplicate(true)
	_limit = maxi(0, limit)
	_replacement_source_id = replacement_source_id
	visible = _limit > 0
	queue_redraw()


func _draw() -> void:
	for index in range(_limit):
		var rect := Rect2(Vector2(float(index) * (SLOT_SIZE.x + SLOT_GAP), 0.0), SLOT_SIZE)
		var occupied := index < _entries.size()
		var entry: Dictionary = _entries[index] if occupied else {}
		var source_id := int(entry.get("source_id", -1))
		var replacing := occupied and source_id == _replacement_source_id
		var color := Color(entry.get("color", Color(0.30, 0.32, 0.36)))
		draw_rect(rect, Color(0.025, 0.030, 0.040, 0.94), true)
		draw_rect(rect, Color(0.95, 0.62, 0.28, 0.98) if replacing else Color(color, 0.82) if occupied else Color(0.28, 0.30, 0.34, 0.78), false, 2.0)
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(7.0, 25.0), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, 16.0, 13, Color(0.72, 0.75, 0.80))
		if occupied:
			draw_circle(rect.position + Vector2(37.0, 19.0), 10.0, Color(color, 0.92))
			draw_string(ThemeDB.fallback_font, rect.position + Vector2(28.0, 24.0), String(entry.get("symbol", "?")), HORIZONTAL_ALIGNMENT_CENTER, 18.0, 13, Color.WHITE)
			draw_string(ThemeDB.fallback_font, rect.position + Vector2(52.0, 25.0), "#%d" % source_id, HORIZONTAL_ALIGNMENT_LEFT, 28.0, 12, Color.WHITE)
