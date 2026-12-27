extends RefCounted

## Координаты в 1280 × 720, как у LocalStage. Время сцены останавливается
## в меню. Движение за стеклом продолжается при смене общего плана на КП-10.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const T := ResonatorGameplayRules.METRONOME_PERIOD
const SECOND_KNOCK := .325
const ANSWER := .79
const GOLD := Color("ffcb41")
const BASE := Rect2(65,193,1150,348)
const AMBER := Vector2(715,324)
const PINS := [Vector2(556,425),Vector2(885,251)]
const DOOR := Rect2(888,50,286,515)
const VIEW := ["z10","d07/pane"]

var room := ""
var time := 0.0
var flight := 0.0
var door := -1.0
var tap := -1.0
var salute := -1.0
var taken := -1.0


func enter(h) -> void:
	if not (room in VIEW and h.world.screen in VIEW): flight = .54
	room = h.world.screen
	time = 0.0
	door = -1.0
	tap = -1.0
	salute = -1.0
	taken = -1.0


func tick(h, dt: float) -> void:
	if h.speech.visible: return
	var old := time
	time += dt
	match room:
		"d07/pane", "z10":
			flight += dt
			if tap >= 0:
				if tap < ANSWER and tap+dt >= ANSWER: h.snd.cue("knock")
				tap += dt
				if tap > 1.56: tap = -1
			if door >= 0:
				door += dt
				if door >= .67:
					h.move("d07/talk")
					return
		"d07/talk":
			if not h.voice.routes.heard("P3/I1"): return
			if salute < 0: salute = 0
			salute += dt
			if salute >= .85:
				h.move("d07/B6")
				return
		"d07/still":
			if not _waiting_for_answer(h): return
			if old < .14 and time >= .14: h.snd.cue("stone")
			if old < 1.22 and time >= 1.22: h.snd.cue("bell")
			if time >= 1.93:
				h._first_thought("well_silent")
				h.voice.start_room(room)
				h.sync()
		"z40":
			if taken < 0: return
			if taken < .19 and taken+dt >= .19: h.snd.cue("glass")
			taken += dt
			if taken > .65: taken = -1
	h.view.queue_redraw()


func slide(h) -> void:
	if door < 0:
		door = 0
		h.snd.cue("stone")


func _waiting_for_answer(h) -> bool:
	return not h.voice.routes.heard("P3/R1") and not h.model.s.get("thoughts",{}).has("well_silent")


func knock(h) -> void:
	if tap < 0 and "o266" in h.world.visible_objects():
		tap = 0
		h.snd.cue("knock")


func remove_center(h) -> void:
	# Высвобождение обеих защёлок — одно действие. При закрытии крупного
	# плана во время движения вставка уже в инвентаре.
	if taken < 0 and not h.step("P3/P5") and h.complete("P3/P5",""):
		taken = 0


func landing(c) -> void:
	var pivot := Vector2(596,-2)
	var angle := deg_to_rad(8) * sin(time * 2.85)
	var wick := pivot + Vector2(0,215).rotated(angle)
	var pulse := .92 + .055*sin(time*11) + .025*cos(time*14.3)
	Surf.glow(c,wick,Vector2(390,341),Color(GOLD,.19*pulse))
	c.draw_set_transform(pivot-c.position,angle)
	c.draw_texture_rect(Stage.image(c,"well/lamp"),Rect2(-38,0,77,290),false)
	c.draw_set_transform(-c.position)
	Surf.glow(c,wick,Vector2(98,199),Color(GOLD,.51*pulse),angle)
	Surf.glow(c,wick,Vector2(83,100),Color(Color("fff7bc"),.47*pulse))
	c._round("o300",wick,60)


func _pose(when: float, near: bool) -> Dictionary:
	# Глубина меняет рост вместе с высотой ступней. От точки разворота
	# до следующего разворота — два удара общего метронома.
	var a := PI * when / (2*T)
	var depth := .5 + .5*sin(a*2)
	var extent := lerpf(215,303,depth) if near else lerpf(100,140,depth)
	var span := Vector2(extent*806.0/606,extent)
	var foot := Vector2(644-363*cos(a),420+127*depth) if near else Vector2(594-131*cos(a),428+57*depth)
	var right := sin(a) >= 0
	var frame := posmod(floori(when*8/T),4)
	var muzzle := Vector2(.815 if right else .185, .398 if frame%2==0 else .426)
	var center := foot - Vector2(0,extent*.5)
	return {"at":center,"size":span,"right":right,"frame":frame,"foot":foot,
		"muzzle":center + (muzzle - Vector2(.5,.5)) * span}


