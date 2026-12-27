extends RefCounted

const Places := preload("res://scripts/chapter/r26/VioletLocations.gd")
const Sea := preload("res://scripts/chapter/r26/SeaSprites.gd")
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const ROOT := "res://assets/chapter/r26/lilac/"
const DAWN := Color("ffce79")
const AZURE := Color("71c6ff")
const EYE := Vector2(212,636)
const CLEAT := Vector2(689,608)
const TOWER := Vector2(1004,88)
const WATER := Rect2(0,584,655,136)

static func _seaward(c) -> bool:
	return not c.host.step("0.2/K2") and c.host.world.recall("o092").get("full",false)

static func background(c) -> Texture2D:
	return c.texture(Places.ROOT+Places.PLATES.beacon+".png")

static func signal_view(c) -> void:
	var w = c.host.world
	c.draw_texture_rect(c.texture(ROOT+"voyager.png"),Rect2(39,226,122,107),false)
	c.draw_texture_rect(c.texture(ROOT+"ripple.png"),Rect2(19,314+sin(c.clock*2),162,20),false)
	c._contour("o083",[39,271,59,277,59,240,94,226,133,242,141,289,159,281,143,327,68,331,40,306])
	if w.has_fact("result:L2:g"):
		Sea.glow(c, Vector2(104,238), Vector2(45,33), Color(DAWN,.67+.24*sin(c.clock*4)))
	elif w.has_fact("result:L2:s"):
		for i in 2:
			Sea.glow(c,Vector2(146,291+15*i),Vector2(28,15),Color(DAWN,.92))
	_pontoon(c)
	_post(c)
	if not c.visible_speech() and not w.has_fact("visited:camp"):
		Stage.person(c,"o084","Рахн",InterludeCatalog.RAHN,Rect2(1094,303,145,316))

static func _pontoon(c) -> void:
	var secured: bool = c.host.step("0.2/K1")
	var low: bool = c.host.step("0.2/K2")
	var far := _seaward(c)
	var pull := smoothstep(0.0,1.2,c.clock-c.moored_at) if secured else 0.0
	var hull := Rect2(170+90*pull,113+3*pull,419+26*pull,438+28*pull)
	if far: hull.position = Vector2(224,142)
	if low: hull.position = Vector2(280,170)
	var angle := deg_to_rad(58.0 if low else (-22.0 if far else 0.0))
	# Система координат корпуса. Подвижные детали, зона перехода и конец
	# цепи следуют одному наклону относительно оси между отсеками.
	var pivot := hull.size*Vector2(.5,.79)
	var frame := Transform2D(angle,hull.size,0.0,hull.position+pivot-pivot.rotated(angle))
	var local := frame
	local.origin -= c.position
	c.draw_set_transform_matrix(local)
	c.draw_texture_rect(c.texture(ROOT+"pontoon.png"),Rect2(0,0,1,1),false)
	for x in [.335,.566]:
		c.draw_texture_rect(c.texture(ROOT+"valve.png"),Rect2(x,.657,.11,.053),false)
	_lantern(c,frame,angle)
	if c.exits.has("z18"):
		var deck := frame*PackedVector2Array([Vector2(.01,.708),Vector2(.16,.625),
			Vector2(.84,.625),Vector2(.99,.708),Vector2(.99,.898),Vector2(.83,.99),
			Vector2(.17,.99),Vector2(.01,.898)])
		for i in deck.size(): deck[i].y = minf(deck[i].y,WATER.position.y)
		c.exits["z18"] = deck
	if low or far:
		# Вода перед притопленным бортом взята с того же места на основе.
		var scale: Vector2 = c.base.get_size()/Vector2(1280,720)
		c.draw_texture_rect_region(c.base,WATER,Rect2(WATER.position*scale,WATER.size*scale))
	var lift := 3*sin(c.clock*2.7)
	if low or far:
		var wash := Rect2(146,526+lift,-415,86) if far else Rect2(313,518+lift,353,93)
		c.draw_texture_rect(c.texture(ROOT+"splash.png"),wash,false)
	else:
		var wake := Rect2(117+96*pull,512+31*pull+lift,548,70)
		c.draw_texture_rect(c.texture(ROOT+"ripple.png"),wake,false)
		if pull>0 and pull<1:
			Sea.paint(c,Sea.SPRAY,Sea.SPLASH,Vector2(559,534+29*pull),Vector2(342+135*pull,89),
				Color(Color.WHITE,.9*sin(PI*pull)))
	_moor(c,frame*Vector2(.64,.87),secured)

