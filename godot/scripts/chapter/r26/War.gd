extends RefCounted

## Здесь есть два разных обратных пути. Днём можно пройти с рабочими
## у самой стены, а в сумерках на мостах останется уцелевший караул.
const PLATES := {
	"war":"houses/war","d05/entry":"houses/entry","d05/light":"houses/light","d05/dawn":"houses/dawn",
	"d05/workers":"houses/workers","d05/helm":"houses/helm","d05/remains":"houses/workers",
	"d05/A1":"combat/bridge01","d05/A2":"combat/bridge02","d05/A3":"combat/bridge03","d05/A4":"combat/bridge04",
	"z08":"houses/z08","z34":"houses/z34","z35":"houses/z35","z36":"houses/z36"
}
const PORTRAITS := {
	"Дед":"houses/grandfather","Бабка":"houses/grandmother","Внучка":"houses/heir","Кровельщик":"houses/roofer",
	"Первый старший":"houses/first","Второй старший":"houses/second"
}
const TARGETS := {
	"war":{"o223":[496,581,"f"],"o224":[783,607,"f"]},
	"z34":{"o223":[366,234,"f"],"o224":[924,474,"f"]},
	"z08":{"o233":[640,347,"fs"],"o233.edge":[640,525,"ss"]}
}
const ROUTES := {
	"war":{
		"hub":[0,162,136,331,"L","Во двор к Тиу",-81,[75,356]],
		"district":[1164,272,114,208,"R","На улицу мастерских",83,[1213,394]],
		"d05/entry":[545,249,175,206,"T","По лестнице в пролом",-7,[631,391]],
		"z34":[327,544,613,92,"Z","Две реликвии",0,[495,595]]},
	"d05/entry":{
		"war":[61,29,181,306,"TL","К двум домам",-45,[124,173]],
		"d05/A1":[882,396,336,179,"R","На мост к караулу",86,[1102,466]],
		"d05/workers":[517,307,164,159,"TL","К опоре у летописи",-26,[595,410]],
		"d05/light":[517,307,164,159,"TL","В галерею над мостом",-26,[595,410]]},
	"d05/light":{
		"d05/dawn":[116,298,315,386,"T","По лестнице на мост",-7,[255,526]],
		"d05/entry":[521,569,757,149,"B","По галерее к пролому",168,[957,651]],
		"z35":[610,164,543,345,"Z","Ряд ставен",0,[897,401]]},
	"d05/dawn":{
		"d05/entry":[294,622,663,98,"B","К пролому по ступеням",180,[624,674]],
		"d05/A4":[34,124,159,202,"TL","Дождаться сумерек",-45,[63,202]],
		"d05/helm":[226,528,786,99,"Z","К застёжке",0,[583,588]],
		"d05/workers":[977,101,181,232,"TR","Между караулами к опоре",39,[1120,157]]},
	"d05/workers":{
		"d05/entry":[40,166,200,288,"TL","За семьями во двор",-36,[161,330]],
		"d05/dawn":[1081,216,180,254,"TR","Назад к старшим",39,[1200,386]],
		"z08":[410,218,460,209,"Z","Световая летопись",0,[640,321]]},
	"d05/helm":{
		"d05/light":[294,64,257,178,"TL","К ставням над мостом",-33,[420,159]],
		"d05/entry":[401,552,451,168,"B","Во двор",180,[640,647]],
		"z36":[321,290,197,173,"Z","Застёжка шлема",0,[423,373]],
		"d05/remains":[706,66,273,173,"TR","К караулам",32,[831,158]]},
	"d05/remains":{"d05/entry":[40,166,200,288,"TL","Через пролом к семьям",-36,[161,330]]}
}


static func guards(w) -> bool:
	for i in range(1,4):
		if not w.cleared("d05/A%d" % i): return true
	return false


static func exit_at(id:String, to:String, w) -> Array:
	var recalled: bool = not guards(w) or w.recall("o231").has("order") or w.has_fact("step:L5/G2")
	var work: bool = w.has_fact("step:L5/G1") and recalled
	match id:
		"war":
			if to=="d05/entry" and (w.has_fact("step:L5/30") or w.has_fact("step:L5/29")): return []
		"d05/entry":
			if to=="d05/light" and work: return []
			if to=="d05/workers" and not work: return []
		"d05/dawn":
			if to=="d05/workers" and not recalled: return []
			if to=="d05/A4" and w.cleared("d05/A4") and not guards(w): return []
		"d05/workers":
			if to=="z08" and not w.has_fact("step:L5/G2") and not w.recall("o232").has("clear"): return []
		"d05/helm":
			if to=="d05/remains" and not w.recall("o238").has("open"): return []
			if to=="z36" and w.has_fact("step:L5/S1"): return []
		"d05/remains":
			if not w.recall("o239").has("left") or not w.recall("o239").has("right"): return []
	return ROUTES.get(id,{}).get(to,[])


