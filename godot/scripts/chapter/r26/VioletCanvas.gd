extends "res://scripts/chapter/ChapterCanvas.gd"

const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const Market := preload("res://scripts/chapter/r26/VioletMarket.gd")
const VioletBeacon := preload("res://scripts/chapter/r26/VioletBeacon.gd")
const Harbour := preload("res://scripts/chapter/r26/VioletHarbour.gd")
const Workshop := preload("res://scripts/chapter/r26/VioletWorkshop.gd")
const Places := preload("res://scripts/chapter/r26/VioletLocations.gd")
const Passages := preload("res://scripts/chapter/r26/ClosedPassages.gd")
const Horizon := preload("res://scripts/adventure/VioletHorizon.gd")
const Type := preload("res://scripts/ui/UiTypography.gd")
const Notes := preload("res://scripts/documents/AstarimNotes.gd")
const INK := Color("573126")
const AMBER := Color("ffe6a1")
const BLUE := Color("6bc9ff")
const VIOLET := Color("dfabff")
var plate := preload("res://scripts/chapter/r26/VioletPlate.gd").new()
var hoist := preload("res://scripts/chapter/r26/LilacHoist.gd").new()
var approach := preload("res://scripts/chapter/r26/ApproachModel.gd").new()
var wharf := preload("res://scripts/chapter/r26/OldWharf.gd").new()
var court := preload("res://scripts/chapter/r26/Court.gd").new()
var garden := preload("res://scripts/chapter/r26/Garden.gd").new()
var bows := {}
var bird_hits := {}
var ceremony_at := -10.0
var violet_bench := preload("res://scripts/chapter/r26/VioletBench.gd").new()
var paths := preload("res://scripts/chapter/r26/PathBench.gd").new()
var well := preload("res://scripts/chapter/r26/WellGlass.gd").new()
var war := preload("res://scripts/chapter/r26/WarStage.gd").new()
var cathedral := preload("res://scripts/chapter/r26/CathedralStage.gd").new()
var mill := preload("res://scripts/chapter/r26/MillPuzzles.gd").new()
var flag_at := -5.0
var ledger := preload("res://scripts/chapter/r26/VioletLedger.gd").new()
var scales := preload("res://scripts/chapter/r26/VioletScales.gd").new()
var sight := preload("res://scripts/chapter/r26/VioletSight.gd").new()
var cork_at := -5.0
var opening_at := -5.0
var moored_at := -5.0
var _present := []
var _spots := {}
var observations := {}
var engravings := false
var _landscape := Horizon.new()
var _arrival := Horizon.new()
var _rail := Node2D.new()

func _init() -> void:
	focus.cursor_hints = true
	_landscape.show_behind_parent = true
	add_child(_landscape)
	add_child(_arrival)
	_arrival.add_child(_rail)
	_rail.draw.connect(_draw_rail)

func paint_focus() -> void:
	super.paint_focus()
	if not hint: return
	# Only the landing and ferry still use the original Adventure hit boxes.
	# Other paintings contribute the exact shapes used in this frame, including
	# moving parts, NPC silhouettes and inspection entrances.
	for item in rm.items:
		if not focus.hint_bounds.has(item.id):
			focus.hint_bounds[item.id] = box(item.hit)
		var anchor := marker(item)
		if target_at(anchor) == item.id:
			hint_points[item.id] = anchor
	if _spots.has("sea"): focus.hint_shape("sea", _spots.sea)
	for id in observations:
		var pin: Vector2 = observations[id].pin
		if target_at(pin) == id: hint_points[id] = pin
		else: focus.hint_shape(id, observations[id].shape)
	_find_hint_points()
	if host.model.s.results.has("ferry"):
		hint_points.erase("ferry.05")
	_paint_hint_points(self)

