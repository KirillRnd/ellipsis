extends Control

var totals: Dictionary = {}
var arrival := false
var language := "ru"

func configure(progress: ProgressState, rendered_rect: Rect2, selected_language: String) -> void:
	position = rendered_rect.position
	size = rendered_rect.size
	language = selected_language
	totals = ChapterOneJournal.path_totals(progress)
	arrival = progress.story_flag(&"chapter1.rahn_crossing.completed")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw() -> void:
	if totals.is_empty():
		return
	var ink := Color(0.20, 0.16, 0.13)
	var font := ThemeDB.fallback_font
	var origin := size * Vector2(0.43, 0.34)
	var labels := ["Золотой", "Серый", "Иной"] if language == "ru" else ["Golden", "Gray", "Other"]
	for index in range(3):
		var key: StringName = [&"golden", &"gray", &"other"][index]
		draw_string(font, origin + Vector2(0, index * 28), "%s: %d" % [labels[index], totals.get(key, 0)], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)
	if arrival:
		var point := size * Vector2(0.651232, 0.784615)
		draw_circle(point, 7.0, ink)
		draw_arc(point, 12.0, 0, TAU, 40, Color(0.96, 0.84, 0.51), 2.0, true)
		draw_string(font, point + Vector2(20, 30), "Переправа пройдена" if language == "ru" else "Crossing passed", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ink)
