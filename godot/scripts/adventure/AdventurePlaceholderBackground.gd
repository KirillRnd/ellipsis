class_name AdventurePlaceholderBackground
extends Node2D

const DESIGN_SIZE := Vector2(1280.0, 720.0)

var title := "ADVENTURE PLACEHOLDER"
var horizon_y := 390.0


func configure(next_title: String, next_horizon_y: float = 390.0) -> void:
	title = next_title
	horizon_y = next_horizon_y
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, DESIGN_SIZE), Color("cad3d7"), true)
	draw_rect(Rect2(Vector2(0.0, horizon_y), Vector2(DESIGN_SIZE.x, DESIGN_SIZE.y - horizon_y)), Color("8f938d"), true)
	draw_line(Vector2(0.0, horizon_y), Vector2(DESIGN_SIZE.x, horizon_y), Color("30383d"), 4.0, true)
	draw_string(ThemeDB.fallback_font, Vector2(300.0, 116.0), title, HORIZONTAL_ALIGNMENT_CENTER, 680.0, 26, Color("20272b"))
	draw_string(ThemeDB.fallback_font, Vector2(34.0, horizon_y - 14.0), "ГОРИЗОНТ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color("4b555a"))
	draw_rect(Rect2(Vector2.ZERO, DESIGN_SIZE), Color("20272b"), false, 4.0)
