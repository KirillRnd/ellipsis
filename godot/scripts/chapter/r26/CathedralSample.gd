extends RefCounted

## У сухой арки можно забрать четыре мерки, оставив камни на месте,
## или отдать мастерским сами камни. Пока заказ не ушёл, можно уйти.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const NAMES := ["springer","archleft","keystone","slab","archright","springer"]
const KIND := [0,1,2,3,1,0]
const PIECES := [
	Rect2(49,352,95,128),Rect2(72,209,240,147),Rect2(275,188,92,89),
	Rect2(38,477,565,33),Rect2(330,209,240,147),Rect2(498,352,95,128)]
const CRADLE := Rect2(94,252,454,228)
const BLANKS := [
	[Rect2(1159,173,88,119),Rect2(856,183,174,109),Rect2(1055,218,76,74),Rect2(668,268,168,24)],
	[Rect2(864,387,87,117),Rect2(666,396,176,108),Rect2(973,429,78,75),Rect2(1072,481,174,23)]]
const STENCILS := [Rect2(694,541,72,97),Rect2(796,561,124,77),Rect2(946,555,85,83),Rect2(1057,612,181,26)]
const SHELVES := [Vector2(767,24),Vector2(767,233)]
const TINT := [Color("c4dfff"),Color("ffe0b4")]
var time := 0.
var shapes := {}
var picked := -1
var hand := ""
var start := Vector2.ZERO
var tip := Vector2.ZERO
var grabbed := ""
var marks := {}
var exchanged := -10.
var assembled := -10.
var sealed := -10.
var depart := -10.
var delay := -1.


func enter(h) -> void:
	shapes = h.world.recall("o257")
	if shapes.is_empty(): shapes = {"fits":[],"templates":[],"swap":-1,"checked":false}


func tick(h,dt:float) -> void:
	time += dt
	if delay>0 and time>=delay:
		delay = -1
		h.voice.start_room("z39")
		h.sync()
	h.view.queue_redraw()


func _save(h) -> void:
	h.world.remember("o257",shapes)
	h.sync()


func click(h,id:String,mode:String) -> void:
	if not h.step("L6/S1"):
		h.tell("Этот замок насухо стоит. А к какому пролёту он подойдёт? Во дворе целых три висит.")
		return
	if h.step("L6/S2") or time-assembled<.87 or time-exchanged<.91: return
	if id=="o258" and mode=="pry":
		if h.world.resolve("L6/S2",true):
			h.snd.cue("stone")
			depart = time
			delay = time+1.66
		return
	if id=="o257.dispatch":
		if h.world.resolve("L6/S2"):
			depart = time
			h.snd.cue("paper")
		return
	if id=="o258" or id.begins_with("o257.master") or id.begins_with("o257.trace"):
		picked = 2 if id=="o258" else int(id.right(1))
		if picked not in shapes.templates:
			shapes.templates.append(picked)
			h.snd.cue("paper")
			marks["trace"+str(picked)] = time
			_save(h)
	hand = id
	start = h.pointer
	tip = start


func drag(h,p:Vector2,released:bool) -> void:
	if hand.is_empty(): return
	tip = p
	if not released: return
	var target: String = h.view.target_at(p)
	var pick := hand
	hand = ""
	if shapes.fits.size()<8:
		if target.begins_with("o257.raw"):
			_fit(h,target.get_slice(".",2))
		elif pick.begins_with("o257.raw") and target.begins_with("o257.master"):
			picked = int(target.right(1))
			if picked in shapes.templates: _fit(h,pick.get_slice(".",2))
		return
	if shapes.checked: return
	if int(shapes.swap)>=0:
		if target.begins_with("o257.pair"):
			shapes.checked = true
			sealed = time
			h.snd.cue("glass")
			_save(h)
			h.tell("Ни одной щёлочки. Вот бы каждый цех по мерке взял, даже арку разбирать не придётся.")
		return
	if not pick.begins_with("o257.pair"): return
	if grabbed.is_empty() or p.distance_to(start)>15: grabbed = pick
	if not target.begins_with("o257.pair") or grabbed==target: return
	var a := grabbed.get_slice(".",2)
	var b := target.get_slice(".",2)
	grabbed = ""
	if a[0]==b[0] or a[1]!=b[1]:
		h.snd.cue("blocked")
		h.tell("А если в нижней арке заменить камень ровно таким же из верхней?")
		return
	shapes.swap = int(a[1])
	exchanged = time
	h.snd.cue("stone")
	_save(h)


