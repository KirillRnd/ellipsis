extends RefCounted

const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const ORDER := [0,4,3,1]
const PAIRS := [[0,3],[2,1]]
const THRONE := Rect2(575,57,364,348)
const SCREEN := Rect2(971,57,317,307)
var moving_at := -5.0
var touched_at := -5.0
var opened_at := -5.0
var selected := -1
var fresh := false

func reset() -> void:
	fresh = false
	moving_at = -5
	touched_at = -5
	opened_at = -5
	selected = -1

func paint(c) -> void:
	var w = c.host.world
	match c.rm.id:
		"races":
			var open: bool = w.recall("o120").get("open",false)
			if open:
				var portion := .13+.87*smoothstep(0,.82,c.clock-touched_at)
				Stage.prop(c,"","lilac/awning",Rect2(94,58,249,88*portion))
			else: Stage.prop(c,"","lilac/furled",Rect2(94,55,249,15))
			c._box("o120",83,51,261,223)
			if "o119" in c._present:
				Stage.person(c,"o119","Младший сын","lilac/son",Rect2(755,311,121,304))
		"court": _hall(c)
		"z05": _chest(c)

func _hall(c) -> void:
	var h = c.host
	var w = h.world
	var away: bool = h.step("L3/S2") or h.step("L3/G3")
	var rolling: bool = h.step("L3/O1") and not away
	var movement := smoothstep(.34,1.52,c.clock-moving_at) if rolling else 0.0
	var opened := smoothstep(0,1.0,c.clock-opened_at) if w.recall("o125").has("visible") else 0.0
	if rolling and movement>=1:
		Stage.prop(c,"","lilac/bier_empty",Rect2(1016,323,247,71))
		Stage.prop(c,"","lilac/king",Rect2(716,208,83,181))
	else:
		Stage.prop(c,"","lilac/bier",Rect2(1016-256*movement,306,247,88))
	var cover := smoothstep(.0,.45,c.clock-moving_at) if rolling else 0.0
	if cover>0:
		_curtain(c,THRONE,cover*(1-opened))
	_curtain(c,SCREEN,1-.87*cover)
	if not rolling:
		Stage.prop(c,"","lilac/chock",Rect2(1008,367,57,28))
		c._round("o124",Vector2(1030,383),43)
		c._box("o124.cover",979,60,293,293)
	elif opened<1: c._box("o125.curtain",592,82,261,249)
	Stage.prop(c,"o125","lilac/bell",Rect2(888,324,52,87))
	c._round("o122",Vector2(818,293),43)
	if "o121" in c._present:
		Stage.person(c,"o121","Орум","lilac/orum",Rect2(430,286,121,283))
		Stage.person(c,"o121.daughter","Старшая дочь","lilac/daughter",Rect2(581,299,109,275))
		Stage.person(c,"o121.son","Младший сын","lilac/son",Rect2(703,300,108,271))
	if h.step("L3/O2"):
		Stage.person(c,"court.clerk","Писец","lilac/scribe",Rect2(506,323,84,225))
		Stage.prop(c,"court.line","lilac/queue",Rect2(323,334,195,204))
	var sails: bool = w.recall("o123").has("sails")
	Stage.prop(c,"o123","lilac/sails" if sails else "lilac/model",Rect2(42,413,159,175))
	if h.step("L3/S1"): Stage.prop(c,"","lilac/case_open",Rect2(236,479,170,123))
	else: Stage.prop(c,"","lilac/case_closed",Rect2(237,528,168,69))
	if h.step("L3/K1"):
		Stage.prop(c,"","lilac/schedule",Rect2(101,592,1097,105))
		c.exits.z05 = PackedVector2Array([Vector2(189,469),Vector2(415,471),Vector2(417,593),Vector2(1196,593),Vector2(1196,692),Vector2(102,692),Vector2(102,591),Vector2(201,591)])
	else: Stage.prop(c,"","lilac/roll",Rect2(128,590,165,33))
	if c.host.waves.feedback.has("o124"):
		var glow := Color("9bddff",.52*c.host.waves.feedback.o124)
		for y in [387,397]: c.draw_line(Vector2(843,y),Vector2(1021,y),glow,2,true)

func _curtain(c,box:Rect2,portion:float) -> void:
	if portion<=0: return
	var sprite := Stage.image(c,"lilac/curtain")
	var size := Vector2(box.size.x*portion,box.size.y)
	c.draw_texture_rect_region(sprite,Rect2(box.end-size,size),Rect2(Vector2.ZERO,sprite.get_size()*Vector2(portion,1)))