func show_room(next: Dictionary) -> void:
	_arrival.hide()
	_arrival.texture = null
	engravings = false
	plate.reset()
	hoist.enter(host)
	approach.reset(host)
	wharf.enter()
	court.reset()
	garden.reset()
	bows.clear()
	bird_hits.clear()
	ceremony_at = -10.0
	violet_bench.reset()
	paths.reset()
	well.enter(host)
	war.enter(host)
	cathedral.enter(host)
	mill.enter(host)
	flag_at = clock if next.id=="start" and not host.voice.routes.heard("0.4.4/P3") else -5.0
	scales.reset()
	sight.reset()
	cork_at = -5
	opening_at = -5
	moored_at = -5
	super.show_room(next)

func refresh() -> void:
	rm = host.model.room()
	_present = host.world.visible_objects()
	_prepare_exits()
	super.refresh()
	if Places.PLATES.has(rm.id) or Places.Lands.region(rm.id): edges = null
	var alternate := ""
	if Places.Lands.region(rm.id)==Places.Lands.Last: alternate=Places.Lands.Last.plate(host)
	if Places.Lands.region(rm.id)==Places.Lands.Mill:
		alternate=Places.Lands.Mill.plate(host)
		if alternate.is_empty(): alternate=mill.panel(host)
	match rm.id:
		"line","red": alternate = Places.Lands.Crossing.plate(host)
		"start":
			if host.step("S1.3/O4"): alternate = "azure/start_finish"
		"breakwater":
			if engravings: base = Market.VOTIVE
		"lev":
			if host.step("L1/08"): alternate = "markets/shell_trade"
			elif host.step("L1/07"): alternate = "markets/shell_clear"
		"song":
			if host.eyes_flashing(): outcome = ""
			alternate = Harbour.plate(host)
		"d02/entry":
			if Harbour.released(host): alternate = "harbour/ready"
		"beacon": base = VioletBeacon.background(self)
		"d01/entry":
			if host.step("L1/07"): alternate = "victory"
			elif host.step("L1/09"): alternate = "markets/guard"
		"d01/gap":
			if host.step("L1/G1"): alternate = "membrane_open"
	if not alternate.is_empty(): base = texture(Places.ROOT+alternate+".png")
	# The blank quay sits behind Rahn, the ferry, props and interactive effects.
	var picture := Cast.empty_plate(self) if rm.id=="ferry" else base
	_landscape.show_plate(picture)
	if rm.id=="z27": _landscape.hide()
	if _landscape.visible:
		var area := frame_rect if rm.id in ["bank","ferry","song"] else rect
		_landscape.frame(Rect2(area.position-position,area.size))

func _process(delta: float) -> void:
	var before := clock
	super._process(delta)
	if is_instance_valid(host.trial) or rm.is_empty(): return
	if Places.Lands.region(rm.id)==Places.Lands.Well and not host._paused_field: well.tick(host,delta)
	if Places.Lands.region(rm.id)==Places.Lands.War and not host._paused_field: war.tick(host,delta)
	if Places.Lands.region(rm.id)==Places.Lands.Cathedral and not host._paused_field: cathedral.tick(host,delta)
	if Places.Lands.region(rm.id)==Places.Lands.Mill and not host._paused_field: mill.tick(host,delta)
	if rm.id=="d09/entry" and not host.step("S2.3/P1"): queue_redraw()
	if rm.id=="start" and clock-flag_at<2.6: queue_redraw()
	if rm.id=="z06" and not host._paused_field:
		approach.tick(host,delta)
	if rm.id=="garden" and not host._paused_field: garden.tick(host)
	if rm.id in ["court","garden","races","z21"]: queue_redraw()
	if rm.id=="z27" and wharf.set_at>0:
		queue_redraw()
		if clock-wharf.set_at>1.3 and not host._paused_field:
			wharf.set_at=-5.0
			if not host.step("S2.2/N2"): host.tell("На месте. Теперь весло. Вон оно, у правой стойки.")
	if rm.id=="song" and before-cork_at<2.2 and clock-cork_at>=2.2 and not host._paused_field and host.note.is_empty():
		host.tell("Раз… Два… А на третьей-то как снесло вбок!")
	if rm.id=="parade" and ceremony_at>0 and clock-ceremony_at>1.3 and not host.speech.visible:
		ceremony_at = -10
		host.voice.start_room("parade")
	if rm.id in ["beacon","d01/gap","d01/hold","z18","z16","z17","breakwater","market","parade","z04"] or clock-cork_at<4.2:
		queue_redraw()

