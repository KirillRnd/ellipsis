extends RefCounted
## Местные координаты весов — исходный рисунок 756 × 504. Ось, чаша,
## стрелка и ноль одни и те же для отрисовки, подсветки и захвата мышью.
const TABLE := Rect2(16, 36, 1076, 717)
const DIM := Vector2(756, 504)
const ZOOM := Vector2(1076.0/756, 717.0/504)
const AXIS := Vector2(288, 115)
const HOME := 407.0
const DIVISION := 74.0
const START := 547.0
const STRIP := 468.0
const HORIZONTAL := -.20
const TOLERANCE := 9.0
const WALL := preload("res://chapter/props/clear2.png")
const WEIGHT := preload("res://chapter/goods/03_galley_weight.png")
const SILK := preload("res://assets/chapter/r26/silk.png")
const BRASS := Color("fbd88c")
const DARK := Color("371b10")
const NEEDLE := Vector2(840, 458)
const EDGE := Vector2(1160, 407)
const SLIDER := "o049.slider"
const RULER := "o050.rule"
const FOLD := "o054"
const BALE := Rect2(414, 327, 137, 83)
const ARM := [8,53, 28,43, 36,34, 54,32, 51,21, 60,14, 74,16, 81,32, 99,40,
	260,73, 264,65, 304,67, 335,54, 607,106, 610,138, 586,142, 653,154,
	664,143, 675,143, 674,133, 685,127, 707,130, 710,145, 701,153, 722,155,
	725,177, 751,185, 753,210, 740,229, 720,224, 713,243, 680,236, 661,228,
	659,220, 328,175, 322,185, 253,171, 248,152, 69,101, 67,104, 31,98, 25,84, 11,84]
const BOWL := [0,321,57,320,112,327,145,331,182,347,199,375,201,408,197,449,167,473,131,489,59,502,0,504]

var _drag := ""
var _origin := Vector2.ZERO
var _move := Vector2.ZERO


func reset() -> void:
	_drag = ""
	_move = Vector2.ZERO


func _poly(values: Array) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for i in range(0, values.size(), 2):
		polygon.append(Vector2(values[i], values[i + 1]))
	return polygon


func _quad(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x,r.position.y), r.end, Vector2(r.position.x,r.end.y)])


func _value(state: Dictionary, id: String) -> float:
	var x := float(state.get(id, START if id == SLIDER else STRIP))
	if _drag == id: x += _move.x / ZOOM.x
	return clampf(x, 355, 560 if id == SLIDER else 494)


func _angle(state: Dictionary) -> float:
	var delta := _value(state, SLIDER) - HOME
	if state.get("weight", false): delta -= DIVISION
	if not state.get("unloaded", false): delta += 106
	return HORIZONTAL + clampf(delta * .00078, -.10, .20)


func _swing(state: Dictionary) -> Transform2D:
	var angle := _angle(state)
	return Transform2D(angle, AXIS - AXIS.rotated(angle))


func _hanger(state: Dictionary, left: bool) -> Vector2:
	return _swing(state) * (Vector2(55, 102) if left else Vector2(686, 232))


func _plate(state: Dictionary, left: bool) -> Vector2:
	# The suspension stays plumb when the arm rotates.
	var p := _hanger(state, left)
	return Vector2(62 if left else 694, p.y + 113)


func _cursor(state: Dictionary) -> Transform2D:
	var x := _value(state, SLIDER)
	return _swing(state) * Transform2D(.193, Vector2(x, 77 + (x-346)*.195))


func _scale(state: Dictionary) -> Transform2D:
	var x := _value(state, RULER)
	return _swing(state) * Transform2D(.193, Vector2(x, 142 + (x-346)*.195))


func _zones(c) -> Dictionary:
	if c.rm.id == "z15": return _cloth_zones(c)
	var state: Dictionary = c.host.world.recall("o049")
	var zones := {}
	zones[SLIDER] = _cursor(state) * _poly([-21,-21, 21,-21, 21,32, 0,58, -21,32])
	var strip := RULER if state.get("rule", false) else "o050"
	zones[strip] = _scale(state) * _quad(Rect2(-41, -11, 160, 34))
	for left in [true, false]:
		var pan := _plate(state, left)
		var lower := 60 if left else 63
		var size := Vector2(150, 135 + lower)
		zones["o051" if left else "o049"] = _quad(Rect2(pan + Vector2(-74, -lower), size))
	if state.get("unloaded", false) and not c.host.step("L1/08"):
		zones["o052"] = _quad(BALE.grow(6))
	for id in zones:
		zones[id] = Transform2D(0.0, ZOOM, 0.0, TABLE.position) * zones[id]
	return zones


