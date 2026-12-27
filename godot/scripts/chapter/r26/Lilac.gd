extends RefCounted

const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const PLATES := {
	"races":"lilac/races","court":"lilac/court","garden":"lilac/garden","z05":"lilac/z05","z21":"lilac/z21",
	"town":"lilac/town", "iout":"lilac/iout",
	"market":"lilac/market", "z04":"lilac/z04", "parade":"lilac/parade",
	"camp":"lilac/camp", "d03/entry":"lilac/entry", "d03/A1":"combat/siege01",
	"d03/A2":"combat/siege02", "d03/A3":"combat/siege03", "gates":"lilac/gates", "z20":"lilac/z20",
}
const PORTRAITS := {"Начальник дозора":"lilac/guard","Церемониймейстер":"lilac/master",
	"Старшая дочь":"lilac/daughter","Младший сын":"lilac/son",
	"Орум":"lilac/orum","Писец":"lilac/scribe","Кормчий у башни":"lilac/helmsman"}
const TARGETS := {"camp":{"telescope":[923,463,"s"]},
	"garden":{"o133":[416,495,"fs"],"o136":[850,390,"f"],"o137":[1213,390,"f"],
		"o139":[952,333,"fs"],"o140":[1112,333,"fs"]},
	"races":{"o120":[216,228,"s"]},"court":{"o123":[119,512,"f"],"o124":[1030,383,"s"]},
	"parade":{"o106":[280,458,"fs"],"o107":[460,438,"fs"],"o108":[640,418,"fs"]}}
const ROUTES := {
	"races":{"town":[250,611,728,109,"B","Спуститься на площадь",181]},
	"garden":{"town":[520,613,611,105,"B","По лестнице на площадь",175],
		"court":[552,175,195,322,"T","По ступеням к трону",0,[645,350]],
		"z21":[972,230,123,128,"Z","Ажурный плод"]},
	"court":{"town":[1043,483,226,79,"BR","Сойти на площадь",128],
		"garden":[37,95,250,316,"TL","К мастерской в саду",-26,[178,316]],
		"z05":[116,485,299,137,"Z","Стол у трона",0,[315,561]]},
	"iout":{
		"town":[1086,337,186,197,"TR","Наверх в город",40,[1193,438]],
		"hub":[43,437,315,249,"TL","На корабль до Синего",24,[208,543]]},
	"town":{
		"races":[15,193,201,333,"TL","К ипподрому",-54,[123,373]],
		"garden":[268,223,142,250,"TL","По лестнице в Верхний сад",-17,[353,380]],
		"court":[510,137,223,325,"T","По золотой дорожке во дворец",0,[608,376]],
		"iout":[1107,272,169,268,"TR","Вниз к сигнальной башне",52,[1193,435]],
		"parade":[0,565,422,146,"BL","К царскому выезду",-121],
		"market":[864,608,406,106,"BR","На рынок",126]},
	"market":{
		"gates":[382,623,555,94,"B","К дозору",180],
		"town":[485,299,264,238,"T","По нижней улице",0,[640,431]],
		"z04":[121,340,288,177,"Z","Ворот под навесом"]},
	"parade":{
		"gates":[371,649,554,69,"B","К дозору",180],
		"town":[952,228,275,268,"TR","Под арку",25,[1066,397]]},
	"camp":{
		"beacon":[0,534,288,180,"BL","К плавучему маяку",-136,[133,649]],
		"d03/entry":[753,316,225,129,"T","К последнему ряду щитов",2,[865,389]],
		"gates":[775,237,192,109,"T","Назад к дозору",0,[862,298]],
		"town":[747,247,224,185,"T","В город вслед за Рахном",0,[863,350]]},
	"d03/entry":{
		"camp":[380,626,525,91,"B","К белому флагу",180],
		"d03/A1":[341,283,596,289,"T","Между двух огней",1,[650,378]]},
	"gates":{
		"camp":[371,604,471,107,"B","Обратно через поле",177],
		"parade":[31,260,271,283,"TL","К царскому выезду",-31,[184,413]],
		"market":[943,275,302,276,"TR","За арку на рынок",38,[1118,424]],
		"z20":[455,135,369,222,"Z","Старая мозаика"]},
}

static func exit_at(id: String, to: String, w) -> Array:
	if to=="z21" and not w.has_fact("step:P4/W3"): return []
	if id=="market" and to=="z04" and not w.has_fact("step:S1.2/S1"): return []
	if id=="camp":
		if to=="d03/entry" and (w.has_fact("flag:field") or w.has_fact("step:S1.2/O1")): return []
		if to=="gates" and w.has_fact("step:S1.2/O1"): return []
	return ROUTES.get(id,{}).get(to,[])

