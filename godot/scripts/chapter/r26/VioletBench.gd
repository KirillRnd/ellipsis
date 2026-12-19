extends RefCounted

## У деталей те же контуры на столе, в руке и в выемке. В сохранение
## попадают только закреплённые детали, повороты и положение бегунка.
const EDGE := preload("res://chapter/goods/vh-edge.png")
const MIRROR := preload("res://chapter/goods/secret-edge.png")
const RULER := preload("res://chapter/goods/05_graduations.png")
const PAINT := preload("res://chapter/art/zoom-01.png")
const SOCKET := preload("res://assets/chapter/r26/bench_socket.png")
const NICHE := preload("res://assets/chapter/r26/bench_niche.png")
const WINDOW := Vector2(168,223)
const FieldFocus := preload("res://scripts/chapter/ChapterFieldFocus.gd")
const ANGLE := 0.083
const SCALE := 0.82
const CENTER := Vector2(552, 360)
const SENSORS := [Vector2(421, 371), Vector2(687, 371)]
const SCALE_MARK := Vector2(155, 552)
const MIRROR_POS := Vector2(554,478)
const START := {
	"o016.base": Vector2(488, 510), "o016.left": Vector2(278, 482),
	"o016.right": Vector2(718, 528), "o017": Vector2(886, 556),
}
const PLATES := ["o016.left", "o016.right"]
const PLATE_UV := [Rect2(36, 178, 140, 128), Rect2(343, 178, 133, 128)]
const BRIDGE_UV := Rect2(176, 215, 167, 51)
const STOP := 27.0
const REST := -43.0
const DARK := Color("28172a")
const COPPER := Color("bc885d")
const SPARK := Color("fff7dc")
var _drag := ""
var _origin := Vector2.ZERO
var _motion := Vector2.ZERO
var _flash := {}
var _lifted := -1.0
var _angle_changed := {}
var _paths := {}


func reset() -> void:
	_drag = ""
	_motion = Vector2.ZERO
	_flash.clear()
	_angle_changed.clear()
	_lifted = -1.0
	_paths.clear()


func flash(host, id: String) -> void:
	_flash[id] = host.canvas.clock
	host.canvas.queue_redraw()


func hit(c, p: Vector2) -> String:
	var icon: Dictionary = c.focus.subject_at(p)
	if icon.get("id","") in ["o015","o024"]:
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
		"o024":
			if host.complete("P2/B1", "Ещё одна вставка для ребра Чертежа."):
				host.snd.cue("glass")
		"o016.slot":
			host.tell("Выемка вровень с длинным основанием.")
		"o018.glass":
			host.tell("В глубине стекла отражаются контакты стенда.")
		"o018.pin":
			host.tell("Штырь поднялся до упора." if host.step("P1/K3") else "Штырь свободно ходит в гнезде. К нему тянется тяга от перемычки.")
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
		"o022", "o023":
			host.tell("Фиолетовая эмаль." if id == "o022" else "Синяя эмаль.")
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
	var in_place := (Vector2(START[id]) + _motion - slot).rotated(-ANGLE)
	if absf(in_place.y) > 61 or absf(in_place.x) > (128 if id == "o016.base" else 71):
		host.snd.cue("wood")
		host.tell("Не здесь.")
		return
	if id == "o017":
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
	return clampf(x + shift.rotated(-ANGLE).x, -46.0, 46.0)


func _slot(id: String) -> Vector2:
	var offset := 0.0
	if id in PLATES:
		offset = (PLATE_UV[PLATES.find(id)].get_center().x - 256) * SCALE
	return CENTER + Vector2(offset,0).rotated(ANGLE)


func _age(c, id: String) -> float:
	return float(c.clock) - float(_flash.get(id,-5.0))


func _target(c, id: String, path: PackedVector2Array) -> void:
	_paths[id] = path
	c.focus.polygon(id, path)


func _sprite(c, id: String, texture: Texture2D, pos: Vector2, span: float) -> void:
	var extent := Vector2.ONE * span
	for j in [5,2]:
		c.icon(texture, pos+Vector2(j*0.4,j), extent, 0, Color("220e164d"))
	c.focus.icon(id, texture, pos, extent)


func draw(c) -> void:
	_paths.clear()
	if c.rm.id == "z01":
		_bench(c)
	elif c.rm.id == "z12":
		_niche(c)
	c.draw_set_transform(-c.position)


