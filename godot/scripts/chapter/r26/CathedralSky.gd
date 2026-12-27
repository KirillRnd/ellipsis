extends RefCounted

## Когда леса сняты, на торцах камня видны гнёзда для наверший.
## Подбирая пары, игрок прослеживает полосы от плиты до открытого неба.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const CHORDS := [[533,747,35],[539,741,150],[555,726,227],[569,711,284],[581,699,334]]
const FINIALS := [13.,22.,17.,14.,11.]
const PLANKS := Rect2(743,605,190,75)
const STONES := Rect2(945,601,122,66)
const FLOWER := Vector2(640,668)
const WORKER := Rect2(223,343,196,331)
const SCAFFOLD := Rect2(234,7,828,608)
var time := 0.
var pulse := -5.
var shadow := -10.
var touch := {}
var last := -10.
var carriage := false


func tick(h,dt:float) -> void:
	time += dt
	if (h.step("L6/31") or h.step("L6/32")) and time>1.82 and not carriage:
		carriage = true
		if not h.world.recall("o241").has("arrival"):
			h.world.remember("o241",{"arrival":true})
			h.voice.start_room("cat")
			h.sync()
	if h.step("L6/33") and shadow<0:
		shadow = time
	if time < 5 or time-pulse<2 or time-last<2 or h.step("L6/33"):
		h.view.queue_redraw()


func draw(c) -> void:
	var h = c.host
	if h.step("L6/31") or h.step("L6/32"):
		var living: bool = h.step("L6/31")
		var top := Stage.image(c,"vaults/living" if living else "vaults/uniform")
		c.draw_texture_rect(top,c.rect,false)
		if living: _light(c)
		else: _cart(c)
	elif h.step("L6/O3"):
		_finish(c)
	else:
		var frame := Stage.image(c,"vaults/scaffold")
		Stage.shadow(c,frame,SCAFFOLD,Vector2(646,606),.084,.123)
		c.draw_texture_rect(frame,SCAFFOLD,false)
		Stage.prop(c,"","vaults/planks",PLANKS,4)
		Stage.prop(c,"","vaults/stones",STONES,4)
	if time-pulse<2: _veins(c,time-pulse)
	Stage.person(c,"o240","Каменщик","vaults/stonecutter",WORKER)
	c._contour("o241",[437,229,558,186,697,180,784,243,796,551,662,572,456,537])
	c._box("o241.floor",504,614,273,42)


func _light(c) -> void:
	var t := smoothstep(.0,1.77,time)
	var ray := Vector2(939,74)
	var target := ray.lerp(FLOWER,t)
	var direction := (target-ray).angle()
	if t>.003:
		Surf.glow(c,ray.lerp(target,.5),Vector2(target.distance_to(ray)*1.8,166),Color("fff3ae",.43*t),direction)
		Surf.glow(c,target,Vector2(171,93),Color("ffe16d",.86*t))
		Surf.glow(c,target,Vector2(65,35),Color("fffdec",.93*t))


func _veins(c,age:float) -> void:
	for i in CHORDS.size():
		var trail := age-i*.136
		if trail < 0 or trail>1.21: continue
		var point := Vector2(CHORDS[i][0],CHORDS[i][2])
		var begin := Vector2(183+i*65,474-12*i)
		var k := smoothstep(.0,.85,trail)
		var ink := Color("71c6ff",sin(PI*trail/1.21)*.92)
		for j in 2:
			var end := begin.bezier_interpolate(begin-Vector2(0,164),point-Vector2((151-20*i)*(1-2*j),0),point,k)
			Surf.glow(c,end,Vector2(133,94),ink)
			Surf.glow(c,end,Vector2(24,18),Color("d4f4ff",ink.a))
			begin.x = 1280-begin.x
			point.x = CHORDS[i][1]


func click(h,id:String) -> void:
	if id.begins_with("o262."):
		if not h.step("L6/O3") or h.step("L6/O4"): return
		var name_ := id.get_slice(".",1)
		var memo: Dictionary = h.world.recall("o262")
		if memo.has(name_): return
		memo[name_] = true
		h.world.remember("o262",memo)
		touch[name_] = time
		last = time
		h.snd.cue("wood" if name_=="planks" else "stone")
		if memo.size()==CHORDS.size()+2 and h.world.resolve("L6/O4"):
			h.voice.start_room("cat")
		return
	if h.world.has_fact("result:L6") and not h.step("L6/P3"):
		h.complete("L6/P3","")
	elif id=="o241.floor":
		if h.step("L6/31"): h.tell("Вот и серединка. Как раз на мизинец света.")
		else: h.tell("Одна синяя полоса прямо под ногами, две налево и две направо. По ним до самого окна можно дойти.")
	elif h.step("L6/32"):
		h.tell("Хоть из другого конца города вези, камни теперь везде впору.")
	else:
		h.tell("Внизу шаг у всех опор один. А выше… Да тут двух одинаковых нет!")


