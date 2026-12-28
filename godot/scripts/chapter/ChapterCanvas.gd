extends Control
## Painted plates remain untouched. Light, actors, pickups, stateful mechanisms,
## hover shapes and travelling wave fronts share the same 1280×720 transform.
const SeaSprites := preload("res://scripts/chapter/r26/SeaSprites.gd")
const STOP_PIN := preload("res://assets/chapter/r26/bench/plunger.png")
const LooseProps := preload("res://scripts/chapter/ChapterLooseProps.gd")
const Mechanisms := preload("res://scripts/chapter/ChapterMechanisms.gd")
var mechanisms := Mechanisms.new()
const Bench := preload("res://scripts/chapter/ChapterBench.gd")
const PROP_EXTENT := {
	"zoom-01.01":Vector2(133,76), "zoom-01.02":Vector2(162,122),
	"zoom-02.01":Vector2(131,115), "zoom-02.02":Vector2(73,119),
	"zoom-03.01":Vector2(140,72), "zoom-03.02":Vector2(125,69), "zoom-03.03":Vector2(129,52),
	"zoom-04.01":Vector2(166,88), "zoom-04.02":Vector2(157,93),
	"zoom-05.01":Vector2(356,202), "zoom-05.02":Vector2(94,159),
	"zoom-06.01":Vector2(157,63), "zoom-06.02":Vector2(184,143), "zoom-06.03":Vector2(191,77),
	"zoom-07.01":Vector2(273,211), "zoom-07.02":Vector2(137,65),
	"zoom-08.01":Vector2(172,106), "zoom-08.02":Vector2(112,71), "zoom-08.03":Vector2(122,46),
	"zoom-09.02":Vector2(143,66), "zoom-09.03":Vector2(72,156),
	"zoom-10.01":Vector2(94,99), "zoom-10.02":Vector2(146,143)
}
var bench := Bench.new()
const Aftermath := preload("res://scripts/chapter/TrialAftermath.gd")
const Cast := preload("res://scripts/chapter/ChapterCast.gd")
const Focus := preload("res://scripts/adventure/AdventureFocus.gd")
const Scenery := preload("res://scripts/chapter/ChapterSceneryFocus.gd")
const Painted := preload("res://scripts/chapter/ChapterPaintedActors.gd")
const Details := preload("res://scripts/chapter/ChapterFieldFocus.gd")
const FIGURES := {
	"vh.01":"cron", "vh.02":"irvel", "vh.03":"warn", "stores.05":"merchant",
	"port.04":"cart", "gates.01":"guard", "gates.05":"lamp",
	"court.01":"orum", "court.04":"stretcher", "hub.01":"cron", "hub.02":"tiu",
	"treasure.01":"chest", "sea.01":"winch", "sea.02":"buoy", "siege.02":"fence",
	"sluice.02":"receiver", "sluice.03":"winch", "war.07":"fence", "varn.01":"warn",
	"battle.01":"winch", "battle.03":"fence", "battle.04":"winch", "race.01":"lamp",
	"race.02":"flag","recogn.01":"knight", "fight.01":"cron", "fight.02":"knight",
	"fight.03":"fence", "fight.04":"receiver","return.01":"cron",
	"lev.05":"letter","court.05":"letter","gates.02":"letter"
}
const CHANGE := "res://chapter/changes/"
const FERRY_RAIL := preload("res://assets/chapter/r26/ferry_rail.png")
const DRIVE := preload("res://assets/chapter/r26/ferry_drive.png")
const DRIVE_CENTER := Vector2(667,588)
const DRIVE_SIZE := Vector2(60,29)
const DRIVE_SKEW := 0.042
var host
var art: Dictionary
var rm: Dictionary
var base: Texture2D
var rect: Rect2
var frame_rect: Rect2
var edges: Texture2D
var factor: Vector2
var loaded := {}
var exits := {}
var look_at := ""
var contact := ""
# A response belongs to a physical contact, not to unlocking a story flag.
# An already lit instrument can always be struck again.
var knocks := {}
var refusals := {}

func impact(id: String, kind: String) -> void:
	knocks[id] = CombatTargetFeedback.HIT_DURATION
	if kind == "blocked":
		refusals[id] = true
	else:
		refusals.erase(id)
	queue_redraw()

func kick(id: String) -> Vector2:
	return CombatTargetFeedback.offset(knocks.get(id, 0.0)) * .65

func response_tint(id: String) -> Color:
	if refusals.has(id):
		return CombatTargetFeedback.tint(knocks.get(id, 0.0), false, 0)
	return Color.WHITE

var hint := false
var cursor_hints: bool:
	get: return focus.cursor_hints
