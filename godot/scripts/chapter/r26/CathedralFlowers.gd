extends RefCounted

## Опыт на верстаке независим от маленького образца. Вынув его из
## латунной оправы, Бесцветный унесёт к подвесу и стекло, и ободок.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
var time := 0.
var changed := -3.
var picked := -3.
var split := -3.
var delay := -1.
var held := -1
var moving := false
var grip := Vector2.ZERO
var tip := Vector2.ZERO
var opened := [0.,0.]


static func center(i:int) -> Vector2:
	return Vector2(254+413*i,354)


func tick(h,dt:float) -> void:
	time += dt
	var memo: Dictionary = h.world.recall("o244")
	for i in 2:
		opened[i]=move_toward(opened[i],1. if memo.get("loose",[]).has(i) else .0,dt*4.2)
	if delay>0 and time>=delay:
		delay = -1
		h.voice.start_room("z37")
		h.sync()
	h.view.queue_redraw()


static func working(h) -> bool:
	return h.world.has_fact("item:Роза") and h.world.has_fact("item:Осколки") and not h.world.has_fact("result:L6")


func click(h,id:String,mode:String) -> void:
	if delay>0 or time-changed<.8: return
	if id.begins_with("o244."):
		var i := int(id.right(1))
		if id.begins_with("o244.latch"):
			_lock(h,i)
			return
		var memo: Dictionary = h.world.recall("o244")
		if memo.get("loose",[]).size()<2:
			if not memo.get("loose",[]).has(i): _lock(h,i)
			else: h.tell("Эта уже свободна. Вот бы её в соседний ободок примерить.")
			return
		held = i
		grip = h.pointer
		tip = grip
		moving = false
		return
	if id=="o245" and h.complete("L6/K1",""):
		picked = time
		h.snd.cue("glass")
	elif id in ["o246","o247"]:
		if mode=="pry" or id=="o246":
			if not working(h): return
			if not h.world.resolve("L6/M1",mode=="pry"): return
			split = time
			delay = time+(1.45 if mode=="pry" else 1.05)
			h.snd.cue("glass" if mode=="pry" else "latch")
		else: h.tell("Маленькая выемка у края. Хватит ногтя, чтобы подцепить.")


func _lock(h,i:int) -> void:
	var memo: Dictionary = h.world.recall("o244")
	var loose: Array = memo.get("loose",[])
	if i in loose: loose.erase(i)
	else: loose.append(i)
	memo.loose = loose
	h.world.remember("o244",memo)
	h.snd.cue("latch")


func drag(h,p:Vector2,released:bool) -> void:
	if held<0: return
	tip = p
	moving = moving or tip.distance_to(grip)>13
	if not released: return
	var original := held
	held = -1
	if moving and tip.distance_to(center(1-original))>160:
		h.snd.cue("wood")
		return
	moving = false
	var memo: Dictionary = h.world.recall("o244")
	memo.swap = not memo.get("swap",false)
	memo.loose = []
	if not memo.has("demo") and not h.world.has_fact("result:L6"):
		delay = time+.92
		memo.demo = true
	h.world.remember("o244",memo)
	h.snd.cue("glass")
	changed = time
	h.sync()


func use(h,id:String,item:String) -> bool:
	if item not in ["Роза","Осколки"]: return false
	if id in ["o246","o247"] and working(h):
		click(h,"o246","")
		return true
	if id.begins_with("o244"):
		h.tell("Для двух больших окон здесь по оправе. А маленькая роза для того, что висит над зеркалом.")
		return true
	return false


static func ornament(c,pattern:int,at:Vector2,size:Vector2,ring:bool=true,ink:=Color.WHITE) -> void:
	var gem := Stage.image(c,"vaults/rose"+str(pattern+1))
	c.draw_texture_rect(gem,Rect2(at-size*.5,size),false,ink)
	if ring:
		var frame := Stage.image(c,"vaults/rim")
		c.draw_texture_rect(frame,Rect2(at-size*.54,size*1.08),false,ink)


