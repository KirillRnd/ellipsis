extends RefCounted

## У каждого рабочего места свои жесты. В сохранение попадают положения
## вещей и сделанная работа, в кадре остаются жест и текущая волна.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const Ledge := preload("res://scripts/chapter/r26/CathedralLedge.gd")
const Court := preload("res://scripts/chapter/r26/CathedralSky.gd")
const Glass := preload("res://scripts/chapter/r26/CathedralGlass.gd")
const Suspension := preload("res://scripts/chapter/r26/CathedralModel.gd")
const Flowers := preload("res://scripts/chapter/r26/CathedralFlowers.gd")
const Works := preload("res://scripts/chapter/r26/CathedralWorks.gd")
const Sample := preload("res://scripts/chapter/r26/CathedralSample.gd")
const Mould := preload("res://scripts/chapter/r26/CathedralMould.gd")
var room := ""
var time := 0.
var nave: Court
var ledge: Ledge
var light: Glass
var model: Suspension
var flowers: Flowers
var works: Works
var sample: Sample
var mould: Mould
var opening := -3.


func enter(h) -> void:
	room = h.world.screen
	time = 0
	opening = -3.
	nave = Court.new() if room=="cat" else null
	ledge = Ledge.new() if room in ["d06/A4","d06/A5"] else null
	light = Glass.new() if room in ["glass","z38","d06/rose"] else null
	model = Suspension.new() if room in ["glass","z38"] else null
	if model: model.enter(h)
	flowers = Flowers.new() if room=="z37" else null
	works = Works.new() if room in ["d06/outside","d06/down","d06/rose"] else null
	if works: works.enter(h)
	sample = Sample.new() if room=="z39" else null
	if sample: sample.enter(h)
	mould = Mould.new() if room=="d06/mould" else null
	if mould: mould.enter(h)


func tick(h,dt:float) -> void:
	time += dt
	if nave:
		nave.tick(h,dt)
		return
	if light: light.tick(h,dt)
	if model: model.tick(dt)
	if flowers: flowers.tick(h,dt)
	if works: works.tick(h,dt)
	if sample: sample.tick(h,dt)
	if mould: mould.tick(h,dt)
	if room in ["d06/entry","d06/lift","d06/nest","z09"] or ledge or light: h.view.queue_redraw()


func draw(c) -> void:
	match room:
		"cat": nave.draw(c)
		"d06/entry": _entry(c)
		"d06/lift": _lift(c)
		"d06/nest","z09": _nest(c,room=="z09")
		"glass": _yard(c)
		"z38": model.paint(c,light)
		"z37": flowers.draw(c)
		"d06/A4","d06/A5": ledge.draw(c,room=="d06/A5",time)
		"d06/outside","d06/down","d06/rose": works.draw(c,light)
		"z39": sample.draw(c)
		"d06/mould": mould.draw(c)


func click(h,id:String,mode:String) -> void:
	match room:
		"cat": nave.click(h,id)
		"glass":
			if id=="o243": h.tell("В шнурке вот тут узел. А в зеркале ровно на его месте острие арки.")
		"z37": flowers.click(h,id,mode)
		"z38": model.click(h,id)
		"d06/entry":
			if id=="rope": h.tell("Конец заделан в кольцо. Привяжусь, хватит как раз до середины. А там что?")
			else: h.tell("Вон он, цветок! А мастер где? Неужели это та крапинка, что только что сдвинулась?")
		"d06/lift":
			if id=="o248.fastener": h.tell("Крепления лесов проходят сквозь камень. А гайки-то снаружи.")
			if id=="o248.pulley": h.tell("Один груз идёт вниз, другой как раз поднимается. И оба над самым проходом.")
			if id in ["o248","o248.wheel"] and h.world.resolve("L6/P2"):
				opening=time
				h.snd.cue("wood")
		"z09":
			if id=="o249": h.tell("Глянь, внизу одно гнездо под другим. А она ещё прут несёт.")
			if id=="o250" and h.step("L6/K09") and h.complete("pickup/o250","Срослись. А я сперва подумал, что это целое стекло."):
				h.snd.cue("glass")
		"d06/outside","d06/down","d06/rose": works.click(h,id,mode)
		"z39": sample.click(h,id,mode)
		"d06/mould": mould.click(h,id)


