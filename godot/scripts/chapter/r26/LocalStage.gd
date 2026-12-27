extends RefCounted

## Coordinates are in the same 1280 × 720 frame as the interactions.
const ROOT := "res://assets/chapter/r26/"

static func image(c, name: String) -> Texture2D:
	return c.texture(name if name.begins_with("res://") else ROOT+name+".png")

static func shadow(c, sprite: Texture2D, dest: Rect2, foot: Vector2, shear := .36, depth := .13) -> void:
	if foot == Vector2.ZERO: foot = dest.get_center()+Vector2(0,dest.size.y*.5)
	c.draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(shear,depth), foot-c.position))
	c.draw_texture_rect(sprite,Rect2(dest.position-foot,dest.size),false,Color("22112f65"))
	c.draw_set_transform(-c.position)

static func person(c, id: String, who: String, source: String, box: Rect2, foot := Vector2.ZERO, mask := PackedVector2Array()) -> void:
	if c.in_dialogue(who): return
	var sprite := image(c,source)
	shadow(c,sprite,box,foot)
	c.draw_texture_rect(sprite,box,false)
	if not id.is_empty():
		c.focus.actor(id,id,box,sprite,who,[mask] if not mask.is_empty() else [])
	if mask.is_empty(): return
	var uv := PackedVector2Array()
	for p in mask: uv.append(p/c.rect.size)
	c.draw_colored_polygon(mask,Color.WHITE,uv,c.base)

static func prop(c, id: String, source: String, dest: Rect2, elevation := 0.0) -> void:
	var sprite := image(c,source)
	if elevation > 0.0:
		c.draw_texture_rect(sprite,Rect2(dest.position+Vector2(-elevation,elevation),dest.size),false,Color("29132372"))
	c.draw_texture_rect(sprite,dest,false)
	if not id.is_empty(): c._box(id,dest.position.x,dest.position.y,dest.size.x,dest.size.y)
