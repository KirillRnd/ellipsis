extends "res://scripts/chapter/ChapterCanvas.gd"

const Workshop := preload("res://scripts/chapter/r26/VioletWorkshop.gd")
const Places := preload("res://scripts/chapter/r26/VioletLocations.gd")
const Type := preload("res://scripts/ui/UiTypography.gd")
const MAP := preload("res://assets/prologue/items/astarim_map_sheet_alpha.png")
const INK := Color("573126")
const AMBER := Color("ffe6a1")
const BLUE := Color("6bc9ff")
const VIOLET := Color("dfabff")
var plate := preload("res://scripts/chapter/r26/VioletPlate.gd").new()
var violet_bench := preload("res://scripts/chapter/r26/VioletBench.gd").new()
var ledger := preload("res://scripts/chapter/r26/VioletLedger.gd").new()
var scales := preload("res://scripts/chapter/r26/VioletScales.gd").new()
var sight := preload("res://scripts/chapter/r26/VioletSight.gd").new()
var cork_at := -5.0
var opening_at := -5.0
var _present := []
var _spots := {}

func show_room(next: Dictionary) -> void:
	plate.reset()
	violet_bench.reset()
	scales.reset()
	sight.reset()
	cork_at = -5
	opening_at = -5
	super.show_room(next)

func refresh() -> void:
	rm = host.model.room()
	_present = host.world.visible_objects()
	_prepare_exits()
	super.refresh()
	if Places.PLATES.has(rm.id): edges = null
	var alternate := ""
	match rm.id:
		"beacon":
			if host.step("0.2/R1"): alternate = "beacon_dark"
			elif host.step("0.2/K2"): alternate = "beacon_moored"
		"d01/entry":
			if host.step("L1/07"): alternate = "victory"
		"d01/gap":
			if host.step("L1/G1"): alternate = "membrane_open"
	if not alternate.is_empty(): base = texture(Places.ROOT+alternate+".png")

func _process(delta: float) -> void:
	super._process(delta)
	if is_instance_valid(host.trial) or rm.is_empty(): return
	if rm.id in ["beacon","d01/gap","d01/hold","z18","z17","breakwater"] or clock-cork_at<4.2:
		queue_redraw()

func target_at(p: Vector2) -> String:
	if not frame_rect.has_point(p): return ""
	if rm.id=="z01": return violet_bench.hit(self,p)
	if rm.id=="z12": return plate.hit(self,p)
	if rm.id in ["z13","z14"]: return ledger.hit(self,p)
	if rm.id in ["z02","z15"]: return scales.hit(self,p)
	if rm.id in ["z16","z17"]: return sight.hit(self,p)
	var subject := focus.subject_at(p)
	if not subject.is_empty(): return subject.id
	for id in _spots:
		if Geometry2D.is_point_in_polygon(p,_spots[id]): return id
	if rm.id=="port" and not host.model.company_present("Разносчик") and Rect2(397,353,96,116).has_point(p):
		return ""
	if rm.id=="stores" and Rect2(675,357,83,159).has_point(p): return "o040"
	if rm.id=="song" and host.step("L2/S1") and Rect2(190,464,67,44).has_point(p): return ""
	var fallback := super.target_at(p)
	if rm.id=="vh" and fallback in ["vh.01","vh.03"] and host.model.absent(fallback): return ""
	return fallback

func contact_name(p: Vector2, id: String) -> String:
	if id.begins_with("o"):
		var subject := focus.subject_at(p)
		return subject.person if not subject.is_empty() else ""
	return super.contact_name(p,id)

func _spot(id: String, poly: PackedVector2Array) -> void:
	_spots[id] = poly
	focus.polygon(id,poly)

func _box(id: String, x: float,y: float,w: float,h: float) -> void:
	_spot(id,PackedVector2Array([Vector2(x+5,y),Vector2(x+w-4,y),Vector2(x+w,y+5),
		Vector2(x+w,y+h-5),Vector2(x+w-4,y+h),Vector2(x+5,y+h),Vector2(x,y+h-5),Vector2(x,y+5)]))

