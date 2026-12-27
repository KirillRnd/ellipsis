extends RefCounted

## Отметки на ободке и удачные стыки сохраняются независимо. Временно
## выровняв шнуры, можно снять грузики и снова увидеть прежний свод.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const Sites := preload("res://scripts/chapter/r26/Cathedral.gd")
const GLASS := ["o253.left","o253.middle","o253.right"]
var time := 0.
var hand := ""
var start := Vector2.ZERO
var tip := Vector2.ZERO
var carrying := ""
var tension := [0.,0.,0.]
var hinge := -1.
var placed := -1.
var previous := -1
var blueprint: Dictionary


static func lane(w) -> int:
	var joined: Array = w.recall("o252").get("joined",[])
	if joined.is_empty(): return 0
	return int(joined.front())


static func center(i:int) -> Vector2:
	var target: Array = Sites.TARGETS.z38[GLASS[i]]
	return Vector2(target[0],target[1])


func enter(h) -> void:
	blueprint = h.world.recall("o252")
	if blueprint.is_empty():
		blueprint = {"shard":-1,"ring":-1,"joined":[],"seen":[],"flat":[],"low":false}
		if h.step("L6/G1"): blueprint.joined = [0,1,2]
		if h.step("L6/S1"):
			blueprint.low = true
			blueprint.seen = [0,1]
			blueprint.ring = 1
			blueprint.flat = [0,1,2]
	for i in 3:
		if blueprint.low and i in blueprint.flat: tension[i] = 1.


func tick(dt:float) -> void:
	time += dt
	for i in 3:
		var low: bool = blueprint.low and i in blueprint.flat
		tension[i] = move_toward(tension[i],1. if low else 0.,dt*1.93)


func _save(h) -> void:
	h.world.remember("o252",blueprint)


func click(h,id:String) -> void:
	if not h.step("L6/M1"):
		if h.world.has_fact("item:Осколки"):
			h.tell("Стекло я принёс. А у розы ещё ободок остался.")
		else: h.tell("Верхушки в зеркале так и гнутся. Туда бы положить кусочек стекла.")
		return
	if h.step("L6/S2") or h.world.has_fact("result:L6"): return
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
	if pick in ["o252.shard","o254.rim"]:
		carrying = pick
		if start.distance_to(p)<14:
			h.snd.cue("latch")
			return
	var edge := target.get_slice(".",1)
	if edge.is_empty() or not edge.right(1).is_valid_int():
		if not carrying.is_empty(): h.snd.cue("wood")
		carrying = ""
		return
	var index := edge.right(1).to_int()
	if not index in range(3): return
	if pick.begins_with("o254.w") and target.begins_with("o254."):
		index = int(pick.right(1))
		carrying = ""
		_weight(h,index)
	elif target.begins_with("o252.") and carrying!="o254.rim":
		_mount(h,index)
	elif target.begins_with("o254.") and carrying!="o252.shard":
		if edge.begins_with("w") and carrying.is_empty(): _weight(h,index)
		else: _measure(h,index)
	else:
		h.snd.cue("blocked")
	carrying = ""
	h.sync()


func _mount(h,i:int) -> void:
	blueprint.low = false
	if i in blueprint.joined:
		h.tell("Здесь и без осколка держится.")
	else:
		previous = int(blueprint.shard)
		blueprint.shard = i
		placed = time
		h.snd.cue("glass")
	_save(h)


func _measure(h,i:int) -> void:
	blueprint.low = true
	blueprint.ring = i
	if i not in blueprint.seen: blueprint.seen.append(i)
	hinge = time
	_save(h)
	h.snd.cue("latch")
	if blueprint.seen.size()>=2 and not h.step("L6/S1") and h._first_thought("identical"):
		h.tell("Ни на волосок не разошлись. Стало быть, одно кружало на весь нижний ряд!")


