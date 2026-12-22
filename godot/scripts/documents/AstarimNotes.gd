extends RefCounted
## All coordinates belong to the unmodified 1443 × 826 sheet. Detail views
## enlarge the same marks from their source, without magnifying tiny mipmaps.
const PAPER := preload("res://assets/prologue/items/astarim_map_sheet_alpha.png")
const STUDIES := preload("res://assets/prologue/items/astarim_studies.png")
const STONE := preload("res://assets/arena/mechanisms/stone.png")
const PORT_MARGIN := Rect2(36, 76, 320, 180)
const CITY_MARGIN := Rect2(1061, 579, 382, 247)
const CITY := Rect2(1141, 597, 240, 176)
const ARCH := Rect2(80, 85, 92, 70)
const QUAY := Rect2(188, 98, 97, 63)
const TOWERS := [Rect2(64, 170, 53, 73), Rect2(124, 166, 56, 77), Rect2(189, 166, 55, 77)]
const STUDY := {
	CITY: Rect2(420, 174, 418, 307),
	ARCH: Rect2(5, 164, 413, 313),
	QUAY: Rect2(846, 226, 401, 255),
	TOWERS[0]: Rect2(32, 686, 344, 474),
	TOWERS[1]: Rect2(436, 662, 372, 500),
	TOWERS[2]: Rect2(860, 654, 363, 508),
}
const PENCIL := Color("983f28da")
static var _sheets := {}
static var _stone: Texture2D
static var _city: Texture2D

# The original inscription from the oath. The two impressions share the
# same outline and dot, at different scales on the rock and the drawing.
const SIGN := """<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="-9 -9 18 18">
<path d="M-7 -3 L0 7 L7 -3 L0 -7 Z" fill="none" stroke="#442315" stroke-opacity=".75" stroke-width="1.3"/>
<circle cy="-1" r="1.6" fill="#442315" fill-opacity=".8"/></svg>"""
const TOWER_SIGN := Vector2i(142, 98)

static func _imprint(surface: Image, center: Vector2i, scale: float) -> void:
	var mark := Image.new()
	mark.load_svg_from_string(SIGN, scale)
	surface.blend_rect(mark, Rect2i(Vector2i.ZERO, mark.get_size()), center - mark.get_size() / 2)


static func stone() -> Texture2D:
	if _stone == null:
		var rock := STONE.get_image()
		if rock.is_compressed(): rock.decompress()
		rock.convert(Image.FORMAT_RGBA8)
		_imprint(rock, Vector2i(198, 177), 14)
		rock.generate_mipmaps()
		_stone = ImageTexture.create_from_image(rock)
	return _stone


static func city() -> Texture2D:
	if _city == null:
		var atlas := STUDIES.get_image()
		if atlas.is_compressed(): atlas.decompress()
		var ink := atlas.get_region(Rect2i(STUDY[CITY]))
		ink.convert(Image.FORMAT_RGBA8)
		# Omit the four draft openings from the ink layer of this facade only.
		for p in [Vector2i(99,146),Vector2i(129,119),Vector2i(157,95),Vector2i(187,69)]:
			ink.fill_rect(Rect2i(p - Vector2i(12,16), Vector2i(24,32)), Color.TRANSPARENT)
		_imprint(ink, TOWER_SIGN, 4)
		ink.generate_mipmaps()
		_city = ImageTexture.create_from_image(ink)
	return _city


## The ink is baked once for a handheld or foreshortened sheet. The player's
## pencil is a separate pass and always follows the current save.
static func sheet(unfinished := false) -> Texture2D:
	if _sheets.has(unfinished): return _sheets[unfinished]
	var page := PAPER.get_image()
	var ink := STUDIES.get_image()
	if page.is_compressed(): page.decompress()
	if ink.is_compressed(): ink.decompress()
	page.convert(Image.FORMAT_RGBA8)
	ink.convert(Image.FORMAT_RGBA8)
	for rect: Rect2 in STUDY:
		var note := city().get_image() if rect == CITY else ink.get_region(Rect2i(STUDY[rect]))
		note.resize(int(rect.size.x), int(rect.size.y), Image.INTERPOLATE_LANCZOS)
		var part := Rect2i(Vector2i.ZERO, note.get_size())
		if rect == CITY and unfinished:
			# The tower is half drawn while Astarim is working at his desk.
			part.position.y = 68
			part.size.y -= 68
		page.blend_rect(note, part, Vector2i(rect.position) + part.position)
	page.generate_mipmaps()
	_sheets[unfinished] = ImageTexture.create_from_image(page)
	return _sheets[unfinished]


static func project(rect: Rect2, crop: Rect2, field: Rect2) -> Rect2:
	var scale := field.size / crop.size
	return Rect2(field.position + (rect.position - crop.position) * scale, rect.size * scale)


static func detail(layer: CanvasItem, crop: Rect2, field: Rect2) -> void:
	layer.draw_texture_rect_region(PAPER, field, crop)
	for rect: Rect2 in STUDY:
		if crop.encloses(rect):
			if rect == CITY:
				layer.draw_texture_rect(city(), project(rect, crop, field), false)
			else:
				layer.draw_texture_rect_region(STUDIES, project(rect, crop, field), STUDY[rect])


## Subdivide in depth so the image follows the perspective of both tables.
static func on_desk(layer: CanvasItem, paper: PackedVector2Array, image: Texture2D, tint: Color) -> void:
	layer.draw_colored_polygon(Transform2D(0.0,Vector2(1,3))*paper, Color("22131866"))
	layer.draw_colored_polygon(Transform2D(0.0,Vector2(0,1))*paper, Color("895238"))
	for i in 12:
		var a := i/12.0
		var b := (i+1)/12.0
		var strip := PackedVector2Array([paper[0].lerp(paper[3],a),paper[1].lerp(paper[2],a),
			paper[1].lerp(paper[2],b),paper[0].lerp(paper[3],b)])
		var uv := PackedVector2Array([Vector2(0,a),Vector2(1,a),Vector2(1,b),Vector2(0,b)])
		layer.draw_colored_polygon(strip, tint, uv, image)


## An unclosed, uneven pencil stroke. The first mark points to the other
## harbour; recognising the signal tower later does not require that visit.
static func marks(layer: CanvasItem, crop: Rect2, field: Rect2, harbour: bool, beacon: bool) -> void:
	if harbour:
		_ring(layer, project(QUAY.grow(5), crop, field), -.12)
	if beacon:
		_ring(layer, project(TOWERS[1].grow(4), crop, field), .08)


static func _ring(layer: CanvasItem, rect: Rect2, rotation: float) -> void:
	var path := PackedVector2Array()
	for i in 83:
		var t := i * TAU / 72.0 - 1.15
		var r := .52 + .017 * sin(t*3) + .008 * cos(t*5) - .0003 * i
		path.append(rect.get_center() + (Vector2.from_angle(t) * rect.size * r).rotated(rotation))
	layer.draw_polyline(path, PENCIL, clampf(rect.size.x * .015, 1.6, 3.2), true)
