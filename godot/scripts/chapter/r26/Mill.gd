extends RefCounted

## Уровень воды меняет способы выхода. Состояние верхнего затвора
## переживает возврат со стороны противовеса и не возрождает машину.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const PLATES := {
	"river":"azure/river","z31":"azure/z31","z32":"azure/z32","z33":"azure/z33",
	"d04/entry":"azure/d04_entry","z07":"azure/z07","d04/deck":"azure/d04_deck",
	"d04/wall":"azure/d04_wall","d04/plate":"azure/d04_plate",
	"d04/barge":"azure/d04_barge","d04/mill":"azure/d04_mill","d04/machine":"azure/d04_machine",
	"d04/A1":"combat/sluice01","d04/A2":"combat/sluice01","d04/A3":"combat/sluice02",
	"d04/A4":"combat/sluice02","d04/A5":"combat/sluice02","d04/A6":"combat/sluice03",
	"d04/A7":"combat/sluice03","d04/B8":"combat/sluice03"
}
const PORTRAITS := {"Хозяин мастерской":"azure/weaver_done"}
const TARGETS := {"z31":{"o159":[636,598,"s"],"past":[636,598,"ss"]},"d04/mill":{"o218":[642,430,"fs"]}}
const ROUTES := {
	"d04/mill":{"d04/machine":[63,95,183,312,"L","Вернуться к приводу",-83],
		"river":[0,498,232,218,"BL","К лодке у мастерской",-133]},
	"d04/plate":{"d04/deck":[30,94,197,344,"TL","К задвижке",-31],
		"river":[30,94,197,344,"TL","К каменному берегу",-31]},
	"d04/barge":{"d04/B8":[791,63,346,288,"TR","К землечерпалке",28,[945,207]],
		"d04/machine":[791,63,346,288,"TR","На нос баржи",28,[945,207]],
		"river":[19,130,289,312,"TL","На берег к мельнице",-48]},
	"d04/machine":{"d04/mill":[0,52,302,299,"TL","Наверх к опоре",-46],
		"river":[0,52,302,299,"TL","К мельнице",-46]},
	"d04/deck":{"d04/entry":[14,48,176,424,"L","В служебную галерею",-85],
		"d04/A6":[296,477,441,224,"B","Спуститься под площадь",167,[552,605]],
		"red":[912,521,368,199,"BR","Вниз к обозу",123,[1115,613]]},
	"d04/wall":{"d04/deck":[0,252,201,398,"TL","К верхнему настилу",-33],
		"d04/A7":[966,199,314,418,"TR","Вниз вдоль тяги",48,[1136,352]]},
	"d04/entry":{"river":[9,65,194,365,"TL","К мельнице",-42,[107,285]],
		"d04/A1":[790,149,169,263,"T","По мосткам в первую камеру",13,[853,296]],
		"d04/deck":[1067,177,150,192,"TR","К верхнему настилу",29,[1149,257]],
		"z07":[855,390,239,283,"Z","Шток затвора",0,[1017,481]]},
	"river":{"district":[0,614,339,106,"BL","К синей мастерской",-133,[78,664]],
		"quay":[859,613,421,107,"BR","По берегу к набережной",132,[1110,662]],
		"z32":[46,38,536,257,"Z","Лодка у верхней двери",0,[427,244]],
		"d04/entry":[1132,165,148,383,"TR","За колесо, в старый шлюз",35,[1213,406]]}
}

static func exit_at(id:String,to:String,w) -> Array:
	if id=="d04/machine" and to=="d04/mill" and w.has_fact("step:L4/G5"): return []
	if id=="d04/entry" and to=="z07" and w.has_fact("result:L4"): return []
	if id=="river" and w.has_fact("result:L4:o"):
		if to=="z32": return [36,355,486,161,"Z","Лодка на воде",0,[328,453]]
		if to=="d04/entry": return [1104,136,176,333,"TR","В проход над водой",31,[1225,325]]
	return ROUTES.get(id,{}).get(to,[])

static func plate(h) -> String:
	if h.world.screen=="d04/plate" and h.step("L4/S3"): return "azure/d04_plate_down"
	if h.world.screen=="d04/machine" and h.step("L4/G5"): return "azure/d04_machine_on"
	if h.world.screen=="d04/deck" and h.step("L4/G3"): return "azure/d04_deck_flow" if h.step("L4/24") else "azure/d04_deck_wet"
	if h.world.screen=="river":
		for outcome in ["g","s","o"]:
			if h.world.has_fact("result:L4:"+outcome): return "azure/river_"+outcome
	return ""