func drag(h,p:Vector2,released:bool) -> void:
	if flowers: flowers.drag(h,p,released)
	if sample: sample.drag(h,p,released)
	if mould: mould.drag(h,p,released)
	if room=="z38": model.drag(h,p,released)


func wave(h,id:String,kind:String) -> void:
	if id.begins_with("o241") and nave and not h.world.has_fact("result:L6"): nave.pulse = time
	if id=="o244" and light and kind=="wave": light.shoots[id]=time
	if room=="z38" and kind=="pair": model.contact(h,id,light)
	if id=="o256" and kind=="pair" and works: works.seal(h,light)


func use(h,id:String,item:String) -> bool:
	if flowers: return flowers.use(h,id,item)
	if item in ["Роза","Осколки"] and room=="z38" and not h.step("L6/M1"):
		h.tell("Этот ободок мешает. Положу на верстак, одной рукой не получится.")
		return true
	return false


func _entry(c) -> void:
	var beam := PackedVector2Array([Vector2(295,421),Vector2(1185,298),Vector2(1186,320),Vector2(294,463)])
	if c.exits.has("d06/A1"):
		c.exits["d06/A1"] = PackedVector2Array([Vector2(270,390),Vector2(1242,245),Vector2(1247,369),Vector2(281,500)])
	c._box("o299",492,148,280,149)
	c._contour("rope",[18,584,93,546,199,570,282,658,213,719,0,719])
	var second := fposmod(time,5.1)
	var wing := Rect2(18,42,673,491) if floori(time*8)%2==0 else Rect2(709,10,521,534)
	var swoop := Vector2(1027,23).lerp(Vector2(358,749),second*.42)
	_shadow(c,beam,"combat/swifts",wing,swoop,Vector2(253,172),-2.45)
	var block := Vector2(657+44*sin(time*2.7),344+147*sin(time*2.46))
	_shadow(c,beam,"combat/rigging",Rect2(534,515,460,466),block,Vector2(126,127),.14)


func _shadow(c,beam:PackedVector2Array,name_:String,crop:Rect2,where:Vector2,size:Vector2,angle:float) -> void:
	var bounds := Rect2(-size*.5,size)
	var corners := PackedVector2Array([bounds.position,bounds.position+Vector2(size.x,0),bounds.end,bounds.end-Vector2(size.x,0)])
	var pose := Transform2D(angle,where)
	for overlap in Geometry2D.intersect_polygons(pose*corners,beam):
		if overlap.size()<3: continue
		var uv := PackedVector2Array()
		var image := Stage.image(c,name_)
		var project := pose.affine_inverse()
		for p in overlap:
			var local := (project*p-bounds.position)/size
			uv.append((crop.position+local*crop.size)/image.get_size())
		c.draw_colored_polygon(overlap,Color("14142cb5"),uv,image)