func _bench(c) -> void:
	var host = c.host
	_gauge(c)
	if not host.step("pickup/o015"):
		_sprite(c, "o015", RULER, SCALE_MARK, 160.0)
	if host.step("P1/R1"):
		return
	var rail := PackedVector2Array([Vector2(277,328),Vector2(820,376),Vector2(834,390),
		Vector2(820,397),Vector2(276,346),Vector2(262,336)])
	if not host.step("P1/T1"):
		_target(c, "o018", rail)
		return
	var state: Dictionary = host.world.recall("o016")
	var fixed: bool = host.step("P1/K1")
	var base: bool = fixed or state.get("base", false)
	if not base:
		_target(c, "o016.slot", rail)
		if _drag == "o016.base":
			c.draw_polyline(rail, Color("ffd998bf"), 3, true)
	var movable := []
	for id in START:
		if id == "o017" and not fixed:
			# Вся четвёрка уже лежит на столе. Перемычка нужна только
			# после установки пластин, когда для неё появляется паз.
			_draw_piece(c,id,START[id],ANGLE)
			continue
		var seated: bool = host.step("P1/K2") if id == "o017" else fixed or state.get(id.get_slice(".",1),false)
		if seated:
			_draw_piece(c,id,_slot(id),ANGLE)
		else:
			movable.append(id)
	var body := Transform2D(ANGLE, CENTER)
	if base:
		var whole := PackedVector2Array([Vector2(-180,-9),Vector2(-138,-9),Vector2(-138,-44),
			Vector2(-116,-52),Vector2(116,-52),Vector2(138,-44),Vector2(138,-9),Vector2(180,-9),
			Vector2(180,9),Vector2(138,9),Vector2(138,44),Vector2(116,52),Vector2(-116,52),
			Vector2(-138,44),Vector2(-138,9),Vector2(-180,9)])
		_target(c, "o019" if host.step("P1/F2") else "o018", body * whole)
		if host.step("P1/K2"):
			_draw_marks(c,body)
	if _drag in movable:
		movable.erase(_drag)
		movable.append(_drag)
	for id in movable:
		var angle := ANGLE
		if id in PLATES:
			var progress := smoothstep(0.0, 0.14, float(c.clock) - float(_angle_changed.get(id,-1)))
			angle += (int(state.get(id,3)) - (1.0-progress)) * PI / 2.0
			if progress < 1:
				_animate(c)
		var pos: Vector2 = START[id] + (_motion if _drag == id else Vector2.ZERO)
		var shape := _draw_piece(c,id,pos,angle)
		_target(c,id,shape)


func _alignment(host) -> float:
	if not host.step("P1/F1") or host.step("P1/R1"): return 0.0
	if host.step("P1/K3"): return 1.0
	var slider := _slider(host, _motion if _drag == "o017" else Vector2.ZERO)
	return 1.0-clampf(absf(slider-STOP)/(STOP-REST),0.0,1.0)


func _gauge(c) -> void:
	# Both fittings belong to the tester. A wave reaches the window directly,
	# a discharge on the instrument couples it to the height of the plunger.
	var sampling: bool = c.host.step("P1/F1") and not c.host.step("P1/R1")
	var age := minf(_age(c,"o018"),_age(c,"o018.glass"))
	var flash_level := 1.0-smoothstep(.15,1.18,age)
	var alignment := _alignment(c.host)
	if age<1.2: _animate(c)
	var power := maxf(.18+.45*alignment if sampling else .0,flash_level)
	c.draw_set_transform(WINDOW-c.position,-.42,Vector2(1,.79))
	if power>0: c.glass_light(c,Vector2.ZERO,84,Color("c06bff"),power)
	c.draw_set_transform(-c.position)
	var lens := PackedVector2Array()
	for i in 36: lens.append(WINDOW+(Vector2.from_angle(i*TAU/36)*Vector2(94,74)).rotated(-.42))
	_target(c,"o018.glass",lens)

	var factor: Vector2 = c.rect.size/PAINT.get_size()
	var top: Vector2 = c.rect.position+Vector2(1236,88)*factor
	var patch := Rect2(top,SOCKET.get_size()*factor)
	c.draw_texture_rect(SOCKET,patch,false)
	# Slide the original cylindrical shaft into the painted socket. Keep
	# its cap, grain and rim at their original scale throughout calibration.
	var pop := sin(PI*clampf(age/.67,0.0,1.0))
	var height := 55.0+25.0*pop
	if sampling:
		var rise := smoothstep(0,.35,_age(c,"o018"))
		height = lerpf(55.0,119.0+alignment*145.0, rise if not c.host.step("P1/K3") else 1.0)
	var base := Vector2(98,354)
	var section := PackedVector2Array()
	var uv := PackedVector2Array()
	for p in [Vector2(-30,0),Vector2(-24,7),Vector2(-12,10),Vector2(4,11),Vector2(21,8),Vector2(29,2),
			Vector2(29,-height),Vector2(25,-height-7),Vector2(11,-height-12),Vector2(-6,-height-13),
			Vector2(-21,-height-10),Vector2(-29,-height-5)]:
		var d: Vector2 = base+p+Vector2(-p.y*.012,0)
		section.append(top+d*factor)
		uv.append((Vector2(1236,88)+d+Vector2(2,70+height-354))/PAINT.get_size())
	c.draw_colored_polygon(section,Color.WHITE,uv,PAINT)
	var pin_zone := PackedVector2Array([top+Vector2(58,354-height-18)*factor,top+Vector2(140,354-height-18)*factor,
			top+Vector2(144,399)*factor,top+Vector2(51,399)*factor])
	_target(c,"o018.pin",pin_zone)


