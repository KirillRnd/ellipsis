extends "res://scripts/chapter/ChapterCanvas.gd"
## The painting, live AdventureItems and ChapterFocus share local coordinates.
## The controller projects this entire group once, just as it does on Violet.
const Piece := preload("res://scripts/adventure/PrologueVoyageItem.gd")
var _items: Array[AdventureItem] = []
var _people := {}
var _owners := {}
var _markers := Node2D.new()
var _sky := preload("res://scripts/adventure/PrologueSky.gd").new()
var _jib := Transform2D.IDENTITY
var _hook_offset := Vector2.ZERO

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
	_jib = Transform2D.IDENTITY
	_hook_offset = Vector2.ZERO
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
	if _jib != Transform2D.IDENTITY: _paint_crane()
	elif base != null: paint_plate(base)
	_markers.queue_redraw()

# B2's jib and tackle are silhouettes against transparent sky. Keep the rope
# vertical while the jib sweeps around the bearing. The sling shares its tip.
func swing_crane(turn: float) -> Vector2:
	var pivot := Vector2(1396, 108)
	var reach := cos(turn * PI)
	_jib = Transform2D(Vector2(reach, .07 * sin(turn * PI)), Vector2.DOWN, Vector2.ZERO)
	_jib.origin = pivot - _jib.basis_xform(pivot)
	var anchor := Vector2(1209, 76)
	_hook_offset = _jib * anchor - anchor
	_hook_offset.y += 99.0 * smoothstep(.72, 1.0, turn)
	queue_redraw()
	return _hook_offset * (rect.size / base.get_size())

func _paint_crane() -> void:
	# Source rectangles are in the original 1672 x 941 painting.
	var local := Transform2D.IDENTITY.scaled(rect.size / base.get_size())
	if absf(_jib.x.x) > .01:
		draw_set_transform_matrix(local * _jib)
		# Follow the stepped outline of the bearing. The stay above it
		# belongs to the jib, down to its attachment on the top pulley.
		for beam in [Rect2(1164,0,201,76), Rect2(1227,76,138,135),
				Rect2(1365,76,48,22), Rect2(1365,98,25,34)]:
			draw_texture_rect_region(base, beam, beam)
	draw_set_transform_matrix(local)
	for fixed in [Rect2(0,0,1164,211), Rect2(1413,0,259,98), Rect2(1390,98,282,34),
			Rect2(1365,132,307,79), Rect2(0,211,1672,730)]:
		draw_texture_rect_region(base, fixed, fixed)
	var rope := Rect2(1189,76,38,32)
	var hook := Rect2(1189,108,38,71)
	var line := rope
	line.position += _jib * Vector2(1209,76) - Vector2(1209,76)
	line.size.y = hook.position.y + _hook_offset.y - line.position.y
	hook.position += _hook_offset
	draw_texture_rect_region(base, line, rope)
	draw_texture_rect_region(base, hook, Rect2(1189,108,38,71))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	paint_edges(frame_rect, edges)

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