func _chest(c) -> void:
	var h = c.host
	var w = h.world
	var m: Dictionary = w.recall("o130")
	var opened: bool = h.step("L3/S1")
	Stage.prop(c,"o123","lilac/sails" if w.recall("o123").has("sails") else "lilac/model",Rect2(67,94,276,304))
	if not h.step("L3/K1"):
		Stage.prop(c,"o126","lilac/roll",Rect2(55,485,452,90))
	else:
		Stage.prop(c,"o127","lilac/schedule",Rect2(36,456,565,149))
		if h.step("L3/G1"):
			c._words("Личный приём. На месте.",Vector2(89,434),24,Color("752331"))
	if not opened:
		Stage.prop(c,"o128","lilac/case_closed",Rect2(603,205,507,208))
		return
	Stage.prop(c,"","lilac/case_open",Rect2(606,87,498,367))
	var seals := Stage.image(c,"lilac/seals")
	if h.step("L3/S2"):
		if fresh:
			for i in 2:
				c.draw_texture_rect_region(seals,Rect2(701+i*222,496,121,121),Rect2(512,i*256,256,256))
			c._box("impressions",693,476,370,145)
		return
	for i in 4:
		var number: int = ORDER[i]
		var row := 0 if i in [0,3] else 1
		var made: bool = m.get("assembled",[]).has(row)
		if made and i in [0,2]: continue
		var rect := Rect2(627+125*i,492-(18 if i==selected else 0),113,113)
		if made:
			if m.get("printed",[]).has(row): number = row*3+2
			else:
				c.draw_texture_rect_region(seals,Rect2(rect.position+Vector2(12,-44),Vector2(85,89)),Rect2(0,256*row,256,256))
		c.draw_texture_rect_region(seals,rect,Rect2(256*(number%3),256*floorf(number/3.0),256,256))
		c._box("o130."+str(i),rect.position.x,rect.position.y-35,113,158)

func click(h,id:String,mode:String) -> void:
	var w = h.world
	match id:
		"o120": h.tell("Лучшая ложа на всём ипподроме. И ни одной лошади туда не затащишь.")
		"o122": h.tell("Да он здесь прямо ногтями выскреб маленький корабль.")
		"o123": h.tell("Оба паруса поднялись! Осталось вырезать руль. Что ж он не закончил?" if w.recall("o123").has("sails") else "С одного борта даже поручни выточены. А второй так и не достроили.")
		"o124.cover": h.tell("Снизу колёса торчат. А по полу след до самого трона.")
		"o124":
			if mode=="pry" and h.complete("L3/O1",""):
				moving_at = h.view.clock
				h.snd.cue("pry")
			else: h.tell("Вон что мешает. Стопор влез под самое колесо.")
		"o125.curtain":
			if h.view.clock-moving_at<1.6: return
			w.remember("o125",{"visible":true})
			opened_at = h.view.clock
			h.snd.cue("cloth")
		"o125":
			if w.recall("o125").has("visible") and h.complete("L3/O2",""):
				h.snd.cue("win")
				h.voice.start_room("court")
			else: h.tell("Этим звонком начинают приём. Открыли бы сперва занавес.")
		"o126":
			if not h.complete("L3/K1",""):
				if h.step("L3/P2"): h.tell("Младшему бы это показать. Он на ипподроме?")
				elif h.step("L3/P3"): h.tell("В четыре утра уже на ногах. А сестра его во сколько встаёт?")
				else: h.tell("«Распорядок дня государя». В четыре утра! Я бы уже на первой строчке заснул.")
		"o127":
			if not h.complete("L3/G1","Лично выслушивать горожан. На месте! А если этим местом будет её мастерская?"):
				h.tell("Столько дел за день я и придумать бы не смог.")
		"o128":
			if not h.complete("L3/S1","",mode=="pry"): h.tell("Две застёжки. На каждой по гербу, а ключа нет ни одного.")
		"impressions": h.tell("Звезда и якорь. Те же знаки над окнами на площади.")
		"court.line","court.clerk": h.tell("Похоже, я был последним, кто хотел услышать его ответ.")
		_:
			if id.begins_with("o130."): _pair(h,int(id.get_slice(".",1)))

func _pair(h,i:int) -> void:
	var m: Dictionary = h.world.recall("o130")
	var row := 0 if i in [0,3] else 1
	if not m.has("assembled"): m = {"assembled":[],"printed":[]}
	if m.printed.has(row): return
	if m.assembled.has(row):
		m.printed.append(row)
		h.snd.cue("use")
	elif selected==-1:
		selected = i
		h.snd.cue("take")
	elif PAIRS[row].has(selected) and i!=selected:
		m.assembled.append(row)
		selected = -1
		h.snd.cue("latch")
	else:
		selected = -1
		h.snd.cue("blocked")
	h.world.remember("o130",m)
	if m.printed.size()==2:
		fresh = true
		h.complete("L3/S2","Звезда в одну канцелярию, якорь в другую. Возьму оттиски с собой на площадь.")

func wave(h,id:String) -> void:
	var w = h.world
	match id:
		"o123": w.remember("o123",{"sails":true})
		"o120":
			if not w.recall("o120").has("open"): touched_at = h.view.clock
			w.remember("o120",{"open":true})
	h.sync()
