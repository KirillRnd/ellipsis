extends RefCounted
## Harbour views A1 and Б2 share the same 1000-wide layout grid.
## The counter at the House of the Shell keeps its 870-wide reference.
const DEALERS := preload("res://assets/chapter/r26/markets/dealers.png")
const PAYMENT := preload("res://assets/chapter/r26/markets/payments.png")
const CART := preload("res://assets/chapter/r26/markets/cart.png")
const PEOPLE := preload("res://assets/chapter/r26/markets/street_cast.png")
const Locals := preload("res://scripts/chapter/VioletPortraits.gd")
const MERCHANT := preload("res://assets/chapter/r26/markets/merchant.png")
const WHALE := preload("res://assets/chapter/r26/markets/leviathan_back.png")
const SLING := preload("res://assets/chapter/r26/markets/sling.png")
const WEIGHT := preload("res://chapter/goods/03_galley_weight.png")
const VOTIVE := preload("res://assets/chapter/r26/markets/votive.png")
const RATIO := 1280.0/870.0
const GRID := 1280.0/1000.0
const TARGETS_PORT := {"o028":[201,415,"f"]}
const TARGETS_QUAY := {"o040":[912,325,"f"],"o041":[1025,612,"f"]}
const EXITS := {
	"port":{
		"vh":[32,230,128,298,"L","В мастерскую Крона",-71],
		"stores":[805,201,170,215,"T","По колее к складу",15,[875,386]],
		"song":[1076,297,176,168,"R","К Старой пристани",73],
		"lev":[538,110,205,124,"TL","К вывеске с раковиной",-24,[645,188]]},
	"lev":{
		"port":[28,130,142,234,"TL","Под аркой на портовую улицу",-19,[119,295]],
		"stores":[1004,163,108,222,"TR","К складскому крану",15,[1058,302]],
		"z14":[394,451,460,123,"Z","Раскрытая книга на столе"]},
	"stores":{
		"port":[362,517,358,200,"B","По настилу на портовую улицу"],
		"lev":[195,205,65,191,"TL","Через дверь к Раковине",-23,[230,374]],
		"breakwater":[580,294,228,144,"T","На грузовой лодке к волнолому",-17],
		"d01/entry":[395,312,157,98,"TL","На лодке к отмели",-42,[490,367]],
		"d01/hold":[405,218,82,110,"T","По освобождённому стропу в трюм"],
		"z02":[770,256,284,190,"Z","Весы Ладьи"],
		"z13":[947,555,142,106,"Z","Бирки и ведомость"],
		"z15":[0,128,165,334,"Z","Тюки под навесом"]},
}
const MASKS := {
	"breakwater":{
		"stores":[265,421,268,381,281,370,296,380,296,399,369,378,422,359,406,325,415,310,
			378,331,374,343,354,344,345,323,347,297,360,288,376,303,420,277,
			493,259,525,251,587,259,656,293,703,362,697,421,664,445,493,451,
			454,423,434,380,370,403,300,422,281,434],
		"song":[0,562,0,532,195,477,369,490,727,509,1000,525,1000,562]},
	"port":{
		"vh":[26,470,21,75,86,52,134,86,131,351,159,412,191,441,86,489],
		"stores":[648,166,715,133,772,159,748,235,727,284,769,364,709,490,594,558,549,557,604,423,625,326,636,264],
		"song":[782,292,829,260,850,194,949,162,1000,145,1000,518,867,469,805,396],
		"lev":[396,115,479,44,541,40,636,137,632,223,555,184,399,214]},
	"lev":{
		"port":[17,249,28,116,59,68,99,78,112,118,101,224,132,242,76,290,13,292],
		"stores":[675,214,684,81,768,76,776,170,748,244,685,264],
		"z14":[245,389,295,309,396,303,422,310,447,303,542,310,593,392,450,397,426,392,397,397,251,395]},
	"stores":{
		"port":[196,411,387,374,525,379,551,562,197,562,231,492],
		"lev":[130,151,154,124,212,125,240,159,231,348,171,368,150,242],
		"breakwater":[377,358,446,337,436,288,449,244,502,222,542,218,588,230,648,279,656,322,638,350,480,353,390,376],
		"d01/entry":[305,258,330,236,362,243,403,246,426,273,420,310,394,335,342,317,308,288],
		"d01/hold":[330,153,362,157,374,249,351,269,326,256,324,213],
		"z02":[702,209,722,209,722,340,740,369,767,390,767,406,725,414,653,405,653,389,690,363,702,338],
		"z13":[614,482,691,409,747,407,777,415,808,408,867,414,851,450,843,488,829,515,
			809,511,805,526,784,520,777,509,751,503,728,505,688,495],
		"z15":[0,71,38,77,100,103,111,118,113,196,105,222,140,231,157,241,164,274,163,340,
			156,352,178,357,183,371,185,412,158,427,143,449,136,481,114,470,107,418,97,406,109,389,
			100,371,59,358,37,346,0,341]},
}
static var _sheets := {}