func _cloth_zones(c) -> Dictionary:
	var zones := {}
	var state: Dictionary = c.host.world.recall("o054")
	if not c.host.world.has_fact("bypass:L1/P11"):
		zones["o055"] = _poly([847,201, 917,207, 988,279, 1020,392, 1039,524, 1034,644, 1040,720, 979,720, 987,501, 958,344, 921,272])
	if not c.host.step("L1/P11"):
		if not state.get("pulled", false):
			zones[FOLD] = _poly([787,439, 872,412, 946,425, 942,467, 832,505, 792,493])
		else:
			zones["o054.ends"] = _quad(Rect2(119,413,411,186))
		zones["o054.water"] = _poly([0,206, 93,184, 245,183, 319,207, 319,253, 217,291, 0,302])
	zones["o053.bad"] = _poly([1022,292, 1280,260, 1280,673, 1043,711, 1047,502])
	zones["o053.good"] = _poly([212,288, 673,201, 856,233, 927,349, 950,593, 512,666, 90,612, 103,372])
	return zones


func hit(c, p: Vector2) -> String:
	var zones := _zones(c)
	for id in zones:
		if Geometry2D.is_point_in_polygon(p, zones[id]): return id
	return ""


func draw(c) -> void:
	if c.rm.id == "z15": _draw_cloth(c)
	else: _draw_balance(c)
	var zones := _zones(c)
	for id in zones:
		if not c.hint and id != c.look_at: continue
		# The wide fabric itself must not hide the strand on its surface.
		if c.hint and id.begins_with("o053.") and not c.host.world.recall("o054").get("compared", false):
			continue
		c.focus.polygon(id, zones[id])


func _image(c, points: PackedVector2Array, motion := Transform2D.IDENTITY) -> void:
	var uv := PackedVector2Array()
	for p in points: uv.append(p / DIM)
	c.draw_polygon(motion * points, PackedColorArray([Color.WHITE]), uv, c.base)


func _background(c) -> void:
	# В исходной постановке в кадр вошла лишь одна чаша. Освобождаем
	# место для движения плеч, сохраняя исходные стойку и стол.
	c.draw_texture_rect_region(WALL, Rect2(-72,0,900,288), Rect2(115,0,526,160))
	for i in 6:
		var x := -72 + i * 150
		var coords := _quad(Rect2(x,285,150,219))
		var tex := _quad(Rect2(464 if i%2==0 else 576,351,112 if i%2==0 else -112,150))
		for j in tex.size(): tex[j] /= DIM
		c.draw_polygon(coords, PackedColorArray([Color("b8a095")]), tex, c.base)
	c.draw_line(Vector2(-72,285),Vector2(828,285),Color("6d4635"),4)
	c.draw_line(Vector2(-72,287),Vector2(828,287),Color("deae87"),2)
	_image(c, _poly([281,193,337,193,337,288,347,303,354,324,363,379,377,392,459,413,462,432,315,487,202,437,202,409,257,392,267,329,275,309]))
	_image(c, _poly([286,0,350,0,347,56,326,72,285,67]))
	c.draw_texture_rect_region(c.base, Rect2(282,54,56,143),Rect2(282,199,56,99))


func _rope(c, a: Vector2, b: Vector2, width: float) -> void:
	var n := a.direction_to(b).orthogonal()
	var off := n * width * .5
	var src := _poly([798,315,831,315,838,532,809,532])
	for i in src.size(): src[i] /= Vector2(1040,585)
	c.draw_line(a,b,Color("3b221cb0"),width+2.7,true)
	c.draw_polygon(PackedVector2Array([a-off,a+off,b+off,b-off]),PackedColorArray([Color.WHITE]),src,SILK)


func _bale(c, area: Rect2, ready: bool) -> void:
	var effect := Transform2D(0.0, area.size / Vector2(140,90), 0.0, area.position)
	var shape := _poly([0,26, 12,12, 72,2, 114,6, 136,19, 140,63, 117,81, 33,90, 4,75])
	var uv := PackedVector2Array()
	for p in shape: uv.append((p * 3.2 + Vector2(382,365)) / Vector2(1280,720))
	c.draw_colored_polygon(Transform2D(0.0,Vector2(3,5)) * (effect * shape), Color("23100e88"))
	c.draw_polygon(effect * shape, PackedColorArray([Color.WHITE if ready else Color("cda4af")]), uv, SILK)
	for x in [29, 105]:
		_rope(c,effect * Vector2(x, 11),effect * Vector2(x+8, 84), 5)
	if ready:
		c.draw_circle(effect * Vector2(104,40), 11, Color("72301a"))
		c.draw_circle(effect * Vector2(104,40), 7, Color("e6ad58"))