func _wave(c, near: bool, fired: float) -> void:
	# Для обратного хода важна точка выпуска, а не нынешнее положение
	# Варна. При приближении к стеклу тот же выстрел виден с другого плана.
	var record := _pose(fired,near)
	var mouth: Vector2 = record.muzzle
	var age := (flight-fired)/T
	var sign_x := 1.0 if record.right else -1.0
	var scale_ := 1.0 if near else .44
	var reaching := 1.24
	var echo := age > reaching
	var phase := 1.0 - absf(age / reaching - 1.0)
	if phase < 0: return
	var flash := pow(1.0 - smoothstep(.0,.28,phase),2)
	if flash > 0:
		Surf.glow(c,mouth,Vector2(233,152)*scale_,Color(GOLD,.94*flash))
		Surf.glow(c,mouth,Vector2(95,49)*scale_,Color(Color.WHITE,flash))
	var distance := (681.0 if near else 282.0) * phase
	var power := (.74 if near else .45) * smoothstep(.0,.12,phase)
	var edge := PackedVector2Array()
	for i in 37:
		var angle := lerpf(-.30,.30,i/36.0)
		edge.append(mouth + Vector2(sign_x*cos(angle),sin(angle)) * distance)
	if power <= 0: return
	var middle := edge[18]
	var extent := Vector2(145,42+distance*.88)*Vector2(scale_,1)
	Surf.glow(c,middle,extent,Color(GOLD,.45*power))
	var floor_at := Vector2(middle.x,record.foot.y)
	Surf.glow(c,floor_at,Vector2(176,42)*scale_,Color(GOLD,.32*power))
	var tail := Vector2((-1 if not echo else 1)*sign_x*15*scale_,0)
	for i in 4:
		var part := edge.duplicate()
		for j in part.size(): part[j] += tail * (i+1)
		c.draw_polyline(part,Color(GOLD,power*(.23-.05*i)),18*scale_,true)
	c.draw_polyline(edge,Color(GOLD,power*.3),19*scale_,true)
	c.draw_polyline(edge,Color(GOLD,power),6*scale_,true)
	c.draw_polyline(edge,Color(Color("fff8be"),power),2.65*scale_,true)


func _through_glass(c, near: bool) -> void:
	var pose := _pose(flight,near)
	var feet: Vector2 = pose.foot
	var span: Vector2 = pose.size
	var img := Stage.image(c,"well/sprint"+str(pose.frame+1))
	var ground := span*Vector2(.86,.12)
	Surf.glow(c,feet,ground,Color("141128c6"))
	var fired := (floorf((flight / T - .19)/2.0)*2.0 + .19) * T
	_wave(c,near,fired-2*T)
	Surf.paint(c,img,Rect2(Vector2.ZERO,img.get_size()),pose.at,span,
		Color("d8e2f2ef") if near else Color("96a9bfe6"),0,pose.right)
	_wave(c,near,fired)


func _slide_door(c) -> void:
	var amount := smoothstep(.04,.62,door)
	if amount <= 0: return
	var veil := Stage.image(c,"well/hall")
	var ratio: Vector2 = veil.get_size()/c.rect.size
	var cut := Rect2(Vector2(700,18)*ratio,Vector2(415,584)*ratio)
	c.draw_texture_rect_region(veil,DOOR,cut)
	var shift := Vector2(-265*amount,0)
	var offset := Rect2(DOOR.position+shift,DOOR.size)
	var pixels: Vector2 = c.base.get_size()/c.rect.size
	c.draw_texture_rect_region(c.base,offset,Rect2(DOOR.position*pixels,DOOR.size*pixels))
	Surf.glow(c,Vector2(offset.end.x+40,214),Vector2(205,571),Color(GOLD,.21*amount))


