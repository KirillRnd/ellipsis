extends RefCounted
## Местные координаты весов — исходный рисунок 756 × 504. Ось, чаша,
## стрелка и ноль одни и те же для отрисовки, подсветки и захвата мышью.
const Water := preload("res://scripts/chapter/r26/SeaSprites.gd")
const TABLE := Rect2(16, 36, 1076, 717)
const ZOOM := Vector2(1076.0/756, 717.0/504)
const AXIS := Vector2(288, 115)
const HOME := 407.0
const DIVISION := 74.0
const START := 547.0
const STRIP := 468.0
const HORIZONTAL := -.20
const TOLERANCE := 9.0
const BACK := preload("res://assets/chapter/r26/scales/balance.png")
const PARTS := preload("res://assets/chapter/r26/scales/atlas.png")
const THREAD := preload("res://assets/chapter/r26/scales/thread.png")
const SILK := preload("res://assets/chapter/r26/silk.png")
const OPENED := preload("res://assets/chapter/r26/scales/opened.png")
const STRIP_IMAGE := preload("res://assets/chapter/r26/bench/strip.png")
const WEIGHT := preload("res://chapter/goods/03_galley_weight.png")
const BEAM := Rect2(51,45,1433,126)
const AXLE := Rect2(51,45,159,126)
const PAN := Rect2(70,293,740,222)
const RING := Rect2(941,215,222,264)
const CHAIN := Rect2(1319,205,54,793)
const RIDER := Rect2(968,510,161,440)
const PARCEL := Rect2(76,578,719,385)
const CORD := Rect2(15,107,1509,244)
const FOLDED := Rect2(106,432,1385,289)
const KNOT := Rect2(520,766,490,164)
const MEASURE := Rect2(70,205,2030,310)
const DARK := Color("371b10")
const NEEDLE := Vector2(840, 458)
const EDGE := Vector2(1160, 407)
const SLIDER := "o049.slider"
const RULER := "o050.rule"
const FOLD := "o054"
const BALE := Rect2(414, 327, 137, 83)


var _drag := ""
var _origin := Vector2.ZERO
var _move := Vector2.ZERO
var _masks := {}
var _sway := 0.0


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
	return HORIZONTAL + _sway + clampf(delta * .00078, -.10, .20)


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
	if c.rm.id == "z15":
		_draw_cloth(c)
		_cloth_edges(c)
	else:
		_draw_balance(c)


func _cloth_edges(c) -> void:
	if not c.hint and c.look_at.is_empty(): return
	# Обе кромки уходят за нижнюю границу кадра. Зона выбора по-прежнему
	# оставляет место нити, а по контуру светится весь видимый край.
	for id in _cloth_zones(c):
		if not c.hint and id != c.look_at: continue
		if c.hint and id.begins_with("o053.") and not c.host.world.recall("o054").get("compared", false):
			continue
		match id:
			"o053.good":
				c.focus.polygon(id,_poly([-8,326,82,312,157,285,229,278,304,258,358,236,450,223,
					582,205,667,210,742,192,812,193,896,209,922,238,949,297,965,362,980,446,
					990,509,986,610,975,726,-8,726]))
			"o053.bad":
				c.focus.polygon(id,_poly([960,210,1020,207,1094,211,1165,225,1239,233,1288,242,
					1288,726,1047,726,1035,642,1044,511,1030,421,1011,340,990,266]))
			"o055":
				c.focus.polygon(id,_poly([887,209,935,203,965,226,986,264,1014,332,1030,411,
					1041,506,1033,640,1046,726,975,726,987,606,991,522,979,442,958,339,939,276,916,232]))
			"o054.water":
				c.focus.polygon(id,_poly([-8,202,67,182,155,177,243,185,305,201,321,215,
					308,230,263,245,174,263,66,273,-8,272]))


func _outline(c, id: String, src: Rect2, dest: Rect2, motion := Transform2D.IDENTITY,
		sheet: Texture2D = PARTS) -> void:
	if c.rm.id=="stores" or (not c.hint and c.look_at != id): return
	if not _masks.has(src):
		var pixels := sheet.get_image()
		if pixels.is_compressed(): pixels.decompress()
		_masks[src] = ImageTexture.create_from_image(pixels.get_region(Rect2i(src)))
	var center := motion * dest.get_center()
	var size := dest.size
	if c.rm.id == "z02":
		center = TABLE.position + center*ZOOM
		size *= ZOOM
	var rect := Rect2(center-size*.5,size)
	c.focus.offer(id,_masks[src],rect,motion.get_rotation(),id+str(src.position))


func _image(c, src: Rect2, dest: Rect2, motion := Transform2D.IDENTITY,
		tint := Color.WHITE, sheet: Texture2D = PARTS) -> void:
	var uv := _quad(src)
	for i in uv.size(): uv[i] /= sheet.get_size()
	c.draw_polygon(motion * _quad(dest), PackedColorArray([tint]), uv, sheet)


