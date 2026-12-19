extends RefCounted

## КП-01 и маленький прибор в мастерской используют один стенд.
## В сохранение попадают только закреплённые детали, повороты и ход перемычки.
const PAINT := preload("res://assets/chapter/r26/bench/walnut.png")
const TESTER := preload("res://assets/chapter/r26/bench/tester.png")
const PLUNGER := preload("res://assets/chapter/r26/bench/plunger.png")
const EDGE := preload("res://assets/chapter/r26/bench/amplifier.png")
const CHASSIS := preload("res://assets/chapter/r26/bench/chassis.png")
const RULER := preload("res://assets/chapter/r26/bench/strip.png")
const TESTER_BOX := Rect2(98,165,1004,289)
const TESTER_UV := Rect2(36,48,2090,604)
const WINDOW := Vector2(249,291)
const PIN := Vector2(998,285)
const CENTER := Vector2(640,310)
const SCALE_MARK := Vector2(135,557)
const START := {
	"o016.base": Vector2(624,550), "o016.left": Vector2(348,550),
	"o016.right": Vector2(906,550), "o017": Vector2(1110,550),
}
const PLATES := ["o016.left", "o016.right"]
const PLATE_POS := [Vector2(493,310),Vector2(787,310)]
const PLATE_UV := [Rect2(130,108,563,488),Rect2(1479,108,563,488)]
const PLATE_BOX := [Rect2(-72,-56,130,112),Rect2(-58,-56,130,112)]
const BRIDGE_UV := Rect2(700,262,776,199)
const STOP := 27.0
const REST := -43.0
const SPARK := Color("fff7dc")
var _drag := ""
var _origin := Vector2.ZERO
var _motion := Vector2.ZERO
var _flash := {}
var _finished_at := -INF
var _angle_changed := {}
var _paths := {}


func reset() -> void:
	_drag = ""
	_motion = Vector2.ZERO
	_flash.clear()
	_angle_changed.clear()
	_finished_at = -INF
	_paths.clear()


func flash(host, id: String) -> void:
	_flash[id] = host.canvas.clock
	host.canvas.queue_redraw()


func hit(c, p: Vector2) -> String:
	var icon: Dictionary = c.focus.subject_at(p)
	if icon.get("id","") == "o015":
		return icon.id
	var ids := _paths.keys()
	ids.reverse()
	for id in ids:
		if Geometry2D.is_point_in_polygon(p, _paths[id]):
			return id
	return ""


func _animate(c) -> void:
	# Нельзя ставить следующую отрисовку в текущую очередь из самого draw.
	if not c.get_tree().process_frame.is_connected(c.queue_redraw):
		c.get_tree().process_frame.connect(c.queue_redraw, CONNECT_ONE_SHOT)


func click(host, id: String) -> void:
	_drag = ""
	_motion = Vector2.ZERO
	if START.has(id) and host.step("P1/T1") and not host.step("P1/R1"):
		if id == "o017" and host.step("P1/K2") and not host.step("P1/F1"):
			host.tell("На пластинах едва видны риски. Интересно, как они отзовутся на резонанс?")
			return
		_drag = id
		_origin = host.pointer
		return
	match id:
		"o015":
			if host.complete("pickup/o015", "На полоске выбиты деления. Ноль отмечен глубоким надрезом."):
				host.snd.cue("pin")
		"o019":
			if host.complete("P1/R1", "Усилитель готов. Можно поставить на ребро Чертежа."):
				host.snd.cue("glass")
		"o016.slot":
			host.tell("Выемка вровень с длинным основанием.")
		"o018.glass":
			host.tell("В глубине стекла отражаются контакты стенда.")
		"o018.pin":
			host.tell("Штырь поднялся до упора." if host.step("P1/K3") and not host.step("P1/R1") else "Штырь свободно ходит в гнезде.")
		"o018":
			if not host.step("P1/T1"):
				host.tell("Здесь что-то собирают. Сам Крон как раз рядом.")
			elif not host.step("P1/K1"):
				host.tell("На концах основания есть гнёзда для контактов.")
			elif not host.step("P1/K2"):
				host.tell("Между контактами остался паз.")
			elif not host.step("P1/F1"):
				host.tell("Нужен резонанс двух Фиолетовых. Прямо на корпусе.")
			elif not host.step("P1/K3"):
				host.tell("Одна риска ходит вместе с перемычкой.")
			else:
				host.tell("Риски совпали. Проверю ещё одним залпом.")
	host.canvas.queue_redraw()