func _fit(h,key:String) -> void:
	if key in shapes.fits: return
	if picked!=int(key[1]):
		h.snd.cue("wood")
		if picked<0: h.tell("Сколько здесь камней! А мерку-то я ещё не снял.")
		else: h.tell("Не сходится. Вон сколько лишнего.")
		return
	shapes.fits.append(key)
	marks[key] = time
	h.snd.cue("stone")
	if str(1-int(key[0]))+key[1] in shapes.fits: picked = -1
	if shapes.fits.size()==8:
		assembled = time
		h.tell("Почти близнецы. Только нижние камни потеплее будут. А если их поменять?")
	_save(h)


func _rect(c,id:String,r:Rect2,border:=4.) -> void:
	var shape := r.grow(border)
	c._box(id,shape.position.x,shape.position.y,shape.size.x,shape.size.y)


func _sprite(c,i:int,r:Rect2,ink:=Color.WHITE) -> void:
	var stone := Stage.image(c,"vaults/"+NAMES[i])
	c.draw_texture_rect(stone,Rect2(r.position+Vector2(-3,4),r.size),false,Color("190e1c",ink.a*.49))
	c.draw_texture_rect(stone,r,false,ink)


func _draw_master(c,done:bool,pry:bool) -> void:
	Stage.prop(c,"","vaults/centering",CRADLE,6)
	if not done:
		_rect(c,"o258",PIECES[2],8)
		_rect(c,"o257.master.3",PIECES[3],7)
		for j in [0,5]: _rect(c,"o257.master%d.0"%j,PIECES[j],5)
		c._contour("o257.master1.1",[61,362,113,283,192,226,290,196,318,265,231,283,147,337,116,362])
		c._contour("o257.master4.1",[337,199,430,221,510,266,583,358,510,360,440,314,362,286])
	for i in [3,0,5,1,4,2]:
		var box: Rect2 = PIECES[i]
		var strength := 1.
		if pry:
			var dt := time-depart
			var turn := smoothstep(.0,.48,dt)
			if i==2: box.position += Vector2(-68,-125)*turn
			var t := smoothstep(.48+KIND[i]*.139,1.14+KIND[i]*.139,dt)
			box.position += Vector2(280-142*KIND[i],211)*t
			strength = 1.-t
		if strength<.005: continue
		_sprite(c,i,box,Color(Color.WHITE,strength))
		if picked==KIND[i] and not done:
			c.draw_texture_rect(Stage.image(c,"vaults/"+NAMES[i]),box,false,Color("fff6b8",.54))


func _blanks(c) -> void:
	for row in 2:
		for i in 4:
			var key := str(row)+str(i)
			var box: Rect2 = BLANKS[row][i]
			var matched: bool = key in shapes.fits
			var t := smoothstep(.0,.34,time-float(marks.get(key,-1))) if matched else 0.
			box.position.y -= 16*sin(t*PI)
			var tint := Color("928376").lerp(TINT[row],t)
			_sprite(c,i,box,tint)
			_rect(c,"o257.raw."+key,box,9)
			if not matched: continue
			var chisel := box.get_center()+Vector2(1,-1)*box.size*.22
			c.draw_line(chisel-Vector2(4,1),chisel+Vector2(6,4),Color("6d503f"),2.,true)
			if t<1: Surf.glow(c,chisel,Vector2(76,85),Color("fff6c1",sin(PI*t)))


