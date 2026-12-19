extends RefCounted

## У причала взгляд сдвигает игрок. На воде дальше и ближе к створу
## везёт сама лодка. Дальний мыс медленнее пересекает поле зрения.
const VIEW := Vector2(1280,720)
const INITIAL := -198.0
const CENTER := 640.0
const THRESHOLD := 22.0
const ROCK := [
	Vector2(-124,0), Vector2(-110,-10), Vector2(-81,-15), Vector2(-74,-28),
	Vector2(-50,-37), Vector2(-43,-58), Vector2(-27,-65), Vector2(-19,-82),
	Vector2(6,-84), Vector2(13,-80), Vector2(20,-58), Vector2(39,-54),
	Vector2(44,-39), Vector2(58,-39), Vector2(70,-24), Vector2(83,-23),
	Vector2(90,-12), Vector2(110,-9), Vector2(135,0), Vector2(83,2),
	Vector2(43,7), Vector2(10,4), Vector2(-34,9), Vector2(-50,4),
]
const GRAIN := [
	Vector2(0,565),Vector2(35,552),Vector2(70,550),Vector2(93,555),
	Vector2(133,568),Vector2(186,592),Vector2(372,593),Vector2(592,596),
	Vector2(644,649),Vector2(696,596),Vector2(946,592),Vector2(1087,584),
	Vector2(1096,572),Vector2(1138,552),Vector2(1176,552),Vector2(1226,587),
	Vector2(1280,581),Vector2(1280,720),Vector2(0,720),
]

var _dragging := false
var _start := 0.0
var _shift := INITIAL
var _notch := Vector2.ZERO
var _near := Vector2.ZERO
var _far := Vector2.ZERO
var _shapes := []
var _settled := false


func reset() -> void:
	_dragging = false
	_settled = false
	_shapes.clear()


func hit(c, p: Vector2) -> String:
	if c.rm.id == "z16":
		return "o076" if p.distance_to(_notch) < 92.0 else ""
	if c.host.step("L2/S2"):
		return ""
	for path in _shapes:
		if Geometry2D.is_point_in_polygon(p,path):
			return "o077"
	for lamp in [_near, _far]:
		if p.distance_to(lamp) <= 31.0:
			return "o077"
	return ""


func click(host, id: String) -> void:
	if id == "o076":
		if host.step("L2/K1"):
			host.tell("С причала оба мыса видны. Как они сойдутся с воды?")
			return
		_dragging = true
		_start = host.pointer.x - _shift
	elif id == "o077" and not host.step("L2/S2"):
		if not host.step("L2/K1"):
			host.tell("Надо бы сперва присмотреться к зарубкам на пристани.")
		elif absf(_near.x - _far.x) <= THRESHOLD:
			host.complete("L2/S2", "Два огня на мгновение стали одним. Пора поворачивать.")
			host.snd.cue("glass")
		else:
			host.tell("Отсюда всё ещё видно оба мыса.")
			host.snd.cue("wood")
		host.canvas.queue_redraw()


func drag(host, p: Vector2, released: bool) -> void:
	if not _dragging:
		return
	_shift = clampf(p.x - _start, -253.0, 253.0)
	var aligned := absf(_shift) <= THRESHOLD
	if aligned and not _settled:
		host.snd.cue("pin")
	_settled = aligned
	host.canvas.queue_redraw()
	if not released:
		return
	_dragging = false
	host.world.remember("o076", {"shift":0.0 if aligned else _shift})
	if aligned:
		host.complete("L2/K1","Из зарубки в зарубку. С берега видно два мыса. А с лодки?")
	else:
		host.tell("Сдвинусь вдоль края настила, пока дальняя зарубка не окажется за ближней.")
		host.sync()


