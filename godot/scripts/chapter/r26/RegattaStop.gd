extends RefCounted

const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Sea := preload("res://scripts/chapter/r26/SeaSprites.gd")
const PLATES := {
	"road":"azure/road","start":"azure/start","z29":"azure/z29",
	"d08/A9":"combat/racestart","d08/A10":"combat/raceisland","d08/A11":"combat/racefinish"
}
const PORTRAITS := {"Судья":"azure/judge","Синий":"azure/blues"}
const MARKS := [Rect2(1139,279,39,41),Rect2(986,287,34,36),Rect2(864,293,30,31)]
const TARGETS := {"start":{"o190":[681,387,"s"],"race_marks":[1003,305,"s"],
	"square":[1159,299,"s"],"star":[879,309,"s"]}}
const ROUTES := {
	"road":{"district":[235,598,820,122,"B","К мастерским",180],
		"start":[572,330,162,200,"T","По ступенькам к трибунам",4,[644,411]]},
	"start":{"road":[154,551,320,168,"BL","Наверх по спуску",-154],
		"line":[207,196,184,238,"TL","К мосту под аркой",-26,[295,324]],
		"z29":[0,174,181,300,"Z","Трасса у трибун",0,[83,299]],
		"d08/A9":[782,342,488,112,"TL","Оттолкнуться от причала",-64,[893,403]],
		"d09/entry":[738,12,184,189,"TR","По лестнице в обсерваторию",26,[826,109]]}
}

static func exit_at(id:String, to:String, w) -> Array:
	if id=="start" and w.has_fact("step:S1.3/O4") and to!="d09/entry": return []
	return ROUTES.get(id,{}).get(to,[])

static func _marks(c, rects:Array) -> void:
	var marks := Stage.image(c,"azure/race_marks")
	var side := marks.get_width()/3.0
	for i in 3:
		c.draw_texture_rect_region(marks,rects[i],Rect2(i*side,0,side,marks.get_height()))

static func paint(c) -> void:
	var h = c.host
	var chosen: bool = h.world.has_fact("flag:ready")
	match c.rm.id:
		"road":
			_marks(c,[Rect2(1092,408,96,112),Rect2(870,415,52,66),Rect2(753,418,30,39)])
			_marks(c,[Rect2(1175,306,23,24),Rect2(1061,299,21,22),Rect2(958,294,19,20)])
			c._box("o189",1084,393,118,144)
			c._box("marks",857,399,79,111)
			if h.step("0.4.4/P2") and not h.step("0.4.4/P3"):
				Stage.person(c,"","","azure/knight",Rect2(282,217,219,329))
				Stage.person(c,"","","company/kron",Rect2(400,212,-263,395))
		"start":
			if h.step("S1.3/O4"):
				_finish(c)
				return
			_marks(c,MARKS)
			var pulse: float = h.waves.feedback.get("race_run",0.0)
			if pulse>0:
				for i in 3:
					var peak := sin(PI*clampf((1.15-pulse-.29*i)/.57,0.0,1.0))
					var post: Vector2 = MARKS[i].get_center()
					var water := Vector2(post.x,429-i*24)
					Sea.glow(c,post,Vector2(70,70),Color("aeebff",peak))
					Sea.glow(c,water,Vector2(134,58),Color("62d8ff",peak))
					Sea.paint(c,Sea.SPRAY,Sea.GLINT,water,Vector2(83,41),Color("defaff",peak))
			if h.world.has_fact("item:Лодка"):
				Stage.prop(c,"","azure/start_moored",Rect2(779.33,446.08,500.67,273.92))
				c._contour("o276",[821,455,1087,491,1266,595,1279,720,905,720,824,595])
			if chosen:
				Stage.person(c,"","","azure/knight",Rect2(330,142,221,332))
				Stage.person(c,"o283","Крон","azure/kron_start",Rect2(456,124,305,496))
			elif h.step("0.4.4/P3") and not h.step("0.4.4/P4"):
				Stage.person(c,"","","azure/knight",Rect2(321,127,241,362))
				Stage.person(c,"","","company/kron",Rect2(476,141,-273,410))
			var up := 1.0 if chosen else smoothstep(0.0,2.4,c.clock-c.flag_at)
			var y := lerpf(223,36,up)+up*90.0*sin(PI*pulse/1.15)
			Stage.prop(c,"","azure/start_flag",Rect2(659,y,200,113))
			c._box("o190",660,y,200,113)
			c._round("drum",Vector2(681,387),35)
		"z29":
			var ink := Color("593322")
			c._words("Кубок Проводников",Vector2(705,132),36,ink)
			c._words("Лучший круг     Крон",Vector2(716,217),30,ink)
			c._words("  I     Белый камень",Vector2(718,294),26,ink)
			c._words(" II     Остров",Vector2(718,347),26,ink)
			c._words("III     Мост",Vector2(718,400),26,ink)
			for i in 3: c._words(["0:18,22","0:36,03","0:54,91"][i],Vector2(993,294+i*53),24,ink)
			c._words("Старт отменён",Vector2(771,536),38,Color("902c21"))
			c._box("o191",119,66,489,600)
			c._box("record",697,73,453,496)

static func _finish(c) -> void:
	var h = c.host
	if not h.voice.routes.heard("S1.3/23"):
		Stage.person(c,"","","azure/wounded",Rect2(216,82,560,315))
		if not c.in_dialogue("Судья"):
			Stage.person(c,"o278","Судья","azure/judge",Rect2(831,57,185,420))
			Stage.prop(c,"","azure/ribbon",Rect2(837,204,62,121))
		return
	if not c.in_dialogue("Крон"):
		Stage.prop(c,"","azure/start_kron",Rect2(370.526,147.673,574.163,572.327))
	c._contour("o283",[514,420,604,266,702,179,770,179,811,346,912,379,910,423,816,432,863,637,660,656,653,507,406,480])
	if h.step("S2.3/O1"):
		var plate := "azure/start_forward" if h.step("S2.3/O2") else "azure/start_light"
		if not c.in_dialogue("Рыцарь Двух Фонарей"):
			if c.in_dialogue("Крон"): plate+="_alone"
			Stage.prop(c,"",plate,Rect2(644.593,0,635.407,720))
		c._contour("o284",[892,290,962,105,943,47,1071,7,1162,37,1227,463,958,471,938,340,979,268])
	Stage.person(c,"","","azure/wounded",Rect2(220,145,380,214))

static func click(h,id:String,_mode:String) -> void:
	match id:
		"o189","marks": h.tell("Квадрат, развилка, звезда. И на той стороне так же. Интересно, за сколько я до звезды догребу?")
		"o190","drum": h.tell("Поставили на завод. Трибуны пустые, а флажок вон как исправно ходит.")
		"o191","record":
			if not h.complete("0.4.4/I1",""):
				h.tell("Гонку отменили. Результат Крона всё равно висит. Меньше минуты на весь круг!")
		"o276":
			if h.step("S1.3/O1"): h.move("d08/A9")
			elif not h.complete("S1.3/O1",""): h.tell("Моя красавица. Вёсла на месте. Кто со мной?")

static func wave(h,_id:String,_kind:String) -> void:
	if h.step("S1.3/O4") or h.waves.feedback.has("race_run"): return
	h.waves.feedback["race_run"] = 1.15
	h.snd.cue("look")

static func use(_h,_id:String,_item:String) -> bool:
	return false
