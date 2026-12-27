extends RefCounted

## У наружной стены игрок освобождает штыри, пока весь вес держат
## канаты. Внутренний проход открывается по действительно сросшейся дуге.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const Model := preload("res://scripts/chapter/r26/CathedralModel.gd")
const Type := preload("res://scripts/ui/UiTypography.gd")
const WHEEL := Vector2(985,239)
const PLANK := Rect2(6,282,1166,505)
const BOLT := Rect2(1214,78,446,794)
const PINS := [Vector2(589,406),Vector2(931,406)]
# Нумерация пролётов от ближайшего к дальнему от окна мастера.
const ENDS := [
	[Vector2(445,344),Vector2(834,344)],
	[Vector2(526,185),Vector2(752,185)],
	[Vector2(511,115),Vector2(769,115)]
]
const CROWN := [Vector2(639,302),Vector2(639,152),Vector2(639,87)]
var first := 0
var time := 0.
var falling := {}
var lower := -10.
var cured := -10.
var clicked := -1
var hit := -10.


func enter(h) -> void:
	first = Model.lane(h.world)


func tick(h,dt:float) -> void:
	time += dt
	if h.world.screen=="d06/rose":
		var at: Vector2 = CROWN[first]
		if h.waves.targets.get("o256",[])!=[at.x,at.y,"ss"]:
			h.waves.targets = {"o256":[at.x,at.y,"ss"]}
	if lower>=0 and time-lower>=2.6:
		lower = -10
		h.snd.cue("wood")
		h.sync()
	h.view.queue_redraw()


func draw(c,glass) -> void:
	match c.rm.id:
		"d06/outside": _pins(c)
		"d06/down": _windlass(c)
		"d06/rose": _vault(c,glass)


func click(h,id:String,mode:String) -> void:
	var w = h.world
	if id=="o251":
		if w.resolve("L6/O1"):
			h.tell("Сто лет. И это только последняя кладка. Давно вы тут.")
		else:
			h.tell("Верхние прутья свежие. А под ними ещё гнездо. И ещё.")
	elif id.begins_with("o260."):
		if not h.step("L6/K09"):
			h.tell("Выдерну леса, а что с птицами будет? Надо посмотреть, на чём гнездо держится.")
			return
		if mode!="pry":
			h.tell("Гнездо на камне. А в эти два кольца залезет даже моя Ковырялка.")
			return
		w.resolve("L6/O1")
		var pin := id.get_slice(".",1)
		var known: Dictionary = w.recall("o260")
		if known.has(pin): return
		known[pin] = true
		w.remember("o260",known)
		falling[pin] = time
		h.snd.cue("latch")
		if known.size()==2: w.resolve("L6/O2")
	elif id=="o261" and w.resolve("L6/O3"):
		lower = time
		h.snd.cue("wood")
	elif id.begins_with("o255."):
		clicked = int(id.get_slice(".",1))
		hit = time
		if clicked!=first:
			h.snd.cue("stone")
			h.tell("Не так загибается. В зеркале первая дуга лежала на другом ребре.")
		elif w.resolve("L6/G2"):
			h.snd.cue("glass")
	elif id=="o256" and not h.step("L6/G3"):
		h.tell("Как на маленькой. Да только по этой дуге я и сам смогу пройти.")


func seal(h,glass) -> void:
	if not h.step("L6/G2") or not h.world.resolve("L6/G3"): return
	h.snd.cue("glass")
	cured = time
	glass.close("o256")
	h.sync()


func _pins(c) -> void:
	var h = c.host
	c._box("o251",239,253,236,163)
	var face := Type.face(600,true)
	for pass_ in 2:
		var tint := Color("f5dabd") if pass_==0 else Color("70503de3")
		c.draw_string(face,Vector2(260,353-pass_*2),"VII · IX",HORIZONTAL_ALIGNMENT_CENTER,180,35,tint)
		c.draw_line(Vector2(293,361-pass_*2),Vector2(412,361-pass_*2),tint,1.5,true)
	var pins := Stage.image(c,"vaults/rigging")
	var memory: Dictionary = h.world.recall("o260")
	for i in 2:
		var part := str(i)
		var loose: bool = h.step("L6/O2") or memory.has(part)
		var dt := time-float(falling.get(part,-1.))
		var pin: Vector2 = PINS[i]
		var point := pin+Vector2(0,27)
		var turn := 0.
		var size := Vector2(62,115)
		if loose:
			var u := clampf(dt/.48,0,1)
			var goal := Vector2(453+371*i,640)
			point = point.lerp(goal,u*u)
			point.x -= 49*sin(u*PI)
			turn = lerpf(0.,2.1-.85*i,u)
			size = size.lerp(Vector2(68,63),u)
		else:
			c._round("o260."+part,point,64)
		Surf.paint(c,pins,BOLT,point+Vector2(-6,7),size,Color("3b190f90"),turn)
		Surf.paint(c,pins,BOLT,point,size,Color.WHITE,turn)