var hint_points := {}
var clock := 0.0
var arrival := 0.0
var hinge := 0.0
var slide := 0.0
var settling := 0.0
var outcome := ""
var trip := -1.0
var speech_in_frame := false
var focus := preload("res://scripts/chapter/ChapterFocus.gd").new()
var placed_ids := {}

static func box(a: Array) -> Rect2:
	return Rect2(a[0],a[1],a[2],a[3])

static func point(a: Array) -> Vector2:
	return Vector2(a[0],a[1])

func bind(controller) -> void:
	_bind_canvas(controller)
	bench.bind(self)
	mechanisms.bind(self)

func _bind_canvas(controller) -> void:
	host = controller
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(focus)
	art = host.art
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

func show_room(next: Dictionary) -> void:
	rm = next
	knocks.clear()
	refusals.clear()
	focus.reset()
	placed_ids.clear()
	for pick in rm.get("placement", []):
		for x in rm.items:
			if x.group == "2.2" and x.name == pick.name:
				placed_ids[pick.name] = x.id
				break
	rect = box(rm.art)
	# All authored points stay in the coordinate system of the original painting.
	# Fit it once, expanding only the unpainted margins in the shorter axis.
	var stage := SceneUiContract.STAGE_RECT
	if rm.kind == "arena":
		rect = stage
	var scale_to_fit := stage.size / rect.size
	var expanded := stage.size / minf(scale_to_fit.x, scale_to_fit.y)
	frame_rect = Rect2(rect.get_center() - expanded * 0.5, expanded)
	position = frame_rect.position
	size = frame_rect.size
	factor = rect.size / point(rm.size)
	bench.reset()
	mechanisms.reset()
	look_at = ""
	contact = ""
	hint = false
	clock = 0.0
	settling = 0.0
	arrival = 1.0
	outcome = host.model.s.results.get(rm.id,"")
	hinge = 1.0 if outcome!="" else 0.0
	slide = 1.0 if host.model.did("glass") else 0.0
	trip = -1.0
	loaded.clear()
	_prepare_exits()
	refresh()

func _prepare_exits() -> void:
	exits.clear()
	var back: String = host.detail_return()
	for door in rm.routes:
		if door.to == back: continue # Only the permanent tab handles this return.
		exits[door.to] = _exit_polygon(door)

func _exit_polygon(door: Dictionary) -> PackedVector2Array:
	var hit := box(door.hit)
	var polygon := PackedVector2Array()
	for v in door.polygon:
		polygon.append(hit.position+point(v)*hit.size/100.0)
	return polygon

func refresh() -> void:
	var s: Dictionary = host.model.s
	var old := outcome
	outcome = s.results.get(rm.id,"")
	if rm.id == "song" and old != outcome and s.room == rm.id:
		rm = host.model.room()
		_prepare_exits()
	if old=="" and outcome!="" and rm.id=="camp": hinge=0.0
	var path: String = art.backgrounds[rm.id]
	if rm.id in ["song","cat"] and not outcome.is_empty() and not own_staging():
		path = CHANGE+rm.id+outcome+".png"
		if rm.id=="song" and outcome=="12": path = CHANGE+"song12_pilot.png"
	if rm.id=="camp" and not outcome.is_empty():
		path = CHANGE+"camp_after.png"
	base = texture(path)
	var edge_id: String = rm.id
	if rm.id in ["song", "cat", "camp"] and outcome != "" and not own_staging():
		edge_id = path.get_file().get_basename()
	var strip := "res://chapter/edges/" + str(rm.get("edge_id", edge_id)) + ".png"
	edges = texture(strip) if rm.kind != "arena" and rm.id not in ["bank", "ferry"] and ResourceLoader.exists(strip) else null
	queue_redraw()

# The generated strips have a short transparent overlap, so a new painting
# never replaces a pickup, portrait or puzzle. The second half is the far side.
func paint_edges(target: Rect2, image: Texture2D, tint := Color.WHITE) -> void:
	if image == null: return
	var sheet := image.get_size()
	var vertical := sheet.y > sheet.x
	var half := sheet * (Vector2(.5, 1) if vertical else Vector2(1, .5))
	var extent := half * (target.size.y / sheet.y if vertical else target.size.x / sheet.x)
	draw_texture_rect_region(image, Rect2(target.position, extent), Rect2(Vector2.ZERO, half), tint)
	draw_texture_rect_region(image, Rect2(target.end - extent, extent), Rect2(sheet - half, half), tint)

func paint_plate(image: Texture2D) -> void:
	if rm.id in ["bank", "ferry"]:
		# These two paintings include both margins. Only the original prop
		# and interaction coordinates retain their narrower frame.
		draw_texture_rect(image, frame_rect, false)
		return
	draw_texture_rect(image, rect, false)
	if rm.id == "song" and image != base and outcome != "":
		paint_edges(frame_rect, texture("res://chapter/edges/song.png"))
	else:
		paint_edges(frame_rect, edges)

