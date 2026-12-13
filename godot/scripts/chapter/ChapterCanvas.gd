extends Control
## Painted plates remain untouched. Light, actors, pickups, stateful mechanisms,
## hover shapes and travelling wave fronts share the same 1280×720 transform.
const FIGURES := {
	"vh.01":"cron", "vh.02":"irvel", "vh.03":"warn", "stores.05":"merchant",
	"port.03":"porter", "port.04":"cart", "gates.01":"guard", "gates.05":"lamp",
	"court.01":"orum", "court.04":"stretcher", "hub.01":"cron", "hub.02":"tiu",
	"treasure.01":"chest", "sea.01":"winch", "sea.02":"buoy", "siege.02":"fence",
	"sluice.02":"receiver", "sluice.03":"winch", "war.07":"fence", "varn.01":"warn",
	"battle.01":"winch", "battle.03":"fence", "battle.04":"winch", "race.01":"lamp",
	"race.02":"flag","recogn.01":"knight", "fight.01":"cron", "fight.02":"knight",
	"fight.03":"fence", "fight.04":"receiver","return.01":"cron",
	"lev.05":"letter","court.05":"letter","gates.02":"letter"
}
const MARKS := {"T":"↑","B":"↓","R":"→","L":"←","TL":"↖","TR":"↗","BL":"↙","BR":"↘","Z":"＋","back":"↓"}
const CROSSING := "res://assets/chapter1/rahn_crossing/"
const CHANGE := "res://chapter/changes/"
var host
var art: Dictionary
var rm: Dictionary
var base: Texture2D
var rect: Rect2
var factor: Vector2
var loaded := {}
var exits := {}
var look_at := ""
var hint := false
var clock := 0.0
var arrival := 0.0
var settling := 0.0
var outcome := ""
var trip := -1.0

static func box(a: Array) -> Rect2:
	return Rect2(a[0],a[1],a[2],a[3])

static func point(a: Array) -> Vector2:
	return Vector2(a[0],a[1])

func bind(controller) -> void:
	host = controller
	art = host.art
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

func show_room(next: Dictionary) -> void:
	rm = next
	var bounds := box(rm.bounds)
	position = bounds.position
	size = bounds.size
	rect = box(rm.art)
	factor = rect.size / point(rm.size)
	look_at = ""
	hint = false
	clock = 0.0
	settling = 0.0
	arrival = 1.0
	trip = -1.0
	loaded.clear()
	exits.clear()
	for door in rm.routes:
		var hit := box(door.hit)
		var polygon := PackedVector2Array()
		for v in door.polygon:
			polygon.append(hit.position+point(v)*hit.size/100.0)
		exits[door.to] = polygon
	refresh()

func refresh() -> void:
	var s: Dictionary = host.model.s
	outcome = s.results.get(rm.id,"")
	var path: String = art.backgrounds[rm.id]
	if rm.id in ["song","cat"] and not outcome.is_empty():
		path = CHANGE+rm.id+outcome+".png"
	if rm.id == "ferry" and not outcome.is_empty():
		path = CHANGE+"empty.png"
	if rm.id=="camp" and not outcome.is_empty():
		path = CHANGE+"camp_after.png"
	base = texture(path)
	queue_redraw()

func visible_speech() -> bool:
	return is_instance_valid(host.speech) and host.speech.visible

func texture(path: String) -> Texture2D:
	if not loaded.has(path):
		loaded[path] = load(path)
	return loaded[path]

func target_at(p: Vector2) -> String:
	if not Rect2(position,size).has_point(p):
		return ""
	if rm.id=="ferry" and outcome!="":
		if Rect2(632,579,70,62).has_point(p): return "ferry.02"
		if Rect2(712,558,77,76).has_point(p): return "ferry.03"
		if Rect2(854,410,111,225).has_point(p): return "ferry.01"
	if rm.id=="ferry" and ferry_rect().grow(5).has_point(p):
		return "ferry.05"
	for key in exits:
		if Geometry2D.is_point_in_polygon(p,exits[key]):
			return key
	var area := INF
	var selected := ""
	for x in rm.items:
		if rm.id=="ferry" and outcome!="" and x.id!="ferry.04": continue
		var bounds := box(x.hit)
		if bounds.has_point(p) and bounds.get_area() < area:
			area = bounds.get_area()
			selected = x.id
	return selected

func _process(delta: float) -> void:
	if rm.is_empty() or is_instance_valid(host.trial):
		return
	clock += delta
	settling += delta
	arrival = minf(1,arrival+delta/1.6)
	if trip >= 0:
		trip += delta
		if trip >= 2.5:
			trip = -1.0
			host.call_deferred("finish_trip")
	if hint or look_at!="" or rm.id=="ferry" or not host.waves.rays.is_empty() or not host.waves.feedback.is_empty() or settling<1.6:
		queue_redraw()

