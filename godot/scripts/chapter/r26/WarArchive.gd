extends RefCounted

## При приближении к летописи на стекле остаются оба её слоя.
## Верхний хранит выход застав, нижний может пополниться при нас.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const War := preload("res://scripts/chapter/r26/War.gd")
const FRAME := Rect2(410,218,460,209)
const ROCKS := Rect2(242,165,796,359)


static func workmen(c,stage) -> void:
	var h = c.host
	var clear: bool = h.world.recall("o232").has("clear") or h.step("L5/G2")
	var age := float(stage.work)
	var moving := age>=0 and age<1.6
	if clear:
		_ledger(c,stage,FRAME)
	if not clear or moving:
		if not clear:
			# Выйти на настил можно с обеих сторон кучи или нажать
			# прямо на завале, где собираются начать разбор.
			c._contour("o232",[231,491,354,299,414,172,751,161,934,229,1064,476,1064,613,837,678,398,678])
		else: c._box("o232",410,218,460,209)
		_clearance(c,age)
	if h.step("L5/28"):
		_visitors(c,stage)
		return
	var approach := smoothstep(.0,.44,age)
	var part := smoothstep(.8,1.66,age)
	if clear and not moving:
		approach = 1
		part = 1
	var feet := Vector2(939,606).lerp(Vector2(722,541),approach).lerp(Vector2(988,555),part)
	if moving: feet.y += 3*sin(age*22)
	var size := Vector2(224,299)*(1.0-.12*approach)
	Stage.person(c,"","","houses/builders",Rect2(feet-Vector2(size.x*.5,size.y),size))


static func _clearance(c,age:float) -> void:
	var stones := Stage.image(c,"houses/debris")
	# За крупным обломком видна сначала верхняя рама, затем оба герба.
	var complete := smoothstep(.32,1.36,age)
	var texture := Rect2(Vector2(0,complete)*stones.get_size(),stones.get_size()*Vector2(1,1-complete))
	var dest := Rect2(ROCKS.position+ROCKS.size*Vector2(0,complete),ROCKS.size*Vector2(1,1-complete))
	if complete < 1:
		c.draw_texture_rect_region(stones,Rect2(dest.position+Vector2(-7,9),dest.size),texture,Color("1a132470"))
		c.draw_texture_rect_region(stones,dest,texture)
	if age>.32 and age<1.56:
		for i in 16:
			var phase := fposmod(age*2.7+.61*i,1.0)
			var pos := dest.position+Vector2(58+43*i,22-61*phase+19*sin(18*age+i))
			var amount := sin(phase*PI)*smoothstep(.32,.54,age)*(1-smoothstep(1.19,1.54,age))
			Surf.glow(c,pos,Vector2(293,159),Color("dccbaf",amount*.55))
			c.draw_line(pos,pos+Vector2(5,-4),Color("ffe0b7",amount*.65),2,true)


static func glass(c,stage) -> void:
	var h = c.host
	_ledger(c,stage,Rect2(0,0,1280,720))
	for id in War.TARGETS.z08:
		var main: bool = id=="o233"
		if not main and not h.step("L5/28"): continue
		var point: Array = War.TARGETS.z08[id]
		var at := Vector2(point[0],point[1])
		c._round(id,at,float(h.waves.FACES[id]))
		var pulse := float(h.waves.feedback.get(id,0))
		if pulse > 0:
			var single: bool = h.waves.partial.has(id)
			var length := .42 if single else 1.15
			var fraction := pulse/length
			Surf.glow(c,at,Vector2(223,161),Color("80bcff" if single else "ffe8b1",.81*fraction))
			Surf.glow(c,at,Vector2(391,25),Color("dae9ff",.52*fraction))
		if main and not h.step("L5/G2"):
			# Два разных отблеска проходят по поверхности линзы.
			for i in 2:
				var pos := at+Vector2(-13+26*i,3+6*sin(2.1*stage.time+i))
				Surf.glow(c,pos,Vector2(37,76),Color("ca8aff" if i==0 else "4faaff",.81))
		if not main and not h.world.recall("o233").has("peace"):
			# При скользящем свете различима нижняя кромка пустой полосы.
			var x := lerpf(332,967,.5+.5*sin(.87*stage.time))
			Surf.glow(c,Vector2(x,584),Vector2(321,19),Color("7ed8ff",.17))


