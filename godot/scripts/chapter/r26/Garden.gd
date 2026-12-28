extends RefCounted

## У павлина память о попадании, у соловьёв совпадение в одном залпе.
## На общем и крупном планах у плода одна ось, одна оболочка и одна вставка.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const FEET := [Vector2(850,390),Vector2(1214,390)]
const LOCKS := ["flag:branch_left","flag:branch_right"]
const MIRROR := Vector2(438,428)
const FRUIT := Vector2(1032,245)
const CHINGS := ["enamel","silver","pearl"]
const TABLE := [Vector2(0,483),Vector2(315,483),Vector2(315,720),Vector2(0,720)]
var fan_at := -5.0
var branch_at := [-5.0,-5.0]
var peck_at := [-5.0,-5.0]
var opening_at := -5.0
var crown_at := -5.0
var bypass := false

func reset() -> void:
	fan_at = -5
	branch_at = [-5.0,-5.0]
	peck_at = [-5.0,-5.0]
	opening_at = -5.0
	crown_at = -5
	bypass = false

func tick(h) -> void:
	if h.step("L3/G2") and not h.step("L3/G3") and h.world.has_fact("flag:fan"):
		if h.complete("L3/G3",""): crown_at = h.view.clock
	if crown_at>=0 and h.view.clock-crown_at>.84:
		crown_at = -5
		h.voice.start_room("garden")
	if h.step("P4/K3") and not h.step("P4/R1"): h.complete("P4/R1","")

func paint(c) -> void:
	if c.rm.id=="z21":
		_fruit(c,true)
		return
	var w = c.host.world
	if "o131" in c._present:
		Stage.person(c,"o131","Старшая дочь","lilac/artisan",Rect2(63,231,211,256),Vector2.ZERO,PackedVector2Array(TABLE))
	var movement := smoothstep(0,.84,c.clock-fan_at) if w.has_fact("flag:fan") else 0.0
	var feather := Stage.image(c,"lilac/reflection" if w.has_fact("flag:audience") and movement>.5 else "lilac/mirror")
	for i in [-4,4,-3,3,-2,2,-1,1,0]:
		c.draw_set_transform(MIRROR-c.position,deg_to_rad(13.0*i)*lerpf(.06,1.0,movement))
		c.draw_texture_rect(feather,Rect2(-29,-216,58,224),false)
	c.draw_set_transform(-c.position)
	Stage.prop(c,"","lilac/peacock",Rect2(366,310,107,201))
	c._round("o133",Vector2(416,490),43)
	c._box("o132",333,232,174,237)
	for i in 3:
		if w.reward(3)==w.PATHS[i]: continue
		Stage.prop(c,"o134."+w.PATHS[i],"lilac/"+CHINGS[i],Rect2(137+80*i,502,73,37),2.0)
	_fruit(c,false)
	for i in 2:
		var correct: bool = w.has_fact(LOCKS[i])
		var age: float = c.clock-branch_at[i]
		var signum := 1-2*i
		var angle := deg_to_rad(-22*signum)*(1.0-(smoothstep(0,.46,age) if correct else 0.0))
		var jab := sin(PI*clampf((c.clock-peck_at[i])/.39,0,1))
		c.draw_set_transform(FEET[i]-c.position,angle,Vector2(signum,1))
		c.draw_texture_rect(Stage.image(c,"lilac/branch"),Rect2(-5,-18,106,34),false)
		c.draw_texture_rect(Stage.image(c,"lilac/songbird"),Rect2(-49+13*jab,-95,178,86),false)
		c.draw_set_transform(-c.position)
		Stage.prop(c,"","lilac/pivot",Rect2(FEET[i]-Vector2(56,25),Vector2(112,96)))
		c._round("o136" if i==0 else "o137",FEET[i]+Vector2(0,10),53)
		var center: Vector2 = FEET[i]+Vector2(102*signum,-57).rotated(angle)
		c._round("o139" if i==0 else "o140",center,61)
		if jab>0: c._light(center,Color("d2c0fe"),19,jab)
	if not c.host.step("P4/W3"): c._round("o135",FRUIT+Vector2(0,53),57)