func scaled(a: Array) -> Rect2:
	var b := box(a)
	return Rect2(rect.position+b.position*factor,b.size*factor)

func _draw() -> void:
	if base==null:
		return
	if is_instance_valid(host.trial):
		draw_texture_rect(base,Rect2(0,0,1280,720),false)
		return
	draw_set_transform(-position)
	draw_texture_rect(base,rect,false)
	if rm.id=="ferry":
		paint_ferry()
	paint_layers()
	paint_taken()
	paint_points()
	paint_consequences()
	if not visible_speech():
		paint_focus()
		draw_set_transform(Vector2.ZERO)
		host.waves.paint(self,position,host.icons)
	draw_set_transform(Vector2.ZERO)

func figure(key: String, center: Vector2, extent: Vector2, tint := Color.WHITE, mirror := false) -> void:
	var actor: Dictionary = art.actors[key]
	var region := box(actor.rect)
	var scale_by := minf(extent.x/region.size.x,extent.y/region.size.y)
	var dims := region.size * scale_by
	var dest := Rect2(center-Vector2(dims.x/2,dims.y-extent.y/2),dims)
	if key in ["cron","irvel","warn","tiu","knight","guard","merchant","orum","porter","cart"]:
		var foot := Vector2(center.x,dest.end.y-1)
		draw_set_transform(foot-position,0,Vector2(1,0.19))
		draw_circle(Vector2.ZERO,dims.x*0.49,Color("2212254a"))
		draw_set_transform(-position)
	if mirror:
		dest.size.x *= -1
	draw_texture_rect_region(texture(actor.path),dest,region,tint)

func icon(image: Texture2D, p: Vector2, extent: Vector2, angle := 0.0, tint := Color.WHITE) -> void:
	var dims := image.get_size() * minf(extent.x/image.get_width(),extent.y/image.get_height())
	draw_set_transform(p-position,angle)
	draw_texture_rect(image,Rect2(-dims/2,dims),false,tint)
	draw_set_transform(-position)

func paint_layers() -> void:
	for layer in art.layers.get(rm.id,[]):
		if layer.id=="camp-letter" and host.model.taken("Запечатанное письмо"):
			continue
		if layer.id=="song-hawser" and outcome!="":
			continue
		if layer.id in ["war-relief","war-bronze"] and outcome=="30":
			continue
		var light: Array = layer.light
		var b := scaled(layer.rect)
		if layer.id=="ferry-winch" and outcome!="":
			# Full handle, unobstructed by the original hands.
			draw_texture_rect(texture(CROSSING+"drive.png"),Rect2(629,541,157,98),false)
			continue
		if layer.id=="lev-balance" and outcome=="08":
			b.position.y += 6
		draw_texture_rect(texture(layer.path),b,false,Color(light[0],light[1],light[2]))
	for pick in rm.get("placement",[]):
		if host.model.taken(pick.name):
			continue
		var region := scaled([pick.x,pick.y,pick.width,pick.height])
		icon(texture(art.items[pick.name]),region.get_center(),region.size,deg_to_rad(pick.angle))

# These three small props are embedded in the approved wide plates.
# Reuse the adjacent course of paving in the scene after the item is picked up.
func paint_taken() -> void:
	var m = host.model
	if rm.id=="district" and m.taken("Обломок синей шкалы"):
		floor_tile(Rect2(237,437,34,25),Vector2(272,437))
	elif rm.id=="cat":
		if m.has("Мерка"):
			floor_tile(Rect2(592,492,64,19),Vector2(722,492))
		if outcome!="31" and m.taken("Деревянная пята"):
			floor_tile(Rect2(655,486,65,27),Vector2(722,486))

func floor_tile(dest: Rect2, source: Vector2) -> void:
	# Taper the outer two pixels, keeping the neighbouring grout visible.
	for pad in [2,1,0]:
		var area := dest.grow(pad)
		var uv := Rect2((source-Vector2.ONE*pad)/factor,area.size/factor)
		draw_texture_rect_region(base,Rect2(rect.position+area.position,area.size),uv,Color(1,1,1,1.0-pad*.34))

