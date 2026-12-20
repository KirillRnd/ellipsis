extends RefCounted
## №10–13 share one camera, pier, and boarding area. Relative coordinates
## preserve resonators placed in existing saves on the original #10 frame.
const Water := preload("res://scripts/chapter/r26/SeaSprites.gd")
const PILOT := preload("res://assets/chapter/r26/harbour/pilot.png")
const SUCCESSOR := preload("res://assets/chapter/r26/harbour/successor.png")
const STONE_EYE := Vector2(966,384)
const TARGETS := {"o069":[535,373,"f"],"o070":[879,391,"f"],"o071":[739,158,"f"]}
const HELM := preload("res://assets/chapter/r26/harbour/helm.png")
const RETURN_PLATE := {"11":"chorus","12":"sights","13":"fleet"}
const SEA := [760,250,284,112,"T","Выйти в море",0,[902,390]]
const STERN := {
	"song":[10,201,96,193,"L","Сойти на причал",-61,[77,332]],
	"vout":SEA, "d02/A1":SEA
}
const FAIRWAY := [361,316,653,301,770,295,770,278,1030,278,1031,297,1192,333,1279,370,
	1279,454,1168,490,826,459,632,444,582,503,423,493]
const ROUTES := {
	"d02/entry":[640,320,113,80,"T","На корабль",-19,[678,357]],
	"port":[-48,211,188,202,"TR","На портовую улицу",26,[37,381]],
	"breakwater":[1013,351,78,66,"TR","На волнолом",32,[1022,406]],
	"z16":[670,414,174,88,"Z","Зарубки на перилах"],
	"z17":[972,459,216,154,"Z","Зарубка на борту лодки"]
}
const EYES := {
	"o069":[12.8,[576,372,598,357,616,348,636,348,650,354,666,364,650,375,632,383,616,384,600,382]],
	"o070":[9.0,[937,384,955,374,966,372,976,374,994,385,976,395,964,397,953,393]],
	"o071":[10.5,[791,150,808,141,821,137,835,138,847,143,859,151,845,157,830,163,817,162,804,157]]
}
const ROUTE_SHAPES := {
	"d02/entry":[193,397,205,254,286,226,343,151,519,124,740,49,678,239,
		810,270,868,195,901,202,847,345,796,437,738,455,591,471,493,458,451,371,277,373],
	"port":[0,463,41,427,52,244,76,151,133,145,176,168,201,213,218,341,190,396,113,479,0,532],
	# Настил заканчивается перед стенкой. Мощение огибает её только справа.
	"breakwater":[746,530,913,453,924,428,1043,431,1099,379,1108,344,1209,316,1247,315,
		1248,334,1222,344,1198,372,1211,395,1184,420,1048,486,944,576,746,571],
	"z16":[721,469,821,438,847,429,920,413,920,453,845,476,744,505,744,570,721,570],
	"z17":[1051,543,1069,523,1121,500,1186,473,1234,458,1243,448,1256,452,
		1269,487,1262,532,1246,559,1189,598,1109,626,1077,605]
}

# Рабочая область рисунка 1280 × 720 заполняет ту же раму, что и исходы.
# Контакты волн и входы хранятся в координатах игры, контуры сняты с рисунка.
static func _at(c, x: float, y: float) -> Vector2:
	return c.frame_rect.position + Vector2(x,y) * c.frame_rect.size / Vector2(1280,720)

static func _path(c, coords: Array) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for i in range(0,coords.size(),2):
		polygon.append(_at(c,coords[i],coords[i+1]))
	return polygon

static func released(host) -> bool:
	return not host.step("L2/P3") and (host.step("L2/O1") or (host.world.has_fact("result:L2") and not host.eyes_flashing()))

static func plate(host) -> String:
	if host.step("L2/P3"):
		return "harbour/"+RETURN_PLATE[host.model.s.results.song]
	if released(host): return "harbour/cast_off"
	return ""

static func fit_routes(c) -> void:
	if c.rm.id=="d02/entry":
		for to in ["vout","d02/A1"]:
			if c.exits.has(to): c.exits[to] = _path(c,FAIRWAY)
		c.exits.song = _path(c,[0,148,62,162,100,238,125,280,145,339,124,432,0,490])
		return
	if c.rm.id != "song": return
	for id in c.exits:
		if ROUTE_SHAPES.has(id): c.exits[id] = _path(c,ROUTE_SHAPES[id])