static func _shape(coords: Array, ratio := GRID) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for i in range(0,coords.size(),2):
		polygon.append(Vector2(coords[i],coords[i+1])*ratio)
	return polygon

static func fit(c) -> void:
	for key in MASKS.get(c.rm.id,{}):
		if c.exits.has(key):
			c.exits[key] = _shape(MASKS[c.rm.id][key],RATIO if c.rm.id=="lev" else GRID)
	if c.rm.id=="stores" and c.host.step("L1/09") and c.exits.has("z13"):
		# The receipts cover the bottom of the open page. The binding
		# and the tags beside the slips still lead to the ledger.
		c.exits.z13 = _shape([683,435,728,403,862,413,830,520,773,510,781,455,741,435])
	if c.engravings: c.exits.clear()

static func _region(key: String, image: Texture2D, region: Rect2) -> Texture2D:
	if not _sheets.has(key):
		var part := AtlasTexture.new()
		part.atlas = image
		part.region = region
		part.filter_clip = true
		_sheets[key] = part
	return _sheets[key]

static func portrait(who: String) -> Texture2D:
	match who:
		"Красильщик": return _region("dyer",PEOPLE,Rect2(58,121,568,732))
		"Грузчик": return _region("loader",PEOPLE,Rect2(1209,80,512,807))
		"Разносчик": return Locals.portrait(who)
		"Купец Ладьи": return MERCHANT
		"Купец Раковины": return _region("shell",DEALERS,Rect2(0,0,890,887))
	return null

static func _figure(c, id: String, who: String, dest: Rect2,
		front := PackedVector2Array(), grounded := false) -> void:
	if c.in_dialogue(who): return
	# Только на улице Разносчик держит рукоять тележки.
	var sprite := _region("porter",PEOPLE,Rect2(704,5,322,881)) if id=="o025" else portrait(who)
	if grounded: _shadow(c,sprite,dest,.44,.16)
	c.draw_texture_rect(sprite,dest,false)
	c.focus.actor(id,id,dest,sprite,who,[front] if not front.is_empty() else [])
	if front.is_empty(): return
	var uv := PackedVector2Array()
	for p in front: uv.append(p/c.rect.size)
	c.draw_colored_polygon(front,Color.WHITE,uv,c.base)

static func _shadow(c, sprite: Texture2D, dest: Rect2, skew: float, depth: float,
		ground := Vector2.ZERO, slope := 0.0) -> void:
	var foot := ground if ground != Vector2.ZERO else dest.get_center()+Vector2(0,dest.size.y*.5)
	var vertical := Vector2(skew,depth)
	# Оставляем на месте всю линию соприкосновения с мостовой.
	var horizontal := Vector2.RIGHT + (Vector2.DOWN-vertical)*slope
	c.draw_set_transform_matrix(Transform2D(horizontal,vertical,foot-c.position))
	c.draw_texture_rect(sprite,Rect2(dest.position-foot,dest.size),false,Color("22112f62"))
	c.draw_set_transform(-c.position)

static func _at(x: float, y: float, width: float, height: float) -> Rect2:
	return Rect2(x*GRID,y*GRID,width*GRID,height*GRID)

static func _glint(c, id: String, region: PackedVector2Array) -> void:
	# A wave picks out the existing fibres or gold leaf on the painting.
	if not c.host.waves.feedback.has(id): return
	var amount := sin(PI*clampf(float(c.host.waves.feedback[id])/1.15,0,1))
	var uv := PackedVector2Array()
	for p in region: uv.append(p/c.rect.size)
	c.draw_colored_polygon(region,Color(1.0+amount,1.0+.72*amount,1.0+.49*amount),uv,c.base)