func paint_points() -> void:
	var m = host.model
	for x in rm.items:
		var p := marker(x)
		var b := box(x.hit)
		if x.id=="stores.02" and not m.taken(x.name):
			icon(texture(art.items[x.name]),p,b.size,-.16)
		if x.group=="2.2" and x.get("draft",false) and not m.taken(x.name) and not rm.has("placement"):
			if x.id=="vh.04" and not m.did("vh.01") and not m.absent("vh.01"): continue
			if x.id=="hub.03" and not m.did("hub.02"): continue
			if x.id=="secret.02" and not m.did("niche"): continue
			if x.id=="varn.02" and "varn" not in m.s.cleared: continue
			if x.id=="lev.06" and not m.did("lev.01"): continue
			if x.id=="after.02" and m.s.results.get("line")!="23": continue
			if art.items.has(x.name):
				icon(texture(art.items[x.name]),p,b.size)
		if FIGURES.has(x.id):
			if m.absent(x.id): continue
			if x.id=="return.01":
				var feet := p + Vector2(0,122)
				draw_set_transform(feet-position,0,Vector2(1,.22))
				draw_circle(Vector2.ZERO,62,Color("22122558"))
				draw_set_transform(-position)
				draw_texture_rect(texture(CHANGE+"cron_after.png"),Rect2(p-Vector2(91.5,122),Vector2(183,244)),false)
				continue
			if x.id=="fight.01" and not m.did("rescue") and "fight" not in m.s.cleared: continue
			if x.id=="war.07" and outcome=="30": continue
			if x.id=="court.05" and outcome=="": continue
			if x.id=="gates.02" and not m.has("Запечатанное письмо"): continue
			if x.id=="court.04" and outcome=="17": continue
			var tint := Color("bdc4db") if x.id=="varn.01" else Color.WHITE
			var feet_offset := Vector2(0,22) if x.id=="hub.02" else Vector2.ZERO
			figure(FIGURES[x.id],p+feet_offset,b.size,tint,x.id in ["vh.01","hub.01"])
		elif x.id in ["ferry.04","song.04"]:
			if x.id=="song.04":
				icon(host.icons.book,p,Vector2(45,42))
		elif x.id=="recogn.02":
			icon(host.icons.pry,p,b.size,0.5)
		elif x.id in ["cat.06","song.06"]:
			for i in 3:
				var a := p+Vector2(i*4-4,0)
				draw_line(a-Vector2(2,4),a+Vector2(1,4),Color("563b32"),1.8,true)
		var pulse: float = host.waves.feedback.get(x.id,0.0)
		if x.id=="ferry.02": continue
		if pulse>0 and x.id in host.waves.partial:
			draw_arc(p,9,PI*.5,PI*1.5,20,Color("ffe7b0"),2,true)
		elif pulse>0 or (x.group=="wave" and x.id in m.s.get("lit_points",[])):
			draw_circle(p,6+clampf(pulse,0,1)*18,Color(1,0.79,0.34,0.3))
			draw_circle(p,4,Color("fff0b2"))

func ferry_rect() -> Rect2:
	var t := 0.0
	if outcome in ["03","04"]:
		t = smoothstep(0,1,arrival)
	if trip>=0:
		t = 1.0-smoothstep(0.35,2.4,trip)
	var center := Vector2(448,370).lerp(Vector2(703,552),t)
	center.y += sin(clock*2)*1.6
	var dims := Vector2(100,33).lerp(Vector2(305,102),t)
	return Rect2(center-dims/2,dims)

func paint_ferry() -> void:
	var platform := ferry_rect()
	draw_texture_rect(texture(CROSSING+"platform.png"),platform,false)
	if outcome=="": return
	var boarding := smoothstep(0,0.35,trip)
	var ratio := platform.size.x/305.0
	for i in 2:
		var person := texture(CROSSING+("rahn.png" if i else "colorless.png"))
		var feet := Vector2(909 if i else 531,634)
		var on_deck := platform.get_center()+Vector2((i-0.5)*93,2)*ratio
		feet = feet.lerp(on_deck,boarding)
		var height := lerpf(221 if i else 203,151*ratio,boarding)
		draw_set_transform(feet-position,0,Vector2(1,0.2))
		draw_circle(Vector2.ZERO,height*0.19,Color("22122560"))
		draw_set_transform(-position)
		icon(person,feet-Vector2(0,height/2),Vector2(height,height))
	if outcome=="04":
		icon(texture(CROSSING+"brace.png"),Vector2(783,607),Vector2(74,67))

func marker(x: Dictionary) -> Vector2:
	if rm.id=="ferry":
		if x.id=="ferry.05": return ferry_rect().get_center()
		if outcome!="":
			if x.id=="ferry.01": return Vector2(909,505)
			if x.id=="ferry.02": return Vector2(667,610)
			if x.id=="ferry.03": return Vector2(731,571)
	return point(x.target)


