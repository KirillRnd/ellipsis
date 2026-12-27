extends RefCounted

const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Notes := preload("res://scripts/documents/AstarimNotes.gd")
const PLATES := {
	"hub":"azure/hub","district":"azure/district","quay":"azure/quay",
	"z06":"azure/z06","z25":"azure/z25",
}
const PORTRAITS := {"Тиу":"azure/tiu","Рыцарь Двух Фонарей":"azure/knight"}
const TARGETS := {"z06":{"o150":[427,395,"ss"]},"quay":{"o161":[580,392,"s"]}}
const ROUTES := {
	"hub":{
		"war":[88,78,148,355,"TL","Под знамёна двух домов",-26,[178,320]],
		"district":[1043,60,225,373,"TR","К золотой рыбе",38,[1162,314]],
		"d07/entry":[816,292,184,147,"B","Спуститься в Световой колодец",157,[897,401]],
		"d07/pane":[816,292,184,147,"B","К стеклу над колодцем",157,[897,401]],
		"d07/still":[816,292,184,147,"B","В зал под колодцем",157,[897,401]],
		"z25":[72,501,407,125,"Z","Книга Тиу"],
		"z06":[822,452,422,161,"Z","Модель Сближения"]},
	"district":{
		"hub":[0,77,229,321,"L","За синий витраж к Тиу",-81,[87,308]],
		"war":[281,180,144,238,"TL","Двор под двумя знамёнами",-27,[354,312]],
		"river":[439,222,198,231,"T","По переулку к мельнице",8,[543,364]],
		"quay":[646,199,170,235,"T","К белому парусу на набережной",0,[724,362]],
		"cat":[839,112,159,308,"TR","По лестнице к собору",27,[913,321]],
		"road":[1163,239,117,344,"R","Под вымпелом к спуску",76,[1239,428]],
		"z31":[1090,231,96,175,"Z","Водомер"],
		"z41":[0,481,352,213,"Z","Свободный верстак"]},
	"quay":{
		"red":[24,165,276,269,"TL","К обозу Красных",-44,[136,292]],
		"river":[0,436,191,154,"BL","Под арку к мельнице",-114,[110,512]],
		"district":[273,628,717,92,"B","На улицу мастерских",180],
		"harbor":[305,110,220,286,"TL","К судам Внешней гавани",-30,[431,309]],
		"wharf":[628,236,262,230,"T","К лодке у Старых пристаней",4,[721,392]],
		"pilots":[951,174,309,293,"TR","К лоцманам Караванного пролива",38,[1118,348]]}
}
const CUTS := {
	"hub":{"z25":[74,615,133,511,220,495,419,501,485,627,295,638,73,635],
		"z06":[806,538,836,480,939,467,1143,468,1205,493,1214,427,1258,427,1256,542,1211,560,1199,591,1142,629,867,629]},
	"quay":{"red":[40,154,219,169,260,296,344,453,284,502,212,389,48,330],
		"river":[22,456,67,403,157,405,201,457,192,527,27,631],
		"harbor":[276,184,401,22,513,71,494,198,584,267,574,326,353,396,279,330],
		"wharf":[583,294,640,224,778,216,923,280,884,391,792,435,796,470,558,469],
		"pilots":[953,221,1118,103,1244,212,1252,349,1187,433,1174,534,941,497]},
}
const OPEN := [Vector2(519,485),Vector2(766,486),Vector2(808,619),Vector2(480,615)]
const DESK := [Vector2(0,460),Vector2(1280,460),Vector2(1280,720),Vector2(0,720)]
const INK := Color("25334c")
const SEPIA := Color("694326")

static func exit_at(id:String, to:String, w) -> Array:
	if id=="hub":
		if to=="d07/entry" and w.has_fact("flag:pane"): return []
		if to=="z06" and not w.has_fact("step:S2.2/P1"): return []
	return ROUTES.get(id,{}).get(to,[])

static func fit(c) -> void:
	var cuts: Dictionary = CUTS.get(c.rm.id,{})
	for key in cuts:
		if not c.exits.has(key): continue
		var poly := PackedVector2Array()
		for i in range(0,cuts[key].size(),2): poly.append(Vector2(cuts[key][i],cuts[key][i+1]))
		c.exits[key] = poly

