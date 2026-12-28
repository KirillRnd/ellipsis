extends RefCounted

const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const PLATES := {"red":"azure/red","line":"azure/line","z30":"azure/z30"}
const PORTRAITS := {"Караульный":"azure/red_guard","Ветеран":"azure/veteran","Обозный":"azure/teamster"}
const TARGETS := {"red":{"o208":[886,213,"s"]}}
const ROUTES := {
	"red":{"quay":[16,55,186,258,"TL","К синему куполу",-42,[122,184]],
		"z33":[713,413,225,160,"Z","Крюк у полозьев"],
		"d04/deck":[419,177,89,181,"T","По лестнице на верхнюю площадку",-4],
		"d04/barge":[450,289,352,154,"TR","По сходням к барже",46]},
	"line":{"pilots":[745,604,531,116,"B","К лоцманам",168],
		"start":[980,261,274,249,"TR","Под флаг к трибунам",55,[1150,335]],
		"d08/entry":[4,195,235,184,"TL","К передовому дозору",-61,[148,321]],
		"d09/entry":[0,189,190,185,"TL","За мост в обсерваторию",-48],
		"z30":[287,506,405,111,"Z","Карта Крона",0,[490,556]]}
}

static func exit_at(id:String, to:String, w) -> Array:
	if id=="red" and to=="z33" and (not w.has_fact("step:L4/G1") or w.has_fact("step:L4/G2") or w.has_fact("result:L4")): return []
	if id=="red" and to=="d04/barge" and not w.has_fact("flag:water"): return [967,402,280,178,"T","Дать знак обозному у ворота",-12,[1111,482]]
	if id=="red" and to=="d04/deck" and w.has_fact("flag:water"): return [1158,44,117,166,"TR","Верхняя дверь",37]
	if id=="line" and to=="z30" and (w.has_fact("step:S2.3/G2") or w.has_fact("step:S2.3/S2")): return []
	return ROUTES.get(id,{}).get(to,[])

static func plate(h) -> String:
	match h.world.screen:
		"line":
			if h.world.has_fact("result:S1.3:g"): return "azure/line_clear"
			if h.step("0.4.4/P4"): return "azure/line_map"
		"red":
			if h.step("L4/24"): return "azure/red_flow"
			if h.step("L4/G3"): return "azure/red_moored"
			if h.step("L4/G2"): return "azure/red_cleared"
	return ""

static func paint(c) -> void:
	var h = c.host
	match c.rm.id:
		"red": _convoy(c)
		"line":
			if h.step("0.4.4/P4"):
				var stone: String = "azure/line_clear" if h.world.has_fact("result:S1.3:g") else "azure/line_map"
				if c.in_dialogue("Крон"):
					Stage.prop(c,"",stone+"_hide_kron",Rect2(125.55,171.392,374.354,548.608))
				if c.in_dialogue("Рыцарь Двух Фонарей"):
					Stage.prop(c,"",stone+"_hide_knight",Rect2(487.656,171.392,473.876,548.608))
				c._contour("o192",[158,662,227,357,189,346,303,242,363,212,411,269,473,318,406,388,412,503,266,575,172,699])
				c._contour("o281",[527,484,546,331,607,302,736,304,805,430,885,637,828,692,744,676,696,505,610,542])
				if h.world.has_fact("result:S1.3:g"):
					c._box("o274",863,521,182,89)
					if h.step("S2.3/G1") and not h.step("S2.3/G2"):
						_bar(c,false)
						c._box("steel",432,531,287,100)
				elif h.step("0.4.4/K42"):
					Stage.person(c,"o194","Рахн","azure/line_rahn",Rect2(75,203,79,102))
				elif not h.voice.routes.heard("0.4.4/P4"):
					Stage.person(c,"","","azure/blues",Rect2(711,169,327,420))
			else:
				Stage.prop(c,"","azure/line_guard",Rect2(35.215,225.717,153.876,125.484))
				c._box("o180",316,218,191,110)
				c._box("standard",42,234,137,119)
		"z30":
			var after: bool = h.world.has_fact("result:S1.3:g")
			var choose: bool = h.step("S1.3/A3") and not after
			if choose:
				c._box("o272",459,203,395,224)
				c._box("near",152,181,307,279)
				var side: String=h.world.recall("o272").get("side","")
				if not side.is_empty():
					var pos:=Vector2(703,537) if side=="gold" else Vector2(351,527)
					c.draw_set_transform(pos-c.position,deg_to_rad(-17))
					Stage.prop(c,"","azure/z30_held",Rect2(-155,-234,312,469))
					c.draw_set_transform(-c.position)
			elif (after and h.step("S2.3/G1")) or (not after and h.step("0.4.4/K42")):
				Stage.prop(c,"","azure/z30_flat",Rect2(895.694,379.511,384.306,340.489))
				if after:
					_bar(c,true)
					if c.in_dialogue("Рыцарь Двух Фонарей"):
						Stage.prop(c,"","azure/z30_reach",Rect2(865.837,0,414.163,604.463))
				else:
					c.draw_set_transform(Vector2(1135,657)-c.position,deg_to_rad(-25))
					Stage.prop(c,"","azure/z30_held",Rect2(-125,-188,251,377))
					c.draw_set_transform(-c.position)
			if not choose:
				if after and h.step("S2.3/G1"): c._box("o280",610,401,670,303)
				else: c._contour("o280" if after else "o193",[969,700,977,581,1108,465,1269,387,1271,711])
				c._box("o272",466,252,205,158)
			c._box("pickets",920,71,240,108)
			c._box("rowing",288,491,177,121)

