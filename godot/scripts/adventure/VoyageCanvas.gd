extends "res://scripts/chapter/ChapterCanvas.gd"
## The painting, live AdventureItems and ChapterFocus share local coordinates.
## The controller projects this entire group once, just as it does on Violet.
const Piece := preload("res://scripts/adventure/PrologueVoyageItem.gd")
var _items: Array[AdventureItem] = []
var _people := {}
var _owners := {}
var _markers := Node2D.new()
var _sky := preload("res://scripts/adventure/PrologueSky.gd").new()
const Crane := preload("res://scripts/adventure/VoyageCrane.gd")
var delivery: Crane

func bind(controller) -> void:
	_bind_canvas(controller)
	_sky.show_behind_parent = true
	add_child(_sky)
	focus.cursor_hints = true
	_markers.z_index = 20
	_markers.draw.connect(_draw_markers)
	add_child(_markers)

func configure(config: Dictionary, field: Adventure) -> void:
	frame_rect = SceneUiContract.VIEW_RECT
	rect = frame_rect
	position = frame_rect.position
	size = frame_rect.size
	base = config.background
	delivery = null
	_sky.look_from(config.id)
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
			"landing":def.effects.get("pin",center)})
		exits[id] = PackedVector2Array([bounds.position, Vector2(bounds.end.x,bounds.position.y),
			bounds.end, Vector2(bounds.position.x,bounds.end.y)])
	refresh()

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
	if delivery:
		delivery.paint(self, base, rect.size)
		paint_edges(frame_rect, edges)
	elif base != null: paint_plate(base)
	_markers.queue_redraw()

func _show_bearing(to: String) -> bool:
	return hint_points.has(to) and _owners.get(look_at,look_at) != to

func _draw_markers() -> void:
	hint_points.clear()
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