func visible_speech() -> bool:
	return is_instance_valid(host.speech) and host.speech.visible

func in_dialogue(key: String) -> bool:
	return visible_speech() and Cast.NAMES.get(key, key) in host.speech.participants

func texture(path: String) -> Texture2D:
	if not loaded.has(path):
		loaded[path] = load(path)
	return loaded[path]

func contact_name(p: Vector2, id: String) -> String:
	if id.is_empty() or not rect.has_point(p): return ""
	var subject := focus.subject_at(p)
	if not subject.is_empty() and subject.id == id: return subject.person
	var actor := Cast.actor_at(rm.id,p)
	return "" if actor.is_empty() or actor[1] != id else Cast.NAMES.get(actor[0],actor[0])

func target_at(p: Vector2) -> String:
	if not Rect2(position,size).has_point(p):
		return ""
	if rm.id=="ferry" and ferry_rect().grow(4).has_point(p):
		if p.x<527 or p.y<395: return "ferry.05"
	if rm.id=="ferry" and Rect2(702,462,42,27).has_point(p): return "ferry.03"
	var loose := LooseProps.target(self, p)
	if loose != "": return loose
	var subject := focus.subject_at(p)
	if not subject.is_empty(): return subject.id
	var actor := Cast.target(rm.id,p)
	if actor!="": return actor
	# These two small details sit inside a much wider passage. The notch
	# itself wins, while the rest of the passage keeps its normal priority.
	if rm.id in ["stores","cat"]:
		var detail := Details.target(self,p)
		if detail in ["stores.04","cat.04"]: return detail
	for key in exits:
		if Geometry2D.is_point_in_polygon(p,exits[key]):
			return key
	var area := INF
	var selected := ""
	for x in rm.items:
		if x.id=="ferry.05": continue
		if not Scenery.visible(self, x.id) or not Details.visible(self,x.id): continue
		if not outcome.is_empty() and rm.id == "song" and x.id in ["song.01","song.07","song.05","song.03"]: continue
		var bounds := box(x.hit)
		bounds.position += bench.offset(x.id) + Scenery.offset(self,x.id)
		if x.id == "zoom-02.03" and Rect2(bench.weight_center()-Vector2(28,27),Vector2(55,83)).has_point(p):
			return x.id
		if x.id == "zoom-04.06": bounds = bounds.grow_individual(24,7,24,7)
		if PROP_EXTENT.has(x.id) and not host.model.taken(x.name):
			var extent: Vector2 = PROP_EXTENT[x.id]
			bounds = bounds.merge(Rect2(marker(x)-extent*.5,extent))
		if not bounds.has_point(p): continue
		# A marker can touch the hit box of a smaller prop after projection.
		if marker(x).distance_squared_to(p) <= 9.0: return x.id
		if bounds.get_area() < area:
			area = bounds.get_area()
			selected = x.id
	if selected != "" and host.model._point(selected).group != "2.3": return selected
	var field := Details.target(self,p)
	if field != "": return field
	var painted := Painted.target(self, p)
	if painted != "": return painted
	if selected != "": return selected
	var scenery := Scenery.target(self,p)
	return scenery if scenery != "" else mechanisms.target_at(p)

func _process(delta: float) -> void:
	if rm.is_empty() or is_instance_valid(host.trial):
		return
	clock += delta
	if bench.tick(delta): queue_redraw()
	if mechanisms.tick(delta): queue_redraw()
	if not knocks.is_empty():
		for id in knocks.keys():
			knocks[id] -= delta
			if knocks[id] <= 0:
				knocks.erase(id)
				refusals.erase(id)
		queue_redraw()
	settling += delta
	if visible_speech()!=speech_in_frame:
		speech_in_frame = visible_speech()
		queue_redraw()
	if rm.id in ["zoom-01","vh"] and host.model.did("glass") and slide<1.0:
		slide = minf(1,slide+delta/.35)
		queue_redraw()
	if rm.id=="camp" and outcome!="" and not visible_speech() and hinge<1:
		hinge = minf(1,hinge+delta/1.05)
		queue_redraw()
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

## Some chapter scenes supply the background, cast, props and masks together.
func own_staging() -> bool:
	return false

