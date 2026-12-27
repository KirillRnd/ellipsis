extends RefCounted

## Одни и те же цепи ведут противовесы и поднимают опору. Передвигать
## её на колёсах можно, лишь когда замковый камень уже держит кладку.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const LOAD := Rect2(534,515,460,466)
const RUN := [0.,1.95,1.14,1.47,1.95]
const SPACING := 344.
var phase := 0
var time := 0.
var moved := -14.
var held := ""
var grip := Vector2.ZERO
var touch := Vector2.ZERO
var lock_sound := false
var travel := 0.
var uplift := 0.


func enter(h) -> void:
	phase = int(h.world.recall("o259").get("phase",0))
	if h.step("L6/S3"): phase = 4
	lock_sound = true


func tick(h,dt:float) -> void:
	time += dt
	var age := time-moved
	if phase in [1,4] and not lock_sound and age>1.82:
		lock_sound = true
		h.snd.cue("stone")
	if phase==4 and age>=1.95 and not h.step("L6/S3") and h.world.resolve("L6/S3"):
		h.voice.start_room("d06/mould")
		h.sync()
	travel = 0.
	uplift = 0.
	match phase:
		1: uplift = smoothstep(.0,1.1,age)
		2: uplift = 1.-smoothstep(.0,1.1,age)
		3: travel = smoothstep(.0,1.44,age)
		4:
			uplift = smoothstep(.0,1.12,age)-smoothstep(2.38,3.54,age)+smoothstep(5.43,6.51,age)
			travel = 1.+smoothstep(3.76,5.24,age)
	if phase==2 and held=="o259.trolley":
		travel = clampf((touch.x-grip.x)/SPACING,.0,1.)
	if phase!=2 and not held.is_empty():
		var extent := (touch.y-grip.y)/168.
		if held=="o259.left": extent *= -1
		uplift = clampf(uplift+extent,.0,1.)
	h.view.queue_redraw()


func click(h,id:String) -> void:
	if phase==4 or time-moved<RUN[phase]: return
	if phase!=2 and id=="o259.trolley":
		h.tell("Не катится. Колёса зажаты, пока кружало враспор.")
		return
	if phase==2 and id!="o259.trolley":
		h.tell("Этот пролёт уже сам держится. А вон в соседнем место пониже пустое.")
		return
	held = id
	grip = h.pointer
	touch = grip


func drag(h,p:Vector2,released:bool) -> void:
	if held.is_empty(): return
	touch = p
	if not released: return
	var id := held
	held = ""
	if p.distance_to(grip)>29:
		var step := (p.y-grip.y)*(-1 if id=="o259.left" else 1)
		if id=="o259.trolley": step = p.x-grip.x
		if phase==1: step *= -1
		if step<24:
			h.snd.cue("blocked")
			return
	var skip := travel if phase==2 else (1.-uplift if phase==1 else uplift)
	phase += 1
	moved = time-skip*(1.44 if phase==3 else 1.1)
	lock_sound = false
	h.world.remember("o259",{"phase":phase})
	h.snd.cue("wood")
	h.sync()


func _hoist(c,x:float,y:float) -> void:
	var wedge := Stage.image(c,"vaults/lever")
	var wheel := Stage.image(c,"vaults/wheel")
	Stage.prop(c,"","vaults/trolley",Rect2(x-115,421,230,31),4)
	for side in [-1,1]:
		var bearing := Vector2(x+side*93.5,441.5)
		Surf.paint(c,wheel,Rect2(Vector2.ZERO,wheel.get_size()),bearing,Vector2.ONE*21,Color.WHITE,(x-296)/10.5)
		var rot: float = asin((429-(y+117))/182)*side
		var point := Vector2(x,(y+117+429)*.5)
		Surf.paint(c,wedge,Rect2(Vector2.ZERO,wedge.get_size()),point,Vector2(198,20),Color.WHITE,rot)
	Stage.prop(c,"","vaults/centering",Rect2(x-145,y,290,139),3)
	if phase==2 and time-moved>1.14:
		c._box("o259.trolley",x-129,355,258,108)
		Surf.glow(c,Vector2(x,442),Vector2(315,56),Color("efc883",.21+.11*sin(time*4)))


func _stones(c,i:int) -> void:
	var x := 296.+SPACING*i
	Stage.prop(c,"","vaults/slab",Rect2(x-173,453,344,21),2)
	Stage.prop(c,"","vaults/springer",Rect2(x-174,246,61,212))
	Stage.prop(c,"","vaults/springer",Rect2(x+113,246,61,212))
	var age := time-moved
	if i==0:
		if phase==0: return
		if phase>1: age = 10.
	elif i==1:
		if phase<4: return
	else:
		if phase<4: return
		age -= 5.4
	# Обе половины несут к пролёту сверху. До подъёма кружала
	# здесь видны только опоры. Без замка дуга не держится сама.
	if age<.71: return
	for side in 2:
		var k := smoothstep(.71+.08*side,1.28+.07*side,age)
		var piece := Rect2(x-159+165*side,155-281*(1.-k),153,94)
		var eye := piece.get_center()
		if k<1.:
			c.draw_line(Vector2(eye.x,0),eye,Color("824e36"),3.,true)
		Stage.prop(c,"","vaults/archleft" if side==0 else "vaults/archright",piece,1)
	var t := smoothstep(1.26,1.82,age)
	var target := Rect2(x-29,142-183*(1.-t)+6*sin(PI*smoothstep(1.82,1.99,age)),59,57)
	Stage.prop(c,"","vaults/keystone",target,2)
	if age<2.2:
		Surf.glow(c,target.get_center(),Vector2(118,105),Color("ffe994",.73*sin(PI*smoothstep(1.61,2.2,age))))


func draw(c) -> void:
	var weights := Stage.image(c,"combat/rigging")
	for i in 2:
		var x := 103+1074*i
		var y := 212+168*(uplift if i else 1.-uplift)
		var point := Vector2(x,y)
		Surf.paint(c,weights,LOAD,point+Vector2(-5,7),Vector2(89,91),Color("1c121979"))
		Surf.paint(c,weights,LOAD,point,Vector2(89,91),Color.WHITE,.05*sin(time*2.7))
		if phase<4:
			c._box("o259.right" if i else "o259.left",x-53,89,106,389)
	_hoist(c,296.+SPACING*travel,182+96*(1.-uplift))
	for i in 3: _stones(c,i)
