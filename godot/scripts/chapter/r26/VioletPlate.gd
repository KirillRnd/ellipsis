extends RefCounted
## The same casting, recess and reward on the wall and in the close-up.
## Movement is in the plane of the plate. The fixed bezel crops the metal.
const DOOR := preload("res://assets/chapter/r26/workshop/door.png")
const ALCOVE := preload("res://assets/chapter/r26/workshop/alcove.png")
const MIRROR := preload("res://assets/chapter/r26/workshop/mirror.png")
const SIZE := Vector2(1280,720)
const SENSORS := [Vector2(461,326), Vector2(822,326)]
const MIRROR_POS := Vector2(640,461)
const WIDTH := 456.0
const GLASS := [Color("bb51ff"),Color("326aff")]
const FACE := [
	Vector2(238,546), Vector2(238,148), Vector2(243,129), Vector2(257,112),
	Vector2(279,103), Vector2(996,103), Vector2(1016,108), Vector2(1035,124),
	Vector2(1044,148), Vector2(1044,545), Vector2(1039,566), Vector2(1022,583),
	Vector2(1002,589), Vector2(280,589), Vector2(261,585), Vector2(245,571)]
const FRAME := [
	Vector2(180,547),Vector2(180,151),Vector2(186,116),Vector2(212,78),
	Vector2(259,56),Vector2(1023,56),Vector2(1068,73),Vector2(1096,109),
	Vector2(1104,152),Vector2(1104,550),Vector2(1099,586),Vector2(1072,624),
	Vector2(1036,642),Vector2(988,647),Vector2(269,647),Vector2(222,635),Vector2(190,599)]

var _flash := {}
var _lifted := -1.0

func reset() -> void:
	_flash.clear()
	_lifted = -1.0

func flash(host, id: String) -> void:
	if host.step("P2/K1"): return
	_flash[id] = host.canvas.clock
	host.canvas.queue_redraw()

func click(host, id: String) -> void:
	match id:
		"o024":
			if host.complete("P2/B1","Вот это да! Как раз под кружок на ребре Чертежа."):
				host.snd.cue("glass")
		"o022": host.tell("Фиолетовое стекло. В бронзе хорошо смотрится.")
		"o023": host.tell("Синее. А оправа точь-в-точь как у фиолетового.")

func hit(c, p: Vector2) -> String:
	var subject: Dictionary = c.focus.subject_at(p)
	return subject.get("id","")

func _plate_motion(left: float, right: float, lift: float) -> Transform2D:
	# Both guides are vertical. One latch gives only the same narrow
	# clearance along the whole bottom lip, whichever lens was hit.
	var clearance := 13.0 * maxf(left,right)
	return Transform2D(0.0,Vector2(0,-lerpf(clearance,492.0,lift)))

func _paint(c, path: PackedVector2Array, image: Texture2D, offset := Transform2D.IDENTITY) -> void:
	var uv := PackedVector2Array()
	for vertex in path: uv.append((offset*vertex)/SIZE)
	c.draw_colored_polygon(path,Color.WHITE,uv,image)

func _reward(c, interactive: bool) -> void:
	if c.host.step("P2/B1"): return
	var size := MIRROR.get_size() * (WIDTH / MIRROR.get_width())
	var dest := Rect2(MIRROR_POS-size*.5,size)
	for deep in [12,6,2]:
		c.draw_texture_rect(MIRROR,Rect2(dest.position+Vector2(deep*.42,deep),size),false,Color("270f2380"))
	if interactive:
		c.focus.icon("o024",MIRROR,MIRROR_POS,size)
	else:
		c.draw_texture_rect(MIRROR,dest,false)

func _slide(c, motion: Transform2D, opened := false) -> void:
	var mask := PackedVector2Array(FACE)
	_paint(c,mask,ALCOVE)
	# The shelf and the prize never move. Reveal them under the rising
	# shutter, then allow pickup once the mechanism has reached the stop.
	if opened: _reward(c, motion.origin.y < -488)
	if motion.origin.y < -488: return
	var moved := motion*mask
	for shape in Geometry2D.intersect_polygons(mask,moved):
		if shape.size()>=3: _paint(c,shape,DOOR,motion.affine_inverse())
	# Contact shadow and the thickness of the lower lip.
	var a := motion*Vector2(265,584)
	var b := motion*Vector2(1017,584)
	if minf(a.y,b.y)>112:
		c.draw_line(a,b,Color("190e0c"),8,true)
		c.draw_line(a-Vector2(0,4),b-Vector2(0,4),Color("935e30"),3,true)

func wall(c, strength: float) -> void:
	# Project the complete frame on the back wall. A taken insert disappears
	# here as well, even after a trip or a reload between the two views.
	c.draw_set_transform(Vector2(665,64)-c.position,0,Vector2(.269,.269))
	_paint(c,PackedVector2Array(FRAME),DOOR)
	if c.host.step("P2/K1"):
		_paint(c,PackedVector2Array(FACE),ALCOVE)
		_reward(c,false)
	elif strength>0:
		_slide(c,_plate_motion(strength,0,0))
		c.glass_light(c,_plate_motion(strength,0,0)*SENSORS[0],105,GLASS[0],strength)
	c.draw_set_transform(-c.position)

func draw(c) -> void:
	var opened: bool = c.host.step("P2/K1")
	var lift := 0.0
	if opened:
		if _lifted < 0: _lifted = float(c.clock) - (1.2 if _flash.is_empty() else 0.0)
		lift = smoothstep(.16,1.0,float(c.clock)-_lifted)
	var ages := Vector2(float(c.clock)-float(_flash.get("o022",-5.0)),float(c.clock)-float(_flash.get("o023",-5.0)))
	var motion := _plate_motion(sin(PI*clampf(ages.x/.98,0,1)),sin(PI*clampf(ages.y/.98,0,1)),lift)
	if minf(ages.x,ages.y)<1.4 or (opened and lift<1.0):
		if not c.get_tree().process_frame.is_connected(c.queue_redraw):
			c.get_tree().process_frame.connect(c.queue_redraw,CONNECT_ONE_SHOT)
	if motion != Transform2D.IDENTITY: _slide(c,motion,opened)
	for i in 2:
		var center: Vector2 = motion*SENSORS[i]
		var glow := (1.0-smoothstep(.22,1.3,ages[i]))*(1.0-smoothstep(.0,.25,lift))
		if glow>0: c.glass_light(c,center,103,GLASS[i],glow)
		if not opened:
			var ring := PackedVector2Array()
			for j in 48: ring.append(center+Vector2.from_angle(j*TAU/48.0)*143)
			c.focus.surface("o022" if i==0 else "o023",ring)