func own_staging() -> bool:
	if Places.Lands.region(rm.id): return true
	return rm.id in ["crash","port","lev","stores","breakwater","shore","vh","song","d02/entry","z11","z19"]

func paint_plate(image: Texture2D) -> void:
	if rm.id=="z27":
		draw_texture_rect_region(image,rect,Rect2(Vector2(134,12)*image.get_size()/rect.size,Vector2(864,486)*image.get_size()/rect.size))
		return
	if _landscape.visible and _landscape.texture == image: return
	if rm.id in ["z11","z19"]:
		Notes.detail(self,Notes.PORT_MARGIN,rect)
		return
	if rm.id=="z02": return # The pans and their stand share one transform in VioletScales.
	if rm.id=="song":
		draw_texture_rect(image,frame_rect,false)
	else:
		super.paint_plate(image)

func target_at(p: Vector2) -> String:
	if not frame_rect.has_point(p): return ""
	if rm.id=="river" and _spots.has("o198") and Places.Lands.Mill.flax(host).has_point(p): return "o198"
	if rm.id=="z01": return violet_bench.hit(self,p)
	if rm.id=="z41": return paths.hit(self,p)
	if rm.id=="z12": return plate.hit(self,p)
	if rm.id in ["z13","z14"]: return ledger.hit(self,p)
	if rm.id in ["z02","z15"]: return scales.hit(self,p)
	if rm.id in ["z16","z17"]: return sight.hit(self,p)
	var subject := focus.subject_at(p)
	if not subject.is_empty(): return subject.id
	for id in _spots:
		if Geometry2D.is_point_in_polygon(p,_spots[id]): return id
	if own_staging():
		# The freed sling hangs down from the hook in front of the boat.
		if rm.id=="stores" and exits.has("d01/hold") and Geometry2D.is_point_in_polygon(p,exits["d01/hold"]):
			return "d01/hold"
		for to in exits:
			if Geometry2D.is_point_in_polygon(p,exits[to]): return to
	else:
		var hit := super.target_at(p)
		if not hit.is_empty(): return hit
	# People, usable objects and every real exit keep their usual priority.
	for key in observations:
		if Geometry2D.is_point_in_polygon(p,observations[key].shape): return key
	return ""

func contact_name(p: Vector2, id: String) -> String:
	if id.begins_with("o"):
		var subject := focus.subject_at(p)
		return subject.person if not subject.is_empty() else ""
	return super.contact_name(p,id)

func _spot(id: String, poly: PackedVector2Array) -> void:
	_spots[id] = poly
	focus.polygon(id,poly)

func _contour(id: String, xy: Array) -> void:
	var shape := PackedVector2Array()
	for i in range(0,xy.size(),2):
		shape.append(Vector2(xy[i],xy[i+1]))
	_spot(id,shape)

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

func _exit_polygon(door: Dictionary) -> PackedVector2Array:
	var cuts: Dictionary = Places.Lands.Azure.CUTS.get(rm.id,Places.Lands.Last.CUTS.get(rm.id,{}))
	if not cuts.has(door.to): return super._exit_polygon(door)
	var xy: Array = cuts[door.to]
	var shape := PackedVector2Array()
	for i in range(0,xy.size(),2):
		shape.append(Vector2(xy[i],xy[i+1]))
	return shape

func _approach(to: String) -> Dictionary:
	var door := Places.passage(rm,to,host.world)
	assert(not door.is_empty(), "Missing passage from " + rm.id + " to " + to)
	return {"shape":_exit_polygon(door), "pin":point(door.pin)}

# Some blocked passages already have an authored reaction or a working mechanism.
func inspect_passage(id: String, to: String) -> void:
	var site := _approach(to)
	_spot(id,site.shape)
	if hint and target_at(site.pin)==id: hint_points[id] = site.pin

