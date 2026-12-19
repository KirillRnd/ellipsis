extends RefCounted
## Locations around the port share sightlines, the delivery cart and the view
## over the strait. Coordinates on the three paintings refer to an 870 px print.
const DEALERS := preload("res://assets/chapter/r26/markets/dealers.png")
const CART := preload("res://assets/chapter/r26/markets/cart.png")
const CLEAR_WATER := preload("res://assets/chapter/r26/markets/quay_clear.png")
const SLING := preload("res://assets/chapter/r26/markets/sling.png")
const WEIGHT := preload("res://chapter/goods/03_galley_weight.png")
const VOTIVE := preload("res://assets/chapter/r26/markets/votive.png")
const RATIO := 1280.0/870.0
const ACTORS := preload("res://scripts/chapter/LocalPortraits.gd")
const EXITS := {
	"port":{
		"vh":[37,214,177,261,"TL","Под парус в мастерскую Крона"],
		"stores":[344,254,109,167,"TL","Под кран к грузовым весам"],
		"song":[598,232,185,334,"T","По лестнице к кораблю"],
		"lev":[1090,250,138,196,"TR","Мимо красильни к лавке Раковины"]},
	"lev":{
		"port":[28,130,142,234,"TL","Под аркой на портовую улицу"],
		"stores":[1004,163,108,222,"TR","К крану у склада"],
		"z14":[394,451,460,123,"Z","Раскрытая книга между купцами"]},
	"stores":{
		"port":[51,153,131,199,"TL","Под арками на портовую улицу"],
		"lev":[803,224,36,128,"T","К лавке Раковины"],
		"breakwater":[1132,235,141,381,"TR","По каменному молу к башням"],
		"d01/entry":[857,297,100,136,"T","В лодку у деревянного причала"],
		"d01/gap":[716,170,86,181,"B","По освобождённому стропу в трюм"],
		"z02":[313,331,235,189,"Z","Грузовые весы"],
		"z13":[242,562,264,75,"Z","Бирки и ведомость"],
		"z15":[582,409,187,115,"Z","Тюки под навесом"]},
}
const MASKS := {
	"port":{
		"vh":[18,322,19,152,34,106,65,84,108,99,137,156,144,295,99,327,28,361],
		"stores":[178,303,185,167,220,147,304,154,315,220,302,257,260,282,260,332,173,375],
		"song":[394,306,416,189,424,148,438,150,472,108,524,90,521,182,541,302],
		"lev":[738,294,745,161,804,129,859,110,867,315,783,367,717,375]},
	"lev":{
		"port":[17,249,28,116,59,68,99,78,112,118,101,224,132,242,76,290,13,292],
		"stores":[675,214,684,81,768,76,776,170,748,244,685,264],
		"z14":[245,389,295,309,396,303,422,310,447,303,542,310,593,392,450,397,426,392,397,397,251,395]},
	"stores":{
		"port":[12,275,47,145,78,77,124,80,129,240,111,252,57,265,14,314],
		"lev":[374,245,371,144,422,118,489,116,530,134,574,164,558,232,451,253],
		"breakwater":[696,394,752,213,796,113,840,115,868,240,869,489,692,488],
		"d01/entry":[550,313,576,209,641,196,705,212,735,233,701,268,668,271,692,392,633,393,622,339],
		"z02":[191,328,218,250,214,237,266,233,276,214,300,212,306,232,363,236,391,322,374,343,333,342,328,363,262,366,251,341,212,344],
		"z13":[148,391,221,374,240,381,258,375,318,371,375,420,265,434,245,430,197,440,165,439],
		"z15":[385,292,389,271,419,263,508,269,524,282,518,306,551,314,550,360,479,382,383,345,397,324]},
}
static var _sheets := {}

static func _shape(coords: Array) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for i in range(0,coords.size(),2):
		polygon.append(Vector2(coords[i],coords[i+1])*RATIO)
	return polygon

static func fit(c) -> void:
	for key in MASKS.get(c.rm.id,{}):
		if c.exits.has(key): c.exits[key] = _shape(MASKS[c.rm.id][key])
	if c.rm.id=="stores" and c.exits.has("d01/gap"):
		c.exits["d01/gap"] = _shape([497,101,532,101,550,223,533,255,503,255,480,222])
	if c.rm.id=="breakwater" and c.engravings: c.exits.clear()

static func _region(key: String, image: Texture2D, region: Rect2) -> Texture2D:
	if not _sheets.has(key):
		var part := AtlasTexture.new()
		part.atlas = image
		part.region = region
		part.filter_clip = true
		_sheets[key] = part
	return _sheets[key]

