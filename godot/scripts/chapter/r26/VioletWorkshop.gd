extends RefCounted
## The last approach to the quay, the two open ends of the awning and
## everything visible on the work surface use 1280 × 720 painting coordinates.
const FERRY := preload("res://assets/chapter/r26/landing/ferry.png")
const LOOP := preload("res://assets/chapter/r26/landing/loop.png")
const COMPANY := [
	# Left padding before mirroring keeps the portrait's branches clear of the awning rope.
	["vh.02","irvel",preload("res://assets/chapter/r26/company/irvel.png"),Rect2(14,15,790,1505),Vector2(319,495),417.0],
	["vh.01","cron",preload("res://assets/chapter/r26/company/kron.png"),Rect2(66,19,741,1472),Vector2(563,583),496.0],
	["vh.03","warn",preload("res://assets/chapter/r26/company/varn.png"),Rect2(71,83,1049,1158),Vector2(981,530),303.0]
]
const TESTER := Rect2(376,477,422,125)
const SCROLL := preload("res://assets/prologue/items/rolled_map_scroll_alpha.png")
const ROLL := Rect2(873,501,191,91)
const PAPER := [Vector2(862,482),Vector2(1082,489),Vector2(1111,607),Vector2(820,597)]
const TABLE := [
	Vector2(0,570),Vector2(77,509),Vector2(187,450),Vector2(212,450),Vector2(221,433),
	Vector2(264,411),Vector2(281,411),Vector2(293,433),Vector2(312,434),Vector2(319,453),
	Vector2(1155,455),Vector2(1164,438),Vector2(1202,438),Vector2(1230,450),
	Vector2(1280,473),Vector2(1280,720),Vector2(0,720)]

static func _path(coords: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0,coords.size(),2): points.append(Vector2(coords[i],coords[i+1]))
	return points

static func fit_routes(c) -> void:
	if c.rm.id=="shore":
		c.exits.vh = _path([665,463,724,354,768,309,774,202,818,129,950,99,995,166,
			1024,268,1002,310,862,399,814,473])
	elif c.rm.id=="vh":
		c.exits.shore = _path([42,381,74,313,154,259,249,258,263,410,175,429,75,468])
		c.exits.port = _path([1087,239,1114,167,1229,162,1276,354,1276,429,1118,424,1066,397,1089,337])
		var pieces: bool = c.host.step("P1/T1") and not c.host.step("P1/K2")
		var ready: bool = c.host.step("P1/F2") and not c.host.step("P1/R1")
		var low := 638 if ready or pieces or not c.host.step("pickup/o015") else 598
		var pin := 460 if c.host.step("P1/F1") and not c.host.step("P1/R1") else 491
		c.exits.z01 = _path([377,513,411,495,435,477,462,477,479,495,
			740,495,740,pin,769,pin,769,495,792,495,798,low,377,low])
		if c.exits.has("z11"):
			if c.Places.map_on_table(c.host.world):
				c.exits.z11 = PackedVector2Array(PAPER)
			else:
				# Keep a small click margin around the roll, not the footprint of the sheet.
				c.exits.z11 = _path([869,548,886,531,1043,496,1061,503,1069,541,1056,556,897,597,875,585])
		c.exits.z12 = _path([714,102,734,78,941,78,961,103,961,219,938,239,735,239,714,219])

static func crew(c) -> void:
	var front := PackedVector2Array(TABLE)
	for actor in COMPANY:
		if c.host.model.absent(actor[0]) or c.in_dialogue(actor[1]): continue
		var reference: Rect2 = actor[3]
		var pic: Texture2D = actor[2]
		var ratio: float = actor[5]/reference.size.y
		var bottom := Vector2(reference.get_center().x,reference.end.y)
		var dest := Rect2(actor[4]-bottom*ratio,pic.get_size()*ratio)
		c.draw_texture_rect(pic,dest,false)
		c.focus.actor(actor[0],actor[1],dest,pic,"",[front])
	var uv := PackedVector2Array()
	for p in front: uv.append(p/c.rect.size)
	c.draw_colored_polygon(front,Color.WHITE,uv,c.base)

static func furniture(c) -> void:
	c._spot("vh.06",_path([123,0,668,0,616,76,396,113,183,120,112,85]))
	c._spot("vh.tower",_path([205,226,217,180,237,182,239,229]))
	c._spot("vh.cups",_path([73,510,106,481,174,481,177,465,223,465,239,493,227,526,168,567,95,561]))
	var age := float(c.host.waves.feedback.get("o013",0))
	c.plate.wall(c,sin(PI*clampf(age/1.15,0,1)))
	c.violet_bench.draw_tester(c,TESTER)
	if c.exits.has("z11") and not c.Places.map_on_table(c.host.world):
		for offset in [Vector2(2,3),Vector2(4,5)]:
			c.draw_texture_rect(SCROLL,Rect2(ROLL.position+offset,ROLL.size),false,Color("270f0866"))
		c.draw_texture_rect(SCROLL,ROLL,false,Color("edc49f"))
		c.focus.offer("z11",SCROLL,ROLL)
	if c.host.waves.feedback.has("o014"):
		var pulse := sin(PI*float(c.host.waves.feedback.o014)/1.15)
		for x in [506,693]: c._light(Vector2(x,539),Color("ffce70"),9,pulse)

static func landing(c, result: String, deck: CanvasItem = null) -> void:
	var target: CanvasItem = deck if deck != null else c
	match result:
		"03":
			for x in [379,403]:
				c.glass_light(target,Vector2(x,335),8.6,Color("be59ff"),.9)
			if not deck: c._box("shore.light",361,318,60,35)
		"04":
			if not deck:
				c.draw_texture_rect(LOOP,Rect2(329.19,492.75,313.88,208.88),false)
				c._spot("shore.loop",_path([375,533,413,518,480,511,544,515,585,530,600,550,
					581,570,527,582,478,585,461,603,442,663,417,663,426,610,444,578,
					397,570,372,557]))
		"05":
			target.draw_texture_rect(FERRY,Rect2(0,371.86,169.95,137.73),false)
			if not deck: c._box("shore.boat",6,378,139,79)
	if deck: return
	c._spot("shore.01",_path([143,531,169,393,148,354,160,313,217,293,289,296,330,319,340,355,315,375,331,529,291,547,166,548]))
	c._spot("shore.02",_path([821,505,851,428,924,364,982,323,1010,337,971,459,1038,486,1168,420,1252,455,1256,521,1032,542,947,517]))
