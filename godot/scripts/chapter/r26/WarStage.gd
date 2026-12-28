extends RefCounted

## Длинные действия оставляют в мире только конечное положение. После
## загрузки сорванная планка не вырастает обратно, как и разбитая дуга.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const War := preload("res://scripts/chapter/r26/War.gd")
const Archive := preload("res://scripts/chapter/r26/WarArchive.gd")
const Type := preload("res://scripts/ui/UiTypography.gd")
const RIGHT := 2

var room := ""
var time := 0.0
var broken := -1.0
var right_first := false
var work := -1.0
var reading := -1.0
var new_page := -1.0
var touch := -1.0
var lift := -1.0
var second := -1.0
var march := -1.0
var marks := {}
var unfasten := {}
var leaves := [0.0,0.0,0.0]
var selected := -1
var bar := 0.0
var all := false


func enter(h) -> void:
	room = h.world.screen
	time = 0.0
	broken = -1
	work = -1
	reading = -1
	new_page = -1
	touch = -1
	lift = -1
	second = -1
	march = -1
	marks.clear()
	unfasten.clear()
	if room=="war":
		if h.step("L5/S1") and h.world.recall("o239").has("left") and h.world.recall("o239").has("right"):
			h.world.resolve("L5/S2")
		if h.step("L5/30") and not h.voice.routes.heard("L5/30"): march = 0
	if room in ["z35","d05/light","d05/dawn"]:
		all = h.world.has_fact("bypass:L5/T1")
		selected = RIGHT if h.step("L5/T1") else int(h.world.recall("o226").get("open",-1))
		for i in 3: leaves[i] = 1.0 if all or i==selected else 0.0
		bar = 1.0 if all else 0.0
	if room=="d05/dawn" and h.voice.routes.heard("war/light"): time = 3.0


func tick(h,dt:float) -> void:
	time += dt
	for id in marks:
		marks[id] = maxf(0,marks[id]-dt)
	for id in unfasten: unfasten[id] += dt
	if broken >= 0:
		if broken < .46 and broken+dt >= .46: h.snd.cue("glass")
		broken += dt
		if broken > 1.26:
			h.move("war")
			return
	if march >= 0: march += dt
	if work >= 0:
		if work < .32 and work+dt >= .32: h.snd.cue("stone")
		if work < .97 and work+dt >= .97: h.snd.cue("wood")
		work += dt
	if lift >= 0: lift += dt
	if touch >= 0:
		touch += dt
		if touch >= .34:
			touch = -1
			h.voice.start_room("z36")
			h.sync()
	if second >= 0: second += dt
	if reading >= 0:
		reading += dt
		if reading > 1.46:
			reading = -1
			h.voice.start_room("z08")
			h.sync()
	if new_page >= 0:
		new_page += dt
		if new_page > 1.1:
			new_page = -1
			h.voice.start_room("z08")
			h.sync()
	if room=="d05/dawn" and time >= 1.36 and h._first_thought("bridge_lit"):
		h.voice.start_room(room)
		h.sync()
	if room=="z35":
		bar = move_toward(bar,1.0 if all else 0.0,dt*2.7)
		for i in 3:
			leaves[i] = move_toward(leaves[i],1.0 if (all and bar>.36) or selected==i else 0.0,dt*2.15)
	h.view.queue_redraw()


func break_relics(h,id:String) -> void:
	if broken < 0 and h.world.resolve("L5/O1"):
		right_first = id!="o223"
		broken = 0
		h.snd.cue("stone")


func shutter(h, id:String, mode:String) -> void:
	if h.step("L5/T1"):
		h.tell("Теперь луч как раз на обоих забралах.")
		return
	if id=="o227":
		if mode=="pry" and h.complete("L5/T1","",true):
			h.snd.cue("latch")
			all = true
		else:
			h.tell("Вот за что они все цепляются. А сквозь петлю хоть целую руку просунь.")
		return
	var index := int(id.get_slice(".",1))
	selected = -1 if index==selected else index
	h.world.remember("o226",{"open":selected})
	h.snd.cue("wood")
	if selected==RIGHT: h.complete("L5/T1","")


func draw(c) -> void:
	match room:
		"war": _square(c)
		"z34": _relics(c)
		"d05/entry": _entry(c)
		"d05/light": _gallery(c)
		"d05/dawn": _morning(c)
		"z35": _windows(c)
		"z36": _latch(c)
		"d05/helm": _helm(c)
		"d05/workers": Archive.workmen(c,self)
		"d05/remains": Archive.remains(c,self)
		"z08": Archive.glass(c,self)


