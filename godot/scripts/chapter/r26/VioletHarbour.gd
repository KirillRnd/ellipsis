extends RefCounted
## №10. До отплытия глаза, швартов и зарубки принадлежат самой пристани.
## У №11–13 остаётся собственная разметка и старая рама с дорисовкой краёв.
const Water := preload("res://scripts/chapter/r26/SeaSprites.gd")
const PILOT := preload("res://assets/chapter/r26/harbour/pilot.png")
const SUCCESSOR := preload("res://assets/chapter/r26/harbour/successor.png")
const TARGETS := {"o069":[537,372,"f"],"o070":[876,407,"f"],"o071":[728,164,"f"]}
const ROUTES := {
	"port":[-48,211,188,202,"TL","На портовую улицу"],
	"breakwater":[1032,253,150,156,"TR","К волнолому"],
	"z16":[670,483,202,102,"Z","Зарубки на причале"],
	"z17":[972,459,216,154,"Z","Зарубка на борту"]
}
const EYES := {
	"o069":[12.8,[576,372,598,357,616,348,636,348,650,354,666,364,650,375,632,383,616,384,600,382]],
	"o070":[11.0,[923,403,943,389,956,384,971,385,989,392,1005,404,987,411,965,417,947,414]],
	"o071":[12.0,[775,165,796,150,812,143,829,141,854,151,836,163,821,170,806,173,789,170]]
}
const ROUTE_SHAPES := {
	"port":[0,463,41,427,52,244,76,151,133,145,176,168,201,213,218,341,190,396,113,479,0,532],
	"breakwater":[1095,334,1147,315,1168,263,1178,243,1191,267,1191,304,1233,302,
		1233,247,1255,238,1269,307,1277,334,1218,391,1131,427,1119,388,1095,390],
	"z16":[761,552,904,486,988,482,872,575,840,574,839,561,830,560,810,574,761,568],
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

static func fit_routes(c) -> void:
	if c.rm.id != "song" or c.host.model.s.results.has("song"): return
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
	if not c.in_dialogue("Преемница"):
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

static func draw(c) -> void:
	for id in EYES:
		c._spot(id,_path(c,EYES[id][1]))
		# Only light is dynamic. The three painted irises are on the plate.
		var age := float(c.host.waves.feedback.get(id,0.0))
		if age>0:
			var strength := smoothstep(0,.82,age)
			c.glass_light(c,c.point(TARGETS[id]),EYES[id][0],Color("c165ff"),strength)
	c._spot("o075",_path(c,[566,576,564,558,589,549,604,507,626,498,625,474,620,461,
		625,448,673,438,688,421,701,383,699,344,708,339,717,364,714,406,698,448,
		706,463,696,476,697,495,711,503,737,529,752,547,750,564,705,586]))
	_people(c)
	_cork(c)