func _cart(c) -> void:
	var age := 2. if c.host.world.recall("o241").has("arrival") else time
	var t := smoothstep(.0,1.79,age)
	var axle := Vector2(1140,463).lerp(Vector2(907,636),t)
	var width := lerpf(.44,1.,t)
	if t<1: axle.y += sin(age*25)*1.6
	var carter := Rect2(axle+Vector2(-238,-276)*width,Vector2(154,302)*width)
	Stage.person(c,"","","vaults/carter",carter)
	Stage.prop(c,"","vaults/cart",Rect2(axle+Vector2(-132,-168)*width,Vector2(309,201)*width),5)


func _finish(c) -> void:
	var end: bool = c.host.step("L6/O4")
	var memo: Dictionary = c.host.world.recall("o262")
	for i in CHORDS.size():
		var pair: Array = CHORDS[i]
		var key := str(i)
		var age := time-float(touch.get(key,-5))
		for k in 2:
			var at := Vector2(pair[k],pair[2])
			if not end and not memo.has(key):
				var r := 31 if i<3 else 24
				c._round("o262.%d.%d"%[i,k],at,r)
				Surf.glow(c,at,Vector2(58,45),Color("72cdff",.24+.12*sin(time*3+i)))
				continue
			var w: float = FINIALS[i]
			var pos := at + Vector2(24-48*k,-21)*(1-smoothstep(.04,.31,age))
			var cap := Stage.image(c,"vaults/finial")
			Surf.paint(c,cap,Rect2(Vector2.ZERO,cap.get_size()),pos-Vector2(0,w*.65),Vector2(w,w*2.7),Color.WHITE,0,k==1)
			if age<.57: Surf.glow(c,at,Vector2(81,58),Color("fff6b8",sin(PI*age/.57)))
	_debris(c,memo,"planks",PLANKS,end)
	_debris(c,memo,"stones",STONES,end)
	if end: _flight(c)


func _debris(c,memo:Dictionary,key:String,area:Rect2,end:bool) -> void:
	var age := time-float(touch.get(key,-10))
	if (end or memo.has(key)) and age>.71: return
	if not memo.has(key):
		Stage.prop(c,"o262."+key,"vaults/"+key,area,4)
	else:
		var t := smoothstep(.0,.68,age)
		var dest := Rect2(area.position+Vector2(0,48)*t,area.size)
		c.draw_texture_rect(Stage.image(c,"vaults/"+key),dest,false,Color(Color.WHITE,1.-t))


func _flight(c) -> void:
	var elapsed := maxf(.0,time-shadow)
	var t := smoothstep(.55,4.14,elapsed)
	var arc := Vector2(414,517).bezier_interpolate(Vector2(939,324),Vector2(454,68),Vector2(817,83),t)
	var floor_point := Vector2(291,708).lerp(Vector2(829,544),smoothstep(.0,2.4,elapsed))
	var size := lerpf(119.,56.,t)
	var wings := Stage.image(c,"combat/swifts")
	var part := Rect2(18,42,673,491) if floori(elapsed*9)%2==0 else Rect2(709,10,521,534)
	var tilt := lerpf(.59,1.28,t)
	var span := part.size*size/part.size.y
	if elapsed < 2.4:
		Surf.paint(c,wings,part,floor_point,span*1.25,Color("061422",.48*(1-smoothstep(1.7,2.4,elapsed))),tilt)
	var landed := smoothstep(.81,.985,t)
	if landed<1: Surf.paint(c,wings,part,arc,span,Color(Color.WHITE,1.-landed),tilt)
	Stage.prop(c,"","vaults/hatchlings",Rect2(838,79,69,55),2)
	if landed>0:
		var bird := Stage.image(c,"vaults/swift")
		Surf.paint(c,bird,Rect2(Vector2.ZERO,bird.get_size()),arc,Vector2(72,77),Color(Color.WHITE,landed),sin(elapsed*3.)*.03)
