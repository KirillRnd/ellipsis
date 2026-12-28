extends RefCounted

## Одна механика в двух масштабах. Координаты тросов, лодки и обоих
## противовесов хранятся в плоскости общего вида старого дока.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Sea := preload("res://scripts/chapter/r26/SeaSprites.gd")
const FACTOR := 1280.0/864.0
const CLOSE := Transform2D(Vector2(FACTOR,0),Vector2(0,FACTOR),Vector2(-134,-12)*FACTOR)
const BOAT := Rect2(36,98,1695,401)
const OAR := Rect2(51,624,1313,161)
const BLUE := Rect2(1414,527,288,315)
const RIG := "azure/wharf_lift"
const PARTS := "azure/wharf_boat"
const CAP := Rect2(34,350,593,603)
const GAUGE := Rect2(1355,52,120,920)
const WEIGHT := Rect2(699,383,218,541)
const RELEASE := Rect2(1000,574,281,289)
const LINE := Rect2(44,111,1229,45)
const CHAIN := Rect2(38,234,1243,63)
var hand := ""
var start := Vector2.ZERO
var dragged := false
var set_at := -5.0
var move_at := -5.0

func enter() -> void:
	hand = ""
	set_at = -5.0
	move_at = -5.0

static func part(c,plane:Transform2D,source:String,uv:Rect2,center:Vector2,size:Vector2,angle:=0.0,mirror:=false) -> void:
	var pose := Transform2D(0.0,-c.position)
	c.draw_set_transform_matrix(pose*plane*Transform2D(angle,center))
	c.draw_texture_rect_region(Stage.image(c,source),Rect2(-size*.5,Vector2(-size.x if mirror else size.x,size.y)),uv)
	c.draw_set_transform(-c.position)

static func cord(c,t:Transform2D,a:Vector2,b:Vector2,chain:=false) -> void:
	var dist := maxf(1,a.distance_to(b))
	var p := (b-a).angle()
	if not chain:
		part(c,t,RIG,LINE,(a+b)*.5,Vector2(dist,8),p)
		return
	var piece := Rect2(CHAIN.position,Vector2(minf(dist*7,CHAIN.size.x),CHAIN.size.y))
	part(c,t,RIG,piece,(a+b)*.5,Vector2(dist+3,9),p)

func draw(c) -> void:
	if c.rm.id in ["z28","strait"]:
		_deck(c)
		return
	var w = c.host.world
	var detail: bool = c.rm.id=="z27"
	var t := CLOSE if detail else Transform2D.IDENTITY
	var m: Dictionary = w.recall("o169")
	var done: bool = c.host.step("S2.2/N2") or m.has("pried")
	var lowered: bool = c.host.step("S2.2/N3")
	var broken: bool = w.has_fact("bypass:S2.2/N2") or m.get("pried",false)
	var fixed: bool = m.get("chain",false)
	var y0: float = m.get("aft",356)
	var y1: float = m.get("fore",267)
	var travel := smoothstep(.08,1.08,c.clock-set_at) if done else 0.0
	var level := 1-clampf((absf(y0-307)+absf(y1-307))/89.0,0,1)
	var angle := lerpf(deg_to_rad(-12),0.0,maxf(level,travel))
	if broken: angle += deg_to_rad(20)*sin(PI*travel)
	var height := lerpf(260,419,travel)
	var turn := (356-y0+y1-267)*.027
	if not lowered:
		var b := t*Transform2D(angle,Vector2(568,height))
		part(c,b,PARTS,BOAT,Vector2.ZERO,Vector2(318,76))
		part(c,b,PARTS,BLUE,Vector2(52,-25),Vector2(34,37))
	elif not c.host.step("S2.2/N4") and not detail:
		part(c,t,PARTS,BOAT,Vector2(560,436),Vector2(212,51),.045)
		part(c,t,PARTS,BLUE,Vector2(606,417),Vector2(22,25))
	if not lowered:
		cord(c,t,Vector2(514,111),Vector2(465,height+32-104*sin(angle)))
		if not broken: cord(c,t,Vector2(603,111),Vector2(676,height+32+106*sin(angle)))
	if not broken and not lowered:
		part(c,t,RIG,RELEASE,Vector2(667,height+7+100*sin(angle)),Vector2(29,31),-.21)
	part(c,t,RIG,CAP,Vector2(808,173),Vector2(111,113),turn)
	var route := [Vector2(774,y0-32),Vector2(751,243),Vector2(773,211),Vector2(803,257),Vector2(824,255),Vector2(829,y1-34)]
	if fixed:
		route = [Vector2(774,y0-32),Vector2(754,173),Vector2(766,138),Vector2(799,118),Vector2(831,122),Vector2(854,144),Vector2(862,173),Vector2(829,y1-32)]
	for i in range(1,route.size()): cord(c,t,route[i-1],route[i],true)
	for i in 2:
		var y := y1 if i else y0
		part(c,t,RIG,GAUGE,Vector2(787+i*55,317),Vector2(23,182))
		part(c,t,RIG,WEIGHT,Vector2(774+i*55,y),Vector2(28,69))
	if not c.host.step("S2.2/N2"):
		part(c,t,PARTS,OAR,Vector2(891,317),Vector2(288,36),PI*.49)
		c._box("o171",t.origin.x+873*t.x.x,t.origin.y+160*t.y.y,46*t.x.x,318*t.y.y)
	if detail:
		if done: return
		c._round("o170",t*Vector2(667,height+7+100*sin(angle)),40)
		if fixed:
			for i in 2:
				c._box("o169."+["aft","fore"][i],(750+i*55-134)*FACTOR,209*FACTOR,53*FACTOR,182*FACTOR)
		c._box("o169",880,137,231,265)
		c._box("o168",388,300,481,201)
	else:
		Stage.person(c,"o167","Хозяин дока","azure/dockmaster",Rect2(933,219,166,342))
		c._box("traffic",1145,238,70,71)
		var glow: float = c.host.waves.feedback.get("traffic",0.0)
		if glow>0:
			var faint: bool = c.host.waves.partial.has("traffic")
			var power := sin(PI*glow/(.42 if faint else 1.15))
			Sea.glow(c,Vector2(1181,274),Vector2(101,101),Color("8ee9ff",power*(.48 if faint else .9)))
		if w.recall("o167").has("map"):
			Stage.prop(c,"","azure/traffic",Rect2(1145,239,70,71))
		if done and not c.exits.has("z28") and not lowered: c._box("o168",391,360,338,117)

