extends RefCounted

## One mechanical state, seen at two scales. The hook, cheek and axle keep
## their coordinates while the copper grip and the bore travel together.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const AXLE := Vector2(487,324)
const TAB := Vector2(486,515)
const RING := Vector2(934,423)
const STAPLE := Vector2(1070,431)
const HOOK := Vector2(798,282)
const POINTS := ["o111","o111.staple","o112","o113","o113.hole"]
var drag_id := ""
var held := ""
var moved := false
var press := Vector2.ZERO
var reach := Vector2.ZERO
var wheel := 0.0
var turn_at := -5.0
var turning := false
var release_at := -5.0
var uncover_at := -5.0

func enter(h) -> void:
	held = ""
	drag_id = ""
	turn_at = -5
	release_at = -5
	uncover_at = -5
	wheel = PI if h.step("S1.2/S2") or h.world.recall("o113").get("aligned",false) else 0.0

static func part(c, which: String, box: Rect2, pivot: Vector2, angle: float, flipped:=false) -> void:
	c.draw_set_transform(pivot-c.position,angle,Vector2(-1,1) if flipped else Vector2.ONE)
	c.draw_texture_rect(Stage.image(c,"lilac/"+which),Rect2(box.position-pivot,box.size),false)
	c.draw_set_transform(-c.position)

static func cord(c, a: Vector2, b: Vector2, width: float, texture:="chain") -> void:
	var strand := Stage.image(c,"lilac/"+texture)
	if a.distance_to(b)<1.0: return
	if strand.get_width() > strand.get_height():
		c.draw_set_transform(a-c.position,(b-a).angle())
		c.draw_texture_rect(strand,Rect2(0,-width*.5,a.distance_to(b),width),false)
		c.draw_set_transform(-c.position)
		return
	c.draw_set_transform(a-c.position,(b-a).angle()-PI*.5)
	var length := a.distance_to(b)
	var stretch := length/maxf(1,round(length/(width*strand.get_height()/strand.get_width())))
	for i in roundi(length/stretch):
		c.draw_texture_rect(strand,Rect2(-width*.5,i*stretch,width,stretch+1),false)
	c.draw_set_transform(-c.position)

func market(c) -> void:
	var h = c.host
	var down: bool = h.world.has_fact("flag:span_down")
	var spread: float = smoothstep(0,1.48,c.clock-release_at) if down else 0.
	var angle := deg_to_rad(52)*(1.-spread)
	part(c,"leaf",Rect2(456,137,185,57),Vector2(472,165),-angle)
	part(c,"leaf",Rect2(793,137,185,57),Vector2(809,165),angle,true)
	for x in [440,777]:
		Stage.prop(c,"","lilac/pulley",Rect2(x,134,64,62))
	if h.step("S1.2/S4"):
		Stage.prop(c,"march","lilac/march",Rect2(443,25,334,123))
	Stage.prop(c,"merchants","lilac/merchants",Rect2(744,397,222,164))
	if not c.exits.has("town"):
		c._contour("lower_street",[530,342,733,342,750,476,671,567,456,559])
	Stage.prop(c,"","lilac/hoist",Rect2(119,359,280,154))
	part(c,"drum",Rect2(164,379,99,99), Vector2(213.5,428.5),wheel)
	Stage.prop(c,"","lilac/tab",Rect2(204,461,19,39))
	Stage.prop(c,"","lilac/pulley",Rect2(276,355,41,40))
	var hooked: bool = h.step("S1.2/K04")
	var pivot := Vector2(314,373)
	if hooked:
		cord(c,pivot,Vector2(338,433),6)
		part(c,"eye",Rect2(334,430,14,25),Vector2(341,442),-.40)
	else:
		var left: float = h.waves.feedback.get("loop",0.0)
		var sway := .19*sin(4*PI*(1-left/1.15))*left/1.15
		cord(c,pivot,pivot+Vector2(0,54).rotated(sway),6)
		part(c,"eye",Rect2(306,423,16,29),pivot,sway)
	Stage.prop(c,"","lilac/hook",Rect2(279,404,15,15))
	Stage.prop(c,"","lilac/pin",Rect2(207,461,13,16) if h.step("S1.2/S2") else Rect2(280,404,13,43))
	Stage.prop(c,"","lilac/bracket",Rect2(339,435,45,33))
	var weight := 277.0+77*spread
	cord(c,Vector2(83,192),Vector2(83,weight+13),11)
	cord(c,Vector2(126,192),Vector2(138,364),11)
	part(c,"pulley",Rect2(79,169,53,51),Vector2(105,194),-3.*spread)
	Stage.prop(c,"","lilac/weight",Rect2(56,weight,55,76))
	var opened: bool = h.step("S1.2/S1")
	var t: float = smoothstep(0,.52,c.clock-uncover_at) if opened else 0.0
	Stage.prop(c,"","lilac/canopy",Rect2(0,315,304-247*t,139))
	Stage.prop(c,"","lilac/canopy",Rect2(320+102*t,314,154-100*t,139))
	Stage.prop(c,"","lilac/rail",Rect2(0,305,476,21))
	if opened: c._box("o110",44,weight-19,74,119)
	else: c._box("o109",0,301,473,162)
	if not down: c._box("span",414,21,445,185)

