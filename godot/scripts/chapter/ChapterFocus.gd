extends Node2D
## A pickup replaces its ordinary draw with the same sprite over the prologue
## outline. For props interleaved with hands, ropes or lights, draw only the
## edge of the mask, as on the prologue worktable, so occlusions stay intact.

const Focus := preload("res://scripts/adventure/AdventureFocus.gd")
const Glow := Focus.Glow
const LAYER_POINTS := {
	"ferry-winch":"ferry.03", "lev-balance":"lev.02", "lev-chest":"lev.04",
	"song-hawser":"song.02", "camp-letter":"camp.02", "line-map":"line.04",
	"court-box":"zoom-05", "court-scroll":"zoom-05", "river-basket":"river.05",
	"war-bronze":"war.02", "war-relief":"war.03"
}
var _nodes := {}
var _regions := {}
var _lit := {}
var _shapes := {}
var _alpha := {}
var _sprites := []
var hint_bounds := {}
var cursor_hints := false

class Pickup extends Node2D:
	var outline := Focus.Outline.new()
	var texture: Texture2D
	var rect := Rect2()

	func _init() -> void:
		add_child(outline)

	func set_image(image: Texture2D, extent: Vector2) -> void:
		if image == texture and extent == rect.size: return
		texture = image
		rect = Rect2(-extent * .5, extent)
		Focus.sprite(outline, image, rect)
		queue_redraw()

	func _draw() -> void:
		draw_texture_rect(texture, rect, false)


func reset() -> void:
	for node in _nodes.values():
		node.hide()
		node.queue_free()
	_nodes.clear()
	_regions.clear()
	_shapes.clear()
	_alpha.clear()
	_sprites.clear()
	hint_bounds.clear()
	_lit.clear()


func begin_pass() -> void:
	# Any layer missing from this pass (e.g. taken while pointing at it)
	# must lose its glow even when the pointer has not moved.
	for node in _nodes.values():
		node.hide()
	_lit.clear()
	_sprites.clear()
	hint_bounds.clear()


func _register(id: String, image: Texture2D, dest: Rect2, angle: float, person := "") -> void:
	_sprites.append({"id":id, "image":image, "dest":dest, "angle":angle, "person":person})
	if cursor_hints and get_parent().hint:
		hint_bounds[id] = dest


## A live AdventureItem owns its own outline. Register only its visible
## geometry, in the painting's coordinates, alongside ordinary layer masks.
func track_item(item: AdventureItem, shape: PackedVector2Array) -> void:
	var def := item.definition
	var id := str(def.item_id)
	var person := def.label if def.kind == &"npc" else ""
	var image := def.state_textures.get(item.state, def.texture) as Texture2D
	if shape.is_empty() and image != null:
		var bounds := item.painted_rect(image)
		var extent := bounds.size * item.scale.abs()
		var center := item.transform * bounds.get_center()
		_register(id, image, Rect2(center - extent * .5, extent), item.rotation, person)
		return
	if shape.is_empty(): shape = def.interaction_quad
	if shape.is_empty():
		var end := item.current_rect().size
		shape = PackedVector2Array([Vector2.ZERO, Vector2(end.x,0), end, Vector2(0,end.y)])
	shape = item.transform * shape
	_sprites.append({"id":id, "path":shape, "person":person})
	if cursor_hints and get_parent().hint: hint_shape(id,shape)


func hint_shape(id: String, points: PackedVector2Array) -> void:
	if points.is_empty() or hint_bounds.has(id): return
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points: bounds = bounds.expand(point)
	hint_bounds[id] = bounds


func subject_at(p: Vector2) -> Dictionary:
	# Front to back, independent of hover and Tab. Never use a glow node
	# as the hit area, since it is absent until the pointer gets there.
	for i in range(_sprites.size()-1, -1, -1):
		var subject: Dictionary = _sprites[i]
		if subject.has("path"):
			if Geometry2D.is_point_in_polygon(p,subject.path): return subject
			continue
		var dest: Rect2 = subject.dest
		var local := p
		if subject.angle != 0.0:
			local = dest.get_center() + (p - dest.get_center()).rotated(-subject.angle)
		if not dest.has_point(local): continue
		var texture: Texture2D = subject.image
		if not _alpha.has(texture): _alpha[texture] = Focus.alpha_map(texture)
		if Focus.contains(_alpha[texture], dest, local): return subject
	return {}


func covers(id: String) -> bool:
	return _lit.has(id)


func _mark(id: String, key: String) -> void:
	if not _lit.has(id): _lit[id] = []
	_lit[id].append(key)


func _wanted(id: String, person := "") -> bool:
	var c = get_parent()
	if cursor_hints:
		return c.look_at == id and c.contact == person and not c.host._paused_field and c.is_person(id)
	# A person and a prop can share a story point but have different actions.
	# Only Tab reveals both. A pointer selects one physical subject.
	return (c.hint or (c.look_at == id and c.contact == person)) and not c.host._paused_field


