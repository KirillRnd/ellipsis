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
	var dark := Color(0.08, 0.055, 0.02, 0.95)
	var yellow := Color("fff071")
	var direction := (tip - origin).normalized()
	var side := direction.orthogonal()
	var arrow := PackedVector2Array([tip - direction * 14.0 + side * 8.0, tip, tip - direction * 14.0 - side * 8.0])
	draw_line(origin, tip, dark, 7.0, true)
	draw_polyline(arrow, dark, 7.0, true)
	draw_line(origin, tip, yellow, 3.0, true)
	draw_polyline(arrow, yellow, 3.0, true)
	draw_circle(origin, 7.0, dark, true, -1.0, true)
	draw_circle(origin, 4.0, yellow, true, -1.0, true)
