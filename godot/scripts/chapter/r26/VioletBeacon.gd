extends RefCounted

const Places := preload("res://scripts/chapter/r26/VioletLocations.gd")
const Sea := preload("res://scripts/chapter/r26/SeaSprites.gd")
const ROOT := "res://assets/chapter/r26/surf/"
const WHEEL := preload("res://assets/chapter/r26/surf/wheel.png")
const WASH := preload("res://assets/chapter/r26/surf/wash.png")
const BREACH := preload("res://assets/chapter/r26/surf/breach.png")
const FRONT := preload("res://assets/chapter/r26/surf/front.png")
const OPEN := preload("res://assets/chapter/r26/surf/open.png")
const DAWN := Color("ffce79")
const AZURE := Color("71c6ff")

static func _seaward(c) -> bool:
	return not c.host.step("0.2/K2") and c.host.world.recall("o092").get("full",false)

static func background(c) -> Texture2D:
	# После снятия Синего поплавок не выпрямляется, цепь не исчезает.
	if c.host.step("0.2/K2"): return c.texture(ROOT+"low.png")
	if _seaward(c): return c.texture(ROOT+"high.png")
	if c.host.step("0.2/K1"): return c.texture(Places.ROOT+"beacon_dark.png")
	return c.texture(Places.ROOT+"beacon.png")

static func signal_view(c) -> void:
	var w = c.host.world
	c._box("o083",55,209,187,94)
	if w.has_fact("result:L2:g"):
		Sea.glow(c, Vector2(132,229), Vector2(45,33), Color(DAWN,.67+.24*sin(c.clock*4)))
	elif w.has_fact("result:L2:s"):
		for i in 2:
			Sea.glow(c, Vector2(201,277+16*i), Vector2(28,15), Color(DAWN,.92))
	if not c.host.step("0.2/K1"):
		c._spot("o085", PackedVector2Array([Vector2(12,633),Vector2(165,562),Vector2(293,556),
			Vector2(377,486),Vector2(419,508),Vector2(390,578),Vector2(274,636),Vector2(35,682)]))
		c._box("o085.post",1010,473,133,156)
		if c.host.actions.pulling:
			_chain(c, Vector2(260,604), c.host.pointer.clamp(Vector2(32,284),Vector2(1220,690)))
	elif c.clock-c.moored_at<1.2:
		# The chain is now painted taut. The wash follows the hull to the quay.
		var t: float = (c.clock-c.moored_at)/1.2
		Sea.paint(c,Sea.SPRAY,Sea.RINGS,Vector2(551,564+39*t),Vector2(255+298*t,33+42*t),
			Color(Color.WHITE,.8*sin(PI*t)))
		Sea.paint(c,Sea.SPRAY,Sea.SPLASH,Vector2(565,572+29*t),Vector2(342+135*t,89),
			Color(Color.WHITE,.9*sin(PI*sqrt(t))))
	_lantern(c)
	_post(c)
	if not c.visible_speech() and not w.has_fact("visited:camp"):
		var tex: Texture2D = c.texture(InterludeCatalog.RAHN)
		var at: Rect2 = c.standing(tex,Vector2(1203,623),296)
		c.focus.actor("o084","Рахн",at,tex,"Рахн")

static func _lantern(c) -> void:
	var low: bool = c.host.step("0.2/K2")
	var open: bool = c.host.step("0.2/B1")
	var away := _seaward(c)
	var center := Vector2(453,321) if away else Vector2(589,329 if low else 306)
	if not low and not away:
		c.draw_texture(FRONT,Vector2(411,205))
	if open:
		c.draw_texture(OPEN,Vector2(401,192))
		if c.host.step("0.2/R1"): return
		var core: Texture2D = c.host.good("Первый Синий Резонатор")
		Sea.glow(c,center,Vector2(156,146),Color(AZURE,.61+.12*sin(3*c.clock)))
		c.focus.icon("o087",core,center,Vector2(100,103))
	else:
		c._round("o086",center,85)
		for side in [-1,1]:
			var glow := Vector2(27*side,0).rotated(-.39 if away else (.27 if low else 0.0))
			Sea.glow(c,center+glow,Vector2(84,127),Color(AZURE,.27+.13*sin(c.clock*3)))
	# Знак предстоящего выбора инструмента даёт свет на волнах под фонарём.
	var t: float = fposmod(c.clock*.55,1.0)
	var at := Vector2(center.x+3*sin(c.clock*2),617+35*t)
	Sea.paint(c,Sea.SPRAY,Sea.RINGS,at,Vector2(114+136*t,31+22*t),
		Color("94dbff",sin(PI*t)*.78))
	Sea.paint(c,Sea.SPRAY,Sea.GLINT,at,Vector2(98,86),Color(AZURE,.68+.13*sin(3*c.clock)))

