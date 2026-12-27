extends "res://scripts/chapter/r26/VioletBench.gd"
## Второй экземпляр стенда. Одно основание, три сменных перемычки.
## До второго разряда запоминаются механические положения, после него
## вариант определяет только reward:5, даже при уходе без готовой вещи.

const LINKS := preload("res://assets/chapter/r26/azure/jumpers.png")
const KEYS := ["g","s","o"]
const NAMES := ["Переплетение","Плотная спираль","Перекрестие"]
const TONES := [Color("ffea80"),Color("e4e6ed"),Color("ff79d2")]
const LOOSE := {"o154.base":Vector2(256,555),"o154.left":Vector2(527,550),"o154.right":Vector2(715,550),
	"o155.g":Vector2(1011,467),"o155.s":Vector2(1011,551),"o155.o":Vector2(1011,635)}

func click(h,id:String) -> void:
	_drag = ""
	_motion = Vector2.ZERO
	if id=="o157":
		if h.world.take_amplifier():
			var chosen := KEYS.find(h.world.reward(5))
			h.state.refresh_world()
			h.snd.cue("glass")
			h.tell(["Переплетение. Теперь два других ребра поделятся свойствами.","Спираль получилась совсем плотная. По лишнему витку на каждом конце.","Ровное перекрестие. Вот интересно, а что они сделают, если я поставлю их рядом?"][chosen])
			h.sync()
		return
	if h.world.reward(5)!="":
		h.tell("Для второй такой штуки у меня нет основания.")
		return
	var s: Dictionary = h.world.recall("o154")
	if id in LOOSE or id=="o156.slide":
		_drag = id
		_origin = h.pointer
	elif id=="o155":
		s.erase("key")
		s.erase("seen")
		s.erase("x")
		_store(h,s)
	elif id=="o156":
		h.tell("Одного Фиолетового тут мало. Нужна дуга между двумя." if s.has("key") else "Гнёзда по бокам, а перемычка посередине.")
	else:
		h.tell("У Крона такой же стенд. Стекло слева, штырь справа.")

func _store(h,s:Dictionary) -> void:
	h.world.remember("o154",s)
	h.snd.cue("latch")
	h.sync()

func drag(h,p:Vector2,released:bool) -> void:
	if _drag=="": return
	_motion = p-_origin
	h.canvas.queue_redraw()
	if not released: return
	var id := _drag
	_drag = ""
	var part := id.get_slice(".",1)
	var s: Dictionary = h.world.recall("o154")
	if part=="slide":
		s.x = clampf(float(s.get("x",REST))+_motion.x,-47,47)
		if absf(s.x-STOP)<=10:
			s.x=STOP
			h.tell("Совпали. Ещё один залп, и снять её уже не получится.")
		_store(h,s)
		return
	var slot := CENTER
	var plate := part in ["left","right"]
	if plate: slot = PLATE_POS[0 if part=="left" else 1]
	var end: Vector2 = LOOSE[id]+_motion-slot
	if _motion.length()<7:
		if plate:
			s[id] = (int(s.get(id,3))+1)%4
			_store(h,s)
		elif part in KEYS:
			h.tell(h.world.data.rewards["5"].descriptions[part] if h.world.score(part)>=5 else "Под стеклом есть дорожка. Пока что в ней совсем нет света.")
		else: h.tell("В самую середину, между креплениями.")
		return
	if absf(end.y)>81 or absf(end.x)>(83 if plate else 167):
		h.snd.cue("wood")
		return
	if part=="base": s.base = true
	elif plate:
		if not s.has("base"):
			h.tell("Сперва уложу основание.")
			return
		if int(s.get(id,3))!=0:
			h.tell("Поверну пластину за выступ.")
			return
		s[part] = true
	elif part in KEYS:
		if not s.has("left") or not s.has("right"):
			h.tell("Нечем прижать концы.")
			return
		if h.world.score(part)<5:
			h.tell("Молчит. Цвета на дорожке совсем чуть-чуть.")
			return
		s.key = part
		s.erase("seen")
		s.erase("x")
		h.tell("Попробую дугу. Пока не сомкну контакты, перемычку можно снять.")
	_store(h,s)