static func _ledger(c,stage,dest:Rect2) -> void:
	var h = c.host
	var wide := dest==FRAME
	if wide: c.draw_texture_rect(Stage.image(c,"houses/z08"),dest,false)
	if not h.step("L5/G2"): return
	var ratio := dest.size/Vector2(1280,720)
	var age := float(stage.reading)
	var progress := smoothstep(.02,1.36,age) if age>=0 else 1.0
	for i in 2:
		var dir := 1-2*i
		var last := Vector2(444.5,189) if i==0 else Vector2(837.5,189)
		var center := last-Vector2(160*dir*(1-progress),0)
		if age>=0: center.y += sin(age*25)*2
		var position := dest.position+center*ratio
		var size := Vector2(327,236)*ratio
		var tint := Color("ffdb8d" if i==0 else "9aeefd")
		Surf.glow(c,position,size*1.35,Color(tint,.29*progress))
		var group := Stage.image(c,"houses/company"+str(i+1))
		c.draw_texture_rect(group,Rect2(position-size*.5,size),false,Color(Color.WHITE,smoothstep(.0,.32,progress)))
	if not h.world.recall("o233").has("peace"): return
	var moment := float(stage.new_page)
	var light := smoothstep(0,.94,moment) if moment>=0 else 1.
	var pair := Stage.image(c,"houses/accord")
	var at := dest.position+Vector2(640,522.5)*ratio
	var span := Vector2(272,237)*ratio
	Surf.glow(c,at,Vector2(697,287)*ratio,Color("ffda84",light*.32))
	c.draw_texture_rect(pair,Rect2(at-span*.5,span),false,Color(Color.WHITE,light))


static func remains(c,stage) -> void:
	var w = c.host.world
	var left: Dictionary = w.recall("o239")
	if w.recall("o232").has("clear"): _ledger(c,stage,FRAME)
	Stage.person(c,"","","houses/builders",Rect2(538,219,210,280))
	for i in 2:
		var house := "left" if i==0 else "right"
		var age := float(stage.unfasten.get(house,2.0)) if left.has(house) else -1.
		var area := Rect2(142+584*i,463,404,104)
		if age<0: c._box("o239."+house,area.position.x,area.position.y-36,404,153)
		var cloth := smoothstep(.56,1.15,age)
		if cloth<1:
			var image := Stage.image(c,"houses/"+("down" if age<0 else "opened")+str(i+1))
			c.draw_texture_rect(image,area,false,Color(Color.WHITE,1-cloth))
		if age>=0 and age<.63:
			Surf.glow(c,Vector2(458+348*i,501),Vector2(119,103),Color("ffd083",.58*(1-age/.63)))
		if cloth>0: _shroud(c,Rect2(128+618*i,483,385,75),i,cloth)


static func _visitors(c,stage) -> void:
	var age := float(stage.time)
	var t := smoothstep(.0,2.4,age)
	var where := Vector2(362,547).lerp(Vector2(600.5,649),t)
	if t < 1: where.y += 2.4*sin(age*12)
	var size := Vector2(293,257)*lerpf(.72,1.,t)
	Stage.person(c,"","","houses/children",Rect2(where-Vector2(size.x*.5,size.y),size))


static func _shroud(c,area:Rect2,i:int,amount:float) -> void:
	var cloth := Stage.image(c,"houses/shroud"+str(i+1))
	c.draw_texture_rect(cloth,Rect2(area.position+Vector2(-7,8),area.size),false,Color("22112f",.37*amount))
	c.draw_texture_rect(cloth,area,false,Color(Color.WHITE,amount))


static func home(c,close:=false) -> void:
	for i in 2:
		var box := Rect2(86+573*i,296,530,102) if close else Rect2(294+348*i,547,326,68)
		_shroud(c,box,i,1)
		if close: c._box("o239.bundle"+str(i),box.position.x,box.position.y,box.size.x,box.size.y)


static func carry(c,age:float) -> void:
	var t := smoothstep(.0,3.8,age)
	var foot := Vector2(503,464).lerp(Vector2(183,283),t)
	var scale_ := lerpf(1.,.51,t)
	var size := Vector2(177,237)*scale_
	if t<1: foot.y += 2*sin(13*age)
	Stage.person(c,"","","houses/builders",Rect2(foot-Vector2(size.x*.5,size.y),size))
	for i in 2:
		var frame := Vector2(177,45)*scale_
		_shroud(c,Rect2(foot+Vector2(-85,-107+41*i)*scale_,frame),i,1)


static func family_walk(c,age:float) -> void:
	if c.in_dialogue("Внучка") or c.in_dialogue("Кровельщик"): return
	var t := smoothstep(.0,4.0,age)
	var foot := Vector2(568,561).lerp(Vector2(643,472),t)
	var size := Vector2(230,202)*lerpf(1.19,.84,t)
	if t<1: foot.y += 2*sin(12*age)
	Stage.person(c,"","","houses/children",Rect2(foot-Vector2(size.x*.5,size.y),size))