func _entry(c) -> void:
	var fire := Vector2(779,314)
	Surf.glow(c,fire,Vector2(222,180),Color("ffb849",.24+.07*sin(time*11)+.04*sin(time*15)))
	var w = c.host.world
	if c.host.step("L5/S1"):
		Archive.carry(c,time)
	elif c.host.step("L5/G1") and (not War.guards(w) or w.recall("o231").has("order")):
		Stage.person(c,"","","houses/builders",Rect2(504,261,116,155))
		Surf.glow(c,Vector2(166,109),Vector2(798,582),Color("ffde89",.29))
	elif not w.cleared("d05/A1"):
		var count := mini(2,w._s.survivors.get("d05/A1",w.data.combat.arenas["d05/A1"].roster).size())
		var sentinel := Stage.image(c,"houses/first")
		for i in count:
			var foot := Vector2(1148-93*i,390+66*i)
			var size := Vector2(71,115)*(1.0+i*.26)
			Stage.shadow(c,sentinel,Rect2(foot-Vector2(.5,1)*size,size),foot)
			Surf.paint(c,sentinel,Rect2(Vector2.ZERO,sentinel.get_size()),foot-Vector2(0,size.y*.5),
				size,Color("b1b8cf"),0,true)
	c._box("o298",137,353,216,157)


func _windows(c) -> void:
	if not all:
		c._contour("o227",[110,537,580,537,602,496,683,496,697,536,1170,536,1170,580,110,580])
	for i in 3:
		var x := 322 + 318*i
		var slide := smoothstep(.0,1.0,leaves[i])
		var y := 264-260*slide
		var bounds := Rect2(x-143,y,286,281)
		Stage.prop(c,"","houses/shutter",bounds,3)
		if not c.host.step("L5/T1"):
			c._box("o226."+str(i),x-143,y,286,281)
		if slide>0:
			var source := Vector2(x,479)
			var daybreak := smoothstep(.15,.55,slide)
			Surf.glow(c,source,Vector2(429,194),Color("ffb261",.37*daybreak))
			var stripe := PackedVector2Array([source-Vector2(108,0),source+Vector2(108,0),
					source+Vector2(62,241),source+Vector2(-218,241)])
			var colors := PackedColorArray([Color("ffdf8a",.09*daybreak),Color("ffdf8a",.15*daybreak),
					Color("ffd371",.025*daybreak),Color("ffd371",.014*daybreak)])
			c.draw_polygon(stripe,colors)
	if bar<1.0:
		var lever := Stage.image(c,"houses/bar")
		c.draw_set_transform(Vector2(640,536)-c.position,.13*bar)
		c.draw_texture_rect(lever,Rect2(-530,-39+72*bar,1060,77),false,Color(Color.WHITE,1-bar))
		c.draw_set_transform(-c.position)


func _helm(c) -> void:
	var opened: bool = c.host.world.recall("o238").has("open")
	for i in 2:
		var exposed: bool = c.host.step("L5/S1") if i==0 else opened
		var rect := Rect2(-353,287,983,259) if i==0 else Rect2(646,287,987,256)
		var texture := "opened" if exposed else "down"
		Stage.prop(c,"","houses/"+texture+str(i+1),rect,6)
	if not opened:
		c._round("o238",Vector2(829,375),83)
	elif second >= 0 and second < .6:
		Surf.glow(c,Vector2(829,375),Vector2(192,139),Color("ffe8a6",.54*(1-second/.6)))


func _square(c) -> void:
	var h = c.host
	var settled: bool = h.step("L5/30")
	if not h.step("L5/29"):
		Stage.prop(c,"","houses/roofers",Rect2(531,65,161,71))
		c._box("o222",525,66,167,84)
	if h.step("L5/28"): Archive.family_walk(c,time)
	if settled and march>=0 and march<3.6:
		var t := smoothstep(.0,3.6,march)
		var dest := Rect2(Vector2(344,264).lerp(Vector2(15,299),t),Vector2(271,277).lerp(Vector2(164,168),t))
		dest.position.y += 3*sin(march*14)
		Stage.person(c,"","","houses/neighbours",dest)
	if not h.step("L5/G3") or settled or h.step("L5/29"):
		_speaker(c,"o221","Внучка","heir",Rect2(181,247,89,268),Vector2(200,309))
		_speaker(c,"o221","Кровельщик","roofer",Rect2(1004,226,98,286),Vector2(1083,296))
	if not settled and not h.step("L5/29"):
		_speaker(c,"o221","Дед","grandfather",Rect2(248,255,170,292),Vector2(288,321))
		_speaker(c,"o221","Бабка","grandmother",Rect2(884,266,138,284),Vector2(992,346))
	var table := Stage.image(c,"houses/z34")
	var scale_ := table.get_size()/Vector2(1280,720)
	c.draw_texture_rect_region(table,Rect2(346,564,588,64),Rect2(Vector2(78,95)*scale_,Vector2(1118,496)*scale_))
	if settled:
		Stage.prop(c,"","houses/broken",Rect2(346,567,579,56),2)
	elif h.step("L5/29"):
		Archive.home(c)
	else:
		Stage.prop(c,"","houses/arc",Rect2(371,566,249,56),2)
		Stage.prop(c,"","houses/relief",Rect2(679,565,209,59),2)
		_glass_marks(c,true)