func drag(host, p: Vector2, released: bool) -> void:
	if _drag.is_empty():
		return
	_motion = p - _origin
	host.canvas.queue_redraw()
	if not released:
		return
	var id := _drag
	_drag = ""
	if id == "o017" and host.step("P1/F1"):
		var now := _slider(host, _motion)
		if absf(now - STOP) <= 9.0:
			host.world.remember(id, {"x": STOP})
			host.snd.cue("latch")
			host.complete("P1/K3", "Одна линия. Ещё один залп.")
		else:
			host.world.remember(id, {"x": now})
			host.snd.cue("pin")
			host.tell("Риски всё ещё врозь.")
			host.sync()
		return
	var state: Dictionary = host.world.recall("o016")
	if _motion.length() < 7:
		if id in PLATES:
			state[id] = (int(state.get(id, 3)) + 1) % 4
			_angle_changed[id] = host.canvas.clock
			host.world.remember("o016", state)
			host.snd.cue("pin")
			host.sync()
		else:
			host.tell("Защёлки войдут в паз между пластинами." if id == "o017" else "Основание можно перетащить в выемку.")
		return
	var slot := _slot(id)
	var in_place := Vector2(START[id]) + _motion - slot
	if absf(in_place.y) > 61 or absf(in_place.x) > (128 if id == "o016.base" else 71):
		host.snd.cue("wood")
		host.tell("Не здесь.")
		return
	if id == "o017":
		if not host.step("P1/K1"):
			host.tell("Перемычка крепится между двумя контактами.")
			host.snd.cue("blocked")
			return
		host.snd.cue("latch")
		host.complete("P1/K2", "Перемычка встала. Теперь нужен резонанс на корпусе.")
		return
	if id in PLATES:
		if not state.get("base", false):
			host.tell("Пластины не на что крепить.")
			host.snd.cue("blocked")
			return
		if int(state.get(id, 3)) != 0:
			host.tell("Выступ не попадает в вырез. Щелчком можно повернуть пластину.")
			host.snd.cue("blocked")
			return
	state[id.get_slice(".",1)] = true
	host.world.remember("o016", state)
	host.snd.cue("latch")
	if state.get("left",false) and state.get("right",false):
		host.complete("P1/K1", "Пластины встали заподлицо. Между ними свободный паз.")
	else:
		host.tell("Встало точно. Пластины можно повернуть щелчком." if id == "o016.base" else "Контакт закреплён.")
		host.sync()


func _slider(host, shift: Vector2) -> float:
	var x := float(host.world.recall("o017").get("x", REST))
	return clampf(x + shift.x, -46.0, 46.0)


func _slot(id: String) -> Vector2:
	if id in PLATES: return PLATE_POS[PLATES.find(id)]
	return CENTER


func _age(c, id: String) -> float:
	return float(c.clock) - float(_flash.get(id,-5.0))


func _target(c, id: String, path: PackedVector2Array) -> void:
	_paths[id] = path
	c.focus.polygon(id, path)


func _alignment(host) -> float:
	if not host.step("P1/F1") or host.step("P1/R1"): return 0.0
	if host.step("P1/K3"): return 1.0
	var slider := _slider(host, _motion if _drag == "o017" else Vector2.ZERO)
	return 1.0-clampf(absf(slider-STOP)/(STOP-REST),0.0,1.0)