func _prepare_exits() -> void:
	super._prepare_exits()
	Workshop.fit_routes(self)
	Market.fit(self)
	Harbour.fit_routes(self)
	if rm.id=="d01/hold" and exits.has("d01/entry"):
		exits["d01/entry"] = PackedVector2Array([Vector2(45,291),Vector2(91,211),Vector2(194,197),
			Vector2(257,231),Vector2(288,297),Vector2(218,352),Vector2(173,390),Vector2(111,339)])
	observations.clear()
	var views := Passages.visible_at(host, exits)
	for to in views:
		if exits.has(to): continue
		var site := _approach(to)
		site.text = views[to]
		observations["look/"+to] = site

func paint_workshop() -> void:
	if rm.id=="vh": Workshop.crew(self)

func paint_crossing() -> void:
	# The ferry has an older aspect ratio. Fit the landing to the whole
	# frame so its last view coincides with the first playable frame.
	var t := smoothstep(0,2.4,trip)
	var zoom := 1.0+.16*(1.0-t)
	var origin := frame_rect.position-frame_rect.size*Vector2(.23,.72)*(zoom-1.0)
	origin.y += sin(trip*5)*3*(1.0-t)
	var fade := smoothstep(0,.52,trip)
	_arrival.show_plate(texture(art.backgrounds.shore))
	_arrival.frame(Rect2(origin-position,frame_rect.size*zoom),fade)
	_rail.queue_redraw()

func _draw_rail() -> void:
	if trip < 0: return
	if _arrival.self_modulate.a>.98:
		_rail.draw_set_transform(Vector2.ZERO,0,_arrival.size/Vector2(1280,720))
		Workshop.landing(self,outcome,_rail)
	_rail.draw_set_transform(-_arrival.position)
	var t := smoothstep(0,2.4,trip)
	var width := frame_rect.size.x+24
	var top := frame_rect.size.y*lerpf(.81,1.02,t)+sin(trip*4)*4
	_rail.draw_texture_rect(FERRY_RAIL,Rect2(-12,top,width,width*FERRY_RAIL.get_height()/FERRY_RAIL.get_width()),false)

func _table_map() -> void:
	Notes.on_desk(self,PackedVector2Array(PAPER),Notes.sheet(),Color("efd6c9"))

func _wreck() -> void:
	# The boat is a single wreck. The only other point of interest is the sea.
	_contour("wreck",[0,407,112,348,54,208,103,220,366,321,668,276,934,203,
		738,318,628,491,396,578,449,627,226,669,0,660])
	_contour("tideline",[150,229,207,222,491,221,590,251,429,277,317,304,230,285])