func zoom(c) -> void:
	var h = c.host
	var caught: bool = h.step("S1.2/K04")
	var fixed: bool = h.step("S1.2/S2")
	var phase := smoothstep(0.0,.62,c.clock-turn_at)
	var theta := wheel
	if phase<1.0:
		theta = PI*phase if turning else .42*sin(PI*phase)
	cord(c,Vector2(610,161),Vector2(814,62),21)
	var grip := RING
	if caught: grip = STAPLE
	elif held=="o111" and moved: grip = reach.clamp(Vector2(889,269),Vector2(1157,503))
	var target := grip+Vector2(-22,-45) if caught else grip-Vector2(0,55)
	cord(c,Vector2(934,132),target,24)
	part(c,"pulley",Rect2(752,35,194,188),Vector2(849,129),-theta*1.6)
	part(c,"drum",Rect2(265,102,444,444),AXLE,theta)
	Stage.prop(c,"","lilac/tab",Rect2(446,474,80,158))
	Stage.prop(c,"","lilac/hook",Rect2(768,252,60,62))
	part(c,"eye",Rect2(grip-Vector2(33,62),Vector2(66,124)),grip,-.40 if caught else 0.)
	Stage.prop(c,"","lilac/bracket",Rect2(1011,400,206,149))
	if caught:
		c.draw_set_transform(grip-c.position,-.40)
		var eye := Stage.image(c,"lilac/eye")
		c.draw_texture_rect_region(eye,Rect2(-33,0,66,62),Rect2(0,eye.get_height()*.5,eye.get_width(),eye.get_height()*.5))
		c.draw_set_transform(-c.position)
	var pending: bool = h.world.recall("o112").get("lifted",false)
	var ring := Vector2(486,470) if fixed else (Vector2(697,465) if pending else HOOK)
	if held=="o112" and moved: ring = reach-Vector2(0,132)
	var anchor := Vector2(731,369)
	var middle := (ring+anchor)*.5+Vector2(0,25)
	cord(c,anchor,middle,12,"lanyard")
	cord(c,middle,ring,12,"lanyard")
	var pin := Rect2(460,455,52,62) if fixed else Rect2(ring-Vector2(30,29),Vector2(60,194))
	Stage.prop(c,"","lilac/pin",pin,3)
	if not fixed:
		var place := Vector2(697,465) if pending else HOOK
		c._box("o112",place.x-48,place.y-38,96,214)
	c._round("o113.hole",TAB,61)
	c._round("o113",AXLE,219)
	c._box("o111",880,336,113,179)
	c._box("o111.staple",1004,368,232,193)
	if not held.is_empty() and not moved:
		c._light(HOOK if held=="o112" else RING,Color("ffdaa0"),61,.48)

func click(h, id:String) -> void:
	var w = h.world
	if h.active_id=="market":
		match id:
			"o109":
				if h.complete("S1.2/S1",""): uncover_at = h.view.clock
				else: h.tell("Хозяева успели занять даже мостовую.")
			"o110":
				if w.mark("flag:span_down"):
					release_at = h.view.clock
					h.snd.cue("move")
					h.sync()
				elif w.has_fact("flag:span_down"): h.tell("Пролёт лёг ровно. Теперь дозор пропустит их над лавками.")
				else: h.tell("Груз тянет цепь. А с другого конца барабан ходит вхолостую.")
			"span": h.tell("Оба конца одной улицы. А под ней ещё одна, с лавками.")
			"lower_street":
				if w.has_fact("flag:span_down"):
					h.tell("Теперь и снизу можно пройти. Надо позвать дозор, пока лавочники не подняли мост.")
				else:
					h.tell("Через рынок и я пройду, и ещё человек пять. А весь их обоз… Ну да, для него тут вторая улица. Над головами.")
			"march": h.tell("Шумят, как на той стороне стены. Только теперь у меня с потолка сыплется штукатурка.")
			"merchants": h.tell("Ни один не смотрит вверх. Отсюда турнир плохо виден, что ли?")
		return
	if h.step("S1.2/S2"):
		h.tell("Теперь не провернётся. Осталось отпустить противовес снаружи.")
		return
	if id in ["o111","o112"] and (id!="o111" or not h.step("S1.2/K04")):
		held = id if held != id else ""
		drag_id = held
		press = h.pointer
		moved = false
		h.snd.cue("take")
		return
	if id=="o111.staple" and held=="o111":
		_attach(h)
	elif id=="o113.hole" and (held=="o112" or w.recall("o112").get("lifted",false)):
		_lock(h)
	elif id in ["o113","o113.hole"]:
		if not h.step("S1.2/K04"):
			h.tell("Гляди-ка, петля закачалась. Цепь до скобы достанет.")
			return
		turn_at = h.view.clock
		turning = h.world.recall("o112").get("lifted",false)
		h.snd.cue("move")
		if turning:
			wheel = PI
			held = ""
			w.remember("o113",{"aligned":true})
		else: h.tell("Под нагрузкой откатывается. Зря я обе руки на рукоять положил.")
	elif id=="o111.staple": h.tell("Скоба намертво вбита в камень.")
	else: h.tell("Цепь натянулась.")

func _attach(h) -> void:
	if h.complete("S1.2/K04",""):
		h.snd.cue("latch")
		held = ""
		turning = false
		turn_at = h.view.clock

func _lock(h) -> void:
	if wheel<3. or h.view.clock-turn_at<.4:
		h.tell("Одно отверстие прямо передо мной. Второе сейчас наверху.")
		return
	if h.complete("S1.2/S2","Стало как влитое. Теперь можно спустить груз."):
		h.snd.cue("latch")
		held = ""

func drag(h, p:Vector2, up:bool) -> void:
	if drag_id=="": return
	reach = p
	moved = moved or press.distance_to(p)>15
	if not up: return
	var selected := drag_id
	drag_id = ""
	if held=="o112":
		h.world.remember("o112",{"lifted":true})
		if moved and p.distance_to(TAB)<99: _lock(h)
	elif held=="o111" and moved and p.distance_to(STAPLE)<111: _attach(h)
	moved = false
	if selected=="o112": h.sync()