func _draw_piece(c, id: String, pos: Vector2, angle: float) -> PackedVector2Array:
	var placement := Transform2D(angle, Vector2.ONE * SCALE, 0, pos)
	c.draw_set_transform(pos - c.position, angle, Vector2.ONE * SCALE)
	var shape := PackedVector2Array()
	if id == "o016.base":
		# Стальная спинка под белыми накладками. Гнёзда повторяют контур
		# штифтов на крайних пластинах и остаются видны до посадки.
		var bed := Rect2(-162,-47,324,94)
		c.draw_rect(Rect2(bed.position+Vector2(3,8),bed.size), Color("270e159f"))
		c.draw_texture_rect_region(PAINT, bed, Rect2(393,409,306,43), Color("fff7de"))
		c.draw_rect(bed, Color("37211b"), false, 4)
		c.draw_rect(bed.grow(-4), COPPER, false, 2)
		for x in [-117,117]:
			for y in [-21,21]:
				c.draw_circle(Vector2(x,y), 14, COPPER, true,-1,true)
				c.draw_circle(Vector2(x,y), 12, DARK, true,-1,true)
			c.draw_line(Vector2(x,0), Vector2(signf(x)*162,0), DARK, 18)
		for strip in [Rect2(176,190,167,25), Rect2(176,266,167,29)]:
			c.draw_texture_rect_region(EDGE, Rect2(strip.position-Vector2(256,242),strip.size),strip)
		c.draw_rect(Rect2(-80,-27,167,51), Color("171327"))
		shape = PackedVector2Array([bed.position,Vector2(162,-47),bed.end,Vector2(-162,47)])
	elif id in PLATES:
		var uv: Rect2 = PLATE_UV[PLATES.find(id)]
		var dst := Rect2(-uv.size/2, uv.size)
		c.draw_texture_rect_region(EDGE, Rect2(dst.position+Vector2(4,6),dst.size),uv,Color("260d16a1"))
		c.draw_texture_rect_region(EDGE, dst, uv, Color("f6e5d8"))
		for p in [Vector2(-70,-12),Vector2(-21,-12),Vector2(-21,-46),Vector2(5,-64),
				Vector2(70,-64),Vector2(70,64),Vector2(5,64),Vector2(-21,45),Vector2(-21,12),Vector2(-70,12)]:
			shape.append(Vector2(-p.x,p.y) if id == "o016.right" else p)
	else:
		var dst := Rect2(BRIDGE_UV.position-Vector2(256,242),BRIDGE_UV.size)
		c.draw_texture_rect_region(EDGE, Rect2(dst.position+Vector2(4,6),dst.size),BRIDGE_UV,Color("290d1587"))
		c.draw_texture_rect_region(EDGE,dst,BRIDGE_UV)
		shape = PackedVector2Array([dst.position,Vector2(87,-27),dst.end,Vector2(-80,24)])
	c.draw_set_transform(-c.position)
	return placement * shape