func icon(id: String, image: Texture2D, center: Vector2, extent: Vector2, angle := 0.0) -> void:
	var c = get_parent()
	var dims := image.get_size() * minf(extent.x / image.get_width(), extent.y / image.get_height())
	_register(id, image, Rect2(center - dims*.5, dims), angle)
	if not _wanted(id):
		c.icon(image, center, extent, angle)
		return
	if not _nodes.has(id):
		var item := Pickup.new()
		add_child(item)
		_nodes[id] = item
	var piece: Pickup = _nodes[id]
	piece.position = center - c.position
	piece.rotation = angle
	piece.set_image(image, dims)
	piece.show()
	_mark(id,id)


## Additional painted sprites can register their exact destination right
## after drawing. No resampling through inventory icons or hit rectangles.
func offer(id: String, image: Texture2D, dest: Rect2, angle := 0.0, slot := "", person := "") -> void:
	_register(id, image, dest, angle, person)
	if _wanted(id, person): _edge(id, image, dest, angle, slot)


func _edge(id: String, image: Texture2D, dest: Rect2, angle: float, slot: String) -> void:
	var key := slot if slot != "" else id
	if not _nodes.has(key):
		var glow := Glow.new()
		add_child(glow)
		glow.set_mask_padding(4)
		_nodes[key] = glow
	var edge: Glow = _nodes[key]
	if edge.texture != image: Focus.painted(edge, image)
	edge.size = dest.size + Vector2(8, 8)
	edge.pivot_offset = edge.size * .5
	edge.position = dest.get_center() - get_parent().position - edge.pivot_offset
	edge.rotation = angle
	edge.set_glow_active(true)
	_mark(id,key)


func surface(id: String, points: PackedVector2Array, slot := "") -> void:
	# Submitted by the part's draw function on every frame, even when idle.
	_sprites.append({"id":id, "path":points, "person":""})
	polygon(id,points,slot)


func polygon(id: String, points: PackedVector2Array, slot := "") -> void:
	if cursor_hints and get_parent().hint:
		hint_shape(id, points)
	if not _wanted(id) or points.size() < 3: return
	var key := slot if slot != "" else id
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points: bounds = bounds.expand(point)
	if not bounds.has_area(): return
	# Moving a part reuses its mask. Deforming it replaces just this slot.
	var local := Transform2D(0.0, -bounds.position) * points
	if not _shapes.has(key) or _shapes[key].points != local:
		_shapes[key] = {"points":local, "mask":Focus.mask(local, Rect2(Vector2.ZERO, bounds.size))}
	_edge(id, _shapes[key].mask, bounds, 0.0, key)


func actor(id: String, key: String, dest: Rect2, image: Texture2D = null,
		person := "", foreground: Array = []) -> void:
	var slot := "actor/" + key
	if not _regions.has(slot):
		var c = get_parent()
		var pixels: Image
		if image == null:
			var data: Dictionary = c.art.actors[key]
			pixels = c.texture(data.path).get_image().get_region(Rect2i(c.box(data.rect)))
		else:
			pixels = image.get_image()
		if pixels.is_compressed(): pixels.decompress()
		if dest.size.x < 0: pixels.flip_x()
		if not foreground.is_empty():
			# The body ends at the *visible* edge of the counter or the
			# window. Use the same polygons as the painted foreground.
			var scale := Vector2(pixels.get_size()) / dest.size.abs()
			var project := Transform2D(0, scale, 0, -dest.position * scale)
			for cut in foreground:
				Focus.fill_shape(pixels, project * cut, Color.TRANSPARENT)
		# Cutting the foreground only edits the base image. Otherwise a
		# minified outline can still trace the actor's legs over the table.
		if pixels.has_mipmaps() and (not foreground.is_empty() or dest.size.x < 0):
			pixels.generate_mipmaps()
		_regions[slot] = ImageTexture.create_from_image(pixels)
	offer(id, _regions[slot], Rect2(dest.position, dest.size.abs()), 0.0, slot, person)


func layer(key: String, image: Texture2D, dest: Rect2, crop := Rect2()) -> void:
	if not LAYER_POINTS.has(key): return # The crate is scenery.
	var id: String = LAYER_POINTS[key]
	if key == "river-basket" and get_parent().host.model.taken("Пучок льна"): return
	var mask := _region(key, image, crop) if crop.has_area() else image
	offer(id, mask, dest, 0, key)


func fixture(id: String, key: String, center: Vector2, extent: Vector2, slot := "") -> void:
	var c = get_parent()
	var actor: Dictionary = c.art.actors[key]
	var source: Rect2 = c.box(actor.rect)
	var mask := _region(key, c.texture(actor.path), source)
	var dims := source.size * minf(extent.x / source.size.x, extent.y / source.size.y)
	offer(id, mask, Rect2(center - Vector2(dims.x * .5, dims.y - extent.y * .5), dims), 0.0, slot)


func _region(key: String, image: Texture2D, source: Rect2) -> Texture2D:
	# The prologue paper shader expects UV 0..1 for the mask, not the
	# coordinates of an entire actor sheet. Cache this cut across hovers.
	if not _regions.has(key):
		_regions[key] = ImageTexture.create_from_image(image.get_image().get_region(Rect2i(source)))
	return _regions[key]