static func flax(h) -> Rect2:
	if h.step("pickup/o198") or h.step("L4/K07"): return Rect2()
	return Rect2(143,185,36,80) if h.step("L4/26") else Rect2(152,367,56,113)

static func _shop(c) -> void:
	var h = c.host
	var flood: bool = h.step("L4/26")
	var stone: bool = h.step("L4/25")
	var full := flax(h)
	if full.has_area():
		Stage.person(c,"o195","Хозяин мастерской","azure/weaver",Rect2(134,126,116,238) if flood else Rect2(142,277,176,360))
		if not c.in_dialogue("Хозяин мастерской"):
			c._box("o198",full.position.x,full.position.y,full.size.x,full.size.y)
	else:
		var hand := Rect2(112,127,145,234) if flood else (Rect2(224,281,210,339) if stone else Rect2(114,282,224,361))
		Stage.person(c,"o195","Хозяин мастерской","azure/weaver_done",hand)
	if flood:
		c._box("o196",941,296,176,127)
	else:
		c._box("o196",841,203,278,400)
		c._box("bridge-posts",531,501,212,190)

static func _gallery(c) -> void:
	var h = c.host
	if h.step("L4/26"): Stage.prop(c,"","azure/d04_river_o",Rect2(16.842,41.317,198.278,330.542))
	if h.world.has_fact("flag:deck"):
		var door := "d04_door_wet" if h.world.has_fact("flag:water") else "d04_door"
		Stage.prop(c,"","azure/"+door,Rect2(1038.086,126.249,222.775,260.149))
	else: c.inspect_passage("o297","d04/deck")
	if h.step("L4/K07"): Stage.prop(c,"","azure/d04_sealed",Rect2(764.019,489.692,276.364,208.119))
	if not h.world.has_fact("clear:d04/A1"):
		var phase: float = c.clock / GameplayMetronome.T
		var column := floori(phase)%3
		var dest := Rect2([460.861,556.555,652.249][column],194.346,93.397,83.401)
		c.draw_texture_rect(Stage.image(c,"azure/d04_glow"),dest,false,Color(1,1,1,sin(fmod(phase,1.0)*PI)))
	c._box("o296",451,152,302,204)

static func paint(c) -> void:
	if c.rm.id=="river": _shop(c)
	elif c.rm.id=="d04/entry": _gallery(c)
	elif c.rm.id=="d04/deck":
		if not c.host.step("L4/G3"):
			Stage.prop(c,"","azure/d04_deck_open",Rect2(0,0,225.837,671.031))
			if c.host.step("L4/K07"): Stage.prop(c,"","azure/d04_deck_dry",Rect2(97.99,276.216,84.976,103.294))
		c._box("o207",681,112,599,134)
		c._box("upper",364,241,579,99)
	elif c.rm.id=="d04/wall":
		c._contour("o214",[292,235,385,233,971,331,972,366,383,355,276,357])
		c._contour("o214.lower",[272,388,399,394,961,407,962,458,375,534,272,526])
	elif c.rm.id=="d04/plate":
		if not c.host.step("L4/S3"):
			c._contour("o216",[553,571,715,499,937,485,883,625,666,697,553,674])
		c._contour("o215",[86,447,309,396,1053,401,996,588,608,638,121,568])
		c._box("o215.wall",734,90,359,244)
	elif c.rm.id in ["d04/barge","d04/machine"]:
		var crane:bool=c.rm.id=="d04/machine"
		if not c.host.step("pickup/o217"):
			var mount:=Rect2(158,319,190,207) if crane else Rect2(985,353,151,165)
			c.draw_texture_rect_region(Stage.image(c,"azure/beacon"),mount,Rect2(0,0,1086,1184))
			c._box("o217" if crane else "approach",mount.position.x,mount.position.y,mount.size.x,mount.size.y)
		if crane:
			c._contour("o220",[853,15,1268,15,1250,473,1086,637,941,617,936,440])
		else:
			c._box("o213",300,307,478,116)
			c._box("o213.ring",1018,314,250,176)
	else: c.mill.draw(c)