func _draw_marks(c, body: Transform2D) -> void:
	var done: bool = c.host.step("P1/F2")
	var fixed: bool = c.host.step("P1/K3")
	var shown: bool = c.host.step("P1/F1")
	var x := STOP if fixed else _slider(c.host, _motion if _drag == "o017" else Vector2.ZERO)
	c.draw_set_transform(CENTER - c.position, ANGLE)
	var pulse := 1.0 - smoothstep(0,0.68,_age(c,"o018"))
	if pulse > 0.0:
		_animate(c)
	if not done:
		var notch := Rect2(x-12,-11,24,29)
		c.draw_rect(notch.grow(2),DARK)
		c.draw_texture_rect_region(EDGE,notch,Rect2(132,195,30,40))
	if shown:
		var marks := [[Vector2(STOP,-41),Vector2(STOP,-6)], [Vector2(x,1),Vector2(x,38)]]
		if done: marks = [[Vector2(STOP,-41),Vector2(STOP,38)]]
		for mark in marks:
			c.draw_line(mark[0],mark[1],Color("a02ef5",0.32+pulse*0.38),15+8*pulse,true)
			c.draw_line(mark[0],mark[1],Color("e385ff"),7,true)
			c.draw_line(mark[0],mark[1],SPARK,5 if done else 3,true)
	c.draw_set_transform(-c.position)
	if not fixed:
		_target(c,"o017",body * PackedVector2Array([Vector2(-68,-21),Vector2(71,-21),Vector2(71,24),Vector2(-68,24)]))


func _niche(c) -> void:
	var opened: bool = c.host.step("P2/K1")
	var lift := 0.0
	if opened:
		if _lifted < 0:
			_lifted = float(c.clock) if not _flash.is_empty() else float(c.clock)-1.0
		lift = smoothstep(0.0, 0.68, float(c.clock) - _lifted)
	var left := sin(PI * clampf(_age(c,"o022")/0.85,0,1))
	var right := sin(PI * clampf(_age(c,"o023")/0.85,0,1))
	var motion := _plate_motion(left,right,lift)
	if (opened and lift < 1.0) or minf(_age(c,"o022"),_age(c,"o023")) < 1.36:
		_animate(c)
	if motion != Transform2D.IDENTITY:
		var plate := FieldFocus.Focus.contours(FieldFocus.SHAPES["secret.01"])[0]
		# The whole casting slides behind the masonry. Keep texture coordinates
		# on the rigid piece, clipping the hidden part against the arch.
		var moved := motion * plate
		var inverse := motion.affine_inverse()
		c.draw_colored_polygon(plate,Color("22171e"))
		c.draw_texture_rect(NICHE,Rect2(278,394,542,140),false)
		for visible in Geometry2D.intersect_polygons(plate,moved):
			var uv := PackedVector2Array()
			for q in visible:
				uv.append((inverse*q-c.rect.position)/c.rect.size)
			c.draw_colored_polygon(visible,Color.WHITE,uv,c.base)
		c.draw_line(moved[0], moved[-1],Color("291b1c"),8,true)
		c.draw_line(moved[0], moved[-1],COPPER,3,true)
	if lift > 0.88 and not c.host.step("P2/B1"):
		_sprite(c,"o024",MIRROR,MIRROR_POS,290.0)
	for i in 2:
		var id := "o022" if i == 0 else "o023"
		var pad: Vector2 = SENSORS[i]
		var lens := PackedVector2Array()
		var uv := PackedVector2Array()
		for k in 48:
			var unit := Vector2.from_angle(k*TAU/48.0)
			lens.append(motion*(pad + unit*67.0))
			uv.append((Vector2(182,267)+unit*Vector2(122,105))/Vector2(1280,853))
		var pos := motion * pad
		var pulse := 1.0-smoothstep(0.26,1.35,_age(c,id))
		var glass := Color("ac39ef") if i == 0 else Color("1745fb")
		var ring := PackedColorArray([Color.WHITE])
		c.draw_polygon(Transform2D(0.0,Vector2(3,6)) * lens,PackedColorArray([Color("220f1280")]))
		c.draw_polygon(lens,ring,uv,PAINT)
		c.draw_set_transform(pos-c.position,motion.get_rotation())
		c.draw_circle(Vector2.ZERO,51,Color(glass,0.25 if i == 0 else 0.58),true,-1,true)
		c.draw_arc(Vector2.ZERO,47,3.54,4.2,12,Color("d9e7ff67"),2,true)
		c.draw_arc(Vector2.ZERO,52,0,TAU,48,Color("f6c391"),2,true)
		if pulse > 0: c.glass_light(c,Vector2.ZERO,51,glass.lightened(.18),pulse)
		c.draw_set_transform(-c.position)
		if not opened:
			_target(c,id,lens)


func _plate_motion(left: float, right: float, lift: float) -> Transform2D:
	var angle := (left-right)*.036*(1.0-lift)
	var hinge := Vector2(820 if angle>0 else 278,534)
	return Transform2D(angle,hinge-hinge.rotated(angle)-Vector2(0,137*lift))