func _glass_marks(c,wide:bool) -> void:
	for id in marks:
		var data: Array = War.TARGETS[room][id]
		var at := Vector2(data[0],data[1])
		var glow := smoothstep(0,1.4,marks[id])
		var span := Vector2(144,70) if wide else Vector2(180,184)
		Surf.glow(c,at,span,Color("d4adff",glow*.91))
		if glow<=0: continue
		var first: bool = id=="o223"
		# Вспыхивает тот же герб, что по краям летописи и на рукаве.
		var record := Stage.image(c,"houses/z08")
		var size := Vector2(32,43) if wide else Vector2(59,79)
		var line := PackedVector2Array([Vector2(-31,-45),Vector2(-5,-52),Vector2(0,-57),
			Vector2(31,-44),Vector2(30,26),Vector2(0,51),Vector2(-30,25)])
		var uv := PackedVector2Array()
		var shape := PackedVector2Array()
		for p in line:
			shape.append(at+p*size/Vector2(62,108))
			uv.append((Vector2(83 if first else 1198,342)+p)/Vector2(1280,720))
		c.draw_colored_polygon(shape,Color(1.6,1.55,2.1,glow),uv,record)
		if wide:
			Surf.glow(c,Vector2(288,321) if first else Vector2(992,346),Vector2(94,103),Color("eacaff",glow*.79))
		else:
			Surf.glow(c,at,span*.52,Color("fff6ff",glow*.89))


func _relics(c) -> void:
	if c.host.step("L5/29"):
		Archive.home(c,true)
		return
	var done: bool = c.host.step("L5/O1")
	var halfway := broken >= 0 and broken < .46
	var first := not done or (halfway and right_first)
	var other := not done or (halfway and not right_first)
	if first:
		Stage.prop(c,"","houses/arc",Rect2(126,162,474,363),7)
		_inscription(c)
		if not done: c._box("o223",107,154,503,383)
	if other:
		Stage.prop(c,"","houses/relief",Rect2(726,135,397,407),6)
		if not done: c._box("o224",712,124,422,441)
	if done:
		var pieces := Stage.image(c,"houses/broken")
		var cut := 984.0/pieces.get_width()
		var x := cut if first else 0.0
		var k := (cut if other else 1.0)-x
		c.draw_texture_rect_region(pieces,Rect2(76+1098*x,127,1098*k,427),
				Rect2(pieces.get_size()*Vector2(x,0),pieces.get_size()*Vector2(k,1)))
		if broken>=0:
			for i in 2:
				var age := broken-i*.46
				if age < 0 or age > .42: continue
				var p := Vector2(922 if (i==0)==right_first else 367,316)
				Surf.glow(c,p,Vector2(474,270),Color("ffdc87",.8*(1-age/.42)))
				for j in 17:
					var v := Vector2.from_angle(j*2.4)*float(138+17*j)
					var pos := p+v*age+Vector2(0,460)*age*age
					c.draw_line(pos,pos+v*.028,Color("fff2bb",1-age/.42),2.6,true)
	else:
		_glass_marks(c,false)
		if "o225" in c._present: c._box("o225",553,272,195,181)


func _speaker(c,id:String,who:String,source:String,dest:Rect2,badge:=Vector2.ZERO,ink:=Color.WHITE) -> void:
	if c.in_dialogue(who): return
	var sprite := Stage.image(c,"houses/"+source)
	Stage.shadow(c,sprite,dest,Vector2.ZERO)
	c.draw_texture_rect(sprite,dest,false,ink)
	# За одним разговором стоят две семьи. Маска каждого участника
	# принадлежит его изображению, даже если у них общий номер сцены.
	if badge==Vector2.ZERO:
		c.focus.offer(id,sprite,dest,0,"houses/"+source,who)
	else:
		var emblem := PackedVector2Array()
		var radius := 18 if dest.size.x >= 123 else 14
		for i in 12: emblem.append(badge+Vector2.from_angle(i*TAU/12)*radius)
		c.focus.actor(id,"houses/"+source,dest,sprite,who,[emblem])
		var speaking: bool = c.host.step("L5/G2") and not c.host.step("L5/G3") and not c.host.world.has_fact("result:L5")
		var emblem_id := ("o234." if speaking else "o222.") + source
		c._round(emblem_id,badge,radius)


