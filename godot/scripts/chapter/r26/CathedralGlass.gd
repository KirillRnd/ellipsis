extends RefCounted

## У модели, в зеркале и над нефом одна и та же пара растущих нитей.
## Отдельная волна доходит почти до стыка. Почерк переплёта остаётся
## только в месте настоящего совпадения двух синих фронтов.
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const GLASS := [Color("238acc"),Color("7cd8ff"),Color("3fa9df"),Color("4881e6"),Color("78dbc9")]
var time := 0.
var shoots := {}
var joins := {}
var struck := {}


func tick(h,dt:float) -> void:
	time += dt
	for id in h.waves.partial:
		if not id.begins_with("o253.") and id!="o256": continue
		var strength := float(h.waves.feedback.get(id,0))
		if strength>float(struck.get(id,0)): shoots[id] = time
		struck[id] = strength
	for id in struck:
		if not h.waves.feedback.has(id): struck[id] = 0


func age(id:String) -> float:
	return time-float(shoots.get(id,-10))


func close(id:String) -> void:
	joins[id] = time


func grow(c,id:String,ends:Array,middle:Vector2,joined:bool,thickness:=16.,reflection:=false) -> void:
	var development := age(id)
	var joined_for := time-float(joins.get(id,-10))
	if not joined and (development>=1.82 or development<0): return
	var length := smoothstep(.0,.68,development)*(1.-smoothstep(.97,1.81,development))*.892
	if joined: length = maxf(length,smoothstep(.0,.53,joined_for))
	if length < .005: return
	var fullness := smoothstep(.23,1.16,joined_for) if joined else 0.
	var strength := .64 if reflection else 1.
	for hand in 2:
		var root: Vector2 = ends[hand]
		var first := root.lerp(middle,.23)
		var second := first.lerp(middle,.39)
		first.x = lerpf(root.x,first.x,.53)
		second.y = middle.y
		var spine := PackedVector2Array()
		var up := PackedVector2Array()
		var down := PackedVector2Array()
		for i in 17:
			var u := i*length/16.
			var p := root.bezier_interpolate(first,second,middle,u)
			var tangent := root.bezier_derivative(first,second,middle,u)
			var w := .6+.4*sin(u*PI)
			var normal := tangent.normalized().orthogonal()*thickness*w
			spine.append(p)
			up.append(p+normal)
			down.append(p-normal)
		if fullness>.001:
			_facets(c,up,down,fullness*strength)
		var width := lerpf(3.,1.,fullness)
		c.draw_polyline(spine,Color("3cadf6",.33*strength),width*4.,true)
		c.draw_polyline(spine,Color("c4faff",.83*strength),width,true)
		if not joined or joined_for<1.36:
			var glow := strength*(1-smoothstep(.49,1.28,joined_for) if joined else 1.)
			Surf.glow(c,spine[-1],Vector2(82,64),Color("68caff",glow))
			Surf.glow(c,spine[-1],Vector2(14,18),Color("edffff",glow))
	if joined and joined_for < 1.65:
		var flare := sin(PI*smoothstep(.36,1.62,joined_for))
		Surf.glow(c,middle,Vector2(190,130),Color("61deff",flare*strength))
		Surf.glow(c,middle,Vector2(233,24),Color("f9fcff",flare*strength))


func _facets(c,up:PackedVector2Array,down:PackedVector2Array,fill:float) -> void:
	var surface := PackedVector2Array()
	var opposite := PackedVector2Array()
	for i in up.size():
		var a := up[i].lerp(down[i],.5)
		surface.append(a.lerp(up[i],fill))
		opposite.append(a.lerp(down[i],fill))
	for i in range(0,surface.size()-1,2):
		var pane := PackedVector2Array([surface[i],opposite[i],surface[i+2],opposite[i+2]])
		for side in 2:
			var piece := PackedVector2Array([pane[side],pane[side+1],pane[side+2]])
			var uv := PackedVector2Array()
			for v in piece:
				uv.append((v+Vector2(-13+side*24,i-7)*fill)/c.rect.size)
			c.draw_colored_polygon(piece,Color(1.05,1.44,1.72,.81*fill),uv,c.base)
			c.draw_colored_polygon(piece,Color(GLASS[(i+side)%GLASS.size()],.47*fill))
			c.draw_line(piece[0],piece[1],Color("d4fafd",fill*.83),1.25,true)
	var rim := Color("a5eeff",.91*fill)
	c.draw_polyline(surface,rim,1.7,true)
	c.draw_polyline(opposite,rim,1.7,true)
