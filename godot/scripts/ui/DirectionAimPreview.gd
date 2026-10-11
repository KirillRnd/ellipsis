extends Node2D

var origin := Vector2.ZERO
var tip := Vector2.ZERO

func update_aim(active: bool, start: Vector2, pointer: Vector2, minimum: float) -> void:
	var aim := pointer - start
	visible = active and aim.length() >= minimum
	origin = start
	tip = start + aim.normalized() * 72.0
	queue_redraw()

func _draw() -> void:
	draw_line(origin, tip, Color(0.08, 0.055, 0.02, 0.95), 7.0, true)
	draw_line(origin, tip, Color("fff071"), 3.0, true)