func _morning(c) -> void:
	var h = c.host
	var arriving := smoothstep(.08,1.31,time)
	var amber := Color("ffd783")
	var left := Vector2(326,225)
	var right := Vector2(948,225)
	Surf.glow(c,left,Vector2(177,208),Color(amber,.39+.09*sin(time*12.7)))
	Surf.glow(c,right,Vector2(144,155),Color("b1d6ff",.45+.08*cos(time*13)))
	Surf.glow(c,Vector2(988,287),Vector2(1855,1420),Color(amber,.21*arriving))
	var shine := Rect2(0,0,1280,720)
	# Узкая полоса потока по камню двух забрал. При сорванной планке
	# видны и оба соседних луча, прошедшие мимо знака встречи.
	var positions := [365,432,501] if all else [501]
	for y in positions:
		var edge := Vector2(1280.0*(1.0-arriving),y-12.+24*arriving)
		var src := Vector2(1280,y-12)
		var destination := edge.lerp(src,.5)
		var opacity := .63 if y==501 else .31
		Surf.glow(c,destination,Vector2(2130.0*arriving,141),Color(amber,.64*arriving),-.02)
		if arriving>.02:
			var brush := PackedVector2Array([src-Vector2(0,34),src+Vector2(0,34),edge+Vector2(0,19),edge-Vector2(0,19)])
			var uv := PackedVector2Array()
			for p in brush: uv.append(p/shine.size)
			c.draw_colored_polygon(brush,Color(1.76,1.5,1.05,opacity*arriving),uv,c.base)
			c.draw_line(src,edge,Color(amber,.27*arriving),45,true)
	if arriving>=.61:
		for x in [535,750]:
			Surf.glow(c,Vector2(x,501),Vector2(155,103),Color("fff1a7",.56*arriving))
	c._box("o228",350,394,574,136)
	if h.step("L5/G3"):
		_speaker(c,"o235","Внучка","heir",Rect2(377,137,94,283),Vector2.ZERO,Color("c5cce0"))
		_speaker(c,"o235","Кровельщик","roofer",Rect2(795,126,101,292),Vector2.ZERO,Color("c5cce0"))
	var living: Array = h.world._s.survivors.get("d05/A4",[])
	for i in 2:
		var id := "o229" if i==0 else "o230"
		var who := "Первый старший" if i==0 else "Второй старший"
		if "d05/A4/elders"+str(i+1) in living:
			_speaker(c,id,who,"first" if i==0 else "second",
				Rect2(112,177,242,393) if i==0 else Rect2(930,174,234,396))
		elif not c.in_dialogue(who):
			var body := Rect2(15,518,511,135) if i==0 else Rect2(753,518,512,133)
			var sprite := Stage.image(c,"houses/down"+str(i+1))
			c.draw_texture_rect(sprite,Rect2(body.position+Vector2(-6,8),body.size),false,Color("150d1c73"))
			c.draw_texture_rect(sprite,body,false)
			c.focus.offer(id,sprite,body,0,"down"+str(i+1),who)
	if War.guards(h.world) and not h.world.recall("o231").has("order"):
		c.inspect_passage("o231","d05/workers")
		if h.step("L5/G1"):
			Surf.glow(c,Vector2(1138,178),Vector2(148,185),Color(amber,.38+.13*sin(time*3)))


