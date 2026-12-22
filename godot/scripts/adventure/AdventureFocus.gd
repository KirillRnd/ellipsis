extends RefCounted
## The same three treatments apply to every Adventure scene. Draw a loose
## sprite over its outline, keep a painted detail in its original layer, and
## trace a passage along its actual interaction polygon.
const Outline := preload("res://scripts/adventure/AdventureSpriteOutline.gd")
const Glow := preload("res://scripts/ui/AlphaMaskGlow.gd")
const LIGHT := Color("fff0a6", 0.95)


static func draw_hint_point(layer: CanvasItem, p: Vector2, scale_by: float) -> void:
	layer.draw_arc(p, 10*scale_by, 0, TAU, 32, Color("392515df"), 4*scale_by, true)
	layer.draw_arc(p, 10*scale_by, 0, TAU, 32, Color("fff0bd"), 1.8*scale_by, true)
	layer.draw_circle(p, 3*scale_by, Color("fff0bd"), true, -1, true)


static func alpha_map(texture: Texture2D) -> BitMap:
	var bits := BitMap.new()
	bits.create_from_image_alpha(texture.get_image(), .08)
	return bits


static func contains(bits: BitMap, dest: Rect2, point: Vector2) -> bool:
	if not dest.has_point(point): return false
	var uv := (point - dest.position) / dest.size
	return bits.get_bitv(Vector2i(uv * Vector2(bits.get_size())))


static func contours(shapes: Array) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for coords in shapes:
		var path := PackedVector2Array()
		for i in range(0, coords.size(), 2):
			path.append(Vector2(coords[i],coords[i+1]))
		result.append(path)
	return result


static func sprite(outline: Node2D, image: Texture2D, dest: Rect2) -> void:
	outline.configure(image, dest, LIGHT, 3.5)


static func painted(edge: TextureRect, image: Texture2D, radius := 3.0) -> void:
	edge.configure(image, LIGHT, radius, .08)


static func passage(canvas: CanvasItem, points: PackedVector2Array, tint := LIGHT, width := 3.0) -> void:
	if points.size() < 3: return
	var closed := points.duplicate()
	closed.append(points[0])
	canvas.draw_polyline(closed, tint, width, true)


## Rasterize the actual contour, including concavities. Scan each row at
## pixel centres, counting shared vertices only once. The same operation can
## cut away objects in front of an actor before the edge shader is applied.
static func fill_shape(image: Image, points: PackedVector2Array, color := Color.WHITE) -> void:
	if points.size() < 3: return
	for y in image.get_height():
		var scan := y + .5
		var xs := PackedFloat32Array()
		var a := points[-1]
		for b in points:
			if (a.y > scan) != (b.y > scan):
				xs.append(a.x + (scan - a.y) * (b.x - a.x) / (b.y - a.y))
			a = b
		xs.sort()
		for i in range(1, xs.size(), 2):
			var left := maxi(0, ceili(xs[i - 1] - .5))
			var right := mini(image.get_width(), ceili(xs[i] - .5))
			if right > left:
				image.fill_rect(Rect2i(left, y, right - left, 1), color)


static func mask(points: PackedVector2Array, rect: Rect2) -> ImageTexture:
	var size := Vector2i(rect.size.ceil())
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var scale := Vector2(size) / rect.size
	var transform := Transform2D(0.0, scale, 0.0, -rect.position * scale)
	fill_shape(image, transform * points)
	return ImageTexture.create_from_image(image)