static func _bar(c,close:bool) -> void:
	var box := Rect2(-314,-38,628,77) if close else Rect2(-128,-15,257,31)
	var pos := Vector2(936,554) if close else Vector2(573,578)
	c.draw_set_transform(pos-c.position,deg_to_rad(14 if close else 9))
	Stage.prop(c,"","res://assets/items/steel_crossbar_topdown.png",box,3)
	c.draw_set_transform(-c.position)

static func _convoy(c) -> void:
	var h = c.host
	var wet: bool = h.step("L4/G3") or h.step("L4/24")
	if not wet and not h.step("L4/G2"):
		c._box("o183",69,316,157,185)
		c.inspect_passage("o212","d04/barge")
		Stage.person(c,"o209","Обозный","azure/teamster",Rect2(879,191,103,264))
	c._round("o208",Vector2(886,213),43)
	var ring := 0
	for mark in [Vector2(866,248),Vector2(1007,222),Vector2(1186,179)]:
		if h.waves.feedback.has("o208"):
			var age: float = 1.15-h.waves.feedback.o208-ring*.2
			if age>=0 and age<.64: c._light(mark,Color("98ceff"),15,sin(age/.64*PI))
		ring+=1
	Stage.person(c,"o181","Караульный","azure/red_guard",Rect2(49,124,83,196) if wet else Rect2(206,176,154,363))
	Stage.person(c,"o182","Ветеран","azure/veteran",Rect2(103,218,122,242) if wet else Rect2(508,186,188,372))

static func click(h,id:String,mode:String) -> void:
	if h.world.screen=="z30" and h.step("S1.3/A3") and not h.world.has_fact("result:S1.3") and id in ["o272","near"]:
		h.world.remember("o272",{"side":"gold" if id=="o272" else "grey"})
		if not h.step("S1.3/D1"): h.world.resolve("S1.3/D1")
		h.voice._begin(h.voice.routes._say("post/centre" if id=="o272" else "post/near"))
		return
	match id:
		"o280":
			if h.step("S2.3/G1"): h.move("line")
			elif mode=="pry": h.complete("S2.3/G1","")
			else: h.tell("Опять поднимается. Руки у меня тоже заняты. Чем бы его прижать? Да хоть Ковырялкой.")
		"steel": h.complete("S2.3/G2","")
		"o274": h.tell("Две подписи, рядом. А под ними свободного места листов на десять.")
		"o193":
			if not h.complete("0.4.4/K42",""): h.tell("Стоит отпустить, и вся карта у меня на шлеме.")
		"o180","standard": h.tell("Провожатые на том берегу, Красные на этом. Придётся моему каравану отправиться без меня." if h.step("S2.2/E4") else "До моста успели первыми. Что у них за спешка?")
		"pickets": h.tell("Сперва маленький дозор. А за ним уже и раскинуть негде все эти палатки.")
		"rowing": h.tell("Трибуны, мост, белый камень. На моей лодке я до камня в два счёта догребу.")
		"o272": h.tell("Впятером-то здесь тесно, а уж с двумя армиями…")
		"o183": h.tell("Я думал, стрелы. Вилки. Сотни серебряных вилок, в каждой корзине ещё по паре подсвечников.")
		"o208": h.tell("Гляди-ка, одинаковые кольца до самого верха. Пока не заржавели, в них что-то ходило.")
		"o212": h.tell("До барабана не добраться, крюк попал между полозьями.")
		_: h.tell("Отсюда видны оба берега сразу.")

static func wave(h,id:String,_kind:String) -> void:
	if id=="o208": h.snd.cue("look")

static func use(_h,_id:String,_item:String) -> bool:
	return false