static func paint(c) -> void:
	var w = c.host.world
	match c.rm.id:
		"court","races","z05": c.court.paint(c)
		"garden","z21": c.garden.paint(c)
		"iout":
			Stage.person(c,"o143","Кормчий у башни","lilac/helmsman",Rect2(190,212,125,221))
			Stage.prop(c,"o144","lilac/locket",Rect2(925,548,94,90),2.)
			c._box("o145",852,73,112,337)
			if c.exits.has("hub"):
				c.exits.hub = PackedVector2Array([Vector2(47,680),Vector2(185,445),Vector2(360,445),Vector2(284,689)])
		"town":
			if "o114" in c._present:
				Stage.person(c,"o114","Орум","lilac/orum",Rect2(406,270,112,262))
			Stage.person(c,"o115","Писец","lilac/scribe",Rect2(738,297,85,231))
			var queue := Rect2(161,366,225,230) if c.host.step("L3/17") else Rect2(895,352,227,239)
			if not c.host.step("L3/18"): Stage.prop(c,"petitioners","lilac/queue",queue)
			else:
				for i in 2:
					c.draw_texture_rect_region(Stage.image(c,"lilac/seals"),Rect2(851+102*i,332,58,58),Rect2(512,i*256,256,256))
			c._box("o116",541,583,125,70)
			Stage.prop(c,"","lilac/wax",Rect2(819,383,66,34))
			c._box("o117",820,378,83,56)
			c._box("o118",821,293,214,106)
		"market": c.hoist.market(c)
		"z04": c.hoist.zoom(c)
		"parade": _birds(c)
		"camp":
			var sent: bool = c.host.step("S1.2/O1")
			if not sent and not w.has_fact("result:S1.2") and not c.host.step("S1.2/G2") and not c.host.step("S1.2/S4"):
				var flag := Stage.image(c,"lilac/flag")
				var bounds := Rect2(242,72,280,490)
				Stage.shadow(c,flag,bounds,Vector2(259,558))
				c.draw_texture_rect(flag,bounds,false)
				Stage.person(c,"o095","Рахн",InterludeCatalog.RAHN,Rect2(322,213,181,394),Vector2(404,593))
				c._contour("flagcloth",[253,70,302,88,449,91,525,173,347,274,259,262])
			if "o096" in c._present:
				Stage.prop(c,"o096","lilac/letter",Rect2(746,536,137,63),4)
			var tube := Stage.image(c,"lilac/scope")
			Stage.shadow(c,tube,Rect2(897,428,205,134),Vector2(996,557),.46,.17)
			Stage.prop(c,"telescope","lilac/scope",Rect2(897,428,205,134))
			if w.recall("o095").get("lit",false): c._light(Vector2(923,463),Color("72caff"),32,.77)
			if not sent: c._box("spire",998,74,85,130)
			if sent and not c.host.step("S1.2/O2"):
				Stage.prop(c,"","lilac/flag",Rect2(857,227,103,179))
				Stage.prop(c,"rider","lilac/rider",Rect2(786,294,109,172))
		"d03/entry":
			if not c.exits.has("d03/A1"): c._box("o295",370,268,561,230)
			c._box("shield",15,341,259,211)
		"gates":
			Stage.person(c,"o098","Начальник дозора","lilac/guard",Rect2(295,226,164,397))
			if "o099" in c._present:
				Stage.person(c,"o099","Церемониймейстер","lilac/master",Rect2(786,239,177,371))
			c._box("o100",1182,353,91,127)
		"z20":
			c._box("o103",201,6,340,270)
			c._box("o104",153,276,700,221)
			c._box("awning",146,497,961,194)