func _weight(h,i:int) -> void:
	if not blueprint.low or blueprint.seen.size()<2:
		_measure(h,i)
		return
	if i in blueprint.flat: blueprint.flat.erase(i)
	else: blueprint.flat.append(i)
	_save(h)
	h.snd.cue("wood")
	if blueprint.flat.size()==3 and h.world.resolve("L6/S1"):
		h.tell("Так и верхние окна можно сложить. По одному образцу.")


func contact(h,id:String,glass) -> void:
	var i := GLASS.find(id)
	if i<0 or int(blueprint.shard)!=i or blueprint.low or i in blueprint.joined: return
	if not h.step("L6/M1") or not h.world.has_fact("item:Второй Синий"): return
	if h.step("L6/S2") or h.world.has_fact("result:L6"): return
	blueprint.joined.append(i)
	blueprint.shard = -1
	glass.close(id)
	_save(h)
	h.snd.cue("glass")
	if blueprint.joined.size()==3: h.world.resolve("L6/G1")
	h.sync()


static func emblem(c,p:Vector2,i:int,s:float) -> void:
	for j in i+1:
		var bead := p+Vector2((j-i*.5)*16,0)*s
		var point := Stage.image(c,"vaults/node")
		var extent := Vector2(26,35)*s
		c.draw_texture_rect(point,Rect2(bead-extent*.5,extent),false)


# Пять подвесов держат общую балку. Зеркало сокращает высоту деталей.
# Идёт одна развеска, один набор грузов, меняется только проекция.
var origin := Vector2.ZERO
var scale_ := Vector2.ONE


func _piece(c,key:String,rect:Rect2,mirror:bool,reverse:=false,shade:=Color.WHITE) -> void:
	if mirror:
		rect.position.y = 662-(rect.end.y-102)*.55
		rect.size.y *= .55
		reverse = not reverse
		shade = shade*Color(.88,.9,1.,.91)
	if reverse: rect.size.y *= -1
	c.draw_texture_rect(Stage.image(c,"vaults/"+key),Rect2(origin+rect.position*scale_,rect.size*scale_),false,shade)


func paint(c,glass,wide:=false) -> void:
	var h = c.host
	var ready: bool = h.step("L6/M1")
	var unlocked: bool = ready and not h.step("L6/S2") and not h.world.has_fact("result:L6")
	origin = Vector2(435,204) if wide else Vector2.ZERO
	scale_ = Vector2(.421,.27) if wide else Vector2.ONE
	if wide:
		var base := Stage.image(c,"vaults/z38")
		var from := Rect2(64,444,1152,256)
		c.draw_texture_rect_region(base,Rect2(473,317,465,84),
				Rect2(from.position*base.get_size()/c.rect.size,from.size*base.get_size()/c.rect.size))
	_piece(c,"spire",Rect2(151,495,978,160),false,false,Color(.9,.9,.9,.57))
	for x in [240,437,643,846,1040]:
		_piece(c,"cord",Rect2(x-3,69,6,42),false)
	for mirror in [false,true]:
		_piece(c,"bar",Rect2(135,101,1010,18),mirror)
		for x in [184,488,792,1096]:
			_piece(c,"strut",Rect2(x-22,111,44,184),mirror,true)
		for i in 3: _arch(c,glass,i,mirror,wide)
		for x in [184,488,792,1096]:
			_piece(c,"node",Rect2(x-19,263,38,38),mirror)
	if wide: return
	if unlocked or not ready:
		for i in 3:
			var at := center(i)
			c._round("o254.w"+str(i),Vector2(at.x,_depth(i)+225),39)
			c._box("o252.node"+str(i),at.x-149,288,298,143)
			c._box("o254.bay"+str(i),at.x-148,475,296,184)
	if not unlocked: return
	if blueprint.low or int(blueprint.shard)==-1 and blueprint.joined.size()<3:
		var pick := Vector2(152,426)
		c._round("o252.shard",pick,65)
		if hand=="o252.shard" and start.distance_to(tip)>8: pick=tip
		_shard(c,pick,1.16)
	var hoop := Vector2(1124,424)
	c._round("o254.rim",hoop,62)
	if hand=="o254.rim" and start.distance_to(tip)>8: hoop=tip
	_rim(c,hoop,.42)


