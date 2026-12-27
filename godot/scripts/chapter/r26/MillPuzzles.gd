extends RefCounted

const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Hoist := preload("res://scripts/chapter/r26/LilacHoist.gd")

var timer := 0.0
var blind_at := -5.0
var splash := -4.0
var hand := ""
var tip := Vector2.ZERO
const LIGHTS := [
	[Vector2(338,389),Vector2(352,337),Vector2(327,298)],
	[Vector2(791,395),Vector2(759,333),Vector2(736,293)],
	[Vector2(1043,388),Vector2(1058,330),Vector2(1099,282),Vector2(1126,255)]
]
var lit := -10.0
var turned := -10.0
var old_heading := 1

func enter(_h) -> void:
	timer=0.0
	blind_at=-5.0
	splash=-4.0
	hand=""
	lit=-10.0
	turned=-10.0

func tick(h,dt:float) -> void:
	timer+=dt
	if splash>=0 and timer-splash>=1.8:
		splash=-4.0
		if h.world.screen=="z32" and h.world.has_fact("step:L4/O4"):
			h.move("river")
			return
	if splash>=0 or timer-blind_at<=.7 or not hand.is_empty() or h.world.screen in ["d04/entry","d04/mill"]: h.view.queue_redraw()

func panel(h) -> String:
	if h.world.screen=="z07":
		if h.step("L4/K07"): return "azure/z07_hit" if h.world.has_fact("bypass:L4/K07") else "azure/z07_flax"
		if h.world.recall("o200").has("lift"): return "azure/z07_open"
	if h.world.screen=="z33":
		var lid: Dictionary = h.world.recall("o211")
		if h.step("L4/G2"): return "azure/z33_hit_hook" if h.world.has_fact("bypass:L4/G2") else "azure/z33_hook"
		if lid.has("hit"): return "azure/z33_hit"
		if lid.has("open"): return "azure/z33_open"
		if h.world.recall("o210").has("rolled"): return "azure/z33_rolled"
	if h.world.screen=="z32":
		if h.step("L4/O4"): return "azure/z32_drop" if splash>=0 else "azure/z32_flood"
		if h.step("L4/O3"): return "azure/z32_tied"
		if h.world.recall("o204").has("over"): return "azure/z32_thread"
	return ""

func draw(c) -> void:
	match c.rm.id:
		"d04/mill": _signal(c)
		"z31": _gauge(c)
		"z32": _hoist(c)
		"z07":
			if c.host.world.recall("o200").has("lift") and not c.host.step("L4/K07"):
				c._box("collar",154,247,299,375)
			c._box("o200",516,124,354,344)
			c._box("o199",283,520,454,200)
			c._box("o201",385,24,714,556)
		"z33":
			c._contour("o211",[85,274,466,214,785,533,292,638])
			if c.host.step("L4/G2"): return
			c._box("o210",70,146,431,114)
			c._box("capstan",904,380,376,340)
			c._box("hook",473,48,238,245)
			if hand=="hook" and tip.distance_to(Vector2(586,183))>28:
				Hoist.cord(c,Vector2(638,240),tip,17,"lanyard")

func _signal(c) -> void:
	var h = c.host
	var tuning: Dictionary = h.world.recall("o219")
	var success:bool=h.step("L4/G4")
	if tuning.has("heading") or success:
		var i:= 2 if success else int(tuning.heading)
		var facing:=lerpf(old_heading,i,smoothstep(0,.3,timer-turned))-1.0
		var width:=206.0-42.0*absf(facing)
		var dest:=Rect2(641-width*.5+14*facing,337,-width if facing>0 else width,225)
		c.draw_texture_rect_region(Stage.image(c,"azure/beacon"),dest,Rect2(0,0,1086,1184))
		c._box("o218",519,318,247,241)
		if h.waves.feedback.has("o218"):
			c._light(Vector2(642+14*facing,430),Color("7edaff"),67,clampf(h.waves.feedback.o218,0,1))
		if success or timer-lit<3.25:
			for j in LIGHTS[i].size():
				var span:float=[74,54,42,32][j]
				var p:Vector2=LIGHTS[i][j]
				var alpha:=smoothstep(.0,.17,timer-lit-j*.26)
				if not success: alpha*=1.0-smoothstep(2.55,3.25,timer-lit)
				c.draw_texture_rect(Stage.image(c,"azure/d04_lamp"),Rect2(p-Vector2.ONE*span*.5,Vector2.ONE*span),false,Color(1,1,1,alpha))
	c._box("o219",381,524,527,190)
	c._contour("square",[257,129,482,200,522,329,434,508,259,415])
	c._contour("rubble",[562,155,762,156,825,422,795,491,480,486])
	c._contour("gardens",[792,193,1179,128,1108,407,836,520,818,356])