func _round(id: String, p: Vector2, r: float) -> void:
	var shape := PackedVector2Array()
	for i in 28: shape.append(p+Vector2.from_angle(i*TAU/28)*r)
	_spot(id,shape)

func _words(t: String, p: Vector2, size_: int, ink:=INK) -> void:
	draw_string(Type.face(400,true),p,t,HORIZONTAL_ALIGNMENT_LEFT,-1,size_,ink)

func _light(p: Vector2, color: Color, radius: float, intensity:=1.0) -> void:
	for i in 6:
		draw_circle(p,radius*(1.0+i*.32),Color(color,clampf(intensity,0,1)*(.18-.025*i)))
	draw_circle(p,radius*.32,Color(Color.WHITE,intensity))

func _lens(id: String, p: Vector2, light: Color, status: bool, radius:=18.0) -> void:
	draw_circle(p+Vector2(1,2),radius+2,Color("3c221d"))
	draw_circle(p,radius,Color("c4945d"))
	draw_circle(p,radius-3,Color("271935"))
	draw_circle(p,radius*.56,Color(light,.45))
	draw_arc(p,radius-1,PI,TAU-.75,24,AMBER,1.3,true)
	if status: _light(p,light,radius)
	_round(id,p,radius+4)

func _seal(index: int, p: Vector2, size_: float, active: bool) -> void:
	var id := "o058."+str(index)
	var ink := AMBER if active else Color("503129")
	if active: _light(p,VIOLET,size_*.8,.58)
	draw_arc(p,size_,0,TAU,42,ink,2,true)
	for j in 3:
		if index==0:
			draw_arc(p-Vector2(0,size_*.32),size_*(.58+j*.1),.3,PI-.3,16,ink,2,true)
			draw_line(p,p-Vector2(0,size_*.69),ink,2,true)
		elif index==1:
			draw_arc(p,size_*(.36+j*.14),-PI,0,14,ink,2,true)
			for i in [-.5,0,.5]: draw_line(p+Vector2(0,size_*.42),p+Vector2(i*size_,0),ink,2,true)
		else:
			var a := Vector2.from_angle(index+j*PI/3)*size_*.76
			draw_line(p-a,p+a,ink,2,true)
	if rm.id=="d01/hold": _round(id,p,size_+6)

const PAPER := Workshop.PAPER

func _prepare_exits() -> void:
	super._prepare_exits()
	Workshop.fit_routes(self)

func paint_workshop() -> void:
	Workshop.crew(self)

func paint_crossing() -> void:
	# The ferry has an older aspect ratio. Fit the landing to the whole
	# frame so its last view coincides with the first playable frame.
	var t := smoothstep(0,2.4,trip)
	var zoom := 1.0+.16*(1.0-t)
	var origin := frame_rect.position-frame_rect.size*Vector2(.23,.72)*(zoom-1.0)
	origin.y += sin(trip*5)*3*(1.0-t)
	var fade := smoothstep(0,.52,trip)
	draw_texture_rect(texture(art.backgrounds.shore),Rect2(origin,frame_rect.size*zoom),false,Color(1,1,1,fade))
	if fade>.98:
		draw_set_transform(origin-position,0,frame_rect.size/Vector2(1280,720)*zoom)
		Workshop.landing(self,outcome,true)
		draw_set_transform(-position)
	var width := frame_rect.size.x+24
	var top := frame_rect.position.y+frame_rect.size.y*lerpf(.81,1.02,t)+sin(trip*4)*4
	draw_texture_rect(FERRY_RAIL,Rect2(frame_rect.position.x-12,top,width,width*FERRY_RAIL.get_height()/FERRY_RAIL.get_width()),false)