func draw(c) -> void:
	var afloat: bool = c.rm.id == "z17"
	var arrived: bool = c.host.step("L2/S2")
	if not _dragging:
		_shift = 0.0 if c.host.step("L2/K1") else float(c.host.world.recall("o076").get("shift",INITIAL))
	var aligned := absf(_shift) <= THRESHOLD
	var offset := 0.0 if aligned else _shift
	var tide := 0.0
	var bob := 0.0
	if afloat and not arrived:
		var t := float(c.clock)
		var drift := -cos(t*PI/4.0)
		tide = signf(drift) * pow(absf(drift),1.48)
		bob = 4.0*sin(t*PI*0.86)
	# Акварель не растягивается при проходе. Запас за рамкой нужен,
	# чтобы ближайший борт не открыл старую зарубку на исходной картине.
	var view := Rect2(-170 + offset*0.045 + 19*tide, -48 + bob, 1620, 911.25)
	c.draw_texture_rect(c.base,view,false)
	var far_x := CENTER + (tide*59.0 if afloat else 99.0 + offset*0.08)
	var near_x := CENTER + (tide*267.0 if afloat else -106.0 + offset*0.20)
	_shapes.clear()
	_far = _cape(c,Vector2(far_x,405+bob),0.70,true)
	_near = _cape(c,Vector2(near_x,438+bob),1.21,false)
	if afloat:
		_beam(c, CENTER, 596, 1.07, 1.05, Color.WHITE)
		if not arrived:
			for i in _shapes.size():
				c.focus.polygon("o077",_shapes[i],"o077.%d" % i)
		else:
			c._light(_near,Color("ffe994"),33,1.0)
		return
	_beam(c,CENTER + offset*0.32,484,1.19,1.22,Color("bfb2ac"))
	_beam(c,CENTER + offset,552,1.51,1.41,Color.WHITE)
	_notch = Vector2(CENTER + offset,594)
	var border := _notch + Vector2(0, -42)
	var notch := PackedVector2Array([border+Vector2(-78,0),border+Vector2(-54,0),
		border+Vector2(0,52),border+Vector2(54,0),border+Vector2(78,0),
		border+Vector2(0,79)])
	c.focus.polygon("o076",notch)
	if aligned:
		for light in [_near,_far]:
			c._light(light, Color("ffe994"),23,0.93)
		c.draw_polyline(PackedVector2Array([Vector2(603,591),Vector2(CENTER,627),
			Vector2(677,591)]),Color("ffdc8ca9"),3,true)


func _beam(c, x: float,y: float,sx: float,sy: float,tint: Color) -> void:
	var polygon := PackedVector2Array()
	var uv := PackedVector2Array()
	for q in GRAIN:
		polygon.append(Vector2(x,y) + (q - Vector2(644,596))*Vector2(sx,sy))
		uv.append(q / VIEW)
	c.draw_polygon(polygon,PackedColorArray([tint]),uv,c.base)


func _cape(c, foot: Vector2, scale: float, distant: bool) -> Vector2:
	# Фактура обеих кромок взята с разных сторон того же пролива.
	# У подошвы — низкий каменистый перешеек и пена.
	var face := PackedVector2Array()
	var uv := PackedVector2Array()
	_shore(c,foot,scale,distant)
	for q in ROCK:
		face.append(foot + q*scale)
		var sample: Vector2 = Vector2(1157,347) + q*Vector2(0.84,0.85) if distant else Vector2(94,351) + q*Vector2(0.73,1.05)
		uv.append(sample / VIEW)
	c.draw_polygon(face,PackedColorArray([Color("d4c7cc") if distant else Color.WHITE]),uv,c.base)
	if distant:
		c.draw_colored_polygon(face,Color("ffdbb342"))
	for i in 39:
		var x := foot.x + scale*(125.0-6*i)
		var crest := 2.8*sin(x*.13)+3.5*sin(x*.075)
		c.draw_line(Vector2(x-7,foot.y+crest),Vector2(x+4,foot.y+crest+1.6),Color("edecda95"),2,true)
	var point := foot + Vector2(-6,-106)*scale
	var leg := Vector2(0,26)*scale
	c.draw_line(point,point+leg,Color("472e2c"),9*scale,true)
	c.draw_line(point-Vector2(2,0),point+leg-Vector2(2,0),Color("ddbb8f"),2*scale,true)
	c.draw_line(point+Vector2(-9,0)*scale,point+Vector2(9,0)*scale,Color("674634"),9*scale,true)
	c._light(point, Color("ffe193"),14*scale)
	_shapes.append(face)
	return point


func _shore(c, foot: Vector2, scale: float, distant: bool) -> void:
	# Низкая полоса камней позади самого мыса. Дальние выступы
	# частично скрыты дымкой, ближайшие разбивают пену у берега.
	var count := ceili((foot.x + 120.0) / (78.0 * scale))
	for i in range(count,0,-1):
		var along := (i * 78.0 + 8.0 * sin(i*4.6)) * scale
		var width := 0.44 + sin(i*3.53)*0.07
		var height := 0.145 + (0.32 + 0.24*sin(i*2.1)) * smoothstep(0,580,along)
		var anchor := foot - Vector2(along, along*0.034 + 5.0 + 2.3*cos(i*3.74))
		var rocks := PackedVector2Array()
		var uv := PackedVector2Array()
		for p: Vector2 in ROCK:
			rocks.append(anchor + p * Vector2(width,height)*scale)
			var source := Vector2(63 + 58*(i%3), 348.0) + p*Vector2(0.42,0.31)
			uv.append(source / VIEW)
		var tint := Color("dad1d0") if distant else Color("dfd1ca")
		c.draw_polygon(rocks,PackedColorArray([tint]),uv,c.base)
		if distant: c.draw_colored_polygon(rocks,Color("ffebd868"))
		for j in 9:
			var crest := anchor + Vector2((j-4)*12.0,2.1*sin(i*11+j*1.83))*scale
			c.draw_line(crest,crest+Vector2(16.0*scale,2.0),Color("f1e7db9c"),1.7,true)
