extends RefCounted
## Mechanical details on the Violet disc. The mechanism owns the position
## used to draw its moving part, to pick it and to place its outline.
const PROPS := "res://chapter/props/"
const RAIL := Vector2(52, 5)
const LIFT := Vector2(9, -36)
var c
var load_pos := 0.0
var cursor_pos := 0.0
var swing := 0.0
var pin_pos := 0.0
var gate_pos := 0.0

func bind(canvas) -> void:
	c = canvas

func reset() -> void:
	var m = c.host.model
	load_pos = float(m.did("slide"))
	cursor_pos = float(m.did("scale_zero"))
	swing = 0
	pin_pos = float(m.did("fixed"))
	gate_pos = float(m.did("shutter"))

func react(id: String, verb: String) -> void:
	if id == "zoom-02.03" and verb in ["do","pry","use"]:
		swing = 1.0

func tick(delta: float) -> bool:
	var m = c.host.model
	var before := Vector4(load_pos,cursor_pos,pin_pos,gate_pos)
	var running := swing > 0
	if c.rm.id == "zoom-02":
		cursor_pos = move_toward(cursor_pos,float(m.did("scale_zero")),delta / .65)
		swing = maxf(0, swing - delta / 1.4)
	elif c.rm.id == "zoom-03":
		load_pos = move_toward(load_pos,float(m.did("slide")),delta / .6)
		gate_pos = move_toward(gate_pos,float(m.did("shutter")),delta / .45)
	elif c.rm.id == "zoom-01":
		pin_pos = move_toward(pin_pos,float(m.did("fixed")),delta / .33)
	return running or before != Vector4(load_pos,cursor_pos,pin_pos,gate_pos)

func offset(id: String) -> Vector2:
	match id:
		"zoom-01.03": return RAIL * smoothstep(0,1,c.slide)
		"zoom-03.01","zoom-03.02": return LIFT * smoothstep(0,1,load_pos)
	return Vector2.ZERO

func draw() -> void:
	match c.rm.id:
		"zoom-01": _stand()
		"zoom-02": _scales()
		"zoom-03": _hold()

func _patch(file: String, src: Rect2, crop: Rect2) -> void:
	# Generated clean cut starts at src on a 1500 x 1000 reference.
	var image: Texture2D = c.texture(PROPS + file + ".png")
	var factor: Vector2 = c.rect.size / Vector2(1500,1000)
	for pad in [6,4,2,0]:
		var part := crop.grow(pad)
		var dest := Rect2(c.rect.position + part.position*factor,part.size*factor)
		c.draw_texture_rect_region(image,dest,Rect2(part.position-src.position,part.size),Color(1,1,1,1-pad*.127))

func _stand() -> void:
	var m = c.host.model
	_patch("clear1",Rect2(624,224,352,280), Rect2(698,258,204,205))
	var center: Vector2 = Vector2(584,264) + offset("zoom-01.03") + c.kick("zoom-01.03")
	var part: Texture2D = c.texture(PROPS+"saddle.png")
	var dest := Rect2(center-Vector2(62,63),Vector2(124,126))
	c.draw_texture_rect(part, Rect2(dest.position+Vector2(4,6),dest.size),false,Color("200f0db3"))
	c.draw_texture_rect(part,dest,false,c.response_tint("zoom-01.03"))
	c.focus.offer("zoom-01.03",part,dest)
	var bore := center + Vector2(-12,27)
	if m.did("stand_pin"):
		c.icon(c.texture(PROPS+"zoom-01.01.png"),bore+Vector2(16,-9) + Vector2(-18,10)*(1-pin_pos),Vector2(68,45))
	elif m.did("fixed"):
		c.draw_line(bore-Vector2(16,-11),bore+Vector2(27,-14),Color("342222"),8,true)
		c.draw_line(bore-Vector2(16,-9),bore+Vector2(27,-16),Color("b78c5d"),4,true)
	if m.did("rule_marked"):
		for i in 12:
			var p := Vector2(442,360) + Vector2(19,1.9)*i
			c.draw_line(p,p+Vector2(-1,13 if i%3==0 else 7),Color("edc793"),2,true)