func _draw() -> void:
	hint_points.clear()
	focus.begin_pass()
	if base==null:
		return
	if is_instance_valid(host.trial):
		# Keep the entire plate in the same frame before, during and after the trial.
		draw_texture_rect(base, SceneUiContract.ARENA_RECT, false)
		return
	draw_set_transform(-position)
	var staged := own_staging()
	if staged: paint_plate(base)
	else: Cast.draw_set(self,visible_speech())
	if rm.id=="ferry":
		paint_ferry()
	if not staged and rm.id=="camp":
		if outcome!="": paint_open_gate()
		paint_cradle()
	if rm.id=="secret" and host.model.did("niche"):
		draw_rect(Rect2(473,436,162,94),Color("775039"))
		draw_rect(Rect2(478,439,152,86),Color("28202a"))
		draw_line(Vector2(478,526),Vector2(630,526),Color("ceb08a"),3)
	if rm.id in ["vh","hub"]: paint_workshop()
	bench.draw()
	mechanisms.draw()
	if rm.kind=="arena" and rm.id in host.model.s.cleared: Aftermath.draw(self,rm.id)
	if not staged: paint_layers()
	paint_points()
	if not staged: LooseProps.paint(self)
	paint_consequences()
	if trip>=0:
		# Fade the fully composed embarkation, including crank and boat.
		paint_crossing()
	elif not visible_speech():
		if not host._paused_field: paint_focus()
		draw_set_transform(Vector2.ZERO)
		host.waves.paint(self,position)
	draw_set_transform(Vector2.ZERO)

func figure(key: String, center: Vector2, extent: Vector2, tint := Color.WHITE, mirror := false) -> Rect2:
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
	return dest

func icon(image: Texture2D, p: Vector2, extent: Vector2, angle := 0.0, tint := Color.WHITE) -> void:
	var dims := image.get_size() * minf(extent.x/image.get_width(),extent.y/image.get_height())
	draw_set_transform(p-position,angle)
	draw_texture_rect(image,Rect2(-dims/2,dims),false,tint)
	draw_set_transform(-position)

func paint_layers() -> void:
	for layer in art.layers.get(rm.id,[]):
		# Handheld pieces have occlusions cut for the fingers of the actor.
		if visible_speech() and layer.id in ["song-hawser","war-relief","war-bronze","line-map"]:
			continue
		if layer.id=="camp-letter" and (host.model.taken("Запечатанное письмо") or visible_speech() or outcome!=""):
			continue
		if layer.id=="song-hawser" and outcome!="":
			continue
		if layer.id in ["war-relief","war-bronze"] and outcome=="30":
			continue
		# The chroma assembly has already applied the room lighting to this PNG.
		var b := scaled(layer.rect)
		var image := texture(layer.path)
		var hit: String = focus.LAYER_POINTS.get(layer.id,"")
		if hit != "": b.position += kick(hit)
		if layer.id=="song-hawser":
			# Terminate the far strand at the ship's mooring, inside the rail.
			var source := Rect2(0,0,842,layer.rect[3])
			b.size.x = source.size.x * factor.x
			draw_texture_rect_region(image,b,source,response_tint(hit))
			focus.layer(layer.id, image, b, source)
			continue
		if layer.id=="ferry-winch" and visible_speech():
			# The original sprite has two gaps for Rahn's hands.
			var a := b.position+Vector2(300,42)*factor
			var z := b.position+Vector2(396,32)*factor
			draw_line(a,z,Color("3b281f"),13,true)
			draw_line(a-Vector2(0,3),z-Vector2(0,3),Color("76523e"),4,true)
		if layer.id=="lev-balance" and outcome=="08":
			b.position.y += 6
		draw_texture_rect(image,b,false,response_tint(hit))
		focus.layer(layer.id, image, b)
	for pick in rm.get("placement",[]):
		if rm.id=="zoom-08" and pick.name=="Слепок второго клейма" and not host.model.did("wax"): continue
		if host.model.taken(pick.name):
			continue
		var id: String = placed_ids[pick.name]
		var piece := texture(Bench.PROPS+id+".png")
		var center := marker(host.model._point(id)) + kick(id)
		var extent: Vector2 = PROP_EXTENT[id]
		# Perspective and rotation already belong to this particular sprite.
		# Contact shadows follow the exact silhouette when an object moves.
		for j in [5,2]:
			icon(piece,center+Vector2(j*.4,j),extent,0,Color("240f0c44"))
		focus.icon(id,piece,center,extent)

func standing(image: Texture2D, feet: Vector2, height: float, mirror := false) -> Rect2:
	var dims := image.get_size() * height / image.get_height()
	draw_set_transform(feet-position,0,Vector2(1,.19))
	draw_circle(Vector2.ZERO,dims.x*.39,Color("2212254a"))
	draw_set_transform(-position)
	var dest := Rect2(feet-Vector2(dims.x*.5,dims.y),dims)
	if mirror: dest.size.x *= -1
	draw_texture_rect(image,dest,false)
	return dest