static func _lantern(c, frame: Transform2D, angle: float) -> void:
	var center := frame*Vector2(.5,.465)
	var opened: bool = c.host.step("0.2/B1")
	if not opened: c.set_meta(&"lid_closed_at",c.clock)
	var elapsed: float = c.clock-c.get_meta(&"lid_closed_at",c.clock-1)
	var turn := smoothstep(0.0,.38,elapsed) if opened and elapsed>=0 else 0.0
	var width := .249*cos(PI*turn)*lerpf(1.0,.76,turn)
	var door := Rect2(.38+minf(0,width),.379,width,.174)
	var lid: Texture2D = c.texture(ROOT+"shutter.png")
	if not opened:
		c._spot("o086",frame*PackedVector2Array([Vector2(.365,.36),Vector2(.645,.36),
			Vector2(.645,.57),Vector2(.365,.57)]))
	if width<0.0 or not opened:
		c.draw_texture_rect(lid,door,false,Color("9d8178") if opened else Color.WHITE)
	c.draw_set_transform(-c.position)
	if c.host.step("0.2/R1"): return
	Sea.glow(c,center,Vector2(111,118),Color(AZURE,(.68 if opened else .27)+.12*sin(3*c.clock)))
	if opened:
		var core: Texture2D = c.host.good("Первый Синий Резонатор")
		c.focus.icon("o087",core,center,Vector2(77,74),angle)
		if width>0:
			var local := frame
			local.origin -= c.position
			c.draw_set_transform_matrix(local)
			c.draw_texture_rect(lid,door,false)
			c.draw_set_transform(-c.position)
	var t: float = fposmod(c.clock*.55,1.0)
	var at := Vector2(minf(459,center.x)+3*sin(c.clock*2),617+35*t)
	Sea.paint(c,Sea.SPRAY,Sea.RINGS,at,Vector2(114+136*t,31+22*t),
		Color("94dbff",sin(PI*t)*.78))
	Sea.paint(c,Sea.SPRAY,Sea.GLINT,at,Vector2(98,86),Color(AZURE,.68+.13*sin(3*c.clock)))

static func _moor(c, ring: Vector2, secured: bool) -> void:
	var bollard: Texture2D = c.texture(ROOT+"bollard.png")
	var dest := Rect2(684,571,115,131)
	Stage.shadow(c,bollard,dest,Vector2.ZERO)
	c.draw_texture_rect(bollard,dest,false)
	var tip := EYE
	var eye: Texture2D = c.texture(ROOT+"eye.png")
	if secured:
		ring.y = minf(ring.y,568)
		_chain(c,ring,CLEAT)
		# Дальняя дужка за тумбой. Видна только ближняя половина звена.
		c.draw_set_transform(Vector2(741,601)-c.position,-PI*.5)
		c.draw_texture_rect_region(eye,Rect2(-21,-59,21,118),Rect2(Vector2.ZERO,eye.get_size()*Vector2(.5,1)))
		c.draw_set_transform(-c.position)
		return
	c._contour("o085.post",[690,584,718,572,762,572,791,583,795,606,782,619,
		784,650,800,673,799,691,776,701,711,701,684,690,684,672,695,651,695,613,690,607])
	if c.host.actions.pulling:
		tip = c.host.pointer.clamp(Vector2(32,284),Vector2(1220,690))
	_chain(c,ring,tip)
	c.draw_set_transform(tip-c.position,ring.angle_to_point(tip)-PI*.5)
	c.draw_texture_rect(eye,Rect2(-22,-36,44,72),false)
	c.draw_set_transform(-c.position)
	if not c.host.actions.pulling:
		c._contour("o085",[169,617,197,602,242,603,324,588,389,539,420,479,454,489,
			428,545,364,606,289,639,221,669,175,668])

static func _post(c) -> void:
	var w = c.host.world
	var glas := Vector2(Places.TARGETS.beacon.o088[0],Places.TARGETS.beacon.o088[1])
	var joint := Vector2(Places.TARGETS.beacon.o089[0],Places.TARGETS.beacon.o089[1])
	var sent: bool = w.has_fact("flag:signal")
	var light: bool = w.has_fact("flag:glass")
	var motion: float = c.host.waves.feedback.get("o089",0.0)
	var post: Texture2D = c.texture(ROOT+"post.png")
	var dest := Rect2(794,245,219,371)
	Stage.shadow(c,post,dest,Vector2.ZERO)
	c.draw_texture_rect(post,dest,false)
	c.draw_texture_rect(c.texture(ROOT+"glass.png"),Rect2(glas-Vector2(33,33),Vector2(65,66)),false)
	var angle := 2.45 if sent else 0.0
	angle += motion*sin(motion*7)*(.17 if sent else 1.0)
	c.draw_set_transform(joint-c.position,angle)
	c.draw_texture_rect(c.texture(ROOT+"reflector.png"),Rect2(-36,-33,73,66),false)
	c.draw_set_transform(-c.position)
	c._round("o088",glas,39)
	c._round("o089",joint,39)
	if sent or motion>0:
		Sea.glow(c,joint,Vector2(91,91),Color("c08eff",.4+.12*sin(c.clock*3)))
	if not light: return
	Sea.glow(c,glas,Vector2(115,116),Color(AZURE,.83))
	var to := TOWER if sent else Vector2(912+29*sin(c.clock*1.3),211)
	var distance := joint.distance_to(to)
	Sea.glow(c,(joint+to)*.5,Vector2(distance*1.64,28),Color("aeebff",.52),joint.angle_to_point(to))
	if sent:
		Sea.glow(c,to,Vector2(89,96),Color(DAWN,.49))
		for k in 2:
			var window := Vector2(996+16*k,89)
			Sea.glow(c,window,Vector2(23,51),Color("ffb331",.88+.12*sin(c.clock*4)))
			Sea.glow(c,window,Vector2(14,39),Color("fffcc2"))
			Sea.paint(c,Sea.SPRAY,Sea.GLINT,window,Vector2(22,39),Color(DAWN,.72))
	else:
		Sea.glow(c,to,Vector2(62,67),Color("c9faff",.85))