func _pan(c, state: Dictionary, left: bool) -> void:
	var hook := _hanger(state, left)
	var pan := _plate(state, left)
	var sign_x := 1 if left else -1
	var ring := hook + Vector2(0, 16)
	c.draw_arc(ring, 19, 0, TAU, 30, DARK, 10, true)
	c.draw_arc(ring, 19, 0, TAU, 30, Color("bd824c"), 6, true)
	c.draw_arc(ring, 18, -.56, 2.8, 15, BRASS, 2, true)
	var knot := ring + Vector2(0, 17)
	_rope(c, knot, pan + Vector2(-89*sign_x,26), 10)
	_rope(c, knot, pan + Vector2(82*sign_x,11), 9)
	var t := Transform2D(0.0, Vector2(sign_x,.79), 0.0, pan - Vector2(62*sign_x, 320*.79))
	_image(c, _poly(BOWL), t)
	_image(c, _quad(Rect2(0,321,72,182)),t * Transform2D(0,Vector2(-1,1),0,Vector2.ZERO))
	if left and state.get("weight", false):
		var place := Rect2(pan + Vector2(-47,-18), Vector2(108,108))
		c.draw_texture_rect(WEIGHT, Rect2(place.position+Vector2(4,4),place.size),false,Color("23141099"))
		c.draw_texture_rect(WEIGHT, place, false)
	elif not left and (not state.get("unloaded", false) or c.host.step("L1/08")):
		_bale(c, Rect2(pan + Vector2(-92,-21),Vector2(147,98)), c.host.step("L1/P11"))
	_rope(c,knot,pan+Vector2(53*sign_x,109),11)
	c.draw_circle(knot, 9, Color("84532b"))
	c.draw_arc(knot, 7, 2.6, 5.1, 10, BRASS, 3, true)


func _draw_balance(c) -> void:
	var state: Dictionary = c.host.world.recall("o049")
	c.draw_set_transform(TABLE.position - c.position, 0, ZOOM)
	_background(c)
	for left in [true,false]:
		_pan(c, state, left)
	_image(c, _poly(ARM), _swing(state))
	var rider := _cursor(state)
	var metal := rider * _poly([-17,-13, 12,-13, 17,-6, 17,32, 0,56, -17,32])
	c.draw_colored_polygon(metal, Color("ad713e"))
	metal.append(metal[0])
	c.draw_polyline(metal,DARK,3,true)
	c.draw_line(rider * Vector2(-14,-10), rider * Vector2(11,-10), BRASS, 2, true)
	for i in 3:
		c.draw_circle(rider * Vector2(0,6),12-3*i,[DARK,BRASS,Color("744323")][i])
	c.draw_line(rider * Vector2(0,24),rider * Vector2(0,50),DARK,3,true)
	var ruler := _scale(state)
	if state.get("rule", false):
		var brass := ruler * _quad(Rect2(-34,-6,142,22))
		c.draw_colored_polygon(brass, Color("e1ac68"))
		brass.append(brass[0])
		c.draw_polyline(brass,DARK,2,true)
		for i in range(-2,8):
			var x := DIVISION * i / 5
			c.draw_line(ruler * Vector2(x,-5), ruler * Vector2(x,13 if i in [0,5] else 2), DARK, 3 if i in [0,5] else 1.6, true)
		for i in 2:
			c.draw_string(preload("res://scripts/ui/UiTypography.gd").face(700),ruler * Vector2(i*DIVISION+4,13),str(i),HORIZONTAL_ALIGNMENT_LEFT,-1,14,DARK)
	else:
		c.draw_line(ruler * Vector2(-68,10),ruler * Vector2(96,10),Color("3c1911b8"),6,true)
		c.draw_line(ruler * Vector2(-68,10),ruler * Vector2(96,10),Color("eac083"),1.8,true)
	if state.get("unloaded", false) and not c.host.step("L1/08"):
		_bale(c, BALE, c.host.step("L1/P11"))
	c.draw_set_transform(-c.position)


func _thread(c, path: PackedVector2Array, tone: Color, width := 5.0) -> void:
	c.draw_polyline(path, Color("210d2499"), width+3.0, true)
	c.draw_polyline(path, tone, width, true)
	c.draw_polyline(path, tone.lightened(.38), 1.3, true)