func _background(c) -> void:
	# Фон в полный кадр. Место стыка двух половин приходится на ось,
	# так стойка остаётся под шарниром при любой ширине поля.
	var start: Vector2 = (c.position - TABLE.position) / ZOOM
	var end := TABLE.size/ZOOM - start
	var pivot := 622.0
	var dims := BACK.get_size()
	# Обе чаши даже в нижнем положении должны оставаться над столешницей.
	dims.y -= 73
	c.draw_texture_rect_region(BACK, Rect2(start, Vector2(AXIS.x-start.x,end.y-start.y)),
		Rect2(0,0,pivot,dims.y))
	c.draw_texture_rect_region(BACK, Rect2(AXIS.x,start.y,end.x-AXIS.x,end.y-start.y),
		Rect2(pivot,0,dims.x-pivot,dims.y))


func _chain(c, a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	var pose := Transform2D((b-a).angle()-PI*.5, a)
	# Use a complete number of links, keeping their thickness constant.
	var links := clampi(roundi(length/8.2),3,10)
	_image(c, Rect2(CHAIN.position,Vector2(CHAIN.size.x,57+73*links)),
		Rect2(-4,-2,8,length+4),pose)


func _bale(c, area: Rect2, ready: bool) -> void:
	_image(c, PARCEL, Rect2(area.position+Vector2(3,5),area.size), Transform2D.IDENTITY, Color("2a151cb0"))
	_image(c, PARCEL, area, Transform2D.IDENTITY, Color.WHITE if ready else Color("deaeae"))
	if ready:
		_image(c,KNOT,Rect2(area.position+Vector2(46,8),Vector2(60,22)),
			Transform2D.IDENTITY,Color.WHITE,THREAD)


func _pan(c, state: Dictionary, left: bool) -> void:
	var hook := _hanger(state, left)
	var pan := _plate(state, left)
	var lead := 1.0 if left else -1.0
	var knot := hook + Vector2(0,32)
	_image(c,RING,Rect2(hook-Vector2(17,7),Vector2(34,43)))
	_chain(c,knot,pan+Vector2(-94,56))
	_chain(c,knot,pan+Vector2(94,56))
	var bowl := Rect2(pan+Vector2(-106,36),Vector2(212,76))
	_image(c,PAN,bowl)
	_outline(c,"o051" if left else "o049",PAN,bowl)
	if left and state.get("weight", false):
		var place := Rect2(pan + Vector2(-51,-37), Vector2(102,102))
		c.draw_texture_rect(WEIGHT, Rect2(place.position+Vector2(4,4),place.size),false,Color("23141099"))
		c.draw_texture_rect(WEIGHT, place, false)
		_outline(c,"o051",Rect2(Vector2.ZERO,WEIGHT.get_size()),place,Transform2D.IDENTITY,WEIGHT)
	elif not left and (not state.get("unloaded", false) or c.host.step("L1/08")):
		var package := Rect2(pan + Vector2(-75,-18),Vector2(150,83))
		_bale(c, package, c.host.step("L1/P11"))
		_outline(c,"o049",PARCEL,package)
	# Front rim covers the foot of the cargo and the weight.
	_image(c,Rect2(70,373,740,142),Rect2(bowl.position+Vector2(0,76*80.0/222),
		Vector2(212,76*142.0/222)))
	var eye := pan+Vector2(lead*31,70)
	_chain(c,knot,eye)
	_image(c,RING,Rect2(eye-Vector2(8,6),Vector2(16,18)))


func _gauge(c, state: Dictionary) -> void:
	# В координатах наклонённой балки 65 единиц между двумя направляющими
	# дают сдвиг вдоль неё. Учитываем его, чтобы кончик бегунка и риска
	# на полоске Крона совпадали при каждом угле поворота весов.
	var ruler := _scale(state) * Transform2D(0.0,Vector2(-65*sin(.193),0))
	var pitch := DIVISION/(1519.0-346.0)
	var strip := Rect2((70-346)*pitch,-6,2030*pitch,22)
	_outline(c,RULER if state.get("rule",false) else "o050",MEASURE,strip,ruler,STRIP_IMAGE)
	if state.get("rule",false):
		_image(c,MEASURE,strip,ruler,Color.WHITE,STRIP_IMAGE)
		for i in 2:
			c.draw_string(preload("res://scripts/ui/UiTypography.gd").face(700),
				ruler * Vector2(i*DIVISION+4,11),str(i),HORIZONTAL_ALIGNMENT_LEFT,-1,14,DARK)
	else:
		# The recess has the outline of the missing strip, down to its broken tip.
		var worn := Rect2(strip.position+Vector2(0,1.3),strip.size)
		_image(c,MEASURE,worn,ruler,Color("ffd482aa"),STRIP_IMAGE)
		_image(c,MEASURE,strip,ruler,Color("381816d4"),STRIP_IMAGE)
	var rider := _cursor(state)
	_image(c,RIDER,Rect2(-12,-15,29,77),rider,Color("270d1888"))
	_image(c,RIDER,Rect2(-14.5,-18,29,77),rider)
	_outline(c,SLIDER,RIDER,Rect2(-14.5,-18,29,77),rider)


# С причала видны те же чаши, что и при осмотре. Колебание от Ф
# затухает в пределах отклика, не сбивая выставленный игроком ноль.
func draw_at_quay(c) -> void:
	var state: Dictionary = c.host.world.recall("o049")
	var scale := Vector2(.43,.50)
	var pin := Vector2(912,302)
	c.draw_set_transform(pin - AXIS*scale - c.position,0,scale)
	var t := 1.0-clampf(float(c.host.waves.feedback.get("o040",0.0))/1.15,0,1)
	_sway = -.32*sin(3*PI*t)*(1.0-t)
	_draw_arm(c,state)
	# The moving parts cover the merchant. Their silhouettes intercept the
	# pointer even before a hover or a Tab pass.
	var at := Transform2D(0.0,scale,0.0,pin-AXIS*scale)
	var bar := _swing(state)*Transform2D(-HORIZONTAL,AXIS)
	c.focus.surface("z02",at*bar*_quad(Rect2(-271,-46,724,92)),"balance/beam")
	c.focus.surface("z02",_poly([898,267,912,251,928,272,923,432,936,465,982,497,982,520,
		927,530,836,519,838,497,883,468,902,432]),"balance/column")
	for left in [true,false]:
		var p := _plate(state,left)
		var hook := _hanger(state,left)
		var pan := _poly([-105,46,-82,35,-11,-85,10,-85,84,35,105,46,99,81,69,101,0,110,-69,101,-99,81])
		pan[2] = hook-p+Vector2(-12,23)
		pan[3] = hook-p+Vector2(12,23)
		c.focus.surface("z02",at*Transform2D(0.0,p)*pan,"balance/left" if left else "balance/right")
	_sway = 0.0
	c.draw_set_transform(-c.position)


func _draw_balance(c) -> void:
	var state: Dictionary = c.host.world.recall("o049")
	c.draw_set_transform(TABLE.position - c.position, 0, ZOOM)
	_background(c)
	_draw_arm(c,state)
	if state.get("unloaded", false) and not c.host.step("L1/08"):
		_bale(c, BALE, c.host.step("L1/P11"))
		_outline(c,"o052",PARCEL,BALE)
	c.draw_set_transform(-c.position)


func _draw_arm(c, state: Dictionary) -> void:
	for left in [true,false]:
		_pan(c,state,left)
	var bar := _swing(state) * Transform2D(-HORIZONTAL,AXIS)
	_image(c,BEAM,Rect2(-271,-46,724,92),bar)
	_image(c,AXLE,Rect2(AXIS-Vector2(41,40),Vector2(82,80)))
	_gauge(c,state)


func _thread(c, src: Rect2, area: Rect2, tint := Color.WHITE, motion := Transform2D.IDENTITY) -> void:
	_image(c,src,Rect2(area.position+Vector2(1,3),area.size),motion,Color("170c28be"),THREAD)
	_image(c,src,area,motion,tint,THREAD)
	if src != KNOT and not c.host.step("L1/P11"):
		var id := "o054.ends" if c.host.world.recall("o054").get("pulled",false) else FOLD
		_outline(c,id,src,area,motion,THREAD)


func _draw_cloth(c) -> void:
	var state: Dictionary = c.host.world.recall("o054")
	if c.host.world.has_fact("bypass:L1/P11"):
		c.draw_texture_rect(OPENED,Rect2(c.position,c.size),false)
	elif not state.get("pulled", false):
		var end := NEEDLE + Vector2(56,-8)
		if _drag == FOLD: end += _move.limit_length(470)
		var start := NEEDLE+Vector2(-54,15)
		var span := end-start
		var height := clampf(span.length()*.38,28,58)
		_thread(c,CORD,Rect2(0,-height*.5,maxf(3.0,span.length()),height),
			Color.WHITE,Transform2D(span.angle(),start))
	elif state.get("compared", false):
		_thread(c,FOLDED,Rect2(154,438,355,105))
	else:
		if state.get("wet", false):
			Water.paint(c,Water.SPRAY,Water.RINGS,Vector2(151,222),Vector2(159,47),Color("efbdd6bf"))
		var tint := Color("cd9cae") if state.get("wet",false) else Color.WHITE
		_thread(c,CORD,Rect2(0,-33,379,79),tint,Transform2D(-.13,Vector2(125,504)))
	if c.host.step("L1/P11"):
		_thread(c,KNOT,Rect2(289,408,129,53))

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
