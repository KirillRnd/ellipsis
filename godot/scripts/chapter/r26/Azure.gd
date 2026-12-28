extends RefCounted

const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Sea := preload("res://scripts/chapter/r26/SeaSprites.gd")
const Notes := preload("res://scripts/documents/AstarimNotes.gd")
const PLATES := {
	"z41":"azure/z41",
	"pilots":"azure/pilots","z26":"azure/z26","harbor":"azure/harbor","roads":"azure/roads",
	"wharf":"azure/wharf","z27":"azure/wharf","z28":"azure/z28","strait":"azure/strait",
	"hub":"azure/hub","district":"azure/district","quay":"azure/quay",
	"z06":"azure/z06","z25":"azure/z25",
}
const PORTRAITS := {"Тиу":"azure/tiu","Рыцарь Двух Фонарей":"azure/knight",
	"Проводник":"azure/navigator","Хозяин дока":"azure/dockmaster","Капитан":"azure/captain","Служащий":"azure/clerk"}
const TARGETS := {"z06":{"o150":[427,395,"ss"]},"quay":{"o161":[580,392,"s"]},"z41":{"o156":[640,310,"ff"]},
	"z26":{"windrose":[263,156,"f"],"o178":[261,334,"fs"],"keel":[265,518,"f"]},
	"wharf":{"traffic":[1180,275,"ss"]}}