func _windlass(c) -> void:
	var active: bool = c.host.step("L6/O3")
	var age := time-lower
	if not active: c._round("o261",WHEEL,173)
	if lower>=0: c._box("o261.moving",1005,412,265,299)
	var angle := TAU*2*smoothstep(.03,2.52,age)
	if lower>=0: _wheel(c,angle)
	var boards := Stage.image(c,"vaults/rigging")
	for i in 3:
		var t := smoothstep(.09*i,2.19+.13*i,age) if active else .0
		var point := Vector2(162+71*i,382-124*i).lerp(Vector2(159+45*i,564-11*i),t*t)
		var extent := Vector2(1.,.397)*lerpf(307+45*i,77-4*i,t)
		var box := Rect2(point-extent*.5,extent)
		for a in [Vector2(.147,.232),Vector2(.819,.232),Vector2(.071,.386),Vector2(.927,.386)]:
			var to: Vector2 = box.position+extent*a
			var start := Vector2(to.x,0)
			c.draw_line(start,to,Color("50341d"),3.7-t*1.6,true)
			c.draw_line(start+Vector2(1,0),to+Vector2(1,0),Color("eac893"),1.5-t*.64,true)
		c.draw_texture_rect_region(boards,box,PLANK,Color(Color.WHITE,1.-t*.21))


func _wheel(c,angle:float) -> void:
	# Рукоятка обходит ось вместе со спицами. Между спицами виден
	# тот же деревянный фон, что под противоположной частью обода.
	var size := Vector2(138,143)
	var local := PackedVector2Array()
	for i in 64: local.append(Vector2.from_angle(i*TAU/64)*size)
	var crank := PackedVector2Array([Vector2(1038,310),Vector2(1062,303),Vector2(1124,326),
			Vector2(1132,342),Vector2(1121,360),Vector2(1058,342)])
	for part in [crank,local]:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		for q in part:
			var p:Vector2 = q-WHEEL if part==crank else q
			points.append(WHEEL+p.rotated(angle if part==local else 0.))
			uv.append((WHEEL+(-p if part==crank else p))/c.rect.size)
		c.draw_colored_polygon(points,Color.WHITE,uv,c.base)
	var moved := PackedVector2Array()
	var tex := PackedVector2Array()
	for p in crank:
		moved.append(WHEEL+(p-WHEEL).rotated(angle))
		tex.append(p/c.rect.size)
	c.draw_colored_polygon(moved,Color.WHITE,tex,c.base)


func _vault(c,glass) -> void:
	var h = c.host
	var active: bool = h.step("L6/G2")
	var complete: bool = h.step("L6/G3")
	if not active:
		for i in 3:
			for j in 2:
				var p:Vector2 = ENDS[i][j]
				c._round("o255.%d.%d"%[i,j],p,55. if i==0 else 31.)
				Model.emblem(c,p,i,1. if i==0 else .7)
				if clicked==i and time-hit<.38:
					Surf.glow(c,p,Vector2.ONE*81,Color("fff0b0",.64*(1.-(time-hit)/.38)))
		return
	var edge: Vector2 = CROWN[first]
	var tips: Array = ENDS[first]
	var arch := Stage.image(c,"vaults/shards")
	for side in 2:
		var point: Vector2 = tips[side]
		var glow := Vector2(119,87) if first==0 else Vector2(83,58)
		Surf.glow(c,point,glow,Color("83deff",.61+.19*sin(time*3.4)))
		var part := Rect2(Vector2(arch.get_width()*.5*side,0),arch.get_size()*Vector2(.5,1.))
		Surf.paint(c,arch,part,point,glow*.52)
	glass.grow(c,"o256",tips,edge,complete,48. if first==0 else 21.)
	if complete:
		if time-cured<1.14: c._box("o256.growing",847,280,427,179)
		# Вслед за первым стыком выстраиваются соседние. По ближайшей
		# дуге герой идёт в тот же проход, по которому летела птица.
		for i in 3:
			if i==first: continue
			var delay := .63+.38*i
			if time-cured<delay: continue
			var extra := "extra"+str(i)
			if not glass.joins.has(extra) and cured>=0: glass.joins[extra] = cured+delay
			glass.grow(c,extra,ENDS[i],CROWN[i],true,44. if i==0 else 19.)
		if time-cured>1.17:
			c.exits["cat"]=PackedVector2Array([Vector2(414,262),Vector2(1057,259),Vector2(1268,328),
					Vector2(1268,494),Vector2(1011,395),Vector2(418,391)])
	else: c._round("o256",edge,76)