func paint_points() -> void:
	var m = host.model
	Cast.draw_company(self)
	if rm.id == "ferry" and outcome.is_empty():
		var hull := ferry_rect()
		focus.fixture("ferry.05", "ferry", hull.get_center(), hull.size)
	for x in rm.items:
		if LooseProps.handles(x.id): continue
		if not Scenery.visible(self, x.id): continue
		var p := marker(x)
		var b := box(x.hit)
		if x.group != "2.3": p += kick(x.id)
		if visible_speech() and x.id in ["war.04","war.05","song.05","song.06","line.06"]: continue
		if x.id in ["vh.01","vh.02","vh.03","hub.01","hub.02","camp.03","ferry.04","song.04"]: continue
		if x.id=="gates.01":
			# The two guards are on the far side of the door.
			continue
		if x.id=="lev.05":
			focus.icon(x.id,texture(art.items["Дело"]),p,Vector2(88,65),-.13)
			continue
		if x.group=="2.2" and x.get("draft",false) and not m.taken(x.name) and not placed_ids.has(x.name):
			if x.id=="vh.04" and not m.did("vh.01") and not m.absent("vh.01"): continue
			if x.id=="hub.03" and not m.did("hub.02"): continue
			if x.id=="secret.02" and not m.did("niche"): continue
			if x.id=="varn.02" and "varn" not in m.s.cleared: continue
			# The insert in the gallery remains visible beyond the shields.
			# Its pickup is gated by ChapterState, not by the room's placement list.
			if art.items.has(x.name):
				var image := texture(art.items[x.name])
				if x.id in ["zoom-04.06","vh.04","secret.02"]:
					var span := Vector2.ONE * (112 if x.id == "zoom-04.06" else 94)
					icon(image,p+Vector2(2,4),span,0,Color("221109be"))
					focus.icon(x.id,image,p,span)
				else:
					focus.icon(x.id,image,p,b.size)
		if FIGURES.has(x.id):
			if in_dialogue(FIGURES[x.id]): continue
			if m.absent(x.id): continue
			if x.id=="return.01":
				var feet := p + Vector2(0,122)
				draw_set_transform(feet-position,0,Vector2(1,.22))
				draw_circle(Vector2.ZERO,62,Color("22122558"))
				draw_set_transform(-position)
				var cron := texture(CHANGE+"cron_after.png")
				var final_rect := Rect2(p-Vector2(91.5,122),Vector2(183,244))
				draw_texture_rect(cron,final_rect,false)
				focus.actor(x.id,"cron_after",final_rect,cron)
				continue
			if x.id=="fight.01" and not m.did("rescue") and "fight" not in m.s.cleared: continue
			if x.id=="war.07" and outcome=="30": continue
			if x.id=="stores.05":
				var merchant := figure("merchant",p,b.size,Color.WHITE,true)
				var scale_front := foreground([Vector2(471,249),Vector2(505,244),Vector2(516,245),Vector2(517,253),
					Vector2(528,252),Vector2(543,263),Vector2(543,295),Vector2(470,291)],850)
				focus.actor(x.id,"merchant",merchant,null,"",[scale_front])
				continue
			if x.id=="court.05" and outcome=="": continue
			if x.id=="gates.02" and not Details.visible(self,x.id): continue
			if x.id=="court.04" and outcome=="17": continue
			var tint := Color("bdc4db") if x.id=="varn.01" else response_tint(x.id)
			var feet_offset := Vector2(0,22) if x.id=="hub.02" else Vector2.ZERO
			var dest := figure(FIGURES[x.id],p+feet_offset,b.size,tint)
			if x.group == "2.3":
				focus.actor(x.id, FIGURES[x.id], dest)
			else:
				focus.fixture(x.id, FIGURES[x.id], p + feet_offset, b.size)
		elif x.id=="recogn.02":
			focus.icon(x.id,host.icons.pry,p,b.size,0.5)
		elif x.id in ["cat.06","song.06"]:
			for i in 3:
				var a := p+Vector2(i*4-4,0)
				draw_line(a-Vector2(2,4),a+Vector2(1,4),Color("563b32"),1.8,true)
		var pulse: float = host.waves.feedback.get(x.id,0.0)
		if x.id=="ferry.02" or mechanisms.handles_wave(x.id): continue
		if pulse > 0 or x.id in m.s.get("lit_points",[]):
			paint_contact(p,pulse,x.id in host.waves.partial,x.id in m.s.get("lit_points",[]))

func paint_contact(p: Vector2, pulse: float, partial: bool, latched: bool) -> void:
	# Two small lamps light from the actual arrival times. No phantom lamp
	# remains on a failed attempt. There is no independent animation clock.
	var strength := clampf(pulse / (.42 if partial else 1.2),0,1)
	var color := Color("ffbd61") if partial else Color("fff0b2")
	if strength > 0:
		for i in range(1,7):
			draw_circle(p,4+i*4.5, Color(color, strength*(7-i)*.032))
	if latched or strength > 0: draw_circle(p, 3.2 + strength * 2, Color(color,1 if latched else strength))
	if partial: draw_circle(p+Vector2(12,0),3,Color("22152a",strength))