func weight_center() -> Vector2:
	var t := 1.0-swing
	var wobble := sin(t*TAU*2.35)*swing*swing
	var n := smoothstep(0,1,cursor_pos) + wobble*.32
	return Vector2(686,162).lerp(Vector2(548,135),n)

func _scales() -> void:
	var m = c.host.model
	# A movable bronze rider spans the scale and points down to a graduation.
	# Its runners and end stops are part of the unaltered plate.
	var p: Vector2 = weight_center()+c.kick("zoom-02.03")
	var bronze := Color("75452a")
	c.draw_set_transform(p-c.position,.192)
	var points := PackedVector2Array([Vector2(-22,-18),Vector2(17,-18),Vector2(23,-10),
		Vector2(23,23),Vector2(3,53),Vector2(-20,25)])
	var surface: Texture2D = c.texture(PROPS+"clear2.png")
	var coordinates := PackedVector2Array()
	for q in points: coordinates.append(Vector2(.67,.75) + q/Vector2(750,415))
	c.draw_polygon(points,PackedColorArray([Color("ffdbb0") * c.response_tint("zoom-02.03")]),coordinates,surface)
	c.focus.polygon("zoom-02.03",Transform2D(.192,p) * points,"zoom-02.03-rider")
	points.append(points[0])
	c.draw_polyline(points,Color("432618"),4,true)
	c.draw_line(Vector2(-18,-14),Vector2(15,-14),Color("fae2ad"),3,true)
	c.draw_line(Vector2(-16,17),Vector2(17,17),bronze,3,true)
	for j in 3:
		c.draw_circle(Vector2.ZERO,14-4*j,[Color("3c2214"),Color("e9be7e"),Color("664128")][j])
	c.draw_line(Vector2(3,23),Vector2(3,49),Color("452b24"),3,true)
	c.draw_set_transform(-c.position)
	if m.did("scale_zero"):
		var zero := Vector2(538,184)
		c.draw_line(zero,zero+Vector2(-7,33),Color("402015"),6,true)
		c.draw_line(zero,zero+Vector2(-7,33),Color("ffe2a1"),3,true)
	if m.did("weigh"):
		c.icon(c.texture(c.art.items["Гирька с ладьёй"]),Vector2(122,601),Vector2(93,92))
	if m.did("sorted_bale"):
		c.draw_line(Vector2(866,108),Vector2(935,63),Color("622554"),4,true)

func _hold() -> void:
	var m = c.host.model
	var move := offset("zoom-03.01")
	if load_pos > 0:
		_patch("clear3",Rect2(220,255,847,420),Rect2(247,300,805,222))
		# Lift the actual plank including its front edge, keeping the winch fixed.
		var poly := PackedVector2Array([Vector2(177,328),Vector2(380,219),Vector2(884,250),Vector2(826,269),
			Vector2(804,380),Vector2(776,416),Vector2(181,355)])
		var uv := PackedVector2Array()
		for q in poly: uv.append((q-c.rect.position)/c.rect.size)
		for j in poly.size(): poly[j] += move
		c.draw_polygon(poly,PackedColorArray([Color.WHITE]),uv,c.base)
	if m.did("sling_set"):
		c.icon(c.texture(PROPS+"zoom-03.02.png"),Vector2(201,395)+move*.5,Vector2(160,84),-.37)
	if m.did("hold"):
		if m.did("latch_pin"):
			c.icon(c.texture(PROPS+"zoom-03.03.png"),Vector2(930,294),Vector2(103,46),-.48)
		else:
			c.draw_line(Vector2(898,300),Vector2(942,332),Color("37221a"),13,true)
			c.draw_line(Vector2(898,297),Vector2(942,329),Color("c68f57"),5,true)
	if gate_pos > 0:
		var reveal := smoothstep(0,1,gate_pos)
		var gap := Rect2(471,199,314,26*reveal)
		c.draw_rect(gap,Color("21151b"))
		c.draw_line(gap.position,gap.position+Vector2(314,0),Color("bc9663"),4,true)
