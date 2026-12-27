extends Control
## Shared 1280 × 720 material plane. UI ornaments are drawn behind the controls.
const TEXTURES := {
	"coral": preload("res://assets/ui/materials/coral.png"),
	"tyre": preload("res://assets/ui/materials/tyre.png"),
	"lapis": preload("res://assets/ui/materials/lapis.png"),
	"chartres": preload("res://assets/ui/materials/chartres.png"),
}
const GARDEN := ["garden-g","garden-s","garden-o"]
static var _samples := {}

static func fabric(id: String) -> Texture2D:
	if id not in GARDEN: return TEXTURES.get(id, TEXTURES.coral)
	if not _samples.has(id):
		var cut := AtlasTexture.new()
		cut.atlas = load("res://assets/ui/materials/garden.png")
		var size := cut.atlas.get_size()
		cut.region = Rect2(0, GARDEN.find(id)*size.y/3+1, size.x, size.y/3-2)
		cut.filter_clip = true
		_samples[id] = cut
	return _samples[id]
const VIEW := SceneUiContract.VIEW_RECT
const GLASS := Rect2(-758, -300, 2260, 1271)
const LIGHT := Color("fff4d9")
const INK := Color("261608")
const DARK_EDGE := Color("170e21bd")
const PALE_EDGE := Color("ffefd295")
const FRAME_GROUP := &"hud_material_frame"
const Type := preload("res://scripts/ui/UiTypography.gd")

var window := SceneUiContract.GAMEPLAY_RECT
var margins_only := false


static func current(node: Node) -> String:
	# The developer room and old standalone arenas still use the dark dock.
	if node.get_tree().get_first_node_in_group(FRAME_GROUP) == null:
		return ""
	var settings := node.get_node_or_null("/root/Settings")
	if settings != null and settings.has_method("get_ui_material"):
		return settings.get_ui_material()
	return "coral"


static func watch(owner_node: Node, refresh: Callable) -> void:
	var settings := owner_node.get_node_or_null("/root/Settings")
	if settings != null and settings.has_signal("ui_material_changed") and not settings.is_connected("ui_material_changed", refresh):
		settings.connect("ui_material_changed", refresh)


func _ready() -> void:
	add_to_group(FRAME_GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	watch(self, queue_redraw)


func _draw() -> void:
	paint(self, current(self), window, margins_only)


static func ink(id: String) -> Color:
	return INK if id == "coral" else LIGHT


static func rim(id: String) -> Color:
	return Color("5e391dcc") if id == "coral" else Color("e6c287ba")


static func caption(label: Label, id: String) -> void:
	label.add_theme_font_override("font", Type.face())
	label.add_theme_color_override("font_color", ink(id))
	label.add_theme_color_override("font_outline_color", PALE_EDGE if id == "coral" else DARK_EDGE)
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_shadow_color", Color("ffffff44") if id == "coral" else Color("100710cc"))
	label.add_theme_constant_override("shadow_offset_y", 1)


static func paint(canvas: CanvasItem, id: String, window: Rect2, margins_only := false) -> void:
	var tex := fabric(id)
	var plane := GLASS if id == "chartres" else VIEW
	# Keep UVs continuous across the four strips, leaving the underlying arena intact.
	var regions := [VIEW]
	if margins_only:
		regions = [
			Rect2(0, 0, VIEW.size.x, window.position.y),
			Rect2(0, window.end.y, VIEW.size.x, VIEW.end.y - window.end.y),
			Rect2(0, window.position.y, window.position.x, window.size.y),
			Rect2(window.end.x, window.position.y, VIEW.end.x - window.end.x, window.size.y),
		]
	var scale_uv := tex.get_size() / plane.size
	for rect: Rect2 in regions:
		if rect.has_area():
			var uv := Rect2((rect.position - plane.position) * scale_uv, rect.size * scale_uv)
			canvas.draw_texture_rect_region(tex, rect, uv)
	for i in 10:
		var tint := Color(0.06, 0.035, 0.02, 0.29 * (1.0 - i * 0.1))
		for y in [i, 719 - i]:
			canvas.draw_rect(Rect2(0, y, 1280, 1), tint)
	for x in [7, 1273]:
		if x > window.position.x and x < window.end.x:
			continue
		if id == "lapis":
			canvas.draw_line(Vector2(x, 0), Vector2(x, 720), Color("e6b851af"), 1.2, true)
			for y in range(22, 720, 75):
				canvas.draw_circle(Vector2(x, y), 3.2, Color("34244c"), true, -1, true)
				canvas.draw_circle(Vector2(x, y), 1.7, Color("f5cf72"), true, -1, true)
		elif id == "tyre":
			for offset in [-4, 4]:
				canvas.draw_line(Vector2(x+offset, 0), Vector2(x+offset, 720), Color("f6bbce61"), 1.0)
			var points := PackedVector2Array()
			for i in 721:
				var a := i * TAU / 22.0
				points.append(Vector2(x + 2.6 * sin(2 * a), floorf(i / 22.0) * 22 + 11 + 10 * sin(a)))
			canvas.draw_polyline(points, Color("eab1bf65"), 0.9, true)
	if window.has_area():
		canvas.draw_rect(window.grow(2), rim(id), false, 1.5)
		canvas.draw_rect(window.grow(1), Color("110b09ed"), false, 2.0)


static func divider(canvas: CanvasItem, center: Vector2, id: String) -> void:
	var color := rim(id)
	for side in [-1, 1]:
		canvas.draw_line(center + Vector2(16*side, 0), center + Vector2(54*side, 0), color)
		canvas.draw_circle(center + Vector2(59*side, 0), 1.5, color)
	for radius in [Vector2(13, 5), Vector2(6, 9)]:
		var loop := PackedVector2Array()
		for i in 33:
			loop.append(center + Vector2.from_angle(i * TAU / 32.0) * radius)
		canvas.draw_polyline(loop, color, 1.0, true)
	canvas.draw_circle(center, 1.6, color)