static func plate(_h) -> String:
	return ""


static func paint(c) -> void:
	c.war.draw(c)


static func click(h,id:String,mode:String) -> void:
	var w = h.world
	var stage = h.view.war
	if id.begins_with("o234."):
		h.speech.start("o221")
		return
	if id.begins_with("o222."):
		h.tell("Полоски. Вилка. А нитка-то на обоих рукавах одна и та же.")
		return
	match id:
		"o222": h.tell("Одному черепицу подают, другой молотком прибивает. Как слаженно у них выходит!")
		"o223","o224","o225":
			if mode=="pry" and "L5/O1" in w.available_events():
				stage.break_relics(h,id)
			elif id=="o223": h.tell("«На первом свету открою лицо. Да будет мир». Кто же это написал?")
			elif id=="o224": h.tell("В первом луче двое. И у обоих забрала подняты.")
			else: h.tell("Оба дома берегут своё доказательство.")
		"o298": h.tell("Вон откуда шаги. И окликают друг друга с разных берегов.")
		"o226.0","o226.1","o226.2","o227": stage.shutter(h,id,mode)
		"o228": h.tell("Точно как на рельефе наверху. Луч на обоих забралах.")
		"o231":
			if h.step("L5/G1") and not w.recall("o231").has("order"):
				w.remember("o231",{"order":true})
				h.voice.start_room("d05/dawn")
			else: h.tell("Стоят у самых досок. От них и рабочим достанется.")
		"o232":
			if not w.recall(id).has("clear"):
				w.remember(id,{"clear":true})
				stage.work = 0
				h.snd.cue("wood")
		"o233":
			if h.step("L5/G2"): h.tell("Да они же шаг в шаг идут. Вот бы наверху видели.")
			else: h.tell("Один знак с этого берега, второй с того. А между ними пусто.")
		"o233.edge":
			if w.recall("o233").has("peace"): h.tell("Рядом. И оба в шлемах.")
			else: h.tell("А снизу как раз на двоих места осталось.")
		"o236.bone": h.tell("Кто же под этой бронёй разговаривает? Рёбра насквозь видно.")
		"o236","o237":
			if stage.touch >= 0: return
			if not h.step("L5/K1") and w.resolve("L5/K1"):
				h.snd.cue("cloth")
				stage.touch = 0
			elif id=="o236": h.tell("Пальцем поддеть, и всё. Ведь он до сих пор со мной разговаривает…")
			elif h.complete("L5/S1",""):
				stage.lift = 0
				h.snd.cue("latch")
		"o238":
			if not h.step("L5/S1"): h.tell("Ещё командует. Кому он там кричит?")
			elif not w.recall(id).has("open"):
				w.remember(id,{"open":true})
				stage.second = 0
				h.snd.cue("latch")
		"o239.bundle0": h.tell("Три синих стежка. И ещё один сбоку.")
		"o239.bundle1": h.tell("Пряжка с развилкой. Кровельщик всё её в руке держал.")
		"o239.left","o239.right":
			var group := id.get_slice(".",1)
			var memo: Dictionary = w.recall("o239")
			if not memo.has(group):
				memo[group] = true
				w.remember("o239",memo)
				stage.unfasten[group] = 0
				h.snd.cue("latch")


static func wave(h,id:String,kind:String) -> void:
	if id in ["o223","o224"] and not h.step("L5/O1"):
		h.view.war.marks[id] = 1.65
	elif kind=="pair":
		if id=="o233" and h.world.resolve("L5/G2"):
			h.view.war.reading = 0
			h.snd.cue("glass")
			h.sync()
		if id=="o233.edge" and h.step("L5/28") and not h.world.recall("o233").has("peace"):
			h.world.remember("o233",{"peace":true})
			h.view.war.new_page = 0
			h.snd.cue("glass")
			h.sync()


static func use(_h,_id:String,_item:String) -> bool:
	return false
