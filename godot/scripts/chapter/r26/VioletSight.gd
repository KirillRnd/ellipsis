extends RefCounted

## У причала взгляд сдвигает игрок. На воде дальше и ближе к створу
## везёт сама лодка. Дальний мыс медленнее пересекает поле зрения.
const VIEW := Vector2(1280,720)
const INITIAL := -198.0
const CENTER := 640.0
const THRESHOLD := 22.0
const Sea := preload("res://scripts/chapter/r26/SeaSprites.gd")
const CAPES := preload("res://assets/chapter/r26/harbour/headlands.png")
const NEAR := Rect2(0,231,2016,129)
const FAR := Rect2(0,487,2030,189)
const LIGHT_Y := 326.0
const NOTCH := Vector2(644,596)
const TIP := Vector2(644,649)
const FORE := Vector2(1.51,1.61)
const LIP := 524.0
const REAR := 446.0
const BOARD := 532.0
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
var _grip := PackedVector2Array()
var _rear_cut := Vector2.ZERO
var _near := Vector2.ZERO
var _far := Vector2.ZERO
var _shapes := []
var _settled := false


func reset() -> void:
	_dragging = false
	_settled = false
	_shapes.clear()
	_grip.clear()


func hit(c, p: Vector2) -> String:
	if c.rm.id == "z16":
		return "o076" if Geometry2D.is_point_in_polygon(p,_grip) or Rect2(_rear_cut-Vector2(86,10),Vector2(172,82)).has_point(p) else ""
	if c.host.step("L2/S2"):
		return ""
	if Geometry2D.is_point_in_polygon(p,_grip): return "o077"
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
			host.tell("С причала видны оба огня. Как они сойдутся с воды?")
			return
		_dragging = true
		_start = host.pointer.x - _shift
	elif id == "o077" and not host.step("L2/S2"):
		if not host.step("L2/K1"):
			host.tell("Надо бы сперва присмотреться к зарубкам на пристани.")
		elif absf(_near.x - _far.x) <= THRESHOLD:
			host.complete("L2/S2", "Два огня на мгновение стали одним. Пора поворачивать.")
		else:
			host.tell("Рано. В зарубке должен остаться один огонь.")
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
		host.complete("L2/K1","Из зарубки в зарубку. С берега видно два огня. А с лодки?")
	else:
		host.tell("Сдвинусь вдоль перил, пока зарубки не окажутся одна за другой.")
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
		tide = pow(absf(drift),2.1)
		bob = 4.0*sin(t*PI*0.86)
	# Акварель не растягивается при проходе. Запас за рамкой нужен,
	# чтобы ближайший борт не открыл старую зарубку на исходной картине.
	var view := Rect2(-170 + offset*0.045 + 19*tide, -48 + bob, 1620, 911.25)
	c.draw_texture_rect(c.base,view,false)
	var far_x := CENTER - (tide*66.0 if afloat else 99.0 - offset*0.08)
	var near_x := CENTER + (tide*170.0 if afloat else 106.0 + offset*0.20)
	_shapes.clear()
	_far = _cape(c,Vector2(far_x,405+bob),FAR,true)
	_near = _cape(c,Vector2(near_x,438+bob),NEAR,false)
	if afloat:
		_beam(c,CENTER,BOARD,1.14,1.54,Color.WHITE)
		var lip := Vector2(CENTER,BOARD)
		_grip = PackedVector2Array([lip+Vector2(-87,-12),lip+Vector2(87,-12),
			lip+Vector2(87,38),lip+Vector2(0,104),lip+Vector2(-87,38)])
		var together := absf(_near.x-_far.x)<=THRESHOLD
		if together and not _settled and not arrived and c.host.step("L2/K1"):
			c.host.snd.cue("pin")
		_settled = together
		if not arrived:
			for i in _shapes.size():
				# At transit the nearer tower occludes the further lantern.
				if i==0 and absf(_near.x-_far.x)<THRESHOLD: continue
				c.focus.polygon("o077",_shapes[i],"o077.%d" % i)
			c.focus.polygon("o077",_rim(lip,Vector2(1.14,1.54)),"o077.notch")
		if arrived or together:
			Sea.glow(c,_near,Vector2(86,86),Color(Sea.VIOLET,.84))
		return
	_rear_cut = Vector2(CENTER + offset*.32,REAR)
	_beam(c,_rear_cut.x,REAR,1.19,1.42,Color("bfb2ac"))
	_beam(c,CENTER + offset,LIP,FORE.x,FORE.y,Color.WHITE)
	var origin := Vector2(CENTER + offset,LIP)
	_notch = origin + (TIP-NOTCH)*FORE
	# Follow the cut on the wood, not the empty V through which we look.
	var left := origin + (Vector2(592,596)-NOTCH)*FORE
	var right := origin + (Vector2(696,596)-NOTCH)*FORE
	var rim := _rim(origin,FORE)
	_grip = PackedVector2Array([left-Vector2(24,8),right+Vector2(24,-8),right+Vector2(24,16),
		_notch+Vector2(0,32),left+Vector2(-24,16)])
	c.focus.polygon("o076",_rim(_rear_cut,Vector2(1.19,1.42)),"o076.rear")
	c.focus.polygon("o076",rim)
	if aligned:
		Sea.glow(c,_near,Vector2(64,64),Color(Sea.VIOLET,.6))
		Sea.glow(c,_far,Vector2(64,64),Color(Sea.BLUE,.6))
		Sea.glow(c,_notch,Vector2(95,40),Color("ffda8180"))