func _depth(i:int) -> float:
	var original := float([24,69,32][i])
	if hand=="o254.w"+str(i) and tip.distance_to(start)>9:
		return clampf(tip.y-225,15.,81.)
	return lerpf(original,15.,smoothstep(.0,1.0,tension[i]))


func _project(p:Vector2,mirror:bool) -> Vector2:
	if mirror: p.y = 662-(p.y-102)*.55
	return origin+p*scale_


func _arch(c,glass,i:int,mirror:bool,wide:bool) -> void:
	var depth := _depth(i)
	var point := center(i)
	var x := point.x
	var flat: bool = i in blueprint.flat and blueprint.low
	var dye := Color("a9e3ff") if flat else Color.WHITE
	_piece(c,"curve",Rect2(x-152,163,304,depth),mirror)
	_piece(c,"cord",Rect2(x-3,163+depth,6,39),mirror)
	_piece(c,"bob",Rect2(x-17,193+depth,34,65),mirror,false,dye)
	if flat and not mirror: Surf.glow(c,_project(Vector2(x,222+depth),mirror),Vector2(57,66)*scale_,Color("7ddaff",.47))
	var height := lerpf(point.y-262,67.,smoothstep(.0,1.0,tension[i]))
	if hand=="o254.w"+str(i) and tip.distance_to(start)>9:
		height = 48+depth*1.35
	point.y = height+262
	var active: bool = int(blueprint.shard)==i and not blueprint.low
	var settled: bool = i in blueprint.joined and not blueprint.low
	var start_point := _project(Vector2(x-152,281),mirror)
	var end_point := _project(Vector2(x+152,281),mirror)
	var crown := _project(point,mirror)
	var target := Rect2(x-152,281,304,height)
	var trans := smoothstep(.49,1.42,time-float(glass.joins.get(GLASS[i],-5.))) if settled else .0
	if trans<1.: _piece(c,"curve",target,mirror,false,Color(Color.WHITE,1.-trans))
	if settled or active:
		glass.grow(c,GLASS[i],[start_point,end_point],crown,settled,scale_.x*(8. if mirror else 17.),mirror)
	if trans>0: _piece(c,"tracery",target,mirror,false,Color(Color.WHITE,trans))
	if active:
		var src := center(previous) if previous>=0 else Vector2(152,427)
		var bead := _project(src.lerp(point,smoothstep(.0,.32,time-placed)),mirror)
		if not mirror: _shard(c,bead,scale_.x)
		else: Surf.glow(c,crown,Vector2(155,57)*scale_,Color("5bc7ff",.31+.12*sin(time*4.)))
	if mirror and blueprint.low and int(blueprint.ring)==i: _rim(c,_project(Vector2(x,264),true),.965*scale_.x)
	if settled and i==int(blueprint.joined.front()):
		_piece(c,"rosette",Rect2(x-32,point.y-32,64,64),mirror)
	if settled or not active:
		emblem(c,crown,i,scale_.x*(.58 if mirror else 1.))


func _shard(c,point:Vector2,s:float) -> void:
	var size := Vector2(106,63)*s
	var arch := Stage.image(c,"vaults/shards")
	Surf.paint(c,arch,Rect2(Vector2.ZERO,arch.get_size()),point,size,Color.WHITE,PI)
	Surf.glow(c,point,size*1.1,Color("51afff",.37+.14*sin(time*4.)))


func _rim(c,point:Vector2,s:float) -> void:
	var rim := Stage.image(c,"vaults/rim")
	var size := Vector2(320,121)*s
	c.draw_texture_rect(rim,Rect2(point-size*.5,size),false)
	if time-hinge<=.62: Surf.glow(c,point,size*1.6,Color("ffe7a0",.53*(1.-(time-hinge)/.62)))