func _bevel(box: Rect2, bevel: float) -> PackedVector2Array:
	var x := Vector2(bevel,0)
	var y := Vector2(0,bevel)
	var top := Vector2(box.end.x,box.position.y)
	var bottom := Vector2(box.position.x,box.end.y)
	return PackedVector2Array([box.position+x,top-x,top+y,box.end-y,
		box.end-x,bottom+x,bottom-y,box.position+y])


func _sprite(c, texture: Texture2D, box: Rect2, region: Rect2, shadow: float, angle := 0.0) -> void:
	if shadow > 0.0:
		var offset := Vector2(.48,1).rotated(-angle) * shadow
		for f in [.5,1.0,1.4]:
			var shift := offset * float(f)
			c.draw_texture_rect_region(texture,Rect2(box.position+shift,box.size),region,
				Color(.12,.044,.116,.34-.13*float(f)))
	c.draw_texture_rect_region(texture,box,region)


func _steel_pin(c, height: float) -> void:
	# Нижняя кромка остаётся за эллиптической втулкой, из гнезда выходит
	# всё большая часть стержня. Крышка и блик движутся строго вместе.
	var section := PackedVector2Array()
	var uv := PackedVector2Array()
	for p in [Vector2(-30,0),Vector2(-27,8),Vector2(-18,14),Vector2(0,17),
			Vector2(18,14),Vector2(27,8),Vector2(30,0),Vector2(30,-height),Vector2(-30,-height)]:
		section.append(PIN+p)
		uv.append((Vector2(359,143)+Vector2(p.x,p.y+height)*6.15)/PLUNGER.get_size())
	c.draw_colored_polygon(section,Color.WHITE,uv,PLUNGER)


func _gauge(c, detail: bool) -> void:
	var age := minf(_age(c,"o018"),_age(c,"o018.glass"))
	var alignment := _alignment(c.host)
	var sampled: bool = c.host.step("P1/F1") and not c.host.step("P1/R1")
	var power := maxf(.18+.45*alignment if sampled else 0.0,1.0-smoothstep(.15,1.18,age))
	var height := 47.0+25.0*sin(PI*clampf(age/.67,0.0,1.0))
	if sampled:
		height = lerpf(47.0,84.0+72.0*alignment,smoothstep(0,.35,_age(c,"o018")) if not c.host.step("P1/K3") else 1.0)
	if not detail:
		# В мастерской два контакта, стекло и штырь отвечают на одну волну.
		var remaining := float(c.host.waves.feedback.get("o014",0))
		var pulse := sin(PI*clampf(remaining/1.15,0,1))
		power = maxf(power,pulse)
		height = maxf(height,47.0+43.0*pulse)
	_steel_pin(c,height)
	if power>0: c.glass_light(c,WINDOW,79,Color("be65fc"),power)
	if not detail: return
	if age<1.2: _animate(c)
	var lens := PackedVector2Array()
	for i in 40: lens.append(WINDOW+Vector2.from_angle(i*TAU/40)*Vector2(88,80))
	_target(c,"o018.glass",lens)
	_target(c,"o018.pin",_bevel(Rect2(PIN-Vector2(36,height),Vector2(72,height+42)),14))


func _plate_outline(right: bool) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for p in [Vector2(-72,-9),Vector2(-66,-12),Vector2(-40,-12),Vector2(-36,-20),
			Vector2(-24,-20),Vector2(-24,-39),Vector2(-11,-48),Vector2(3,-48),
			Vector2(8,-55),Vector2(58,-55),Vector2(58,55),Vector2(7,55),Vector2(0,48),
			Vector2(-14,48),Vector2(-24,38),Vector2(-24,20),Vector2(-36,20),
			Vector2(-40,12),Vector2(-66,12),Vector2(-72,9)]:
		shape.append(Vector2(-p.x,p.y) if right else p)
	return shape