func paint_points() -> void:
	if not own_staging(): super.paint_points()
	_spots.clear()
	var region := Places.Lands.region(rm.id)
	if region:
		region.paint(self)
		return
	var w = host.world
	match rm.id:
		"crash": _wreck()
		"shore": Workshop.landing(self,host.model.s.results.get("ferry",""))
		"vh":
			Workshop.furniture(self)
			if Places.map_on_table(w): _table_map()
		"port": Market.street(self)
		"lev": Market.shell(self)
		"stores": Market.quay(self)
		"z01": violet_bench.draw(self)
		"z12": plate.draw(self)
		"z02","z15": scales.draw(self)
		"z13","z14": ledger.draw(self)
		"z11","z19": _map_sheet()
		"z03": _cargo()
		"breakwater": _breakwater()
		"d01/entry":
			if host.step("L1/09"):
				_contour("shoal.guard",[774,529,832,413,885,349,913,388,1024,414,1088,302,
					1116,252,1161,278,1213,380,1177,560,1008,582])
			if host.step("L1/07"):
				_contour("o292",[225,416,285,399,340,415,395,409,450,396,509,409,563,379,620,366,
					671,365,716,347,789,319,807,351,757,377,710,399,671,417,624,437,551,452,453,479,
					402,481,365,470,349,497,302,505,232,483,206,454])
			else:
				_contour("o291",[338,363,402,338,443,300,413,115,438,107,462,262,492,132,
					517,110,477,298,570,238,538,174,530,122,552,122,551,166,592,241,471,326,380,377])
		"d01/hold":
			_contour("o056",[232,373,299,321,414,270,463,256,445,222,392,187,479,204,537,216,
				637,165,689,154,625,296,552,278,472,291,381,321,353,404,217,385])
			_contour("o057",[0,281,86,341,166,407,241,403,373,451,604,485,517,551,355,548,289,598,
				204,624,80,487,0,499])
			for i in 4:
				var p := point(Places.TARGETS[rm.id]["o058."+str(i)])
				_seal(i,p,26,w.has_fact(Places.MARKS[i]))
			if not host.step("L1/K03"):
				_contour("z03" if exits.has("z03") else "o060",
					[917,631,922,611,1037,534,1078,512,1085,498,1108,495,1132,502,1163,535,
					1212,608,1277,667,1279,707,1230,665,1170,670,1068,666,1019,667,955,663,924,649])
			if host.step("L1/P2"):
				_breach()
				if not host.step("L1/K03"):
					Surf.glow(self,Vector2(1113,580),Vector2(92,133),Color(AMBER,.39),-.4)
		"d01/gap": _membrane()
		"song": Harbour.draw(self)
		"z16","z17": sight.draw(self)
		"d02/entry":
			_contour("o293.blue",[701,291,711,215,706,192,721,188,722,171,731,161,741,174,741,188,755,194,750,210,758,288])
			_contour("o293.violet",[1040,291,1050,215,1046,192,1059,187,1060,171,1069,161,1079,174,1079,188,1091,193,1087,210,1096,288])
			_contour("lighter",[1107,306,1124,288,1153,288,1192,304,1191,324,1172,335,1124,331,1109,323])
			Harbour.stern(self)
			if not exits.has("d02/A1") and not exits.has("vout"):
				# The water can explain a blocked sailing, but is not a glowing object.
				_spots["sea"] = Harbour._path(self,Harbour.FAIRWAY)
			_contour("o294",[598,470,627,448,792,468,1020,487,1168,501,1175,474,1226,452,
				1280,460,1280,641,1170,619,1040,586,846,539,640,507,594,492])
		"beacon": VioletBeacon.signal_view(self)
		"z18": VioletBeacon.ballast(self)

func paint_consequences() -> void:
	if not own_staging(): super.paint_consequences()

# The broken planks frame a glimpse of the next room. This cutout is
# cosmetic only. The existing exit and the sling keep their own hit areas.
var _breach_mask := PackedVector2Array([
	Vector2(1023,219),Vector2(1131,178),Vector2(1069,187),Vector2(1090,162),
	Vector2(1050,172),Vector2(1060,153),Vector2(1058,141),Vector2(1044,136),
	Vector2(1065,127),Vector2(1066,109),Vector2(1093,99),Vector2(1090,92),
	Vector2(1108,85),Vector2(1137,64),Vector2(1165,51),Vector2(1153,74),
	Vector2(1191,53),Vector2(1175,140),Vector2(1206,71),Vector2(1218,71),
	Vector2(1211,96),Vector2(1277,68),Vector2(1249,110),Vector2(1272,101),
	Vector2(1269,118),Vector2(1274,119),Vector2(1265,139),Vector2(1275,141),
	Vector2(1263,189),Vector2(1252,205),Vector2(1248,217),Vector2(1231,234),
	Vector2(1220,269),Vector2(1162,271),Vector2(1199,285),Vector2(1159,293),
	Vector2(1162,298),Vector2(1121,315),Vector2(1138,321),Vector2(1097,333),
	Vector2(1082,325),Vector2(1100,291),Vector2(1077,308),Vector2(1103,259),
	Vector2(1045,314),Vector2(1011,312),Vector2(1031,266),Vector2(1021,273),
	Vector2(1033,243),Vector2(1006,275),Vector2(1008,248),Vector2(1021,241),
	Vector2(1015,234)
])
var _breach_uv := PackedVector2Array()