func _table_map() -> void:
	# Subdivide in depth so the image follows the perspective of the boards.
	var paper := PackedVector2Array(PAPER)
	draw_colored_polygon(Transform2D(0.0,Vector2(1,3))*paper,Color("22131866"))
	draw_colored_polygon(Transform2D(0.0,Vector2(0,1))*paper,Color("895238"))
	for i in 12:
		var a := i/12.0
		var b := (i+1)/12.0
		var strip := PackedVector2Array([paper[0].lerp(paper[3],a),paper[1].lerp(paper[2],a),
			paper[1].lerp(paper[2],b),paper[0].lerp(paper[3],b)])
		var uv := PackedVector2Array([Vector2(0,a),Vector2(1,a),Vector2(1,b),Vector2(0,b)])
		draw_colored_polygon(strip,Color("efd6c9"),uv,MAP)

func paint_points() -> void:
	if rm.id not in ["shore","vh"]: super.paint_points()
	_spots.clear()
	var w = host.world
	match rm.id:
		"shore": Workshop.landing(self,host.model.s.results.get("ferry",""))
		"vh":
			Workshop.furniture(self)
			if Places.map_on_table(w): _table_map()
		"port":
			if w.has_fact("result:L1"): icon(texture(art.items["Пучок льна"]),Vector2(367,500),Vector2(86,59))
		"lev":
			icon(texture(art.items["Дело"]),Vector2(813,509),Vector2(166,99),.03)
		"stores":
			icon(texture(art.items["Деревянная бирка тюка"]),Vector2(569,493),Vector2(87,68),.16)
			focus.icon("o037",texture(art.items["Дело"]),Vector2(677,475),Vector2(100,67))
			if "o038" in _present: focus.icon("o038",host.good("Гирька Ладьи"),Vector2(472,464),Vector2(68,72))
			if "o039" in _present: figure("rope",Vector2(848,496),Vector2(86,97))
			_box("o040",661,421,103,34)
		"z01": violet_bench.draw(self)
		"z12": plate.draw(self)
		"z02","z15": scales.draw(self)
		"z13","z14": ledger.draw(self)
		"z11","z19": _map_sheet()
		"z03": _cargo()
		"breakwater": _breakwater()
		"d01/entry":
			if host.step("L1/07"): _box("o292",269,405,528,133)
			else: _box("o291",401,141,108,211)
		"d01/hold":
			_box("o056",115,106,354,201)
			_box("o057",108,366,343,213)
			for i in 4:
				var p := point(Places.TARGETS[rm.id]["o058."+str(i)])
				_seal(i,p,26,w.has_fact(Places.MARKS[i]))
			if host.step("L1/P2"):
				for i in 9:
					var f := fposmod(clock*.45+i*.11,1.0)
					_light(Vector2(158+920*f,499-87*f+sin(i)*10),AMBER,5,1.0-f)
				_light(Vector2(1087,207),VIOLET,37,.55+.23*sin(clock*3))
		"d01/gap": _membrane()
		"song": _song()
		"z16","z17": sight.draw(self)
		"d02/entry":
			_box("o293",709,333,483,80)
			if not exits.has("d02/A1"): _box("o294",613,448,593,145)
		"beacon": _signal()
		"z18": _ballast()

