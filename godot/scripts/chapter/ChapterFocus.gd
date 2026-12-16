extends Node2D
## A pickup replaces its ordinary draw with the same sprite over the prologue
## outline. For props interleaved with hands, ropes or lights, draw only the
## edge of the mask, as on the prologue worktable, so occlusions stay intact.

const Outline := preload("res://scripts/adventure/AdventureSpriteOutline.gd")
const Glow := preload("res://scripts/ui/AlphaMaskGlow.gd")
const LAYER_POINTS := {
	"ferry-winch":"ferry.03", "lev-balance":"lev.02", "lev-chest":"lev.04",
	"song-hawser":"song.02", "camp-letter":"camp.02", "line-map":"line.04",
	"court-box":"zoom-05", "court-scroll":"zoom-05", "river-basket":"river.05",
	"war-bronze":"war.02", "war-relief":"war.03"
}
const LIGHT := Color("fff0a6", 0.95)

var _nodes := {}
var _regions := {}
var _lit := {}

class Pickup extends Node2D:
	var outline := Outline.new()
	var texture: Texture2D
	var rect := Rect2()

	func _init() -> void:
		add_child(outline)

	func set_image(image: Texture2D, extent: Vector2) -> void:
		if image == texture and extent == rect.size: return
		texture = image
		rect = Rect2(-extent * .5, extent)
		outline.configure(image, rect, LIGHT, 3.5)
		queue_redraw()

	func _draw() -> void:
		draw_texture_rect(texture, rect, false)


func reset() -> void:
	for node in _nodes.values():
		node.hide()
		node.queue_free()
	_nodes.clear()
	_regions.clear()
	_lit.clear()


func begin_pass() -> void:
	# Any layer missing from this pass (e.g. taken while pointing at it)
	# must lose its glow even when the pointer has not moved.
	for node in _nodes.values():
		node.hide()
	_lit.clear()


func covers(id: String) -> bool:
	return _lit.has(id)


func _wanted(id: String) -> bool:
	var c = get_parent()
	return (c.hint or c.look_at == id) and not c.visible_speech() and c.trip < 0 and c.host.overlay == ""


func icon(id: String, image: Texture2D, center: Vector2, extent: Vector2, angle := 0.0) -> void:
	var c = get_parent()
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
	piece.set_image(image, image.get_size() * minf(extent.x / image.get_width(), extent.y / image.get_height()))
	piece.show()
	_lit[id] = true


## Additional painted sprites can register their exact destination right
## after drawing. No resampling through inventory icons or hit rectangles.
func offer(id: String, image: Texture2D, dest: Rect2, angle := 0.0, slot := "") -> void:
	if not _wanted(id): return
	var key := slot if slot != "" else id
	if not _nodes.has(key):
		var glow := Glow.new()
		add_child(glow)
		glow.set_mask_padding(4)
		_nodes[key] = glow
	var edge: Glow = _nodes[key]
	if edge.texture != image: edge.configure(image, LIGHT, 3.0, .08)
	edge.size = dest.size + Vector2(8, 8)
	edge.pivot_offset = edge.size * .5
	edge.position = dest.get_center() - get_parent().position - edge.pivot_offset
	edge.rotation = angle
	edge.set_glow_active(true)
	_lit[id] = true


func layer(key: String, image: Texture2D, dest: Rect2, crop := Rect2()) -> void:
	if not LAYER_POINTS.has(key): return # The crate is scenery.
	var id: String = LAYER_POINTS[key]
	if not _wanted(id): return
	if key == "river-basket" and get_parent().host.model.taken("Пучок льна"): return
	var mask := _region(key, image, crop) if crop.has_area() else image
	offer(id, mask, dest, 0, key)


func fixture(id: String, key: String, center: Vector2, extent: Vector2) -> void:
	if not _wanted(id): return
	var c = get_parent()
	var actor: Dictionary = c.art.actors[key]
	var source: Rect2 = c.box(actor.rect)
	var mask := _region(key, c.texture(actor.path), source)
	var dims := source.size * minf(extent.x / source.size.x, extent.y / source.size.y)
	offer(id, mask, Rect2(center - Vector2(dims.x * .5, dims.y - extent.y * .5), dims))


func _region(key: String, image: Texture2D, source: Rect2) -> Texture2D:
	# The prologue paper shader expects UV 0..1 for the mask, not the
	# coordinates of an entire actor sheet. Cache this cut across hovers.
	if not _regions.has(key):
		_regions[key] = ImageTexture.create_from_image(image.get_image().get_region(Rect2i(source)))
	return _regions[key]