func _breach() -> void:
	var elapsed := clock-opening_at
	var reveal := smoothstep(.05,.70,elapsed)
	var flare := reveal*(1.0-smoothstep(.70,1.75,elapsed))
	var skin := texture(Places.ROOT+("membrane_open.png" if host.step("L1/G1") else "membrane.png"))
	if _breach_uv.is_empty():
		for p in _breach_mask:
			_breach_uv.append((p-Vector2(730,28))/Vector2(560,315))
	draw_colored_polygon(_breach_mask,Color(Color.WHITE,.82*reveal),_breach_uv,skin)
	if flare>0.0:
		Surf.glow(self,Vector2(1148,192),Vector2(360,256),Color(VIOLET,.64*flare),-.4)

func _membrane() -> void:
	# A lone thread pulls a narrow slit open on its own side. Both threads
	# reveal the heart. Returning later shows the finished painting immediately.
	_contour("o059",[102,374,130,307,195,280,264,270,314,304,298,362,202,396,136,411])
	var open: bool = host.step("L1/G1")
	var elapsed := clock-opening_at
	if open and elapsed>1.12: return
	var progress := smoothstep(.0,1.08,elapsed) if open else 0.0
	var strain := [0.0,0.0]
	if open:
		draw_texture_rect(texture(Places.ROOT+"membrane.png"),rect,false,Color(Color.WHITE,1.0-progress))
	for i in 2:
		var id := "o061" if i==0 else "o062"
		var remaining := float(host.waves.knot_seconds.get(id,0.0))
		strain[i] = smoothstep(.0,.25,remaining) * (1.0-progress)
	if open or strain.max()>0.0:
		var skin := texture(Places.ROOT+"membrane_open.png")
		var boundary := PackedVector2Array()
		var uv := PackedVector2Array()
		for i in 54:
			var radial := Vector2.from_angle(i*TAU/54)
			var scale_x: float = 199*progress + 77*strain[0 if radial.x<0 else 1]
			var vertex := Vector2(474,203)+radial*Vector2(4+scale_x,122+progress*48)*(1.0+.037*sin(i*1.6+clock*3))
			boundary.append(vertex)
			uv.append(vertex/rect.size)
		draw_colored_polygon(boundary,Color(Color.WHITE,maxf(progress,strain.max())),uv,skin)
		boundary.append(boundary[0])
		draw_polyline(boundary,Color(Color("ffb697"),maxf(strain.max()*.65,sin(PI*progress)*.8)),1.6,true)
	for i in 2:
		var id := "o061" if i==0 else "o062"
		var p := point(Places.TARGETS[rm.id][id])
		if not open: _round(id,p,Places.KNOT_RADIUS)
		# Three beats on the actual painted knot. A lone wave cannot light it.
		var beats := float(host.waves.knot_seconds.get(id,0.0))/ResonatorGameplayRules.METRONOME_PERIOD
		var pulse := .5+.5*cos(TAU*beats)
		Surf.glow(self,p,Vector2.ONE*56,Color("a7ffeb",.27+.11*sin(clock*3)))
		if strain[i]>0.0:
			Surf.glow(self,p,Vector2.ONE*(100+21*beats),Color("c777ff",strain[i]*(.73+.26*pulse)))
			Surf.glow(self,p,Vector2.ONE*86,Color("fff0ff",strain[i]*(.75+.23*pulse)))

func _map_sheet() -> void:
	Notes.marks(self, Notes.PORT_MARGIN, rect, host.step("0.1/M1") and not visible_speech(), host.step("0.2/M1"))
	if rm.id=="z11":
		_study_spot("o020", Notes.ARCH)
		_study_spot("o021", Notes.QUAY)
	else:
		for i in 3:
			_study_spot("o094."+str(i), Notes.TOWERS[i])