static func click(h, id:String, mode:String) -> void:
	if h.active_id in ["races","court","z05"]:
		h.view.court.click(h,id,mode)
		return
	if h.active_id in ["garden","z21"]:
		h.view.garden.click(h,id,mode)
		return
	if h.active_id in ["market","z04"]:
		h.view.hoist.click(h,id)
		return
	match id:
		"o144": h.tell("Двое. На крышке Синее стекло, а петлю уже дважды чинили проволокой. Дорогая, видно, вещь.")
		"o145": h.tell("Вот и второе окно. С той стороны я его за башней не видел. Учитель даже это нарисовал.")
		"o116": h.tell("Под ногами речная галька. А полоску золота не тронули. Я бы первым делом её и выковырял.")
		"o117": h.tell("Пишешь одним концом, а другим стираешь. Удобно. Пожалуй, я бы писать начал со второго.")
		"o118": h.tell("В одном окошке выдают прошения, в другом принимают. Между ними три шага и два дня очереди.")
		"petitioners":
			if h.step("L3/17"): h.tell("Теперь очередь ведёт прямо в мастерскую. Интересно, за птицами или к государыне?")
			elif h.step("L3/18"): h.tell("Уже третий ушёл с печатью. Я за ними даже заскучать не успел.")
			else: h.tell("Все они ждут одного человека. Долго же он собирается.")
		"o105","o105.right":
			if h.step("S1.2/G3"): h.tell("Герб города и герб Рахна. Кажется, оба довольны.")
			elif not h.step("S1.2/G2"): h.tell("Золотые штанги, а на них даже флага нет.")
			else:
				var memory: Dictionary = h.world.recall("o105")
				memory[id] = true
				h.world.remember("o105",memory)
				if memory.has("o105") and memory.has("o105.right"):
					h.complete("S1.2/G3","Смотри-ка, птицы головы подняли!")
				else: h.snd.cue("cloth")
		"o106","o107","o108":
			if h.step("S1.2/G4"): h.tell("Ни одна не шелохнётся. Свита прошла, можно отдыхать.")
			elif not h.step("S1.2/G3"): h.tell("На всех трёх по пустой выемке для штандарта. На мозаике над ними были гербы.")
			else: h.tell("Ровно в середине грудки Лиловое стекло. У всех трёх одинаковое.")
		"retinue": h.tell("Так вот кто у Рахна считается ближней свитой. Их же до самых ворот!")
		"o096": h.complete("S1.2/P1","Тяжёлое. Неужели там всё его титулы?")
		"flagcloth": h.tell("Ветер с поля. Если понесу этот флаг, придётся бежать спиной вперёд.")
		"telescope","spire": h.tell("Та самая башня, с которой мне ответили. И ведь с воды до неё было каких-нибудь полмили!")
		"rider":
			if h.complete("S1.2/O2",""): h.voice.start_room("camp")
		"shield": h.tell("С этой стороны ни единой царапины. Пожалуй, не буду заглядывать с той.")
		"o295": h.tell("Вряд ли они перестанут стрелять только потому, что я там появлюсь. А вот письмо…")
		"o100": h.tell("Сколько здесь масла на полу! А черепок подставили под соседнюю лампу.")
		"o103","o104","awning":
			h.world.resolve("S1.2/K1")
			h.tell({"o103":"Точно такой же знак на печати Рахна. Любопытно, за кого они его здесь примут?",
				"o104":"Лошади и колесница едут по крыше рынка. Широкая у них там дорога.",
				"awning":"А лавки-то под колёсами! Торгуют себе в тени."}[id])
		_: h.tell("Здесь ничего.")

static func wave(h, id: String, kind: String) -> void:
	if h.active_id in ["court","races"]:
		h.view.court.wave(h,id)
		return
	if h.active_id=="garden":
		h.view.garden.wave(h,id,kind)
		return
	if h.active_id=="parade" and kind=="pair":
		h.view.bows[id] = h.view.clock
		if not h.step("S1.2/G3") or h.step("S1.2/G4"): return
		var which: int = h.waves.last_volley
		var batch: Dictionary = h.view.bird_hits.get(which,{})
		batch[id] = true
		h.view.bird_hits[which] = batch
		h.snd.cue("latch")
		if batch.size()==3 and h.complete("S1.2/G4",""):
			h.view.ceremony_at = h.view.clock
			h.waves.clear()
			h.waves.remember(h.model.s)
		return
	if id=="telescope" and not h.world.recall("o095").get("lit",false):
		h.world.remember("o095", {"lit":true})
		h.snd.cue("look")
		h.tell("В трубе блеснул белый камень над воротами. Там дозор.")
		h.sync()

static func use(h, id: String, item: String) -> bool:
	if item=="Письмо" and id in ["o095","o098","o099"]:
		return h.voice.start(id,"","use",item)
	return false

static func _birds(c) -> void:
	var h = c.host
	var memory: Dictionary = h.world.recall("o105")
	var done: bool = h.step("S1.2/G4")
	for i in 2:
		var id: String = ["o105","o105.right"][i]
		var box: Rect2 = [Rect2(212,168,96,157),Rect2(544,204,86,140)][i]
		if memory.has(id) or h.step("S1.2/G3"):
			Stage.prop(c,id,"lilac/herald",box)
		else: c._box(id,box.position.x-8,box.position.y-16,box.size.x+16,box.size.y+12)
	var birds := Stage.image(c,"lilac/falcons")
	for i in 3:
		var id := "o%d"%(106+i)
		var perch: Rect2 = [Rect2(227,527,106,128),Rect2(410,503,100,120),Rect2(593,479,94,113)][i]
		Stage.prop(c,"","lilac/plinth",perch)
		var box: Rect2 = [Rect2(187,372,186,169),Rect2(372,357,176,160),Rect2(557,341,166,151)][i]
		var t: float = c.clock-c.bows.get(id,-5.0)
		var frame := 2 if done or t>=.46 and t<1.38 else (1 if t<.46 else 0)
		c.draw_texture_rect_region(birds,box,Rect2(frame*740,0,740,672))
		var p := Vector2(TARGETS.parade[id][0],TARGETS.parade[id][1])
		c._round(id,p,69)
		if t<1.0: c._light(p,Color("ccaaff"),24,.85*(1.-t))
	if done:
		Stage.prop(c,"","lilac/rider",Rect2(977,244,117,185))
		Stage.prop(c,"retinue","lilac/retinue",Rect2(783,288,247,301))