static func street(c) -> void:
	var cloth := _shape([135,281,163,275,201,280,178,294,173,399,152,405,141,365])
	var vat := _shape([132,278,249,269,268,277,246,365,136,380])
	_figure(c,"o029","Красильщик",_at(110,128,132,170),vat)
	c._spot("o028",cloth)
	_glint(c,"o028",cloth)
	_figure(c,"o027","Грузчик",_at(738,190,84,132),PackedVector2Array(),true)
	# Обе оглобли привязаны к кистям Разносчика в обоих состояниях кузова.
	var full: bool = c.host.world.has_fact("result:L1")
	var wagon := _region("grain" if full else "empty",CART,Rect2(0,752 if full else 32,1024,720))
	var dest := _at(214,238,396,274)
	var far_wheel := Vector2(405,459)*GRID
	var near_wheel := Vector2(535,495)*GRID
	var axle := near_wheel - far_wheel
	_shadow(c,wagon,dest,.58,.30,far_wheel,axle.y/axle.x)
	for wheel in [far_wheel,near_wheel]:
		c.Surf.glow(c,wheel,Vector2(116,28)*GRID,Color("22112fce"))
	c.draw_texture_rect(wagon,dest,false)
	c.focus.offer("o026",wagon,dest)
	if c.host.model.company_present("Разносчик"):
		_figure(c,"o025","Разносчик",_at(197,111,158,430),PackedVector2Array(),true)

static func shell(c) -> void:
	var desk := _shape([198,302,316,302,334,298,542,298,690,303,693,490,196,490],RATIO)
	_figure(c,"o030","Купец Раковины",
		Rect2(Vector2(256.3,79)*RATIO,Vector2(417.4,416)*RATIO),desk)
	c._spot("o031",_shape([688,267,749,253,766,184,870,186,862,332,805,341,764,317,732,327,691,320],RATIO))
	var ledger := _shape([49,374,108,303,210,310,194,385,68,388],RATIO)
	c._spot("o032",ledger)
	_glint(c,"o032",ledger)
	c._spot("o033",_shape([716,369,746,339,761,320,823,329,849,368,817,390,754,390],RATIO))

	if c.host.step("L1/09"):
		_payment(c,false,_at(689,346,130,56))

# Cloth on the warehouse floor, receipts at both counters. The player
# can still examine the books, silver chest and scales behind them.
static func _payment(c, trade: bool, dest: Rect2) -> void:
	var id := "cargo.trade" if trade else "cargo.notes"
	var region := Rect2(0,20,964,698) if trade else Rect2(1088,33,1103,647)
	var sprite := _region(id,PAYMENT,region)
	_shadow(c,sprite,dest,.46,.12)
	c.draw_texture_rect(sprite,dest,false)
	c.focus.offer(id,sprite,dest)

static func quay(c) -> void:
	if not c.host.step("L1/07"):
		c.draw_texture_rect(WHALE,_at(351,141,200,76),false)
	if "o039" in c._present:
		c.draw_texture_rect(SLING,_at(311,169,76,108),false)
	c._spot("o035",_shape([149,458,160,435,165,432,165,415,190,415,193,428,207,437,210,471,198,515,173,521,154,511]))
	c._spot("o036",_shape([0,339,89,372,111,394,103,421,117,484,150,522,103,554,0,562]))
	c._spot("o037",_shape([898,398,994,420,976,548,830,525,846,463]))
	c._spot("o040",_shape([538,342,675,338,685,359,656,377,650,408,683,413,618,477,
		674,497,715,562,559,562]))
	_glint(c,"o041",_shape([701,488,739,453,772,471,823,469,828,522,788,526,755,507,696,506]))
	for id in ["z13","z15"]:
		if c.exits.has(id): c.focus.surface(id,c.exits[id])
	# The grain bin and the foot of the balance stand in front of the merchant.
	var front := _shape([535,339,692,336,702,232,724,230,727,345,748,367,772,387,
		772,405,816,409,864,409,900,400,995,420,1000,543,551,550])
	_figure(c,"o034","Купец Ладьи",_at(603,86,418,333),front)
	if not c.in_dialogue("Купец Ладьи") and not c.host.step("L1/P10"):
		var hand := Vector2(707,194)*GRID
		var size := Vector2(35,35)*GRID
		if "o038" in c._present:
			c.focus.icon("o038",WEIGHT,hand,size)
		else:
			c.icon(WEIGHT,hand,size)
	c.scales.draw_at_quay(c)
	if c.host.step("L1/08"):
		_payment(c,true,_at(208,383,142,103))
	elif c.host.step("L1/09"):
		_payment(c,false,_at(640,437,137,65))