static func _post(c) -> void:
	var w = c.host.world
	var glas := Vector2(Places.TARGETS.beacon.o088[0],Places.TARGETS.beacon.o088[1])
	var joint := Vector2(Places.TARGETS.beacon.o089[0],Places.TARGETS.beacon.o089[1])
	var sent: bool = w.has_fact("flag:signal")
	var light: bool = w.has_fact("flag:glass")
	var motion: float = c.host.waves.feedback.get("o089",0.0)
	var post: Texture2D = c.texture(Places.ROOT+"post.png")
	c.draw_texture_rect(post, Rect2(745,152,280,420),false)
	c._round("o088",glas,42)
	c._round("o089",joint,42)
	# Поворачивается существующая вставка с цветной оправой, а не указатель
	# поверх неё. Повторный залп даёт короткий отклик уже наведённому стеклу.
	if sent or motion>0:
		var angle := 2.45 if sent else 0.0
		angle += motion*sin(motion*7)*(.17 if sent else 1.0)
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		for i in 44:
			var d := Vector2.from_angle(i*TAU/44.0)*31
			points.append(joint+d.rotated(angle))
			uv.append((joint+d-Vector2(745,152))/Vector2(280,420))
		c.draw_colored_polygon(points,Color.WHITE,uv,post)
		Sea.glow(c,joint,Vector2(91,91),Color("c08eff",.4+.12*sin(c.clock*3)))
	if not light: return
	Sea.glow(c,glas,Vector2(115,116),Color(AZURE,.83))
	var to := Vector2(1106,31) if sent else Vector2(967+33*sin(c.clock*1.3),165)
	var distance := joint.distance_to(to)
	Sea.glow(c,(joint+to)*.5,Vector2(distance*1.64,28),Color("aeebff",.52),joint.angle_to_point(to))
	if sent:
		# Two neighbouring openings immediately below the roof. Leave a dark
		# gap so that the distant answer reads like the sketch on the map.
		Sea.glow(c,to,Vector2(56,40),Color(DAWN,.31))
		for k in 2:
			Sea.glow(c,Vector2(1103+6*k,31-k),Vector2(12,24),Color(DAWN,.83+.17*sin(c.clock*4)))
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
		var span := Vector2(a.distance_to(b)+13,9 if i%2 else 21)
		Sea.paint(c,Sea.RIG,Sea.LINK,(a+b)*.5,span,Color.WHITE if i%2 else Color("e6c6b3"),a.angle_to_point(b))
		a = b

static func ballast(c) -> void:
	var pierced: bool = c.host.world.has_fact("bypass:0.2/K2")
	var near: bool = c.host.step("0.2/K2")
	var far := _seaward(c)
	c._spot("o090",PackedVector2Array([Vector2(599,232),Vector2(673,232),
		Vector2(689,484),Vector2(577,484)]))
	c._spot("o093",PackedVector2Array([Vector2(749,513),Vector2(905,507),
		Vector2(1027,441),Vector2(1039,451),Vector2(1045,486),Vector2(1049,557),
		Vector2(985,586),Vector2(953,605),Vector2(909,617),Vector2(853,633),
		Vector2(800,646),Vector2(750,647)]))
	# Текущее положение сохраняется в модели. Для промежуточного кадра
	# запоминаем только долю поворота на этом крупном плане.
	var target := Vector2(1.0 if far else 0.0,1.0 if near else 0.0)
	var turn: Vector2 = c.get_meta(&"ballast_turn",target)
	var before: float = c.get_meta(&"ballast_clock",c.clock)
	if before>c.clock: turn = target
	turn = turn.move_toward(target,maxf(0,c.clock-before)*1.85)
	c.set_meta(&"ballast_clock",c.clock)
	c.set_meta(&"ballast_turn",turn)
	for i in 2:
		var id := "o092" if i==0 else "o091"
		var at := Vector2(417+i*444,277)
		var rim := PackedVector2Array()
		for j in 36: rim.append(at+Vector2.from_angle(j*TAU/36)*Vector2(97,74))
		c._spot(id,rim)
		var amount := smoothstep(.0,1.,turn[i])
		var angle := 0.0 if i==1 and pierced else amount*2.35
		_wheel(c,at+c.kick(id),angle)
		if amount>0: _flood(c,i,amount,pierced and i==1)

static func _wheel(c, at: Vector2, angle: float) -> void:
	var pivot := Transform2D(angle,Vector2.ZERO).scaled(Vector2(1,.75))
	var area := Rect2(-97,-97,194,194)
	pivot.origin = at-c.position+Vector2(4,26)
	c.draw_set_transform_matrix(pivot)
	c.draw_texture_rect(WHEEL,area,false,Color("200e058c"))
	for i in [3,0]:
		pivot.origin = at-c.position+Vector2(0,i)
		c.draw_set_transform_matrix(pivot)
		c.draw_texture_rect(WHEEL,area,false,Color("865837") if i else Color.WHITE)
	c.draw_set_transform(-c.position)

static func _flood(c, side: int, amount: float, pierced: bool) -> void:
	# Обе кромки заканчиваются на стыках досок. Вода не меняет ни
	# основание задвижки, ни крепёж под маховиком.
	var source := Rect2(0,0,314,331) if side==0 else Rect2(862,0,283,331)
	var dest := Rect2(Vector2(50,377)+source.position,source.size)
	c.draw_texture_rect_region(WASH,dest,source,Color(Color.WHITE,amount))
	if pierced: c.draw_texture(BREACH,Vector2(752,529),Color(Color.WHITE,amount))
	var lip := Vector2(877,618) if pierced else (Vector2(297,562) if side==0 else Vector2(985,554))
	var time: float = c.clock
	for j in 3:
		var f := fposmod(time*(.74+.08*j)+.33*j,1.0)
		var center := lip+Vector2((j-1)*21+7*sin(time*4+j),7-19*f)
		var size := Vector2(38+21*f,32+18*f)
		Sea.paint(c,Sea.SPRAY,Sea.BUBBLES,center,size,Color(Color.WHITE,amount*sin(f*PI)*.91))
	Sea.paint(c,Sea.SPRAY,Sea.SPLASH,lip+Vector2(0,4*sin(time*3)),Vector2(118,39),
		Color(Color.WHITE,amount*(.58+.18*sin(time*4))),.28 if side==0 else -.28)