func _rim(origin: Vector2, scale: Vector2) -> PackedVector2Array:
	var a := origin - Vector2(52 * scale.x,0)
	var b := origin + Vector2(52 * scale.x,0)
	var tip := origin + (TIP-NOTCH)*scale
	return PackedVector2Array([a-Vector2(19,0),a,tip,b,b+Vector2(19,0),tip+Vector2(0,18)])


func _beam(c, x: float,y: float,sx: float,sy: float,tint: Color) -> void:
	var polygon := PackedVector2Array()
	var uv := PackedVector2Array()
	for q in GRAIN:
		polygon.append(Vector2(x,y) + (q - NOTCH)*Vector2(sx,sy))
		uv.append(q / VIEW)
	c.draw_polygon(polygon,PackedColorArray([tint]),uv,c.base)


func _cape(c, foot: Vector2, region: Rect2, distant: bool) -> Vector2:
	# Дальний мыс входит в кадр слева, ближний мол справа. Световые
	# центры сходятся над зарубкой, а основания остаются на разных планах.
	var scale := .55 if distant else .63
	var anchor := 1820.0 if distant else 1816.0
	var center := foot+Vector2(region.size.x*.5-anchor,-region.size.y*.5)*scale
	if not distant: center.x = foot.x+(anchor-region.size.x*.5)*scale
	Sea.paint(c,CAPES,region,center,region.size*scale,Color.WHITE,0.0,not distant)
	var color := Sea.BLUE if distant else Sea.VIOLET
	var lamp := Vector2(foot.x,LIGHT_Y+foot.y-(405.0 if distant else 438.0))
	var height := (foot.y-lamp.y-(24.0 if distant else 22.0))/.84
	var extent := Vector2(height*.54,height)
	var top := lamp.y-height*.15
	var area := Rect2(foot.x-extent.x*.5,top,extent.x,extent.y)
	Sea.paint(c,Sea.SIGNS,Sea.TOWERS[0 if distant else 1],area.get_center(),extent)
	var shape := PackedVector2Array()
	for q in [Vector2(.34,0),Vector2(.66,0),Vector2(.84,.24),Vector2(.78,.32),
			Vector2(.89,.8),Vector2(1,.86),Vector2(1,1),Vector2(0,1),Vector2(0,.86),
			Vector2(.11,.8),Vector2(.22,.32),Vector2(.16,.24)]:
		shape.append(area.position+area.size*q)
	_shapes.append(shape)
	_breakers(c,foot,scale,distant)
	Sea.glow(c,lamp,Vector2(53,53),Color(color,.74))
	Sea.glow(c,lamp,Vector2(12,12),Color(Color.WHITE,.8))
	return lamp


func _breakers(c, foot: Vector2, scale: float, distant: bool) -> void:
	var t := float(c.clock)*1.8
	var haze := .56 if distant else .87
	var offsets := [168,87,-7,-96,-177,-248,-362,-445,-552,-635,-721,-824,-903,-996,-1113,-1213]
	for i in offsets.size():
		var surf := foot+Vector2(offsets[i] if distant else -offsets[i],1.6*sin(i*3.71))*scale
		if surf.x < -90 or surf.x > VIEW.x+90: break
		var swell := .5+.5*sin(t+i*1.35)
		var crest := 9.0+12.0*swell+12.0*(.5+.5*cos(i*2.35))
		if i<2: crest += 13*swell
		var extent := Vector2(142+cos(i*4.3)*18,crest)*scale
		var foam := Color("fff7ec",haze*(.45+.53*swell))
		Sea.paint(c,Sea.SPRAY,Sea.SPLASH,surf-Vector2(0,extent.y*.20),extent,foam,0,i%2==1)