func _draw_cloth(c) -> void:
	var state: Dictionary = c.host.world.recall("o054")
	var light := Color("daa1bc")
	var dark := Color("a13d85")
	if c.host.world.has_fact("bypass:L1/P11"):
		# Открытое полотно заменяет обвязку, бледный край виден во всю ширину.
		var spread := _poly([855,190, 977,208, 1080,268, 1280,259, 1280,720, 637,720, 842,589, 882,391])
		var uv := PackedVector2Array()
		for p in spread: uv.append(Vector2(428 + (p.x-637)*.65, 240+(p.y-190)*.8)/Vector2(1280,720))
		c.draw_polygon(spread, PackedColorArray([Color.WHITE]), uv, SILK)
		c.draw_colored_polygon(_poly([821,598, 927,540, 1092,547, 1280,518, 1280,720, 637,720]),Color("edc6cb54"))
		_rope(c,Vector2(1280,248),Vector2(1148,273),21)
		_rope(c,Vector2(1148,273),Vector2(1101,342),21)
	elif not state.get("pulled", false):
		var end := NEEDLE + Vector2(44,-5)
		if _drag == FOLD: end += _move.limit_length(470)
		_thread(c, PackedVector2Array([NEEDLE+Vector2(-30,20), NEEDLE-Vector2(8,19), NEEDLE+Vector2(18,-21), end]),light)
	else:
		if state.get("wet", false):
			c.draw_arc(Vector2(151,230),44,.18,2.77,18,Color("efbdd6b0"),3,true)
		if state.get("compared", false):
			var curve := Curve2D.new()
			curve.add_point(Vector2(446,448),Vector2.ZERO,Vector2(-100,14))
			curve.add_point(Vector2(212,504),Vector2(0,-42),Vector2(0,41))
			curve.add_point(Vector2(440,497),Vector2(-90,7))
			var thread := curve.get_baked_points()
			_thread(c,thread,dark,7)
			_thread(c,thread.slice(roundi(thread.size()*.76)),light,7)
		else:
			var tone := Color("9b3c70") if state.get("wet", false) else light
			_thread(c,_poly([139,521,211,489,275,482,340,472,408,480,486,443]),tone,8)
			for pos in [Vector2(139,521), Vector2(486,443)]:
				c.draw_circle(pos,9,light if pos.x>300 else dark)
	if c.host.step("L1/P11"):
		_thread(c,_poly([359,417,343,407,340,425,355,432,367,421,355,455,322,469]),BRASS,3)

func _store(host, id: String, state: Dictionary, text: String, sound := "use") -> void:
	host.world.remember(id, state)
	host.snd.cue(sound)
	host.tell(text)
	host.sync()


func click(host, id: String, mode: String, item: String) -> void:
	reset()
	if host.world.has_fact("result:L1"):
		host.tell("Оба дома уже рассчитались.")
		return
	if host.world.screen == "z15":
		_cloth_click(host, id, mode)
		return
	if host.world.screen != "z02": return
	var state: Dictionary = host.world.recall("o049")
	if mode == "pry":
		host.tell("Погну коромысло. Тогда уж точно ничего не взвешу.")
		return
	if mode == "use" and item == "Мерная полоска" and id in [SLIDER, RULER, "o050"]:
		if not host.world.has_fact("item:Мерная полоска"): return
		state.rule = true
		_store(host,"o049",state,"Полоска встала в паз. Ноль можно сдвинуть под стрелку.", "pin")
		return
	if mode == "use" and item == "Гирька Ладьи" and id == "o051":
		if not host.world.has_fact("item:Гирька Ладьи"): return
		if not state.get("rule",false) or not state.get("unloaded",false):
			host.tell("Сначала надо снять груз и выставить ноль на полоске.")
			return
		state.weight = true
		_store(host,"o049",state,"Одна мера. А если передвинуть бегунок на одно деление вправо?", "weight")
		return
	if mode == "use":
		host.tell("Сюда не подойдёт.")
		return
	match id:
		"o049":
			if not state.get("unloaded",false):
				state.unloaded = true
				_store(host,"o049",state,"Тюк снят. Правая подвеска даже пустая тянет вниз.", "cloth")
			else: host.tell("Пустая чаша. Гирьку надо класть слева.")
		"o051":
			if state.get("weight",false):
				state.weight = false
				_store(host,"o049",state,"Гирьку снял. Теперь можно положить тюки." if host.step("L1/P11") else "Гирьку снял.", "weight")
			else: host.tell("Для проверки нужна гирька Ладьи.")
		"o050":
			host.tell("Прямо под стрелкой след узкой полоски. На верстаке у Крона такая же.")
		"o052":
			if not host.step("L1/K02"):
				host.tell("Пустые чаши должны сравняться. Только тогда можно взвешивать.")
			elif not host.step("L1/P11"):
				host.tell("Далеко не все тюки годятся. Надо посмотреть пурпур под навесом.")
			elif state.get("weight",false):
				host.tell("Сначала сниму контрольную гирьку.")
			else:
				host.complete("L1/08", "Пурпур взвешен. К Ладье и Раковине разъезжаются два обоза.")
		SLIDER, RULER:
			if host.step("L1/K02"):
				host.tell("Уже проверено. Одно деление на одну меру.")
				return
			if not state.get("unloaded",false):
				host.tell("Сначала сниму тюк с правой чаши.")
				return
			if id == RULER and state.get("weight",false):
				host.tell("Чтобы поправить ноль, сниму гирьку.")
				return
			_drag = id
			_origin = host.pointer