static func _shade(c, x: float, y: float, radius: float, height: float) -> void:
	c.draw_set_transform(_at(c,x,y)-c.position,0,Vector2(1,height/radius))
	for i in 8:
		c.draw_circle(Vector2.ZERO,radius*(1.0-i*.082),Color("26132a1d"),true,-1,true)
	c.draw_set_transform(-c.position)

static func _actor(c, id: String, name: String, texture: Texture2D, at: Vector2, width: float, cut := []) -> void:
	var box := Rect2(at,Vector2.ONE*width*c.frame_rect.size.y/720.0)
	c.draw_texture_rect(texture,box,false)
	c.focus.actor(id,name,box,texture,name,cut)

static func _people(c) -> void:
	var aboard: bool = c.outcome!="" and not c.host.step("L2/P3")
	if not aboard and not c.in_dialogue("Преемница"):
		_shade(c,416,564,138,29)
		for x in [374,477]: _shade(c,x,582,38,10)
		_actor(c,"o068","Преемница",SUCCESSOR,_at(c,294,293),298)
	if not c.in_dialogue("Старый кормчий"):
		_shade(c,208,642,177,28)
		for x in [92,203,309]: _shade(c,x,655,47,10)
		var leg := _path(c,[64,564,137,563,141,591,113,596,111,656,75,656,77,592,65,590])
		_actor(c,"o067","Старый кормчий",PILOT,_at(c,48,321),344,[leg])
		c._spot("o072",leg)

static func _cork(c) -> void:
	var image: Texture2D = c.host.good("Пробковый поплавок")
	if not c.host.step("L2/S1"):
		var center := _at(c,912,624)
		_shade(c,915,633,43,9)
		c.icon(image,center+Vector2(2,4),Vector2(80,80),.96,Color("2b10184a"))
		c.focus.icon("o073",image,center,Vector2(80,80),.96)
		return
	var t: float = c.clock-c.cork_at
	if t>=4: return
	# Two swells pass under the cork. The third carries it along the hull.
	var at := _at(c,887-129*smoothstep(2.2,3.2,t),425+39*smoothstep(1.9,3.7,t)+4*sin(t*TAU))
	var alpha := 1.0-smoothstep(3.35,4.0,t)
	for i in 3:
		var age := t-i
		if age>=0 and age<1.3:
			var size := Vector2(59,20)*(1.0+1.25*age)
			Water.paint(c,Water.SPRAY,Water.RINGS,at,size,Color(Color.WHITE,.96-.68*age))
	c.icon(image,at,Vector2(45,34),.6+.3*sin(t*TAU),Color(Color.WHITE,alpha))

static func stern(c) -> void:
	if not released(c.host) or not c.host.world.has_fact("result:L2") or c.in_dialogue("Преемница"): return
	_actor(c,"o068","Преемница",HELM,Vector2(144,210),515)

static func draw(c) -> void:
	# Обе зарубки открывают один вид. Настил между перилами ведёт к молу.
	if c.exits.has("z16"):
		c._spot("z16",_path(c,[921,480,978,453,1008,440,1049,426,1054,477,1035,484,
			1033,456,957,514,956,588,920,587]))
		c.focus.polygon("z16",c.exits.z16,"z16.far")
	for id in EYES:
		c._spot(id,_path(c,EYES[id][1]))
		# Only light is dynamic. The three painted irises are on the plate.
		var age := float(c.host.waves.feedback.get(id,0.0))
		if age>0:
			var strength := smoothstep(0,.82,age)
			c.glass_light(c,c.point(TARGETS[id]),EYES[id][0],Color("c165ff"),strength)
	if released(c.host):
		c._spot("mooring",_path(c,[566,576,566,551,625,532,621,458,649,444,700,451,696,533,751,550,748,574,704,586]))
	else:
		var id := "mooring" if c.host.step("L2/P3") else "o075"
		c._spot(id,_path(c,[566,576,564,558,589,549,604,507,626,498,625,474,620,461,
			625,448,673,438,688,421,701,383,699,344,708,339,717,364,714,406,698,448,
			706,463,696,476,697,495,711,503,737,529,752,547,750,564,705,586]))
	_people(c)
	if c.outcome=="": _cork(c)
	if c.host.step("L2/P3"):
		match c.outcome:
			"11": c._spot("chorus",_path(c,[292,316,310,239,353,210,487,212,605,220,807,191,827,281,761,314,599,329]))
			"12": c._spot("copies",_path(c,[826,657,844,610,904,601,1069,636,1077,689,964,705]))
			"13": c._spot("fleet",_path(c,[861,336,866,323,899,301,907,300,898,336,894,344,873,344]))