func _aim(h,id:String) -> void:
	if h.step("L4/G4"):
		h.tell("Через сад до самой стены. А пускать машину нужно с баржи.")
		return
	var tuning: Dictionary = h.world.recall("o219")
	if not tuning.has("heading"):
		if id=="square": h.tell("Левый канал от площади. До самой баржи всё видно.")
		elif id=="rubble": h.tell("Завал по самый свод. Вода туда точно не пойдёт.")
		elif id=="gardens": h.tell("Кто-то уже вёдра подставил. А до садов отсюда в гору!")
		else: h.tell("Три риски на ободке. Без маяка мне машину за собой не увести.")
		return
	old_heading=int(tuning.heading)
	var heading := ["square","rubble","gardens"].find(id)
	if heading<0: heading=(old_heading+1)%3
	if old_heading==heading:
		h.tell("На стекле два цвета. На маяке у берега я уже с такими имел дело.")
		return
	turned=timer
	lit=-10
	h.world.remember("o219",{"heading":heading})
	h.snd.cue("latch")

func _gauge(c) -> void:
	var h = c.host
	var level := 565
	if h.step("L4/24"): level=348
	elif h.step("L4/25"): level=460
	elif h.step("L4/26"): level=192
	if h.world.recall("o160").has("past"):
		Stage.prop(c,"","azure/z31_past",Rect2(331.483,98.704,609.378,86.461))
	var k := 720.0/941
	c.draw_texture_rect_region(Stage.image(c,"azure/z31_blue"),Rect2(587.177,level*k,95.694,(645-level)*k),Rect2(0,level-135,125,645-level))
	var rest := 557.0
	if h.world.recall("o159").has("open"): rest*=1-smoothstep(0,.64,timer-blind_at)
	if rest>.1:
		c.draw_texture_rect_region(Stage.image(c,"azure/z31_blind"),Rect2(564.211,97.173,136.268,rest*k),Rect2(0,557-rest,178,rest))
	c._box("o159",546,45,177,639)
	c._box("o160",112,89,423,119)
	c._box("waterline",730,85,364,128)

func _hoist(c) -> void:
	var h = c.host
	var threaded: bool = h.world.recall("o204").has("over")
	if splash>=0:
		var wash := smoothstep(.3,1.56,timer-splash)
		c.draw_texture_rect(Stage.image(c,"azure/z32_flood"),c.rect,false,Color(1,1,1,wash))
		return
	c._contour("o203",[9,387,324,411,312,550,19,677])
	if h.step("L4/O4"): return
	c._box("ring",123,85,199,294)
	c._box("block",525,15,168,250)
	c._box("o205",1091,379,189,191)
	if not h.step("L4/O3"):
		if threaded: c._box("o204",481,211,113,459)
		else: c._contour("o204",[750,274,1012,260,1063,366,863,390,832,536,753,541])
	if hand=="o204":
		var anchor := Vector2(539,590) if threaded else Vector2(812,456)
		if anchor.distance_to(tip)>20:
			Hoist.cord(c,anchor,tip,16,"lanyard")

