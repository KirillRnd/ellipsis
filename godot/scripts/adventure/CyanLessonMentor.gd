extends AdventureItem

func _draw_ground_shadow(size: Vector2) -> void:
	var rect := _contained_texture_rect(definition.texture,size)
	var center := Vector2(rect.get_center().x,rect.end.y-3.0)
	var points := PackedVector2Array()
	for index in range(32):
		var angle := TAU*float(index)/32.0
		points.append(center+Vector2(cos(angle)*rect.size.x*0.27,sin(angle)*4.0))
	draw_colored_polygon(points,Color(0.03,0.025,0.035,0.35))