func paint_consequences() -> void:
	if rm.id in ["shore","vh"]: return
	super.paint_consequences()
	if rm.id not in ["port","lev","stores","breakwater"]: return
	for id in Places.TARGETS.get(rm.id,{}):
		if not host.waves.feedback.has(id): continue
		var center := point(Places.TARGETS[rm.id][id])
		var t := clampf(1.0-float(host.waves.feedback[id])/1.15,0,1)
		var amount := sin(t*PI)
		var color := Color(AMBER,amount)
		match id:
			"o028":
				for i in 12:
					var at := center+Vector2((i-6)*4,16)
					var end := at+Vector2((i-6)*amount*3,45+i%3*3)
					draw_line(at,end,Color(Color("ffcada") if i<6 else VIOLET,amount),3.0,true)
			"o032","o041":
				draw_circle(center,23,Color(INK,amount))
				_seal(1 if id=="o032" else 0,center,19,true)
			"o040":
				var tilt := sin(t*TAU*1.6)*11*amount
				var pivot := Vector2(525,347)
				for sign_ in [-1,1]:
					var y: float = (tilt+(0 if host.step("L1/K02") else 4))*sign_
					var end := pivot+Vector2(sign_*72,y)
					draw_line(pivot,end,color,4,true)
					draw_line(end,end+Vector2(0,83),color,2,true)
					draw_arc(end+Vector2(0,51),37,.56,PI-.56,30,color,4,true)
			"o044":
				draw_set_transform(center-position,0,Vector2(1,maxf(.05,amount)))
				for side in [-1,1]:
					draw_arc(Vector2(0,side*16),25,-2.39 if side>0 else .75,-.75 if side>0 else 2.39,28,color,4,true)
				_light(Vector2.ZERO,VIOLET,11,amount)
				draw_set_transform(-position)

func _membrane() -> void:
	# A lone thread pulls a narrow slit open on its own side. Both threads
	# reveal the heart. Returning later shows the finished painting immediately.
	var open: bool = host.step("L1/G1")
	var elapsed := clock-opening_at
	if open and elapsed>1.12: return
	var progress := smoothstep(.0,1.08,elapsed) if open else 0.0
	var strain := [0.0,0.0]
	if open:
		draw_texture_rect(texture(Places.ROOT+"membrane.png"),rect,false,Color(Color.WHITE,1.0-progress))
	for i in 2:
		var id := "o061" if i==0 else "o062"
		var level := float(host.waves.feedback.get(id,0))
		if host.waves.partial.has(id): continue
		strain[i] = smoothstep(0,.32,level)
	if open or strain.max()>0.0:
		var skin := texture(Places.ROOT+"membrane_open.png")
		var boundary := PackedVector2Array()
		var uv := PackedVector2Array()
		for i in 54:
			var radial := Vector2.from_angle(i*TAU/54)
			var scale_x: float = 199*progress + 47*strain[0 if radial.x<0 else 1]
			var vertex := Vector2(474,203)+radial*Vector2(4+scale_x,122+progress*48)*(1.0+.037*sin(i*1.6+clock*3))
			boundary.append(vertex)
			uv.append(vertex/rect.size)
		draw_colored_polygon(boundary,Color(Color.WHITE,maxf(progress,strain.max())),uv,skin)
		boundary.append(boundary[0])
		draw_polyline(boundary,Color(Color("ffb697"),maxf(strain.max()*.65,sin(PI*progress)*.8)),1.6,true)
	for i in 2:
		var id := "o061" if i==0 else "o062"
		var p := point(Places.TARGETS[rm.id][id])
		if not open: _round(id,p,24)
		var level := float(host.waves.feedback.get(id,0))
		var tug := Vector2(26 if i==0 else -26,0)*float(strain[i])
		_light(p-tug,Color("a7ffeb"),11+absf(tug.x),.36+.2*sin(clock*3)+level*.38)
		draw_line(p,p-tug,Color("e1ffedb9"),2.8,true)

func _map_sheet() -> void:
	if rm.id=="z11":
		_box("o020",154,44,556,224)
		_box("o021",786,55,167,272)
	if host.step("0.1/M1"):
		_words("Через город",Vector2(695,336),31)
		draw_dashed_line(Vector2(677,301),Vector2(572,217),INK,2,9)
	if rm.id=="z19":
		for i in 3:
			_box("o094."+str(i),119+252*i,370,198,287)
		if host.step("0.2/M1"):
			draw_set_transform(Vector2(451,511)-position,.06,Vector2(.64,1))
			for j in 2:
				draw_arc(Vector2(-3,4*j),156+j*3,-.87-j*.25,5.2+j*.39,64,Color("9d381eca"),3.2,true)
			draw_set_transform(-position)