func pulse(h,kind:String) -> void:
	if kind!="pair" or h.world.reward(5)!="": return
	flash(h,"o018")
	var s: Dictionary = h.world.recall("o154")
	if not s.has("key"): return
	if not s.has("seen"):
		s.seen = true
		s.x = REST
		_store(h,s)
		h.tell("Вон она, вторая риска. Нижнюю можно подвинуть.")
	elif s.x==STOP and h.world.claim(5,s.key):
		h.snd.cue("glass")
		h.state.refresh_world()
		h.tell("Есть! Обе пластины схватились. Сниму, пока не остыл.")
		h.sync()
	else: h.tell("Ещё ступенька между рисками. Сдвину нижнюю.")

func _link(c,i:int,pos:Vector2,w:float,power:float) -> void:
	var box := Rect2(pos-Vector2(w*.5,w*.125),Vector2(w,w*.25))
	var clip := Rect2(81,66+418*i,1093,272)
	c.draw_texture_rect_region(LINKS,Rect2(box.position+Vector2(-2,5),box.size),clip,Color("22113675"))
	c.draw_texture_rect_region(LINKS,box,clip,Color.WHITE if power>=1 else Color(.58,.58,.64))
	var lit := Rect2(pos.x-.26*w,pos.y-.036*w,.52*w,.07*w)
	c.draw_texture_rect_region(LINKS,lit,Rect2(343,163+418*i,568,76),Color(TONES[i],.8*power))

func _gauge(c,detail:bool) -> void:
	var f := 1.0-smoothstep(.04,1.18,_age(c,"o018"))
	var s: Dictionary = c.host.world.recall("o154")
	var x := float(s.get("x",REST))+(_motion.x if _drag=="o156.slide" else 0.0)
	var level := 1.0-clampf(absf(x-STOP)/70,0,1) if s.has("seen") else 0.0
	_steel_pin(c,47+72*level+f*26)
	if f>0 or s.has("seen"): c.glass_light(c,WINDOW,79,Color("c393ff"),maxf(f,.23+level*.46))
	if detail:
		_target(c,"o156.glass",_bevel(Rect2(163,219,176,151),48))
		_target(c,"o156.pin",_bevel(Rect2(949,156,100,180),16))
	if f>0: _animate(c)

func _assembly(c,surface:Transform2D,_detail:bool) -> void:
	var w = c.host.world
	if w.has_fact("item:Путевой усилитель"): return
	var s: Dictionary = w.recall("o154")
	var made: String = w.reward(5)
	var key: String = made if made!="" else s.get("key","")
	var whole := _bevel(Rect2(402,234,476,156),23)
	_target(c,"o157" if made!="" else "o156",whole)
	if key!="":
		c.draw_set_transform_matrix(surface)
		_link(c,KEYS.find(key),CENTER,437,1)
		if made!="": return
		_target(c,"o155",_bevel(Rect2(430,258,420,104),13))
		if s.has("seen"):
			var x := clampf(float(s.x)+(_motion.x if _drag=="o156.slide" else 0.0),-47,47)
			for p in [Vector2(STOP,-20),Vector2(x,21)]:
				c.draw_line(CENTER+p-Vector2(0,20),CENTER+p+Vector2(0,20),Color("8b39cc"),13,true)
				c.draw_line(CENTER+p-Vector2(0,20),CENTER+p+Vector2(0,20),SPARK,4,true)
			_target(c,"o156.slide",_bevel(Rect2(537,306,206,62),10))
	elif s.has("base"):
		c.draw_set_transform_matrix(surface*Transform2D(0.0,CENTER))
		_piece(c,"o016.base",false)
		for i in 2:
			if s.has(["left","right"][i]):
				c.draw_set_transform_matrix(surface*Transform2D(0.0,PLATE_POS[i]))
				_piece(c,PLATES[i],false)
	var parts := LOOSE.keys()
	if _drag in parts:
		parts.erase(_drag)
		parts.append(_drag)
	for id:String in parts:
		var part := id.get_slice(".",1)
		if s.has(part) or key==part: continue
		var point: Vector2 = LOOSE[id]+(_motion if _drag==id else Vector2.ZERO)
		if part in KEYS:
			c.draw_set_transform_matrix(surface)
			_link(c,KEYS.find(part),point,262,minf(1.0,w.score(part)/5.0))
			_target(c,id,_bevel(Rect2(point-Vector2(136,38),Vector2(272,76)),17))
		else:
			var a := 0.0 if part=="base" else float(s.get(id,3))*PI/2
			var pose := Transform2D(a,point)
			c.draw_set_transform_matrix(surface*pose)
			var polygon := _piece(c,"o016."+part,true,a)
			_target(c,id,pose*polygon)

func draw(c) -> void:
	_paths.clear()
	_draw_tester(c,TESTER_BOX,true)
