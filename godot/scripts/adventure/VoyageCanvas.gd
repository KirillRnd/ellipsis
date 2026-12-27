extends "res://scripts/chapter/ChapterCanvas.gd"
## The painting, live AdventureItems and ChapterFocus share local coordinates.
## The controller projects this entire group once, just as it does on Violet.
const Piece := preload("res://scripts/adventure/PrologueVoyageItem.gd")
const TrialPlaces := preload("res://scripts/adventure/PrologueVoyagePlaces.gd")
const RangeArt := preload("res://scripts/adventure/VoyageRange.gd")
var _range_layer := Node2D.new()
var _rise := 1.0
var _camp_pose := RangeArt.Pose.DOWN
var _removed := false
var _lever := 0.0
var _items: Array[AdventureItem] = []
var _people := {}
var _owners := {}
var _markers := Node2D.new()
var _sky := preload("res://scripts/adventure/PrologueSky.gd").new()
const Crane := preload("res://scripts/adventure/VoyageCrane.gd")
var delivery: Crane
var _hoist := Crane.new()


func bind(controller) -> void:
	_bind_canvas(controller)
	_sky.show_behind_parent = true
	add_child(_sky)
	add_child(_range_layer)
	_range_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_range_layer.draw.connect(_draw_range)
	focus.cursor_hints = true
	_markers.z_index = 20
	_markers.draw.connect(_draw_markers)
	add_child(_markers)

func configure(config: Dictionary, field: Adventure) -> void:
	frame_rect = SceneUiContract.VIEW_RECT
	_rise = 1.0
	_lever = 0.0
	rect = frame_rect
	position = frame_rect.position
	size = frame_rect.size
	base = config.background
	delivery = null
	var d: Dictionary = host.voyage.done
	_range_layer.visible = config.id=="voyage_camp"
	if _range_layer.visible:
		_hoist.idle(1.0 if d.has("hung") and not d.has("cargo") else 0.0)
		_removed = d.has("third")
		_camp_pose = RangeArt.Pose.DOWN
		if not d.has("a2") and TrialPlaces.trial_ready(d):
			_camp_pose = RangeArt.Pose.LIVE if d.has("a1") else RangeArt.Pose.READY
			if not d.has("briefed") or d.has("delivery_pending"): _rise = 0.0
		_range_layer.queue_redraw()
	_sky.look_from(config.id,d.has("sail") and not d.has("a3"))
	rm = {"id":config.id, "name":config.title, "routes":[], "items":config.items}
	look_at = ""
	contact = ""
	hint = false
	hint_points.clear()
	focus.reset()
	exits.clear()
	_owners.clear()
	_people.clear()
	_items = field.adventure_items()
	_items.sort_custom(func(a: AdventureItem, b: AdventureItem) -> bool:
		return a.z_index < b.z_index if a.z_index != b.z_index else a.get_index() < b.get_index())
	for item in _items:
		var def := item.definition
		var id := str(def.item_id)
		if def.kind == &"npc": _people[id] = def.label
		if def.effects.has("hint_owner"): _owners[id] = def.effects.hint_owner
		if not def.effects.has("bearing") or not item.interaction_enabled: continue
		var bounds := item.current_rect()
		var center := bounds.get_center()
		rm.routes.append({"to":id, "side":"T", "angle":def.effects.bearing, "pin":[center.x,center.y],
			"landing":def.effects.get("pin",center), "arena":id == "range"})
		exits[id] = PackedVector2Array([bounds.position, Vector2(bounds.end.x,bounds.position.y),
			bounds.end, Vector2(bounds.position.x,bounds.end.y)])
	refresh()

func catch_net(progress: float) -> void:
	_hoist.idle(smoothstep(0.0,.87,progress))
	var bundle: AdventureItem = host.adventure.item_by_id(&"netted")
	if is_instance_valid(bundle):
		var taut := smoothstep(.83,1,progress)
		bundle.position.y = Crane.BUNDLE.position.y - 7*taut
	queue_redraw()

func refresh() -> void:
	_track_items()
	_markers.queue_redraw()
	queue_redraw()