func _breakwater() -> void:
	if "o043" in _present:
		_spot("o043",PackedVector2Array([Vector2(364,279),Vector2(506,234),Vector2(723,216),Vector2(797,185),
			Vector2(777,221),Vector2(931,267),Vector2(879,285),Vector2(505,291)]))
		for i in 12:
			var t := fposmod(clock*.35+i*.38,1.0)
			var start := Vector2(427+i*34,281+sin(i*4.5)*5+13*t)
			draw_line(start,start+Vector2(43*t,0),Color(AMBER,.65*sin(t*PI)),2,true)
	else:
		for i in 3: figure("ferry",Vector2(502+i*110,291+sin(clock+i)*2),Vector2(61,24))
	var old: String = host.world.recall("o044").get("view","")
	for i in 2:
		var id := "o044."+str(i)
		_box(id,69+i*126,435-11*i,125,155)
		if old==id or host.step("L1/P7"):
			var x := 95+i*125
			draw_arc(Vector2(x+41,525-i*10),58,-2.36,-.8,24,Color(AMBER,.6),3,true)
	if "o045" in _present and not visible_speech():
		var tex := Cast.Locals.portrait("Разносчик")
		var at := standing(tex,Vector2(613,565),235)
		focus.actor("o045","Разносчик",at,tex,"Разносчик")

func _cargo() -> void:
	var s: Dictionary = host.world.recall("o063")
	for i in 2:
		var p := Vector2(429+401*i,326)
		var id := "o063."+str(i)
		_seal(i,p,61,s.has(id))
		_round(id,p,87)
	focus.icon("o064",host.good("Серебро"),Vector2(550,582),Vector2(239,130))
	focus.icon("o065",host.good("Деревянная бирка тюка"),Vector2(342,620),Vector2(127,96),.2)
	_round("o065.loop",Vector2(163,580),116)
	if not host.step("L1/K03") and not s.has("split"):
		focus.icon("o066",host.good("Каменный клин"),Vector2(141,523),Vector2(208,141),-.32)

func _song() -> void:
	if not outcome.is_empty() or visible_speech(): return
	# Oxidation around the missing foot on the coping.
	draw_set_transform(Vector2(883,423)-position,.02,Vector2(1,.37))
	for i in 3:
		draw_arc(Vector2.ZERO,34+i*2,PI*.13+i,PI*1.55+i,26,Color("683929a0"),2,true)
		draw_arc(Vector2(1,3),34+i*2,PI*.13+i,PI*1.55+i,26,Color("ffe2b793"),2,true)
	draw_set_transform(-position)
	for id in Places.TARGETS.song:
		var p := point(Places.TARGETS.song[id])
		var lit: bool = host.waves.feedback.has(id)
		for j in [-1,1]:
			draw_arc(p+Vector2(0,19*j),28,(-2.39 if j>0 else .75),(-.75 if j>0 else 2.39),28,Color("d9a660"),5,true)
		_lens(id,p,VIOLET,lit,14)
		if not lit: draw_line(p-Vector2(16,0),p+Vector2(16,0),INK,6,true)
		else: draw_circle(p,5,Color("260b23"))
	var t := clock-cork_at
	if t<4:
		var at := Vector2(855,459)+Vector2(126*smoothstep(2.2,3.2,t),sin(t*TAU)*7)
		for i in 3:
			if t>=i and t<i+1.4: draw_arc(at,18+61*(t-i),0,TAU,40,Color("d9f9ff9f"),2,true)
		icon(host.good("Пробковый поплавок"),at,Vector2(45,34))