func _stone(c) -> void:
	var stone := Rect2(239,602,117,85)
	var active: bool = "o266" in c._present
	if tap >= 0:
		for t0 in [.0,SECOND_KNOCK,ANSWER,ANSWER+SECOND_KNOCK]:
			var elapsed: float = tap - t0
			if elapsed < 0 or elapsed > .4: continue
			var answer: bool = t0 > .5
			var p := Vector2(641,428) if answer else Vector2(321,568)
			if not answer and elapsed < .20:
				stone.position += Vector2(14,-69)*sin(PI*elapsed/.20)
			var radius := 16+130*elapsed/.4
			var tint := GOLD if answer else Color("c9e6ff")
			c.draw_arc(p,radius,0,TAU,48,Color(tint,.52*(1-elapsed/.4)),1.6,true)
			Surf.glow(c,p,Vector2.ONE*radius*3,Color(tint,.33*(1-elapsed/.4)))
	Stage.prop(c,"o266" if active else "","well/pebble",stone,5)


func run(c) -> void:
	var near: bool = room == "z10"
	_through_glass(c,near)
	if near:
		c._box("o265",61,167,1132,388)
		_stone(c)
	else:
		if door >= 0: _slide_door(c)
		else: c._box("o267",892,52,280,515)


func meeting(c) -> void:
	if c.in_dialogue("Варн"): return
	var at := Rect2(460,112,248,458)
	var pose := "well/raise" if salute >= .34 else "well/varn"
	Stage.person(c,"","Варн",pose,at,Vector2(601,570))
	if salute > .38:
		var flare := smoothstep(.38,.85,salute)
		Surf.glow(c,Vector2(521,227),Vector2(254,145),Color(GOLD,.8*flare))


func _assembly(c, origin: Vector2, factor: float) -> void:
	var separated: bool = c.host.step("P3/P5")
	var spread := 1.0 if separated else 0.0
	var lift := spread
	if taken >= 0:
		spread = smoothstep(.0,.2,taken)
		lift = smoothstep(.17,.61,taken)
	c.draw_set_transform(origin-c.position,0,Vector2.ONE*factor)
	var gun := Stage.image(c,"well/rifle")
	c.draw_texture_rect(gun,Rect2(BASE.position+Vector2(-9,14),BASE.size),false,Color("160e1b8c"))
	c.draw_texture_rect(gun,BASE,false)
	if lift < 1.0:
		var pos := AMBER+Vector2(-41,-145)*lift
		c.draw_set_transform(origin+pos*factor-c.position,deg_to_rad(-37+21*lift),Vector2.ONE*factor)
		var bar := Stage.image(c,"well/center")
		c.draw_texture_rect(bar,Rect2(-185,-12,354,49),false,Color(Color("211025"),.52*(1-lift)))
		c.draw_texture_rect(bar,Rect2(-177,-24,354,49),false,Color(Color.WHITE,1-lift))
		Surf.glow(c,origin+pos*factor,Vector2(520,137)*factor,Color(GOLD,.23*(1-lift)),deg_to_rad(-37))
	var lever := Stage.image(c,"well/lever")
	for i in 2:
		var angle := lerpf(-28,15,spread) if i==0 else lerpf(166,226,spread)
		c.draw_set_transform(origin+PINS[i]*factor-c.position,deg_to_rad(angle),Vector2.ONE*factor)
		c.draw_texture_rect(lever,Rect2(-16,-11,114,37),false,Color("160d19ae"))
		c.draw_texture_rect(lever,Rect2(-13,-18.5,114,37),false,Color("d5bcaf"))
	c.draw_set_transform(-c.position)


func rifle(c) -> void:
	if room == "z40":
		_assembly(c,Vector2.ZERO,1.0)
		if "o270" in c._present:
			c._contour("o270",[519,408,838,182,921,223,889,280,570,475,525,459])
		c._contour("breech",[66,350,525,350,735,203,887,200,940,254,1195,239,1211,359,921,348,
			1007,507,939,526,831,422,628,459,565,483,503,451,66,451])
		return
	Stage.prop(c,"","well/shard",Rect2(131,523,78,47),3)
	Stage.prop(c,"","well/cloth",Rect2(341,501,212,101),4)
	_assembly(c,Vector2(190,515)-BASE.position*.32,.32)
	if _waiting_for_answer(c.host):
		c.exits.erase("hub")
		c.exits.erase("z40")