func _cloth_click(host, id: String, mode: String) -> void:
	if not host.step("L1/K02"):
		host.tell("У самого края ткань светлее. По чему здесь отмеряют пурпур за зерно?")
		return
	if host.step("L1/P11"):
		host.tell("Отобранный пурпур уже у весов.")
		return
	var state: Dictionary = host.world.recall("o054")
	if mode == "pry":
		if id == "o055":
			host.complete("L1/P11","Обвязка лопнула. Ткань цела, но правая кромка выцвела. На весы пойдёт левый тюк.",true)
		else: host.tell("Жаль рвать ткань. Обвязка куда прочнее.")
		return
	match id:
		"o055": host.tell("Узел затянут так, что пальца под бечеву не просунуть.")
		FOLD:
			_drag = FOLD
			_origin = host.pointer
			host.tell("Потянуть за нить из сгиба до самой кромки.")
		"o054.water":
			if not state.get("pulled",false):
				host.tell("В тазу вода. Здесь остались короткие мокрые нитки.")
				return
			state.wet = true
			_store(host,"o054",state,"Нить намокла. Сложу пополам, здесь тень.", "cloth")
		"o054.ends":
			if not state.get("wet",false):
				host.tell("Сухая нить вся блестит на солнце.")
				return
			state.compared = true
			_store(host,"o054",state,"У правого тюка наружный конец светлее. На левом цвет ровный.", "cloth")
		"o053.good", "o053.bad":
			if not state.get("compared",false):
				host.tell("В складке цвет гуще. Тут бы сравнить на одной нитке.")
			elif id == "o053.bad": host.tell("На кромке цвет уже сошёл.")
			else: host.complete("L1/P11","У этого тюка и в сгибе, и с краю тот же цвет. Теперь на весы.")


func drag(host, p: Vector2, released: bool) -> void:
	if _drag.is_empty(): return
	_move = p - _origin
	host.canvas.queue_redraw()
	if not released: return
	var id := _drag
	if id == FOLD:
		reset()
		if p.x >= EDGE.x - 64:
			_store(host,"o054",{"pulled":true},"До самой кромки. В тени ещё не различить.", "cloth")
		else: host.tell("Нить тянется из сгиба вправо, до светлой кромки.")
		return
	var state: Dictionary = host.world.recall("o049")
	var value := _value(state,id)
	reset()
	var goal := HOME + DIVISION if id == SLIDER and state.get("weight",false) else HOME
	if absf(value - goal) <= TOLERANCE: value = goal
	state[id] = value
	if state.get("weight",false):
		if value == goal and _value(state,RULER) == HOME:
			host.world.remember("o049",state)
			host.complete("L1/K02","Одна мера, одно деление. Можно отбирать пурпур под навесом.")
			return
		_store(host,"o049",state,"Весы не сходятся. Если ноль сбит, надо снять гирьку и поправить полоску.", "weight")
		return
	var message := "Подвески ещё на разной высоте. Подвину бегунок."
	if _value(state,SLIDER) == HOME:
		if not state.get("rule",false): message = "Коромысло ровно. Под стрелкой след узкой полоски."
		elif _value(state,RULER) == HOME: message = "Стрелка на нуле. Положу на левую чашу гирьку Ладьи."
		else: message = "Коромысло ровно. Осталось подвести нулевую риску под стрелку."
	_store(host,"o049",state,message,"pin")