static func paint(c) -> void:
	var w = c.host.world
	match c.rm.id:
		"hub":
			var front := PackedVector2Array(DESK)
			var party: bool = "o186" in c._present
			if party: Stage.person(c,"o186","Рыцарь Двух Фонарей","azure/knight",Rect2(420,74,306,459),Vector2.ZERO,front)
			if "o271" in c._present:
				Stage.person(c,"o271","Крон","company/kron",Rect2(556,79,-334,501) if party else Rect2(460,78,-352,528),Vector2.ZERO,front)
			Stage.person(c,"o146","Тиу","azure/tiu",Rect2(264,122,292,438) if party else Rect2(316,123,302,453),Vector2.ZERO,front)
			if c.host.step("S2.2/M1"):
				Notes.on_desk(c,PackedVector2Array(OPEN),Notes.sheet(),Color("efe1b9"))
				c._spot("o152",PackedVector2Array(OPEN))
			if not c.host.step("S2.2/P1"): c._box("model",819,464,411,151)
			c._box("o147",348,88,56,89)
			c._box("cups",125,445,118,62)
			if not c.host.step("P3/H1"): c._box("o264",811,336,174,101)
		"z25": _book(c)
		"z06": c.approach.draw(c)
		"district":
			c._box("o158",1013,95,149,106)
			if not c.exits.has("z41"): c._box("o153",2,494,365,138)
		"quay":
			if w.has_fact("step:S2.2/N2"): Stage.prop(c,"","azure/quay_empty",Rect2(671.39,244.85,100.28,107.12))
			if w.has_fact("step:L4/24"): Stage.prop(c,"","azure/quay_mill",Rect2(84.98,406.29,111,144.61))
			c._box("o184",518,86,299,129)
			c._box("o161",513,347,109,91)
			if c.host.waves.feedback.has("o161"):
				for p in [Vector2(362,166),Vector2(720,215),Vector2(1124,166)]: c._light(p,Color("79dcff"),19)
			if "o185" in c._present: Stage.person(c,"o185","Крон","company/kron",Rect2(120,85,208,312))

static func _book(c) -> void:
	var h = c.host
	for side in [0,1]:
		var origin := Vector2(214+side*507,86)
		var entries := [["У Тиу","Синяя мастерская","Велена, за колесом","Садовник с Лилового","Крон","Человек Астарима","Бесцветный"],
			["Световой колодец","Третья смена","Смотритель","Варн","Велена","Третья смена","Варн"]]
		for i in 7:
			var p := origin+Vector2(8 if i<5 else 23,i*57)
			c._words(entries[side][i],p,27 if i==0 else 23,SEPIA if i==0 or i==5 else INK)
			if side==1 and (i==3 or (i==6 and h.step("P3/T1"))):
				c.draw_line(p+Vector2(-6,-5),p+Vector2(74,-12),SEPIA,2.4,true)
				c.draw_line(p+Vector2(3,-11),p+Vector2(70,-7),SEPIA,1.3,true)
	if h.step("S2.2/P1"):
		c._words("Это тоже я.    Бесцветный",Vector2(258,516),25,Color("443369"))
	else:
		c._words("Подпись",Vector2(227,516),18,SEPIA)
	c._box("o148",170,318,487,252)
	c._box("o263",704,218,429,264)

static func click(h,id:String,mode:String) -> void:
	match id:
		"o148":
			if not h.complete("S2.2/P1",""): h.tell("Вот и моя первая подпись. У Крона разобрать легче.")
		"o263":
			if not h.complete("P3/P1",""): h.tell("Дважды расписался и оба раза наискось. Варн.")
		"o149","o149.knob": h.view.approach.begin(h)
		"o150": h.tell("Стекло закреплено на оси. А берега искривляются совсем как на Карте Учителя.")
		"o151": h.tell("Ещё чуть-чуть, и на тот берег упадёт первый луч.")
		"model": h.tell("Ух ты. Сколько тут всего вертится! Сначала впишу себя, а то Крон так и простоит тут до вечера.")
		"o147": h.tell("Одна ячейка прозрачная. А за ней воробей. Эй, ты оттуда на меня смотришь?")
		"o152": h.tell("Вон этот изгиб у Учителя повторяется трижды. Один раз у Караванного пролива, потом у Внешней гавани и ещё у Старых пристаней.")
		"cups": h.tell("У одной чашки дрожит ручка. Это ещё что за стук под полом?")
		"o264": h.complete("P3/H1","Два удара. Слышал я уже где-то… Из колодца.")
		"o153": h.tell("Узнаю, вон где подставка для Чертежа стояла. Как у Крона.")
		"o158": h.tell("Как пить дать, эта рыба стоила больше, чем весь дом под ней.")
		"o161": h.tell("Вон три пристани. Корабль уже грузится. А с лодки ещё даже верёвки не сняли.")
		"o184": h.tell("На Лазурном я отсюда вижу отдельные дома. Ничего себе, как близко!")
		_: h.tell("Ничего не вышло.")

static func wave(h, id:String, kind:String) -> void:
	if id=="o150": h.view.approach.expose(h,kind)
	if id=="o161": h.snd.cue("look")

static func use(_h,_id:String,_item:String) -> bool:
	return false