static func _chain(c, start: Vector2, end: Vector2) -> void:
	var distance := start.distance_to(end)
	var count := maxi(1,roundi(distance/22.0))
	var dip := minf(75,distance*.15)
	var a := start
	for i in count:
		var t := float(i+1)/count
		var b := start.lerp(end,t)+Vector2(0,4*t*(1.0-t)*dip)
		var span := Vector2(a.distance_to(b)+17,12 if i%2 else 25)
		Sea.paint(c,Sea.RIG,Sea.LINK,(a+b)*.5,span,Color.WHITE if i%2 else Color("e6c6b3"),a.angle_to_point(b))
		a = b

static func ballast(c) -> void:
	var pierced: bool = c.host.world.has_fact("bypass:0.2/K2")
	var near: bool = c.host.step("0.2/K2")
	var far := _seaward(c)
	c._contour("o090",[611,155,667,155,675,563,605,563])
	c._contour("o093",[677,402,741,402,740,536,788,580,853,573,905,632,970,625,
		925,575,863,506,860,402,988,398,1137,278,1134,425,1052,567,1001,611,
		957,642,679,641])
	# При возврате или загрузке положение клапанов задаёт модель.
	var target := Vector2(1.0 if far else 0.0,1.0 if near else 0.0)
	var turn: Vector2 = c.get_meta(&"ballast_turn",target)
	var before: float = c.get_meta(&"ballast_clock",c.clock)
	if before>c.clock or c.clock-before>.6: turn = target
	turn = turn.move_toward(target,maxf(0,c.clock-before)*1.85)
	c.set_meta(&"ballast_clock",c.clock)
	c.set_meta(&"ballast_turn",turn)
	for i in 2:
		var id := "o092" if i==0 else "o091"
		var at := Vector2(455+i*369,185)
		var rim := PackedVector2Array()
		for j in 36: rim.append(at+Vector2.from_angle(j*TAU/36)*Vector2(108,74))
		c._spot(id,rim)
		var amount := smoothstep(.0,1.,turn[i])
		var angle := 0.0 if i==1 and pierced else amount*2.35
		_wheel(c,at+c.kick(id),angle)
		if amount>0: _flood(c,i,amount,pierced and i==1)

static func _wheel(c, at: Vector2, angle: float) -> void:
	var wheel: Texture2D = c.texture(ROOT+"valve.png")
	var pivot := Transform2D(angle,Vector2.ZERO).scaled(Vector2(1,.685))
	var area := Rect2(-108,-108,216,216)
	for i in [51,4,0]:
		pivot.origin = at-c.position+Vector2(-7 if i==51 else 0,i)
		c.draw_set_transform_matrix(pivot)
		var tint := Color("20102e71") if i==51 else (Color("865837") if i else Color.WHITE)
		c.draw_texture_rect(wheel,area,false,tint)
	c.draw_set_transform(-c.position)

static func _flood(c, side: int, amount: float, pierced: bool) -> void:
	var time: float = c.clock
	var lip := Vector2(1002,565) if side else Vector2(221,565)
	var rise := 64*(1-amount)+5*sin(time*3)
	var wash := Rect2(621,506+rise,552,158) if side else Rect2(36,506+rise,-595,158)
	c.draw_texture_rect(c.texture(ROOT+"splash.png"),wash,false,Color(Color.WHITE,amount))
	if pierced:
		c.draw_texture_rect(c.texture(ROOT+"leak.png"),Rect2(858,475,185,131),false,Color(Color.WHITE,amount))
		lip = Vector2(971,576)
	for j in 3:
		var f := fposmod(time*(.74+.08*j)+.33*j,1.0)
		var center := lip+Vector2((j-1)*21+7*sin(time*4+j),7-19*f+rise)
		var size := Vector2(38+21*f,32+18*f)
		Sea.paint(c,Sea.SPRAY,Sea.BUBBLES,center,size,Color(Color.WHITE,amount*sin(f*PI)*.91))
	Sea.paint(c,Sea.SPRAY,Sea.SPLASH,lip+Vector2(0,rise),Vector2(118,39),
		Color(Color.WHITE,amount*(.58+.18*sin(time*4))),.28 if side==0 else -.28)
