extends RefCounted

## Тиу. Пять отдельных барабанов на ближней оси. Результат переживает
## уход, незаконченный жест при возвращении останавливается на фиксаторе.
const Stage := preload("res://scripts/chapter/r26/LocalStage.gd")
const RIMS := [Rect2(42,94,264,341),Rect2(343,94,266,341),Rect2(640,94,266,341),Rect2(934,94,268,341),Rect2(1233,94,270,341)]
const RATES := [.44,1.15,-.86,1.52,-1.7]
const PIVOT := Vector2(983,406)
var angle := 0.0
var rest := 0.0
var holding := false
var previous := 0.0
var pulled := false
var moving := false
var spark := 0.0

func reset(h) -> void:
	angle = float(h.world.recall("o149").get("angle",0.0))
	rest = angle
	moving = false
	holding = false
	spark = 0

func tick(h, dt:float) -> void:
	if spark>0:
		spark = maxf(0,spark-dt)
		h.view.queue_redraw()
	if not moving: return
	angle = move_toward(angle,rest,dt*4.85)
	h.view.queue_redraw()
	if not is_equal_approx(angle,rest): return
	moving = false
	h.snd.cue("latch")
	h.world.remember("o149",{"angle":angle})
	if angle<0:
		h.tell("А это мы! Видно даже, откуда снесло маяк. Успел я как раз вовремя.")
	elif not h.step("S2.2/P1"):
		h.tell("Сколько здесь крошечных пристаней! А Тиу всё смотрит на свою книгу.")
	elif not h.step("S2.2/M1"):
		h.complete("S2.2/M1","")
	elif h.world.has_fact("flag:imprint") and "0.4/K1" in h.world.available_events():
		h.complete("0.4/K1","")
	elif not h.world.has_fact("flag:imprint") and h.world.has_fact("item:Второй Синий"):
		h.tell("Уже и след простыл… Сведу два Синих на стекле. Посмотрю, куда за это время уплывает берег.")
	else:
		h.tell("Разошлись. А пристани подходят друг к другу опять. Интересно, кто из них ждал дольше?")
	h.sync()

func begin(h) -> void:
	if moving: return
	holding = true
	previous = (h.pointer-PIVOT).angle()
	pulled = false

func drag(h,p:Vector2,released:bool) -> void:
	if not holding: return
	var aim := (p-PIVOT).angle()
	var arc := angle_difference(previous,aim)
	if not released and absf(arc)>.025 and p.distance_to(PIVOT)>46:
		pulled = true
		angle += arc
		previous = aim
		h.view.queue_redraw()
	if not released: return
	holding = false
	var direction := -1 if pulled and angle<rest else 1
	# Целый оборот оставляет деревянную ручку справа от колеса. При
	# обратном повороте проходим предыдущую пару сближений.
	rest = TAU*float(direction) + TAU*roundf(rest/TAU)
	if absf(rest-angle)>TAU+.05: rest = TAU*roundf(angle/TAU)
	moving = true
	h.snd.cue("use")

func expose(h, kind:String) -> void:
	spark = 1.15
	if kind!="pair" or not h.world.mark("flag:imprint"): return
	h.snd.cue("goal")
	h.tell("Берег остался на стекле. Так, теперь ещё оборот…")
	h.sync()

func draw(c) -> void:
	var atlas := Stage.image(c,"azure/z06_parts")
	for i in RIMS.size():
		var dest := Rect2(198+121*i,338,96,121)
		var src: Rect2 = RIMS[i]
		c.draw_texture_rect_region(atlas,dest,src)
		# Рамка и втулки неподвижны. За стеклом движется только эмаль.
		var off := fposmod(angle/TAU*RATES[i],1.0)
		var inner := dest.grow_individual(-12,-16,-12,-16)
		var crop := Rect2(src.position+src.size*Vector2(.125,.132),src.size*Vector2(.75,.736))
		if off>.001 and off<.999:
			c.draw_texture_rect_region(atlas,Rect2(inner.position,inner.size*Vector2(1,1-off)),
				Rect2(crop.position+Vector2(0,off*crop.size.y),crop.size*Vector2(1,1-off)))
			c.draw_texture_rect_region(atlas,Rect2(inner.position+Vector2(0,inner.size.y*(1-off)),inner.size*Vector2(1,off)),
				Rect2(crop.position,crop.size*Vector2(1,off)))
		if i in [1,2] and (spark>0 or c.host.world.has_fact("flag:imprint")):
			c.draw_texture_rect_region(atlas,dest,src,Color(1.05,1.36,1.84,maxf(.53,spark)))
	var end := PIVOT + Vector2(220,-13).rotated(angle)*Vector2(1,.73)
	var crank := Transform2D(Vector2(cos(angle),sin(angle)*.73),Vector2(-sin(angle),cos(angle)),PIVOT-c.position)
	for shade in [true,false]:
		var color := Color("180f1073") if shade else Color.WHITE
		var shift := Vector2(2,7) if shade else Vector2.ZERO
		crank.origin = PIVOT-c.position+shift
		c.draw_set_transform_matrix(crank)
		c.draw_texture_rect_region(atlas,Rect2(-29,-29,260,63),Rect2(62,655,1093,266),color)
		c.draw_set_transform(-c.position)
		c.draw_texture_rect_region(atlas,Rect2(end+Vector2(-27,-151)+shift,Vector2(56,163)),Rect2(1268,538,133,386),color)
	c._box("o149",end.x-37,end.y-163,78,194)
	c._round("o149.knob",PIVOT,55)
	c._box("o150",303,281,242,199)
	c._box("o151",72,141,145,250)