func _study_spot(id: String, area: Rect2) -> void:
	var hit := Notes.project(area, Notes.PORT_MARGIN, rect).grow(10)
	_box(id,hit.position.x,hit.position.y,hit.size.x,hit.size.y)

func _breakwater() -> void:
	if engravings:
		_signal_eye(Vector2(640,231),1.18)
		_contour("figurine",[528,111,537,100,566,127,585,134,632,26,635,7,643,8,646,25,
			737,65,737,91,720,111,655,129,651,145,724,132,738,124,740,113,751,113,750,129,
			728,173,698,182,566,182,545,154])
		for i in 2:
			var id := "o044."+str(i)
			_box(id,80+i*580,301,538,324)
			if host.world.recall("o044").get("view","")==id or host.step("L1/P7"):
				var island := PackedVector2Array([Vector2(415,429),Vector2(490,411),Vector2(535,411),Vector2(557,402),Vector2(551,414),Vector2(608,429)])
				for j in island.size(): island[j].x += i*573
				_wash(island,.39)
		return
	_contour("o043.blue",[510,248,512,218,508,211,514,209,520,195,526,209,531,211,528,219,530,248])
	_contour("o043.violet",[952,283,960,205,954,192,955,182,970,178,981,144,995,178,1009,182,1010,192,1002,205,1011,283])
	_contour("votive",[72,488,72,475,78,468,160,451,195,430,207,428,237,436,300,421,310,425,312,436,
		312,548,304,556,293,556,240,572,213,592,200,596,176,593,87,629,77,628,73,617])
	_contour("offering",[115,380,119,374,126,374,131,382,163,388,166,380,134,382,164,323,
		150,316,162,317,166,306,170,306,171,319,226,355,218,357,215,365,195,371,
		172,382,172,388,205,388,220,382,223,375,229,373,227,387,215,404,
		215,410,169,417,136,419,131,410,125,401,123,388,116,386])
	if "o045" in _present and not visible_speech():
		var tex := Market.portrait("Разносчик")
		var at := standing(tex,Vector2(1032,578),235)
		focus.actor("o045","Разносчик",at,tex,"Разносчик")
	_signal_eye(Vector2(205,445),.46)


func _signal_eye(center: Vector2, factor_: float) -> void:
	# Эмаль на верхушке рамки раскрывается по форме глаза с мола.
	var t := clampf(float(host.waves.feedback.get("o044",0.0))/1.15,0,1)
	var level := smoothstep(.0,.32,t)*smoothstep(.0,.19,1-t)
	if level<=0.0: return
	var points: Array = Harbour.EYES.o070[1]
	var shape := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in range(0,points.size(),2):
		var p := Vector2(points[i],points[i+1])
		uv.append(p/Vector2(1280,720))
		shape.append(center+(p-Harbour.STONE_EYE)*Vector2(1.0,level)*factor_)
	draw_colored_polygon(shape,Color(1.2,1.08,1.32,level),uv,texture(Places.ROOT+"harbour/song.png"))
	glass_light(self,center,9.7*factor_,Color("b655ff"),level*.8)

func _wash(shape: PackedVector2Array, power: float) -> void:
	var uv := PackedVector2Array()
	for p in shape: uv.append(p/rect.size)
	draw_colored_polygon(shape,Color(1+power,1+.74*power,1+.43*power),uv,base)

func _cargo() -> void:
	var s: Dictionary = host.world.recall("o063")
	for i in 2:
		var p := Vector2(429+401*i,326)
		var id := "o063."+str(i)
		_seal(i,p,61,s.has(id))
		_round(id,p,87)
	focus.icon("o064",preload("res://assets/chapter/r26/cargo_ingots.png"),Vector2(550,582),Vector2(239,130))
	focus.icon("o065",host.good("Деревянная бирка тюка"),Vector2(342,620),Vector2(127,96),.2)
	_round("o065.loop",Vector2(163,580),116)
	if not host.step("L1/K03") and not s.has("split"):
		focus.icon("o066",host.good("Каменный клин"),Vector2(141,523),Vector2(208,141),-.32)