func _piece(c, id: String, loose: bool, angle := 0.0) -> PackedVector2Array:
	var drop := 0.0
	if loose: drop = 11.0 if _drag==id else 5.0
	if id=="o016.base":
		var bed := Rect2(-161,-46,322,92)
		_sprite(c,CHASSIS,bed,Rect2(134,148,1904,412),drop)
		return _bevel(bed,15)
	if id in PLATES:
		var side := PLATES.find(id)
		_sprite(c,EDGE,PLATE_BOX[side],PLATE_UV[side],drop,angle)
		return _plate_outline(side==1)
	var bridge := Rect2(-91,-23,182,46)
	_sprite(c,EDGE,bridge,BRIDGE_UV,drop)
	return _bevel(bridge,9)


func _assembled(left: bool, right: bool) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for side in [0,1]:
		var edge := PackedVector2Array()
		if [left,right][side]:
			var plate := _plate_outline(side==1)
			# Зазор между пластинами чуть уже их наружной кромки.
			var seam := -85.0 if side==0 else 85.0
			edge.append(Vector2(seam,46))
			for i in plate.size():
				edge.append(plate[(i+10)%plate.size()]+Vector2(PLATE_POS[side])-CENTER)
			edge.append(Vector2(seam,-46))
		else:
			var end := _bevel(Rect2(-161,-46,322,92),15)
			for i in [5,6,7,0]:
				edge.append(end[i] if side==0 else Vector2(-end[i].x,end[i].y))
		if side==1: edge.reverse()
		shape.append_array(edge)
	return shape


func _marks(c, detail: bool, done: bool) -> void:
	var fixed: bool = c.host.step("P1/K3")
	var shown: bool = c.host.step("P1/F1")
	var x := STOP if fixed else _slider(c.host,_motion if _drag=="o017" else Vector2.ZERO)
	if not done:
		# Латунный язычок и риска движутся по стеклу под рукой игрока.
		c.draw_texture_rect_region(EDGE,Rect2(-73,-7,146,16),Rect2(775,292,619,31))
		var slider := Rect2(x-34,-6,68,14)
		_sprite(c,EDGE,slider,Rect2(782,334,614,48),2.5)
		if detail and not fixed:
			_target(c,"o017",_bevel(Rect2(CENTER-Vector2(90,25),Vector2(180,50)),10))
	if not shown or not detail: return
	var pulse := 1.0-smoothstep(.04,.68,_age(c,"o018"))
	var strength := 1.0
	if done:
		strength = 1.0-smoothstep(.6,1.15,float(c.clock)-_finished_at)
		if strength<=0: return
	var marks := [[Vector2(STOP,-41),Vector2(STOP,-5)], [Vector2(x,0),Vector2(x,38)]]
	if done: marks = [[Vector2(STOP,-41),Vector2(STOP,38)]]
	for mark in marks:
		c.draw_line(mark[0],mark[1],Color("7518da",(.4+pulse*.38)*strength),15+8*pulse,true)
		c.draw_line(mark[0],mark[1],Color("e385ff",strength),7,true)
		c.draw_line(mark[0],mark[1],Color(SPARK,strength),5 if done else 3,true)