static func _deck(c) -> void:
	var at_sea: bool = c.rm.id=="strait"
	var t := Transform2D.IDENTITY
	var w = c.host.world
	if not at_sea and not w.has_fact("visited:strait"):
		part(c,t,PARTS,OAR,Vector2(577,601),Vector2(690,66),deg_to_rad(-2))
	var pos := Vector2(957,609) if at_sea else Vector2(994,439)
	if not c.host.step("S2.2/N4"):
		part(c,t,PARTS,BLUE,pos,Vector2(109,119) if at_sea else Vector2(138,151),deg_to_rad(-7))
		c._round("o173",pos,82)
	for i in 2:
		var axis := Vector2(192+896*i,565) if at_sea else Vector2(140+1000*i,383)
		var rot := deg_to_rad(9 if at_sea else 13)*(i*2-1)
		var center := axis + Vector2(73*(i*2-1),0).rotated(rot)
		part(c,t,PARTS,OAR,center,Vector2(923,86),rot,i==0)
		var cut := Rect2(175*i,231 if at_sea else 0,175,231)
		var r := Rect2(127.08+898.76*i,504.23,133.97,176.75) if at_sea else Rect2(86.51+973.78*i,316,133.97,176.75)
		c.draw_texture_rect_region(Stage.image(c,"azure/rowlocks"),r,cut)
		c._box(("o175" if at_sea else "o172")+str(".oar",i),764*i,421 if at_sea else 229,507,176)
	if at_sea: c._box("o174",282,146,714,262)
	elif not w.has_fact("visited:strait"): c._box("o172",196,516,773,133)

func click(h,id:String,mode:String) -> void:
	var w = h.world
	if id.begins_with("o169"):
		hand = id
		start = h.pointer
		dragged = false
		return
	if id.begins_with("o172"):
		if h.complete("S2.2/N3","Превосходно! А теперь поглядим, что там за пролив."):
			h.snd.cue("release")
		elif w.has_fact("visited:strait"): h.tell("Оба весла на месте. Только с другой стороны меня уже ждут.")
		else: h.tell("Я на воде. От причала до берега один рывок.")
		return
	if id.begins_with("o175"):
		h.move("wharf")
		return
	match id:
		"o171":
			if h.active_id=="wharf":
				h.move("z27")
			elif w.recall("o169").has("pried"):
				if h.complete("S2.2/N2","",w.recall("o169").pried): h.snd.cue("look")
			else: h.tell("Весло-то я возьму. Вот бы ещё лодку к этому веслу! Цепь у подъёмника слетела.")
		"o170":
			if mode=="pry":
				_settle(h,true)
			else: h.tell("На этой скобе вся корма висит. Если кто-нибудь выбьет её, лодка сама сюда упадёт.")
		"o168": h.tell("Правая петля короче. Мне бы эти два груза на одной высоте поставить.")
		"o173":
			if h.active_id=="z28" and w.has_fact("visited:strait") and h.complete("S2.2/N4",""):
				h.snd.cue("goal")
			elif h.active_id=="strait": h.tell("Здесь его лучше не снимать. Надо же мне как-то развернуться.")
			else: h.tell("Белая керамика с серебряным пером! Погляжу, как она на воде.")
		"o174": h.tell("И ещё за тем камнем одна шеренга. Убьюсь я об этот причал. Разворачиваюсь.")
		"traffic":
			if w.recall("o167").has("map"): h.tell("Вот он, старый круг. Сперва белый камень, потом остров, и сразу финишная арка.")
			else: h.tell("Эта синяя пластинка совсем мутная. По краям два гнезда.")

func drag(h,p:Vector2,released:bool) -> void:
	if hand.is_empty(): return
	if start.distance_to(p)>11: dragged = true
	var m: Dictionary = h.world.recall("o169")
	var local := CLOSE.affine_inverse()*p
	if hand=="o169":
		if not released: return
		hand = ""
		if m.get("chain",false): return
		if dragged and local.distance_to(Vector2(808,173))>78: return
		m.chain = true
		h.world.remember("o169",m)
		h.snd.cue("latch")
		h.sync()
		return
	var key := hand.get_slice(".",1)
	var aligned: bool = not dragged and released or absf(local.y-307)<20
	m[key] = 307.0 if aligned else clampf(local.y,255,360)
	h.world.remember("o169",m)
	h.view.queue_redraw()
	if not released: return
	hand = ""
	h.snd.cue("latch")
	if m.get("aft")==307.0 and m.get("fore")==307.0: _settle(h,false)
	h.sync()

func _settle(h,broken:bool) -> void:
	if not h.step("S2.2/J0"):
		h.tell("Теперь бы понять, куда на ней идти. Сперва гляну у Тиу на модель.")
		return
	var m: Dictionary = h.world.recall("o169")
	m.pried = broken
	h.world.remember("o169",m)
	set_at = h.view.clock
	h.snd.cue("release")
	h.sync()