func _latch(c) -> void:
	var open: bool = c.host.step("L5/S1")
	var held: bool = c.host.step("L5/K1")
	var at := Vector2(824,336)
	var pin := Vector2(889,289)
	var raised := smoothstep(.02,.49,lift) if lift >= 0 else (1.0 if open else .0)
	if open:
		c.draw_texture_rect(Stage.image(c,"houses/z36_open"),c.rect,false)
		if raised < 1:
			var shape := PackedVector2Array([Vector2(492,171),Vector2(706,4),Vector2(772,144),
				Vector2(793,249),Vector2(865,264),Vector2(896,290),Vector2(865,319),
				Vector2(795,307),Vector2(672,348),Vector2(581,227)])
			var angle := deg_to_rad(76)*raised
			var turn := Transform2D(angle,pin-pin.rotated(angle))
			var bounds := PackedVector2Array([Vector2.ZERO,Vector2(1280,0),c.rect.size,Vector2(0,720)])
			for part in Geometry2D.intersect_polygons(turn*shape,bounds):
				var uv := PackedVector2Array()
				var back := turn.affine_inverse()
				for vertex in part: uv.append((back*vertex)/c.rect.size)
				c.draw_colored_polygon(part,Color.WHITE,uv,c.base)
	else:
		c._contour("o237",[505,168,702,7,789,255,931,229,947,347,789,359,680,345])
		c._box("o236",824,352,251,314)
		c._box("o236.bone",62,291,226,207)
	var grip := smoothstep(0,.3,touch) if touch >= 0 else (1.0 if held else 0.0)
	var pos := at.lerp(Vector2(777,256),grip) + Vector2(174,501)*smoothstep(.0,.92,raised)
	if pos.y < 720:
		var hand := Stage.image(c,"houses/glove")
		var visible := Vector2(285,minf(538,720-pos.y))
		c.draw_texture_rect_region(hand,Rect2(pos,visible),Rect2(Vector2.ZERO,hand.get_size()*visible/Vector2(285,538)))


func _gallery(c) -> void:
	var scale_ := .551
	var sky := Stage.image(c,"houses/z35")
	var pixels := sky.get_size()/Vector2(1280,720)
	var offset := Vector2(621,151)-Vector2(155,0)*scale_
	var living: Array = c.host.world._s.survivors.get("d05/A4",[])
	for i in 2:
		if "d05/A4/elders"+str(i+1) in living:
			Stage.prop(c,"","houses/first" if i==0 else "houses/second",
					Rect2(170,285,53,86) if i==0 else Rect2(310,285,51,86),3)
		else:
			Stage.prop(c,"","houses/down"+str(i+1),Rect2(151+141*i,376,98,26),2)
	var wall := Rect2(Vector2(155,0)*pixels,Vector2(970,577)*pixels)
	c.draw_texture_rect_region(sky,Rect2(621,151,534,318),wall)
	# Та же стенка в зуме и на общем плане. Луч доходит до стыка
	# камней даже при промахе, в этом случае узор остаётся тёмным.
	for i in 3:
		var x := 322 + 318*i
		var point := offset+Vector2(x,264)*scale_
		var dest := Rect2(point,Vector2(286,281)*scale_)
		dest.position.x -= dest.size.x*.5
		dest.position.y -= 260*scale_*leaves[i]
		c.draw_texture_rect(Stage.image(c,"houses/shutter"),dest,false)
		if leaves[i]<.5: continue
		Surf.glow(c,point+Vector2(0,104),Vector2(303,158),Color("ffb869",.48))
		var y := 325+24*i
		var reach := smoothstep(.0,.68,time)
		var strip := PackedVector2Array([Vector2(421,y-9),Vector2(421,y+9),
				Vector2(421-342*reach,y+11),Vector2(421-342*reach,y-6)])
		if reach > .02:
			c.draw_colored_polygon(strip,Color("ffd983",.35))
			Surf.glow(c,Vector2(272,y),Vector2(538,59),Color("ffde86",.56*reach))
			if i==RIGHT:
				for x2 in [228,311]:
					Surf.glow(c,Vector2(x2,y),Vector2(91,75),Color("ffffd2",.74*reach))
	if not all: Stage.prop(c,"","houses/bar",Rect2(offset+Vector2(110,497)*scale_,Vector2(1060,77)*scale_))


func _inscription(c) -> void:
	# Две половины надписи проходят по латунному ободу и прерываются
	# у герба. Их можно прочесть, не вызывая комментария.
	var center := Vector2(366,431)
	var font := Type.face(600,true)
	for side in 2:
		var words := "НА ПЕРВОМ СВЕТУ" if side==0 else "ОТКРОЮ ЛИЦО"
		var start := 3.09 if side==0 else 5.13
		var end := 4.29 if side==0 else 6.32
		c.draw_arc(center,182,start,end,42,Color("552f1be2"),23,true)
		var sheen := Color("f5cb79")
		var glint := smoothstep(.0,1.42,marks.get("o223",0))
		for i in words.length():
			var a := lerpf(start,end,(i+.5)/words.length())
			var pos := center+Vector2.from_angle(a)*182
			c.draw_set_transform(pos-c.position,a+PI*.5)
			c.draw_string(font,Vector2(-12,7),words[i],HORIZONTAL_ALIGNMENT_CENTER,24,17,Color("32190f"))
			c.draw_string(font,Vector2(-12,6),words[i],HORIZONTAL_ALIGNMENT_CENTER,24,17,sheen.lerp(Color.WHITE,glint))
	c.draw_set_transform(-c.position)