func paint_consequences() -> void:
	var m = host.model
	var res: Dictionary = m.s.results
	match rm.id:
		"ferry":
			var y := 588 if outcome=="" else 610
			figure("receiver",Vector2(667,y),Vector2(68,51))
			if outcome=="03" or m.did("lit"):
				for dx in [-8,12]:
					draw_circle(Vector2(667+dx,y-1),5,Color("ffe7b0"))
			elif outcome=="" and "ferry.02" in host.waves.feedback:
				draw_circle(Vector2(659,y-1),5,Color("ffe7b0"))
		"shore":
			match res.get("ferry",""):
				"03":
					for x in [142,195]: figure("lamp",Vector2(x,342),Vector2(28,48))
				"04": figure("rope",Vector2(238,524),Vector2(108,62))
				"05": draw_texture_rect(texture(CROSSING+"platform.png"),Rect2(-58,539,211,70),false)
		"port":
			match res.get("lev",""):
				"07": figure("merchant",Vector2(316,436),Vector2(68,143))
				"08": figure("chest",Vector2(381,504),Vector2(63,49))
				"09": figure("letter",Vector2(385,513),Vector2(44,34))
		"vout":
			match res.get("song",""):
				"11": figure("ferry",Vector2(828,364),Vector2(130,53))
				"12": figure("buoy",Vector2(940,410),Vector2(26,41))
				"13":
					for i in 2: figure("ferry",Vector2(852+i*103,391-i*38),Vector2(100-i*26,44-i*10))
		"town":
			match res.get("camp",""):
				"14": figure("guard",Vector2(942,435),Vector2(58,118))
				"15":
					figure("guard",Vector2(114,396),Vector2(46,102))
					figure("porter",Vector2(997,399),Vector2(52,92))
				"16": figure("flag",Vector2(116,341),Vector2(33,50),Color("a7a5af"))
		"iout":
			if m.did("slab"):
				draw_rect(Rect2(303,475,88,64),Color("281d20e0"))
				draw_line(Vector2(303,538),Vector2(391,538),Color("fac77e"),3)
			match res.get("court",""):
				"17": figure("guard",Vector2(137,437),Vector2(65,131))
				"18": figure("guard",Vector2(213,359),Vector2(47,98))
				"19": figure("letter",Vector2(185,395),Vector2(42,33))
		"district":
			match res.get("war",""):
				"28": figure("blocks",Vector2(756,418),Vector2(83,49))
				"29": figure("letter",Vector2(768,403),Vector2(47,35))
				"30": figure("porter",Vector2(693,410),Vector2(61,109))
			if m.did("meter") and res.has("river"):
				var level: int = {"24":465,"25":429,"26":378}[res.river]
				draw_line(Vector2(220,level),Vector2(242,level),Color("46e1ff"),5)
		"river":
			if outcome=="26": figure("ferry",Vector2(740,461),Vector2(192,91))
			if outcome=="25": figure("fence",Vector2(445,523),Vector2(135,91))
			if outcome=="24": figure("blocks",Vector2(871,556),Vector2(126,79))
		"war":
			if outcome=="30": figure("blocks",Vector2(246,541),Vector2(97,64))
			if outcome=="29": figure("letter",Vector2(768,509),Vector2(62,45))
		"after":
			match res.get("line",""):
				"21":
					for x in [326,792]: figure("lamp",Vector2(x,391),Vector2(35,61))
				"22": figure("fence",Vector2(749,483),Vector2(182,121))
				"23": figure("flag",Vector2(847,403),Vector2(61,102))

func paint_focus() -> void:
	for route in rm.routes:
		var active: bool = look_at == route.to
		if not active and not hint: continue
		var poly: PackedVector2Array = exits[route.to]
		var col := Color("ffe9ab") if host.model.blocked(route.to)=="" else Color("e6c6b6")
		draw_colored_polygon(poly,Color(col,0.14 if active else 0.08))
		poly.append(poly[0])
		draw_polyline(poly,col,1.8,true)
		var p := point(route.pin)
		draw_circle(p,17,Color("171620cf"))
		draw_string(ThemeDB.fallback_font,p+Vector2(-16,7),MARKS[route.side],HORIZONTAL_ALIGNMENT_CENTER,32,21,col)
	for x in rm.items:
		if x.id!=look_at and not hint: continue
		var p := marker(x)
		var col := Color("fff0bd")
		draw_arc(p,11,0,TAU,32,Color("392515bd"),4,true)
		draw_arc(p,11,0,TAU,32,col,1.7,true)
		draw_circle(p,3,col)