func click(h,id:String,mode:String) -> void:
	match h.world.screen:
		"d04/mill": _aim(h,id)
		"z07":
			if h.step("L4/K07"):
				h.tell("Разве что по капле. А раньше как из ведра." if h.world.has_fact("bypass:L4/K07") else "Сухо. И в нижней камере теперь не снесёт.")
			elif mode=="pry" and id!="o199":
				h.snd.cue("release")
				h.complete("L4/K07","Немного помял. Зато старую набивку вдавил.",true)
			elif id=="o199":
				h.tell("Вниз, сквозь решётку. Кому-то внизу неплохо так достаётся.")
			elif id=="collar":
				h.world.remember("o200",{})
				h.snd.cue("latch")
			elif not h.world.recall("o200").has("lift"):
				h.world.remember("o200",{"lift":true})
				h.snd.cue("latch")
			else: h.tell("Льняные волокна. Да здесь их всего-то три осталось!")
		"z33":
			var lid:Dictionary = h.world.recall("o211")
			var opened := lid.has("open") or lid.has("hit")
			if h.step("L4/G2"): h.tell("Можно крутить. А лошадей уже нет, я и не заметил.")
			elif id=="hook":
				if not opened: h.tell("Здесь одна цепь. Она к барже, а та, что к затвору, под крышкой.")
				else:
					hand=id
					tip=Vector2(571,179)
			elif id=="o211":
				if opened: h.tell("А вот и вторая цепь. Теперь сюда крюк с баржи.")
				elif mode=="pry":
					h.world.remember("o211",{"hit":true})
					h.snd.cue("release")
				elif h.world.recall("o210").has("rolled"):
					h.world.remember("o211",{"open":true})
					h.snd.cue("latch")
				else: h.tell("На ней вся баржа стоит. Мне пришлось бы их вместе поднимать.")
			elif id=="o210":
				if opened or h.world.recall("o210").has("rolled"): h.tell("Всё. Дальше только вплавь.")
				else:
					h.world.remember("o210",{"rolled":true})
					h.snd.cue("release")
					h.tell("Эй, ещё на один каток! Вот так. Держи!")
			else: h.tell("Если сейчас повернуть, я сдвину баржу. Мне бы затвор.")
		"z31":
			if id=="o159":
				if not h.world.recall(id).has("open"): h.tell("За щитком булькает. Стекло Синее, а под ним деления.")
				elif h.step("L4/26"): h.tell("Ровно до старой полосы. Странно, что ещё никто не привязал лодку к этому крыльцу.")
				elif h.step("L4/24"): h.tell("До прежней черты ещё полстены. Остальное ушло в сады.")
				elif h.step("L4/25"): h.tell("В пределах русла. Мельнице хватит.")
				else: h.tell("А на самом дне её всё-таки немного осталось.")
			elif h.world.recall("o160").has("past"): h.tell("Вот до какой высоты раньше доходила вода. Можно было с лодки прямо в верхние двери заходить.")
			else: h.tell("Полоса уходит через все дома на той же высоте. Плесень, что ли?")
		"z32":
			match id:
				"o203":
					if not h.complete("L4/O2","Плотина. Канал идёт в обход площади с баржей, через улицы, до самой гавани. А вон и наши скамьи под водой!"):
						h.tell("Вода обойдёт баржу и пойдёт прямо в город.")
				"o204":
					hand=id
					tip=Vector2(539,590) if h.world.recall(id).has("over") else Vector2(812,456)
				"block":
					if hand=="o204": _thread(h)
					else: h.tell("А поднимали её через этот блок. Вон как канат выбрал дерево.")
				"ring":
					if h.step("L4/O3"): h.tell("Хороший узел. Пожалуй, теперь вся лодка на нём повиснет.")
					elif h.world.recall("o204").has("over"): h.complete("L4/O3","Всё. Пока держит красный крюк, на кольце никакого веса.")
					else: h.tell("Чуть плечо не вывихнул! Нужен груз потяжелее меня.")
				"o205":
					if h.step("L4/O3") and not h.step("L4/O4"):
						splash=timer
						h.snd.cue("release")
						h.complete("L4/O4","")
					else: h.tell("На ней вся лодка висит. Ослаблю петлю — грохнется оземь.")

func _thread(h) -> void:
	h.world.remember("o204",{"over":true})
	hand=""
	h.snd.cue("latch")
	h.sync()

func drag(h,p:Vector2,up:bool) -> void:
	if hand.is_empty(): return
	tip=p
	if not up: return
	var target: String = h.view.target_at(p)
	var held := hand
	hand=""
	if held=="hook":
		if target=="o211" or p.distance_to(Vector2(450,453))<176:
			h.snd.cue("latch")
			h.complete("L4/G2","Крюк держит. Дождусь, пока они уведут лошадей.",h.world.recall("o211").has("hit"))
		else: h.tell("Снял с баржи. А крепить куда?")
		return
	if not h.world.recall("o204").has("over"):
		if target=="block" or p.distance_to(Vector2(604,174))<125:
			_thread(h)
		elif target=="ring": h.tell("Коротковат. До блока-то дотянется.")
		else: h.tell("Свободный конец. Куда он здесь продевается?")
	elif target=="ring" or p.distance_to(Vector2(225,273))<165:
		h.complete("L4/O3","Всё. Пока держит красный крюк, на кольце никакого веса.")

func wave(h,id:String,kind:String) -> void:
	if id=="o218" and kind=="pair" and not h.step("L4/G4"):
		var tuning:Dictionary = h.world.recall("o219")
		if not tuning.has("heading"): return
		lit=timer
		h.snd.cue("glass")
		if tuning.heading==2: h.complete("L4/G4","")
		return
	if id=="o159" and kind=="wave" and not h.world.recall(id).has("open"):
		blind_at=timer
		h.world.remember(id,{"open":true})
		h.snd.cue("latch")
		h.sync()
	if id=="past" and kind=="pair":
		h.world.remember("o160",{"past":true})
		h.world.remember("o159",{"open":true})
		h.snd.cue("glass")
		h.sync()

func use(h,id:String,item:String) -> bool:
	if item=="Синий маяк" and id=="o219" and not h.world.recall("o219").has("heading"):
		h.world.remember("o219",{"heading":1})
		h.snd.cue("latch")
		return true
	if h.world.screen=="z07" and item=="Лён" and id in ["o200","o201","o199","collar"]:
		h.snd.cue("cloth")
		return h.complete("L4/K07","Крышку на место. Вот, теперь ничего не вымывает.")
	return false