func draw(c) -> void:
	var h = c.host
	var memo: Dictionary = h.world.recall("o244")
	var swap: bool = memo.get("swap",false)
	var progress := smoothstep(.0,.79,time-changed)
	var diameter := 385.
	var brass := Stage.image(c,"vaults/rim")
	var clasp := Stage.image(c,"vaults/clasp")
	for i in 2:
		var at := center(i)
		var pattern := 1-i if swap else i
		var amount := sin(progress*PI)
		var p := center(1-i).lerp(at,progress)+Vector2(0,125-250*i)*amount
		if i==held and moving:
			p += tip-grip
		var size := Vector2.ONE*diameter
		if p.distance_to(at)>4:
			Surf.glow(c,at,Vector2.ONE*diameter,Color("22112e",.66))
		else:
			var spot := Rect2(at-size*.5+Vector2(-6,6),size)
			c.draw_texture_rect(brass,spot,false,Color("1a132470"))
		ornament(c,pattern,p,size*.88,false)
		c.draw_texture_rect(brass,Rect2(at-size*.5,size),false)
		var pin := at+Vector2(0,diameter*.467)
		var rotation: float = opened[i]*1.17
		var axis := pin-Vector2(0,25)
		Surf.paint(c,clasp,Rect2(Vector2.ZERO,clasp.get_size()),axis+Vector2(0,25).rotated(rotation),Vector2(115,49),Color.WHITE,rotation)
		c._round("o244.latch"+str(i),pin,44)
		c._round("o244.glass"+str(i),at,diameter*.55)
	if h.step("L6/M1") and time-split>=1.45: return
	if h.step("L6/K1") and not working(h) and time-picked>.45 and not h.step("L6/M1"): return
	_small(c)


func _small(c) -> void:
	var h = c.host
	var active: bool = working(h)
	var apart: bool = h.step("L6/M1")
	var age := time-split
	var flick := sin(PI*smoothstep(.0,.62,time-picked))
	var pos := Vector2(1031,354)-Vector2(0,44)*flick
	var fade := 1.
	if apart: fade = 1.-smoothstep(.85,1.43,age)
	elif h.step("L6/K1") and not active: fade = 1.-smoothstep(.0,.42,time-picked)
	if fade<=0: return
	var rose := Stage.image(c,"vaults/rosette")
	var size := Vector2(222,222)
	var broken: bool = apart and h.world.has_fact("bypass:L6/M1")
	var release := smoothstep(.0,.34,age) if apart else 0.
	var shift := (sin(PI*smoothstep(.0,1.22,age))*42. if broken else 0.)
	var glaze := Color(Color.WHITE,fade)
	# Половинки округлой розы возвращаются к общей оси, прежде чем
	# Бесцветный уберёт оправу с верстака.
	for i in 2:
		var side := 2*i-1
		var part := Rect2(rose.get_size()*Vector2(i*.5,0),rose.get_size()*Vector2(.5,1))
		var dest := Rect2(pos+Vector2((i-1)*size.x*.5+shift*side,-size.y*.5),size*Vector2(.5,1))
		c.draw_texture_rect_region(rose,dest,part,glaze)
	if broken:
		Surf.glow(c,pos,Vector2(61,205),Color("8ce7ff",smoothstep(.66,1.18,age)*fade))
	var ring := Stage.image(c,"vaults/rim")
	var pin := Stage.image(c,"vaults/clasp")
	var inset := pos+Vector2(38,81)*release
	c.draw_texture_rect(ring,Rect2(inset-size*.57,size*1.14),false,glaze)
	var key := inset+Vector2(0,118)
	Surf.paint(c,pin,Rect2(Vector2.ZERO,pin.get_size()),key,Vector2(76,33),glaze,release*1.28)
	if not h.step("L6/K1"): c._round("o245",pos,139)
	elif active:
		c._round("o246",key,41)
		c._round("o247",pos,118)