static func click(h,id:String,mode:String) -> void:
	if h.world.screen=="d04/plate":
		if h.step("L4/S3"):
			h.tell("Теперь уже не вытащишь. Машина в точности встала в углубление.")
		elif id=="o216" and mode=="pry":
			if not h.step("L4/S2"): h.world.resolve("L4/S2")
			if h.complete("L4/S3","Чуть сам под неё не провалился. Стена-то уже поднялась!"):
				h.snd.cue("release")
		elif not h.complete("L4/S2",""):
			h.tell("Этот красный палец как раз и держит машину на весу. Выпустить его из паза чего-нибудь тяжёлого хватит.")
		return
	if h.world.screen=="d04/barge":
		if id=="approach" and h.world.has_fact("clear:d04/B8"): h.tell("Ковш замер. Теперь и до маяка можно дотянуться.")
		elif id=="approach": h.tell("Синий маяк у неё на носу. Когда ковш проходит, до него рукой достать можно. И там же остаться без руки.")
		else: h.tell("До прежней метки ещё совсем чуть-чуть. Поглядите-ка, вся площадь под водой, а баржа на месте!")
		return
	if h.world.screen=="d04/machine":
		if id=="o217":
			if h.complete("pickup/o217","Ничего себе! Вот этот штырь точь-в-точь под пустую опору у мельницы."): h.snd.cue("latch")
		elif h.step("L4/G5"): h.tell("Ковш уходит к садам. Хорошо бы они там успели убрать с дороги горшки.")
		elif h.step("L4/G4"):
			if h.complete("L4/G5","Пошла! И в гору ведь поползла."): h.snd.cue("release")
		else: h.tell("Куда она пойдёт, если я её пущу? За самым ярким огнём? Тогда мне нужно сперва к мельнице.")
		return
	if h.world.screen=="d04/deck":
		if id=="upper": h.move("red")
		elif h.world.has_fact("flag:water"): h.tell("Вот и баржа у самых колец. На ней теперь и до верхней двери доберёшься.")
		elif h.step("L4/O1"): h.tell("Кольца над баржей, на высоте верхних окон. А ту лодку я чуть было не столкнул вниз.")
		else: h.tell("Кольца над баржей, на высоте верхних окон. Как же они туда канаты закидывали?")
		return
	if h.world.screen=="d04/wall":
		if not h.complete("L4/S1",""): h.tell("Каждая тяга с мачту. А хватит меня одного, если знать, что у них там за аркой.")
		return
	if h.world.screen=="d04/entry":
		if id=="o297": h.tell("Задвинуто с той стороны. Щёлка для задвижки, рука не пролезет.")
		elif h.world.has_fact("clear:d04/A1"): h.tell("Три потухших стекла. Пустил бы ещё раз волну, для верности.")
		elif not h.complete("L4/P2",""): h.tell("Красные. Все три. Сразу за той дверью начинаются мостки.")
		return
	if h.world.screen!="river":
		h.view.mill.click(h,id,mode)
		return
	match id:
		"o198":
			if h.complete("pickup/o198","Возьму прядь. Вот из этого Учитель делал прокладки, я потом полдня расчёсывал."):
				h.snd.cue("cloth")
		"o196":
			if h.step("L4/24"): h.tell("Маяк на месте. Издалека похоже на синюю пуговицу.")
			elif h.step("L4/25"): h.tell("Здесь будет течь ровно столько, сколько они пустят между плитами.")
			elif h.step("L4/26"): h.tell("Как он теперь крутится! Могу и сам доплыть до моста.")
			elif h.step("L4/G4"): h.tell("До самых садов огни. А колесо всё ещё стоит.")
			elif h.world.recall("o219").has("heading"): h.tell("Маяк сел как влитой. Интересно, докуда он добьёт?")
			elif h.world.has_fact("clear:d04/B8"): h.tell("Подставка для огня. Без стекла. За колесом стало совсем тихо.")
			else: h.tell("Подставка для огня. Без стекла. А за колесом что-то скребётся. С таким размахом, что я его ногами слышу.")
		"bridge-posts":
			h.tell("Макушки на одной высоте. И как раз от мельницы до самых ворот." if not h.step("L4/25") else "До дальних ворот теперь можно дойти посуху.")

static func wave(h,id:String,kind:String) -> void:
	h.view.mill.wave(h,id,kind)

static func use(h,id:String,item:String) -> bool:
	return h.view.mill.use(h,id,item)