# Use the scene's own foreground as the occluder. Coordinates in each mask
# refer to the unscaled illustration, never to the clickable rectangles.
func foreground(vertices: Array, width: float) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	var uv := PackedVector2Array()
	for v in vertices:
		var q: Vector2 = v*rect.size.x/width
		polygon.append(rect.position+q)
		uv.append(q/rect.size)
	draw_polygon(polygon,PackedColorArray([Color.WHITE]),uv,base)
	return polygon

func paint_workshop() -> void:
	var m = host.model
	var figures := {}
	var front := []
	if rm.id=="vh":
		if not m.absent("vh.01") and not in_dialogue("cron"): figures["vh.01"] = figure("cron",Vector2(488,368),Vector2(126,242))
		if not in_dialogue("irvel"): figures["vh.02"] = figure("irvel",Vector2(356,377),Vector2(120,226))
		# The rifle projects to the right. Keep Varn's head and feet in place.
		if not m.absent("vh.03") and not in_dialogue("warn"): figures["vh.03"] = figure("warn",Vector2(724,383),Vector2(146,231))
		front.append(foreground([Vector2(160,297),Vector2(249,250),Vector2(499,249),Vector2(568,297),
			Vector2(568,317),Vector2(160,317)],760))
		# The instrument projects above the rear edge.
		front.append(foreground([Vector2(279,242),Vector2(321,242),Vector2(321,265),Vector2(279,265)],760))
		front.append(foreground([Vector2(438,232),Vector2(452,232),Vector2(452,257),Vector2(438,257)],760))
	else:
		if not m.absent("hub.01") and not in_dialogue("cron"): figures["hub.01"] = figure("cron",Vector2(90,379),Vector2(111,211))
		if not in_dialogue("tiu"): figures["hub.02"] = figure("tiu",Vector2(446,342),Vector2(105,192))
		front.append(foreground([Vector2(159,181),Vector2(245,174),Vector2(265,172),Vector2(295,173),
			Vector2(295,226),Vector2(160,232)],670))
	for id in figures:
		focus.actor(id, FIGURES[id], figures[id], null, "", front)

func ferry_rect() -> Rect2:
	var t := smoothstep(0,1,arrival) if outcome in ["03","04"] else 0.0
	var water := Vector2(411,392).lerp(Vector2(400,532),t)
	water.y += sin(clock*2)*lerpf(.5,1.3,t)
	var dims := Vector2(90,38).lerp(Vector2(254,107),t)
	return Rect2(water-Vector2(dims.x*.5,dims.y),dims)

func paint_ferry() -> void:
	var hull := ferry_rect()
	var vessel: Dictionary = art.actors.ferry
	var sheet := texture(vessel.path)
	var sprite_rect := box(vessel.rect)
	var reflected := Color(.61,.55,.68,.26)
	var water := hull.end.y
	# Broken reflection and wash stay anchored to the waterline.
	for j in 17:
		var span := hull.size.y*.027
		var stripe := Rect2(hull.position.x+sin(clock*1.8+j*4.3)*2.1,water+j*span,hull.size.x,span*.83)
		draw_texture_rect_region(sheet,stripe,Rect2(sprite_rect.position.x,sprite_rect.end.y-(j+1)*6,sprite_rect.size.x,6),Color(reflected,reflected.a*(1.0-j/17.0)))
	draw_texture_rect_region(sheet,hull,sprite_rect,Color(.91,.88,.92))
	var glint := Vector2(hull.get_center().x+sin(clock)*3,water+1.5)
	SeaSprites.paint(self,SeaSprites.SPRAY,SeaSprites.GLINT,glint,hull.size*Vector2(1.05,.17),Color(1,1,1,.47+.09*sin(clock*2)))
	Cast.draw_ferry_quay(self)
	if outcome=="04":
		# A physical stop at the ratchet, well below Rahn's hands.
		draw_set_transform(Vector2(735,565)-position,.88)
		draw_texture_rect(STOP_PIN,Rect2(-10,-39,23,82),false,Color("200e04a6"))
		draw_texture_rect(STOP_PIN,Rect2(-12,-41,23,82),false)
		draw_set_transform(-position)

func paint_crossing() -> void:
	var t := smoothstep(0,2.4,trip)
	var horizon := texture(art.backgrounds.shore)
	var push := (1.0-t)*.18
	var approaching := Rect2(rect.position-Vector2(rect.size.x*.21,rect.size.y*.73)*push,rect.size*(1+push))
	approaching.position.y += sin(trip*5)*3*(1.0-t)
	var fade := Color(1,1,1,smoothstep(0,.52,trip))
	draw_texture_rect(horizon,approaching,false,fade)
	var margin := (frame_rect.size - rect.size) * (1+push) * .5
	paint_edges(Rect2(approaching.position-margin, approaching.size+2*margin),texture("res://chapter/edges/shore.png"),fade)
	var line := 588.0+141.0*t+sin(trip*4)*4
	var width := frame_rect.size.x+24
	draw_texture_rect(FERRY_RAIL,Rect2(frame_rect.position.x-12,line,width,width*FERRY_RAIL.get_height()/FERRY_RAIL.get_width()),false)

