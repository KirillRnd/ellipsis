extends AdventureItem

func interaction_radius() -> float:
	# Match the visible disk, rather than the corners of its interaction quad.
	return minf(current_rect().size.x,current_rect().size.y) * 0.44

func apply_wave(wave: Dictionary) -> Dictionary:
	if state in [&"activated",&"broken"]: return {}
	return super.apply_wave(wave)

func apply_prying_tool() -> Dictionary:
	if state in [&"activated",&"broken"]: return {}
	return super.apply_prying_tool()

func _draw_ground_shadow(size: Vector2) -> void:
	var points := PackedVector2Array()
	for index in range(32):
		var angle := TAU*float(index)/32.0
		points.append(Vector2(size.x*0.5,size.y*0.98)+Vector2(cos(angle)*size.x*0.25,sin(angle)*5.0))
	draw_colored_polygon(points,Color(0.03,0.025,0.035,0.40))

func _draw_health_bar(size: Vector2) -> void:
	var solved := state in [&"activated",&"broken"]
	var background := Rect2(Vector2((size.x-72.0)*0.5,-13),Vector2(72,6))
	draw_rect(background,Color(0.02,0.015,0.025,0.85))
	if not solved: draw_rect(background,Color(0.26,0.78,1.0,0.90))
	draw_rect(background,Color(0.82,0.92,1.0,0.7),false,1.0)
	if solved:
		var color := Color(0.25,0.9,1.0) if state == &"activated" else Color(1.0,0.79,0.35)
		var mark := Vector2(size.x*0.5,size.y*0.5)
		draw_line(mark+Vector2(-8,0),mark+Vector2(-2,6),color,3.0,true)
		draw_line(mark+Vector2(-2,6),mark+Vector2(10,-8),color,3.0,true)