func _signal() -> void:
	var w = host.world
	_box("o083",55,209,187,94)
	if w.has_fact("result:L2:g"): _light(Vector2(132,229),AMBER,16,.6+.35*sin(clock*4))
	if w.has_fact("result:L2:s"):
		for i in 2: _light(Vector2(201,277+16*i),AMBER,6)
	if not host.step("0.2/K1"):
		_box("o085",27,550,402,137)
		_box("o085.post",1010,473,133,156)
		if host.actions.pulling:
			_chain(Vector2(202,565),host.pointer.clamp(Vector2(32,284),Vector2(1220,690)))
	elif not host.step("0.2/K2"):
		_chain(Vector2(389,513),Vector2(1080,569))
	if not host.step("0.2/R1"):
		if host.step("0.2/B1"):
			focus.icon("o087",host.good("Первый Синий Резонатор"),Vector2(588,324),Vector2(152,143))
		else: _box("o086",497,207,187,193)
		draw_arc(Vector2(577,538),29+145*fposmod(clock*.5,1),.28,2.77,42,Color("7bc8ffab"),3,true)
	if not visible_speech():
		var tex := texture(InterludeCatalog.RAHN)
		var at := standing(tex,Vector2(1203,623),296)
		focus.actor("o084","Рахн",at,tex,"Рахн")
	var tilt := .5*sin(clock*6)*float(host.waves.feedback.get("o089",0))
	draw_texture_rect(texture(Places.ROOT+"post.png"),Rect2(745,152,280,420),false)
	var glass := point(Places.TARGETS.beacon.o088)
	var p := point(Places.TARGETS.beacon.o089)
	_round("o088",glass,42)
	_round("o089",p,42)
	if w.has_fact("flag:signal"):
		tilt += PI*.8
		_light(p,VIOLET,24,.75)
	draw_arc(p,31,PI*.45+tilt,PI*1.4+tilt,32,BLUE,4,true)
	if w.has_fact("flag:glass"):
		_light(glass,BLUE,34,.88)
		var to := Vector2(1108,43) if w.has_fact("flag:signal") else Vector2(967+33*sin(clock*1.3),165)
		draw_line(p,to,Color("a6e2ff99"),7,true)
		_light(to,BLUE,17)
	if w.has_fact("flag:signal"):
		for k in 2: _light(Vector2(1109,37+k*21),AMBER,9,.7+.3*sin(clock*4))

func _ballast() -> void:
	var wrong: bool = host.world.recall("o092").get("full",false)
	_box("o090",551,330,147,99)
	_box("o093",795,449,337,140)
	for i in 2:
		var at := Vector2(415+i*444,279)
		var full: bool = wrong if i==0 else host.step("0.2/K2")
		var id := "o092" if i==0 else "o091"
		_round(id,at,100)
		if full:
			var turn := smoothstep(0.0,1.0,1.0-float(knocks.get(id,0.0))/CombatTargetFeedback.HIT_DURATION)
			draw_line(at,at+Vector2.from_angle(PI*turn)*57,Color("e4b26b"),7,true)
			for j in 6:
				var b := at+Vector2(sin(j*11)*46,258-fposmod(clock*63+j*33,105))
				draw_arc(b,7,0,TAU,20,Color("a7deffb8"),2)
	if host.world.has_fact("bypass:0.2/K2"):
		draw_circle(Vector2(924,518),19,Color("1f1b1d"))

func _chain(start: Vector2, end: Vector2) -> void:
	var distance := start.distance_to(end)
	var count := maxi(1,roundi(distance/16.0))
	var dip := minf(75,distance*.15)
	var a := start
	for i in count:
		var t := float(i+1)/count
		var b := start.lerp(end,t)+Vector2(0,4*t*(1.0-t)*dip)
		draw_set_transform((a+b)*.5-position,(b-a).angle(),Vector2(1,.23 if i%2==1 else .61))
		draw_arc(Vector2.ZERO,11,0,TAU,13,Color("41281d"),7,true)
		draw_arc(Vector2.ZERO,11,.4*PI,1.89*PI,12,Color("c19068"),3,true)
		a = b
	draw_set_transform(-position)