func _assembly(c, surface: Transform2D, detail: bool) -> void:
	var host = c.host
	if host.step("P1/R1"): return
	var recess := _bevel(Rect2(381,249,521,124),22)
	if not host.step("P1/T1"):
		if detail: _target(c,"o018",recess)
		return
	var state: Dictionary = host.world.recall("o016")
	var fixed: bool = host.step("P1/K1")
	var base: bool = fixed or state.get("base",false)
	var left: bool = fixed or state.get("left",false)
	var right: bool = fixed or state.get("right",false)
	var joined: bool = host.step("P1/K2")
	var done: bool = host.step("P1/F2")
	if not base:
		if detail: _target(c,"o016.slot",recess)
	elif joined:
		# Прибор подъезжает к игроку только при проверочном залпе.
		# После загрузки он уже лежит у края верстака.
		var pos := CENTER
		var amount := 0.0
		if done and not detail:
			# На общем плане вставка лежит там же, где до сборки был корпус.
			surface = _front_edge(surface)
			pos = START["o016.base"]
			amount = 1.0
		elif done:
			if _finished_at == -INF:
				_finished_at = float(_flash.get("o018",-5.0))
			amount = smoothstep(.55,1.15,float(c.clock)-_finished_at)
			if amount<1.0: _animate(c)
			pos = CENTER.lerp(START["o016.base"],amount)
		c.draw_set_transform_matrix(surface*Transform2D(0.0,pos))
		_sprite(c,EDGE,Rect2(-219,-56,438,112),Rect2(130,108,1912,488),3+amount*6)
		if detail:
			_target(c,"o019" if done else "o018",Transform2D(0.0,pos)*_assembled(true,true))
		_marks(c,detail,done)
	else:
		c.draw_set_transform_matrix(surface*Transform2D(0.0,CENTER))
		_piece(c,"o016.base",false)
		for i in 2:
			if [left,right][i]:
				c.draw_set_transform_matrix(surface*Transform2D(0.0,PLATE_POS[i]))
				_piece(c,PLATES[i],false)
		if detail: _target(c,"o018",Transform2D(0.0,CENTER)*_assembled(left,right))
	if joined: return
	_loose(c,surface if detail else _front_edge(surface),base,left,right,detail)


func _front_edge(surface: Transform2D) -> Transform2D:
	# На общем плане детали лежат на узком участке перед стендом.
	# Нижняя кромка дерева на y=638, центр ряда на y=616.
	var ratio := surface.get_scale()*Vector2(.825,.59)
	var middle := surface*Vector2(TESTER_BOX.get_center().x,TESTER_BOX.end.y+32)
	return Transform2D(0.0,ratio,0.0,middle-Vector2(640,550)*ratio)


func _loose(c, surface: Transform2D, base: bool, left: bool, right: bool, detail: bool) -> void:
	var state: Dictionary = c.host.world.recall("o016")
	var loose := []
	if not base: loose.append("o016.base")
	if not left: loose.append("o016.left")
	if not right: loose.append("o016.right")
	loose.append("o017")
	if _drag in loose:
		loose.erase(_drag)
		loose.append(_drag)
	for id in loose:
		var angle := 0.0
		if id in PLATES:
			var progress := smoothstep(0,.14,float(c.clock)-float(_angle_changed.get(id,-1)))
			angle = (int(state.get(id,3))-(1.0-progress))*PI/2.0
			if progress<1: _animate(c)
		var pos: Vector2 = START[id]+(_motion if _drag==id else Vector2.ZERO)
		var placement := Transform2D(angle,pos)
		c.draw_set_transform_matrix(surface*placement)
		var shape := _piece(c,id,true,angle)
		if detail: _target(c,id,placement*shape)


func _draw_tester(c, box: Rect2, detail: bool) -> void:
	var ratio := box.size/TESTER_BOX.size
	var surface := Transform2D(0.0,ratio,0.0,box.position-TESTER_BOX.position*ratio-c.position)
	c.draw_set_transform_matrix(surface)
	_sprite(c,TESTER,TESTER_BOX,TESTER_UV,11)
	_gauge(c,detail)
	_assembly(c,surface,detail)
	if not detail and not c.host.step("pickup/o015"):
		c.draw_set_transform_matrix(_front_edge(surface)*Transform2D(-.19,SCALE_MARK))
		_sprite(c,RULER,Rect2(-105,-38,211,76),Rect2(Vector2.ZERO,RULER.get_size()),5,-.19)
	c.draw_set_transform(-c.position)


func draw_tester(c, box: Rect2) -> void:
	# Ф–04. Место на общем плане принадлежит переходу в КП–01.
	_draw_tester(c,box,false)


func draw(c) -> void:
	_paths.clear()
	_draw_tester(c,TESTER_BOX,true)
	if not c.host.step("pickup/o015"):
		var size := Vector2(211,76)
		for j in [5,2]:
			c.icon(RULER,SCALE_MARK+Vector2(j*.4,j),size,-.19,Color("220e1652"))
		c.focus.icon("o015",RULER,SCALE_MARK,size,-.19)