func _twins(c,active:bool) -> void:
	var build := smoothstep(.0,.85,time-assembled)
	var swap := smoothstep(.0,.88,time-exchanged)
	var checked: bool = shapes.checked
	var struck := int(shapes.swap)
	for row in 2:
		var offset: Vector2 = SHELVES[row]
		for i in [3,0,5,1,4,2]:
			var kind: int = KIND[i]
			var original: Rect2 = PIECES[i]
			var box := Rect2(offset+original.position*.53,original.size*.53)
			var warm := row
			if struck==kind:
				var src: Vector2 = SHELVES[1-row]
				box.position += (src-offset)*(1.-swap)+Vector2(197-394*row,0)*sin(PI*swap)
				warm = 1-row
			var from: Rect2 = BLANKS[row][kind]
			box = Rect2(from.position.lerp(box.position,build),from.size.lerp(box.size,build))
			_sprite(c,i,box,TINT[warm])
		if active and time-assembled>=.85:
			for i in [2,3,0,5,1,4]:
				var piece: Rect2 = PIECES[i]
				var which := str(row)+str(KIND[i])
				var id := "o257.pair."+which+"."+str(i)
				var rect := Rect2(offset+piece.position*.53,piece.size*.53)
				_rect(c,id,rect,7)
				if hand==id or grabbed==id:
					Surf.glow(c,rect.get_center(),rect.size*1.6,Color("ffdda5",.62))
		if struck<0: continue
		var strength := .22+.12*sin(time*4)
		if checked: strength = 1.-smoothstep(.26,1.48,time-sealed)
		for p in [Vector2(93,352),Vector2(287,232),Vector2(356,232),Vector2(541,352)]:
			var pos: Vector2 = offset+p*.53
			Surf.glow(c,pos,Vector2(46,68),Color("83d3ff",strength))
			Surf.glow(c,pos,Vector2(18,36),Color("fffce8",strength))


func _templates(c,done:bool) -> void:
	var t := smoothstep(.0,.79,time-depart) if done else 0.
	if t>=1: return
	if shapes.checked and not done: c._box("o257.dispatch",667,533,584,115)
	for i in shapes.templates:
		var shade := Color("ffe9ab",.97*(1.-t))
		var box: Rect2 = STENCILS[i]
		var src: Rect2 = PIECES[i]
		var u := smoothstep(.0,.37,time-float(marks.get("trace"+str(i),-1)))
		box = Rect2(src.position.lerp(box.position,u),src.size.lerp(box.size,u))
		box.position.y += t*t*154
		if not shapes.checked and not done: _rect(c,"o257.trace."+str(i),STENCILS[i],7)
		if i==picked or shapes.checked:
			Surf.glow(c,box.get_center(),box.size*1.9,Color("ffd691",(.52+.19*sin(time*3))*(1.-t)))
		_stencil(c,i,box,shade)
	if not hand.is_empty() and picked>=0 and tip.distance_to(start)>12:
		var size: Vector2 = STENCILS[picked].size*1.13
		_stencil(c,picked,Rect2(tip-size*.5,size),Color("ffedb9",.71))


func _stencil(c,i:int,box:Rect2,shade:Color) -> void:
	var stencil := Stage.image(c,"vaults/"+NAMES[i])
	# Светлая кромка под шаблоном позволяет видеть точный силуэт
	# камня даже на тёмной, почти чёрной стене.
	c.draw_texture_rect(stencil,box.grow(5.),false,shade)
	c.draw_texture_rect(stencil,box,false,Color("ba7039",shade.a))


func draw(c) -> void:
	var h = c.host
	var done: bool = h.step("L6/S2") or h.world.has_fact("result:L6")
	var pried: bool = h.world.has_fact("bypass:L6/S2")
	_draw_master(c,done,pried)
	if shapes.fits.size()==8: _twins(c,not done)
	elif not done: _blanks(c)
	_templates(c,done)