func _lift(c) -> void:
	var latched: bool = not c.host.step("L6/P2")
	var part := Rect2(534,515,460,466)
	var blocks := Stage.image(c,"combat/rigging")
	for i in 2:
		var y := 319+102*sin(time*1.6+i*PI)
		var point := Vector2(308+119*i,y)
		Surf.paint(c,blocks,part,point+Vector2(-6,8),Vector2.ONE*114,Color("14142ca9"))
		Surf.paint(c,blocks,part,point,Vector2.ONE*114,Color.WHITE,.05*sin(time*1.9))
	var t := smoothstep(.08,1.3,time-opening) if not latched else 0.
	var ladder := Stage.image(c,"vaults/ladder")
	var a := Vector2(148,654)
	var b := Vector2(304,587)
	# Секции разворачиваются по очереди вокруг первой перекладины.
	# Удалённые ступени видны в сильном ракурсе из-под лебёдки.
	var midpoint := a.lerp(b,.5)
	var folded := Vector2(62,71)
	var bottom := Vector2(208,485)
	var previous_left := a
	var previous_right := b
	for i in 4:
		var v := float(i+1)/4.
		var u := float(i)/4.
		var turn := smoothstep(.18*i,.44+.18*i,t)
		var depth := lerpf(1.,.26,v)
		var center := midpoint.lerp(bottom,pow(v,.61))+folded*(1-turn)
		center.y = lerpf(midpoint.y+folded.y-i*4,center.y,turn)
		var span := (b-a)*.5*lerpf(1.,depth,turn)
		var left := center-span
		var right := center+span
		if absf((left-previous_left).cross(previous_right-previous_left))>1.:
			var shape := PackedVector2Array([previous_left,previous_right,right,left])
			var uv := PackedVector2Array([Vector2(0,u),Vector2(1,u),Vector2(1,v),Vector2(0,v)])
			c.draw_colored_polygon(shape,Color.WHITE,uv,ladder)
		previous_left=left
		previous_right=right
	if latched:
		c._contour("o248",[98,640,330,546,424,658,311,718,121,718])
		c._box("o248.pulley",248,182,251,282)
		c._box("o248.wheel",675,69,199,314)
		c._box("o248.fastener",876,40,58,250)
	else:
		c.exits["glass"]=PackedVector2Array([Vector2(110,449),Vector2(263,379),Vector2(328,600),Vector2(144,691)])


func _nest(c,near:bool) -> void:
	Stage.prop(c,"","vaults/empty",Rect2(64,155,506,410) if near else Rect2(392,170,219,176),7)
	if not c.host.step("pickup/o250"):
		var arch := Rect2(162,224,309,172) if near else Rect2(435,199,130,73)
		Stage.prop(c,"","vaults/shards",arch,3)
		Surf.glow(c,arch.get_center(),arch.size*1.1,Color("5bbdff",.37+.17*sin(4*time)))
		if near: c._contour("o250",[143,335,308,194,491,324,475,417,151,417])
	Stage.prop(c,"","vaults/hatchlings",Rect2(693,176,508,415) if near else Rect2(718,161,215,175),7)
	if near: c._round("o249",Vector2(938,372),229)
	var bird := Stage.image(c,"vaults/swift")
	var t := 1. if near or c.host.world.has_fact("visited:z09") else smoothstep(.0,1.62,time)
	var p := Vector2(627,204) if near else Vector2(277,138).bezier_interpolate(Vector2(375,87),Vector2(482,149),Vector2(673,155),t)
	p.y += (4.-2.*t)*sin(time*6.)
	var extent := Vector2(332,359) if near else Vector2(207,222)*lerpf(.72,1.,t)
	Surf.glow(c,Vector2(p.x+5,467 if near else 293),Vector2(215,67),Color("171427",.42*t),-.08)
	Surf.paint(c,bird,Rect2(Vector2.ZERO,bird.get_size()),p,extent,Color.WHITE,-.12*(1.-t)+.03*sin(time*3.))


func _yard(c) -> void:
	var h = c.host
	if h.step("L6/P2") and not h.world.has_fact("result:L6"):
		var ladder := Stage.image(c,"vaults/ladder")
		var visible := Rect2(370,0,87,269)
		c.draw_texture_rect(ladder,visible,false)
		Stage.prop(c,"","vaults/ladder",Rect2(370,254,87,227),5)
	model.paint(c,light,true)
	c._box("o243",488,382,439,45)
	Stage.person(c,"o242","Витражист","vaults/glazier",Rect2(434,342,132,302))
	var swapped: bool = h.world.recall("o244").get("swap",false)
	Flowers.ornament(c,1 if swapped else 0,Vector2(855,531),Vector2(182,57))
	Flowers.ornament(c,0 if swapped else 1,Vector2(1068,509),Vector2(163,55))
	light.grow(c,"o244",[Vector2(917,521),Vector2(1027,506)],Vector2(969,482),false)
	if not h.step("L6/K1"):
		Stage.prop(c,"","vaults/rosette",Rect2(930,554,87,29),3)