func _track_items() -> void:
	focus.begin_pass()
	for item in _items:
		if not is_instance_valid(item) or not item.visible or not item.interaction_enabled: continue
		focus.track_item(item, (item as Piece).painted_shape())

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or rm.is_empty(): return
	# Use the transition clock so the hook, load and audio all pause with the menu.
	if delivery and host.overlay != "menu":
		host.voyage.effects.advance_load(delivery, Crane.DURATION - host.voyage._fading)
		queue_redraw()
	_track_items()
	for item in _items:
		if is_instance_valid(item) and item.definition.kind == &"npc":
			item.set_hovered(not host._paused_field and item.visible and item.definition.item_id == look_at)
	if hint or not hint_points.is_empty(): _markers.queue_redraw()

func target_at(p: Vector2) -> String:
	if not frame_rect.has_point(p): return ""
	return focus.subject_at(p).get("id","")

func contact_name(_p: Vector2, id: String) -> String:
	return _people.get(id,"")

func is_person(id: String) -> bool:
	return _people.has(id)

func _draw() -> void:
	if rm.id=="voyage_camp":
		(delivery if delivery else _hoist).paint(self, base, rect.size)
		paint_edges(frame_rect, edges)
	elif base != null: paint_plate(base)
	_markers.queue_redraw()

func _show_bearing(to: String) -> bool:
	return hint_points.has(to) and _owners.get(look_at,look_at) != to

func pry(t: float) -> void:
	_lever = clampf(t,0,1)
	_range_layer.queue_redraw()

func raise_targets(t: float) -> void:
	_rise = clampf(t,0,1)
	_range_layer.queue_redraw()
	_markers.queue_redraw()

func _draw_range() -> void:
	if _rise >= 1 or _camp_pose == RangeArt.Pose.DOWN:
		RangeArt.paint(_range_layer,false,_camp_pose,_camp_pose,_removed)
		if _lever > 0:
			var turn := smoothstep(.3,.88,_lever)
			var pos := Vector2(617,278).lerp(Vector2(633,265),smoothstep(0,.27,_lever))
			_range_layer.draw_set_transform(pos,.32+turn*.28)
			_range_layer.draw_texture_rect(preload("res://assets/items/steel_crossbar_interlude.png"),Rect2(-94,-13,102,120),false)
			_range_layer.draw_set_transform(Vector2.ZERO)
		return
	var delay := .25 if _camp_pose == RangeArt.Pose.LIVE else 0.0
	var left := smoothstep(delay,.50+delay,_rise)
	var right := smoothstep(.19+delay,.69+delay,_rise)
	RangeArt.paint(_range_layer,false,_camp_pose,_camp_pose,false,false,false,smoothstep(0,.25,_rise))
	for side in [false,true]:
		var up := right if side else left
		if up>0 and up<1:
			RangeArt.tip(_range_layer,false,side,1.0-up)
		else:
			RangeArt.target(_range_layer,false,side,_camp_pose if up>=1 else RangeArt.Pose.DOWN)

func _ring_glint() -> void:
	var circle := TrialPlaces.RING
	var sweep := clampf((_rise - .10) / .86, 0.0, 1.0)
	for j in 12:
		var f := sweep * 1.14 - j * .012
		if f < 0 or f > 1: continue
		var axis := Vector2.UP.rotated(TAU * f)
		var p := circle.get_center() + axis * circle.size * .5
		var tangent := (axis.orthogonal() * circle.size).angle()
		var strength := 1.0 - j / 12.0
		SeaSprites.glow(_markers, p, Vector2(102, 38) * strength,
			Color(1, .77, .39, .75 * strength), tangent)
		if j == 0: SeaSprites.glow(_markers, p, Vector2(65,13), Color("fff7da"), tangent)

func _draw_markers() -> void:
	hint_points.clear()
	if _rise > 0.0 and _rise < 1.0: _ring_glint()
	if not hint or host._paused_field: return
	_track_items()
	_find_hint_points()
	for id in _owners: hint_points.erase(id)
	for route in rm.routes:
		if hint_points.has(route.to):
			var p: Vector2 = route.landing if target_at(route.landing) == route.to else hint_points[route.to]
			route.pin = [p.x,p.y]
	_paint_routes(_markers)
	_paint_hint_points(_markers)