func _fruit(c,large:bool) -> void:
	var opened: bool = c.host.step("P4/W3")
	var degree := smoothstep(.10,.74,c.clock-opening_at) if opened else 0.0
	var pivot := Vector2(640,97) if large else FRUIT
	var width := 532.0 if large else 112.0
	var scale := width/112.0
	var chain := Stage.image(c,"lilac/chain")
	c.draw_texture_rect(chain,Rect2(624,0,32,115) if large else Rect2(1026,132,12,113),false)
	c.draw_texture_rect(chain,Rect2(626,102,28,257) if large else Rect2(1029,245,6,56),false)
	if not c.host.step("P4/K3"):
		var insert := Rect2(454,338,372,96) if large else Rect2(990,297,84,22)
		Stage.prop(c,"o142" if large and opened else "","lilac/repeater",insert)
	var shell := Stage.image(c,"lilac/fruit")
	var half := shell.get_width()*.5
	var sway := sin(PI*clampf((c.clock-maxf(peck_at[0],peck_at[1]))/.5,0,1))
	for i in 2:
		var tilt := (1-2*i)*deg_to_rad(38 if large else 32)*degree
		if not large: tilt += sway*.1*(1 if peck_at[1]>peck_at[0] else -1)
		c.draw_set_transform(pivot-c.position,tilt,Vector2(scale,scale))
		c.draw_texture_rect_region(shell,Rect2((i-1)*56,-9,56,124),Rect2(half*i,0,half,shell.get_height()))
	c.draw_set_transform(-c.position)

func click(h,id:String,mode:String) -> void:
	var w = h.world
	if id.begins_with("o134."):
		var path := id.get_slice(".",1)
		if w.score(path)>=3 and w.reward(3)=="":
			if w.actor_present("daughter"):
				h.voice.start("o134")
			else:
				h.tell("Я бы вот это взял. Спрошу, когда она из дворца вернётся.")
		else: h.tell(w.data.rewards["3"].descriptions[path])
		return
	match id:
		"o142": h.complete("P4/K3","С одного конца крыло и с другого тоже. На Чертёж как раз между двух приборов.")
		"o136","o137":
			if mode=="pry": _branch(h,0 if id=="o136" else 1,true)
			else: h.tell("Ветка поворачивается. А под ней в пазу стекло.")
		"o139","o140": h.tell("И этому Синий глаз вставили. А грудка Фиолетовая.")
		"o133","o132":
			if w.has_fact("flag:audience") and w.has_fact("flag:fan"): h.tell("Сколько просителей! А нет, это один и тот же.")
			elif w.has_fact("flag:fan"): h.tell("Это я? Семь, восемь… Девять раз я.")
			else: h.tell("У него в хвосте зеркальца, а в основании сразу два стекла.")
		"o135":
			if not h.complete("P4/P1","Там же вставка с Чертежа! А у птиц клювы точь-в-точь под прорези."): h.tell("Если клюнут по очереди, он так и будет качаться.")

func _branch(h,which:int,pry:bool) -> void:
	if not h.world.mark(LOCKS[which]): return
	branch_at[which] = h.view.clock
	bypass = bypass or pry
	h.world.remember("o138",{"broken":bypass or h.world.recall("o138").get("broken",false)})
	h.snd.cue("pry" if pry else "latch")
	if h.world.has_fact(LOCKS[1-which]):
		h.complete("P4/W1","",h.world.recall("o138").broken)
	h.sync()

func wave(h,id:String,kind:String) -> void:
	var w = h.world
	match id:
		"o133":
			if kind=="pair" and w.mark("flag:fan"):
				fan_at = h.view.clock
				h.snd.cue("release")
				h.sync()
		"o136","o137":
			if kind=="wave": _branch(h,0 if id=="o136" else 1,false)
		"o139","o140":
			if not h.step("P4/W1") or kind!="pair": return
			var i := 0 if id=="o139" else 1
			peck_at[i] = h.view.clock
			h.snd.cue("look" if i==0 else "take")
			w.resolve("P4/K1" if i==0 else "P4/K2")
			h.sync()
		"garden":
			if kind=="simultaneous" and h.step("P4/W1") and h.complete("P4/W3",""):
				opening_at = h.view.clock
				h.snd.cue("goal")