const ROUTES := {
	"pilots":{
		"quay":[0,240,272,205,"TL","К набережной",-59,[118,333]],
		"line":[1041,163,193,253,"TR","По дороге к мосту",33,[1150,302]],
		"z26":[136,461,461,172,"Z","Книга рейсов"]},
	"harbor":{
		"quay":[0,234,96,359,"TL","Подняться к набережной",-41,[35,389]],
		"roads":[560,327,208,210,"T","По сходням на палубу",-28,[645,465]],
		"wharf":[1096,186,182,154,"TR","К старому доку",61,[1190,255]]},
	"roads":{"harbor":[190,546,872,159,"B","Вернуться к причалу",180]},
	"wharf":{
		"quay":[255,542,616,153,"B","Наверх по мосткам",179],
		"harbor":[0,96,278,311,"TL","К большому кораблю",-49,[167,279]],
		"z27":[396,103,461,276,"Z","Подъёмник старого дока"],
		"z28":[388,369,349,112,"Z","На борт своей лодки"],
		"strait":[439,150,225,199,"T","Выйти в Узкий пролив",1,[552,221]]},
	"strait":{"wharf":[284,558,668,158,"B","Грести назад, к своему причалу",179]},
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
	"pilots":{"z26":[93,635,183,464,546,460,661,636],"line":[1058,154,1183,145,1228,214,1209,316,1157,423,1037,423,1012,373,1095,332]},
	"harbor":{"roads":[483,242,560,244,676,318,857,548,615,566,555,408],
		"quay":[0,205,86,256,104,498,178,581,39,662,0,631],
		"wharf":[1064,289,1100,190,1278,186,1278,387,1137,344]},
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
	if id=="wharf":
		if to=="z27" and w.has_fact("step:S2.2/N2"): return []
		if to=="z28" and w.has_fact("cross:N"): return []
	if id=="pilots" and to=="line" and not w.has_fact("step:S2.2/E2"): return []
	if id=="hub" and to=="d07/entry" and w.has_fact("flag:pane"): return []
	return ROUTES.get(id,{}).get(to,[])

static func fit(c) -> void:
	var cuts: Dictionary = CUTS.get(c.rm.id,{})
	for key in cuts:
		if not c.exits.has(key): continue
		var poly := PackedVector2Array()
		for i in range(0,cuts[key].size(),2): poly.append(Vector2(cuts[key][i],cuts[key][i+1]))
		c.exits[key] = poly

static func paint(c) -> void:
	if c.rm.id=="z41":
		c.paths.draw(c)
		return
	var w = c.host.world
	match c.rm.id:
		"z27","z28","strait","wharf": c.wharf.draw(c)
		"pilots":
			Stage.person(c,"o176","Проводник","azure/navigator",Rect2(311,107,223,474),Vector2.ZERO,
				PackedVector2Array([Vector2(0,464),Vector2(760,464),Vector2(760,720),Vector2(0,720)]))
			c._contour("o179",[791,620,852,374,941,361,1022,381,999,628])
			c.draw_set_transform(Vector2(868,419)-c.position,.075)
			var names := ["Караван","Проводники","Астарим","Келон","Сера"]
			if c.host.step("S2.2/E2"): names.append("Бесцветный")
			for i in names.size(): c._words(names[i],Vector2(-2*i,i*27),17,INK)
			c.draw_set_transform(-c.position)
		"z26": _ships(c)
		"harbor":
			if c.host.step("S2.2/N2"): Stage.prop(c,"","azure/harbor_empty",Rect2(1123.06,215.77,74.26,73.45))
			Stage.person(c,"o162","Служащий","azure/clerk",Rect2(267,201,138,356))
			Stage.person(c,"o163","Капитан","azure/captain",Rect2(920,250,176,355))
			if w.has_fact("cross:W"): Stage.prop(c,"refund","azure/refund",Rect2(374,202,298,397))
			if not c.exits.has("roads"): c._contour("o165",[490,235,570,244,860,563,605,571])
		"roads": c._box("o166",402,44,352,251)
		"hub":
			var front := PackedVector2Array(DESK)
			var party: bool = "o186" in c._present
			if party: Stage.person(c,"o186","Рыцарь Двух Фонарей","azure/knight",Rect2(420,74,306,459),Vector2.ZERO,front)
			if "o271" in c._present:
				Stage.person(c,"o271","Крон","company/kron",Rect2(615,79,-326,489) if party else Rect2(580,78,-352,528),Vector2.ZERO,front)
			Stage.person(c,"o146","Тиу","azure/tiu",Rect2(264,122,292,438) if party else Rect2(316,123,302,453),Vector2.ZERO,front)
			if c.host.step("S2.2/M1"):
				Notes.on_desk(c,PackedVector2Array(OPEN),Notes.sheet(),Color("efe1b9"))
				c._spot("o152",PackedVector2Array(OPEN))
			c._box("o147",348,88,56,89)
			c._box("o187" if "o187" in c._present else "cups",125,445,118,62)
			if not c.host.step("P3/H1") and not c.host.world.has_fact("flag:pane"):
				c._contour("o264",[924,296,994,286,967,419,899,398])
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
			var pulse: float = c.host.waves.feedback.get("o161",0.0)
			if pulse>0:
				# Стекло у западного причала, башня за доком и шпиль Проводников.
				var lights := [Vector2(371,392),Vector2(594,219),Vector2(1146,132)]
				for i in 3:
					var shine := sin(PI*clampf((1.15-pulse-.18*i)/.79,0,1))
					Sea.glow(c,lights[i],Vector2(98,86),Color("71d5ff",shine))
					Sea.glow(c,lights[i],Vector2(42,27),Color("eeffff",shine))
			if "o185" in c._present: Stage.person(c,"o185","Крон","company/kron",Rect2(137,134,176,264))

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
	if h.active_id=="z41":
		h.view.paths.click(h,id)
		return
	if h.active_id in ["wharf","z27","z28","strait"]:
		h.view.wharf.click(h,id,mode)
		return
	match id:
		"o179": h.tell("А вот и я, последним. До моста можно и пешком." if h.step("S2.2/E2") else "Первым вписан Астарим. Тут никто не знает, что он уже не придёт?")
		"o177","o178","o178.folio":
			if h.world.recall("o178").has("visible") and not h.step("S2.2/E2"):
				h.complete("S2.2/E2","")
			elif not h.complete("S2.2/E1","Узнаю, Учитель всегда вот так протыкал бумагу в конце. Рядом клеймо Раковины."):
				h.tell("Чернила заканчиваются у самого сгиба. Под клеймом — Синее стекло и Фиолетовое.")
		"windrose": h.tell("Роза ветров. Впервые её вижу.")
		"keel": h.tell("Ладья. Эти уже ушли.")
		"o165": h.tell("Колёса вытерли две борозды до самых гвоздей. Без груза я поднимусь быстрее.")
		"refund": h.tell("Хорошо, что я ехал бесплатно. Они всерьёз собрались корпеть над этой ведомостью весь день.")
		"o166": h.tell("Впереди ещё шесть. И все со знаком Рахна.")
		"o148":
			if not h.complete("S2.2/P1",""): h.tell("Вот и моя первая подпись. У Крона разобрать легче.")
		"o263":
			if "P3/T1" in h.world.available_events(): h.speech._begin(h.voice.routes._say("P3/T1"))
			elif not h.complete("P3/P1",""): h.tell("Дважды расписался и оба раза наискось. Варн.")
		"o149","o149.knob": h.view.approach.begin(h)
		"o150": h.tell("Стекло закреплено на оси. А берега искривляются совсем как на Карте Учителя.")
		"o151": h.tell("Тиу даже три окошка над мостом вырезал. А Поток вон где, у правой башни.")
		"o147": h.tell("Одна ячейка прозрачная. А за ней воробей. Эй, ты оттуда на меня смотришь?")
		"o152": h.tell("Вон этот изгиб у Учителя повторяется трижды. Один раз у Караванного пролива, потом у Внешней гавани и ещё у Старых пристаней.")
		"cups": h.tell("У одной чашки дрожит ручка. Это ещё что за стук под полом?")
		"o187":
			if h.step("P3/T1"): h.tell("В книге уже зачеркнул. А чашку так и оставил.")
			elif h.step("P3/B6"): h.tell("Тиу всё-таки налил ему чаю. Сейчас скажу. Сейчас.")
			elif h.world.has_fact("flag:pane"): h.tell("Варн внизу. А здесь, у окна, его чай. Даже не тронут.")
			else: h.tell("Одну чашку Тиу поставил у самого окна. Выбрал бы Варн это место? Отсюда все крыши как на ладони.")
		"o264": h.complete("P3/H1","Два удара. Слышал я уже где-то… Из колодца.")
		"o153": h.tell("Узнаю, вон где подставка для Чертежа стояла. Как у Крона.")
		"o158": h.tell("Как пить дать, эта рыба стоила больше, чем весь дом под ней.")
		"o161":
			if h.step("S2.2/N2"): h.tell("Вон три пристани. С моей отсюда и сейчас всю дорогу видно. Красных только башня закрывает.")
			else: h.tell("Вон три пристани. Корабль уже грузится. А с лодки ещё даже верёвки не сняли.")
		"o184": h.tell("На Лазурном я отсюда вижу отдельные дома. Ничего себе, как близко!")
		_: h.tell("Ничего не вышло.")

static func wave(h, id:String, kind:String) -> void:
	if id=="o156": h.view.paths.pulse(h,kind)
	if id=="o150": h.view.approach.expose(h,kind)
	if id=="o161": h.snd.cue("look")
	if id=="o178" and kind=="pair" and not h.world.recall(id).has("visible"):
		h.world.remember(id,{"visible":true})
		h.snd.cue("goal")
		h.tell("Пятая в караване! Дай-ка я ему покажу эту запись.")
		h.sync()
	if id=="traffic" and kind=="pair" and not h.world.recall("o167").has("map"):
		h.world.remember("o167",{"map":true})
		h.tell("Ха, а это гоночная трасса! Белый камень, остров, финиш. Вот бы её пройти.")
		h.sync()

static func use(h,id:String,item:String) -> bool:
	if h.active_id=="z28" and item=="Рулевое весло" and id.begins_with("o172"):
		h.view.wharf.click(h,id,"")
		return h.step("S2.2/N3")
	return false

static func _ships(c) -> void:
	var names := [["Морская звезда","Лоцманская служба","Идёт первой"],["Астарим","Проводник","Ученик идёт со мной"],["Ладья","Бочки, девять мер","Отбыла"]]
	for i in 3:
		var id: String = ["windrose","o178","keel"][i]
		var p := Vector2(264,156+181*i)
		c._round(id,p,78)
		for j in 3:
			c._words(names[i][j],Vector2(352,p.y-31+27*j),23 if j==0 else 19,SEPIA if j==0 else INK)
		if c.host.waves.feedback.has(id): c._light(p,Color("d8c6ff"),68,.66)
	c._box("o177",341,245,269,171)
	if c.host.world.recall("o178").has("visible") or c.host.step("S2.2/E2"):
		c._words("Раковина",Vector2(726,306),27,INK)
		c._words("Пятое место в караване",Vector2(726,354),24,INK)
		c._words("У моста через пролив",Vector2(726,386),22,INK)
		c._box("o178.folio",666,250,432,155)