func marker(x: Dictionary) -> Vector2:
	if LooseProps.handles(x.id): return LooseProps.center(self, x)
	if x.id=="ferry.05": return ferry_rect().get_center()
	# The suspension ring goes over the hook, not through the timber.
	if x.id=="zoom-09.03": return point(x.target)+Vector2(30,38)
	return point(x.target) + bench.offset(x.id) + Scenery.offset(self,x.id)

func paint_cradle() -> void:
	# A brass socket fixed to the stone parapet. Its centre survives the pickup.
	var p := Vector2(145,503)
	var brass := Color("bd955e")
	var bronze := Color("4a3641")
	draw_line(p+Vector2(-30,32),p+Vector2(40,32),Color("432e4044"),8,true)
	for side: int in [-1,1]:
		var base_pin := p+Vector2(21*side,26)
		draw_line(base_pin,base_pin+Vector2(0,-29),bronze,8,true)
		draw_line(base_pin,base_pin+Vector2(0,-29),brass,4,true)
		draw_circle(base_pin+Vector2(0,-29),4,brass)
	draw_line(p+Vector2(-29,26),p+Vector2(29,26),bronze,11,true)
	draw_line(p+Vector2(-28,24),p+Vector2(28,24),brass,4,true)
	draw_circle(p,19,bronze)
	draw_circle(p,17,brass)
	draw_circle(p,14,Color("262334"))
	draw_arc(p,12,0,PI,26,Color("a59377"),1.2,true)
	if not host.model.taken("Первый Синий Резонатор"):
		focus.icon("camp.03",host.icons["С"],p,Vector2(48,52))

func paint_open_gate() -> void:
	# Replace the faulty off-centre gap. Both door leaves turn about the
	# jambs. Their centre ornament travels with them, the arch stays fixed.
	var original := texture(art.backgrounds.camp)
	var court := texture(art.backgrounds.town)
	var t := smoothstep(0,1,hinge)
	var mid := 831.0
	var half := 75.0
	var floor_y := 542.0
	var far := 53.0*t
	var w := half-far
	for side: int in [-1,1]:
		var jamb := mid+side*half
		for i in 36:
			var u0 := float(i)/36.0
			var u1 := float(i+1)/36.0
			var top := 369.0-73.0*sqrt(1.0-pow(1.0-(u0+u1)*.5,2))
			var x0 := jamb-side*half*u0
			var x1 := jamb-side*half*u1
			var gap := Rect2(minf(x0,x1)-.5,top,absf(x1-x0)+1,floor_y-top)
			var sample := Rect2(24+(gap.position.x-mid+half)*.98,57+(top-296)*1.12,gap.size.x*.98,gap.size.y*1.12)
			sample.position*=court.get_size()/Vector2(575,383)
			sample.size*=court.get_size()/Vector2(575,383)
			draw_texture_rect_region(court,gap,sample,Color(.82,.78,.79))
		for i in 36:
			var u := (float(i)+.5)/36.0
			var original_x := jamb-side*half*u
			var x := jamb-side*w*u
			var y := 369.0-73.0*sqrt(1.0-pow(1.0-u,2))
			var sample := Rect2((Vector2(original_x-half/72,y)-rect.position)/factor,Vector2(half/36,floor_y-y)/factor)
			var leaf := Rect2(x-w/72-.5,y+u*t*17,w/36+1,floor_y-y-u*t*25)
			draw_texture_rect_region(original,leaf,sample,Color.WHITE.darkened(t*.22))
		var edge := mid+side*far
		draw_line(Vector2(edge,296+t*17),Vector2(edge,floor_y-t*8),Color("362d46"),1+3*t,true)

func _paint_drive() -> void:
	# The plate is riveted to the drum. Only its glass lights up.
	var center := DRIVE_CENTER + kick("ferry.03")
	var plate := Rect2(-DRIVE_SIZE*.5, DRIVE_SIZE)
	draw_set_transform(center-position,DRIVE_SKEW)
	draw_texture_rect(DRIVE,Rect2(plate.position+Vector2(0,2),plate.size),false,Color("1a0909bf"))
	draw_texture_rect(DRIVE,plate,false)
	var lit: bool = outcome=="03" or host.model.did("lit")
	var contact: float = host.waves.feedback.get("ferry.02",0.0)
	var energy := smoothstep(0.0,0.65,contact)
	for i in 2:
		var lens := Vector2(-14 if i==0 else 13,0)
		var strength := energy if i==0 or not host.waves.partial.has("ferry.02") else 0.0
		if lit: strength = maxf(strength,.74)
		elif i==0: strength = maxf(strength,.25+sin(clock*2.7)*.055)
		if strength>0: glass_light(self,lens,9.3,Color("bd52ff"),strength)
	draw_set_transform(-position)
	focus.offer("ferry.02",DRIVE,Rect2(center+plate.position,plate.size),DRIVE_SKEW)