static func _person(c, id: String, who: String, foot: Vector2, height: float, sprite: Texture2D = null, front := PackedVector2Array()) -> void:
	if c.in_dialogue(who): return
	if sprite==null: sprite = ACTORS.portrait(who)
	var at := foot*RATIO
	var size := sprite.get_size() * height * RATIO / sprite.get_height()
	var dest := Rect2(at-Vector2(.5*size.x,size.y),size)
	if front.is_empty():
		# Cast a short shadow from the feet, following the figure, on the stones.
		c.draw_set_transform_matrix(Transform2D(Vector2(1,0),Vector2(.44,.16),at-c.position))
		c.draw_texture_rect(sprite,Rect2(dest.position-at,size),false,Color("22112f52"))
		c.draw_set_transform(-c.position)
	c.draw_texture_rect(sprite,dest,false)
	c.focus.actor(id,id,dest,sprite,who,[front] if not front.is_empty() else [])
	if front.is_empty(): return
	var uv := PackedVector2Array()
	for p in front: uv.append(p/c.rect.size)
	c.draw_colored_polygon(front,Color.WHITE,uv,c.base)

static func _glint(c, id: String, region: PackedVector2Array) -> void:
	# A wave picks out the existing fibres or gold leaf on the painting.
	if not c.host.waves.feedback.has(id): return
	var amount := sin(PI*clampf(float(c.host.waves.feedback[id])/1.15,0,1))
	var uv := PackedVector2Array()
	for p in region: uv.append(p/c.rect.size)
	c.draw_colored_polygon(region,Color(1.0+amount,1.0+.72*amount,1.0+.49*amount),uv,c.base)

static func street(c) -> void:
	var dyed := _shape([606,167,695,150,698,204,610,213])
	c._spot("o028",dyed)
	_glint(c,"o028",dyed)
	_person(c,"o029","Красильщик",Vector2(631,356),160)
	_person(c,"o027","Грузчик",Vector2(217,318),142)
	if c.host.model.company_present("Разносчик"):
		_person(c,"o025","Разносчик",Vector2(411,412),202)
	var loaded: bool = c.host.world.has_fact("result:L1")
	var wagon := _region("grain" if loaded else "empty", CART, Rect2(0,720 if loaded else 0,1024,804 if loaded else 720))
	var size := wagon.get_size() * (.176*RATIO)
	var dest := Rect2(Vector2(287,430)*RATIO-size*Vector2(.5,1.0),size)
	c.draw_texture_rect(wagon,dest,false,Color("e9d8e8"))
	c.focus.offer("o026",wagon,dest)

static func shell(c) -> void:
	var desk := _shape([198,302,316,302,334,298,542,298,690,303,693,490,196,490])
	_person(c,"o030","Купец Раковины",Vector2(465,495),416,_region("shell",DEALERS,Rect2(0,0,890,887)),desk)
	c._spot("o031",_shape([688,267,749,253,766,184,870,186,862,332,805,341,764,317,732,327,691,320]))
	var ledger := _shape([49,374,108,303,210,310,194,385,68,388])
	c._spot("o032",ledger)
	_glint(c,"o032",ledger)
	c._spot("o033",_shape([716,369,746,339,761,320,823,329,849,368,817,390,754,390]))

static func quay(c) -> void:
	if c.host.step("L1/07"):
		# Only the strait beyond the quay changes after the hunt.
		var water := _shape([562,169,643,141,732,134,799,140,756,179,746,229,630,208,581,221,566,216])
		var uv := PackedVector2Array()
		for p in water: uv.append(p/c.rect.size)
		c.draw_colored_polygon(water,Color.WHITE,uv,CLEAR_WATER)
	c._spot("o035",_shape([53,315,50,264,75,247,118,254,136,283,99,329]))
	c._spot("o036",_shape([1,392,12,324,49,307,100,329,96,370,54,404,21,403]))
	c._spot("o037",_shape([353,376,365,364,420,357,466,402,462,417,403,426]))
	c._spot("o040",_shape([258,445,442,429,600,378,615,450,550,487,281,487]))

	_glint(c,"o041",_shape([464,309,491,318,494,350,465,353]))
	if "o039" in c._present:
		c.draw_texture_rect(SLING,Rect2(670,148,175,227),false)
	var front := _shape([336,325,383,309,386,274,443,262,514,271,522,305,550,313,551,341,621,363,621,487,330,487])
	_person(c,"o034","Купец Ладьи",Vector2(421,381),231,_region("galley",DEALERS,Rect2(891,0,883,887)),front)
	c.scales.draw_at_quay(c)
	if "o038" in c._present:
		var p := Vector2(477,505)
		c.icon(WEIGHT,p+Vector2(2,4),Vector2(54,54),0,Color("29142470"))
		c.focus.icon("o038",WEIGHT,p,Vector2(54,54))