static func glass_light(c: CanvasItem, at: Vector2, radius: float, hue: Color, strength: float) -> void:
	# Broad tinted reflection in the glass, a hot centre and light spilling
	# onto adjacent metal. Preserve the painted bevel under the falloff.
	for j in 12:
		var f := float(j)/11.0
		c.draw_circle(at,radius*(2.45-1.42*f),Color(hue,(.018+.095*f*f)*strength),true,-1,true)
	c.draw_circle(at,radius,Color(hue.lightened(.13),strength*.81),true,-1,true)
	for j in 12:
		var f := float(j)/11.0
		c.draw_circle(at,radius*(.97-.76*f),Color(hue.lightened(.4+.58*f),(.09+.2*f)*strength),true,-1,true)

func paint_consequences() -> void:
	var m = host.model
	var res: Dictionary = m.s.results
	match rm.id:
		"ferry":
			_paint_drive()
		"shore":
			match res.get("ferry",""):
				"03":
					for x in [142,195]: figure("lamp",Vector2(x,342),Vector2(28,48))
				"05": figure("ferry",Vector2(49,589),Vector2(201,85))
		"port":
			match res.get("lev",""):
				"07":
					if not in_dialogue("merchant"): figure("merchant",Vector2(316,436),Vector2(68,143))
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

func is_person(id: String) -> bool:
	return not id.is_empty() and not exits.has(id) and host.model._point(id).get("group","") == "2.3"


func paint_focus() -> void:
	if look_at == "" and not hint: return
	if not own_staging():
		Painted.draw(self)
		Scenery.draw(self)
		Details.draw(self)
	_paint_routes(self)

func _show_bearing(to: String) -> bool:
	return host.model.blocked(to) == ""

func _paint_routes(layer: CanvasItem) -> void:
	var hovered: String = host._cursor_target(look_at) if hint else look_at
	for route in rm.routes:
		if not exits.has(route.to): continue
		# The live compass already points at the hovered exit, even on Tab.
		if route.side != "Z":
			if hint and route.to != hovered and PhaseCursor.BEARINGS.has(route.side) and _show_bearing(route.to):
				var scale_by := frame_rect.size.x / SceneUiContract.STAGE_RECT.size.x
				PhaseCursor.draw_marker(layer, point(route.pin), PhaseCursor.route_bearing(route),
						host.arena_exit(route.to), scale_by)
			continue
		if cursor_hints:
			if hint: focus.hint_shape(route.to, exits[route.to])
			continue
		if focus.covers(route.to): continue
		var active: bool = look_at == route.to
		if not active and not hint: continue
		var poly: PackedVector2Array = exits[route.to]
		var col := Focus.LIGHT if host.model.blocked(route.to)=="" else Color("e6c6b6")
		Focus.passage(self,poly,col,3.0 if active else 2.0)
		if not hint or (active and host.pointer.distance_to(point(route.pin)) < 30): continue
		var p := point(route.pin)
		for width in [7,3]:
			for arm in [Vector2(10,0), Vector2(0,10)]:
				draw_line(p-arm,p+arm,Color("382211") if width==7 else col,width,true)

func _find_hint_points() -> void:
	for id in focus.hint_bounds:
		if not hint_points.has(id):
			_place_hint(id, focus.hint_bounds[id])

func _paint_hint_points(layer: CanvasItem) -> void:
	for route in rm.routes:
		if route.side != "Z": hint_points.erase(route.to)
	var scale_by := frame_rect.size.x / SceneUiContract.STAGE_RECT.size.x
	for p in hint_points.values():
		Focus.draw_hint_point(layer, p, scale_by)

func _place_hint(id: String, bounds: Rect2) -> void:
	# A hollow ring or a sleeve behind a table may not be clickable in the
	# middle. Never mark a point that actually belongs to another action.
	var visible_bounds := frame_rect.intersection(bounds)
	if not visible_bounds.has_area(): return
	var center := visible_bounds.get_center()
	if target_at(center) == id:
		hint_points[id] = center
		return
	for radius in [.19, .32, .44]:
		for offset in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT,
				Vector2(-1,-1), Vector2(1,-1), Vector2(-1,1), Vector2(1,1)]:
			var p: Vector2 = center + offset * visible_bounds.size * radius
			if target_at(p) == id:
				hint_points[id] = p
				return
