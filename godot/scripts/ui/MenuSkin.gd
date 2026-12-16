extends Control
## Common frame for in-game menus. Only the rim follows the player's material.
const Surface := preload("res://scripts/ui/HudSurface.gd")
const Plate := preload("res://scripts/ui/MenuPlate.gd")
const WOOD := preload("res://assets/prologue/items/wood_table_background.png")
const PAPER := Color("f6ead1")
const GOLD := Color("f3d299")
const MUTED := Color("d3bd9e")
const SHADE := Color("100c0ad1")
const EDGE := Color("bb9257")
const INK := Color("21160e")
var rim_width := 16.0
var rule_y := 0.0


static func mount(panel: Control, inset_width := 16.0, header_y := 0.0) -> void:
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var backing := new()
	backing.name = "MenuSurface"
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.show_behind_parent = true
	backing.rim_width = inset_width
	backing.rule_y = header_y
	panel.add_child(backing)
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	Surface.watch(self, queue_redraw)


func _draw() -> void:
	paint(self, Rect2(Vector2.ZERO, size), Surface.current(self), rim_width, rule_y)


static func paint(canvas: CanvasItem, bounds: Rect2, id: String, edge := 16.0, header_y := 0.0) -> void:
	if minf(bounds.size.x, bounds.size.y) <= 2 * edge + 6:
		return
	var wood := bounds.grow(-edge)
	var material: Texture2D = Surface.TEXTURES.get(id, Surface.TEXTURES.coral)
	var sheet := Rect2(Vector2.ZERO, material.get_size())
	var uv := bounds.size * sheet.size / Surface.VIEW.size
	var center := sheet.get_center()
	canvas.draw_style_box(_shadow(), bounds)
	canvas.draw_texture_rect_region(material, bounds, Rect2(center - uv * 0.5, uv))
	# A dark recessed tablet keeps long labels readable on every inlay.
	canvas.draw_texture_rect_region(WOOD, wood, Rect2(Vector2(32, 20), wood.size * 1.15))
	canvas.draw_rect(wood, Color("100e0ded"))
	canvas.draw_rect(bounds.grow(-1), INK, false, 2.0)
	canvas.draw_rect(bounds.grow(-3), EDGE, false, 2.0)
	canvas.draw_rect(bounds.grow(-4.5), Color("302117"), false, 1.0)
	canvas.draw_rect(wood.grow(1.0), Color("261910"), false, 3.0)
	canvas.draw_rect(wood.grow(-1.0), Color("d7b070"), false, 1.5)
	canvas.draw_rect(wood.grow(-4.5), Color("a3794577"), false, 1.0)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var corner := bounds.get_center() + (bounds.size - Vector2.ONE * edge) * Vector2(sx, sy) * 0.5
			rivet(canvas, corner, minf(4.0, edge * 0.22))
	if header_y > 0.0:
		divider(canvas, bounds.position + Vector2(bounds.size.x * 0.5, header_y), bounds.size.x * 0.5 - edge - 24)


static func divider(canvas: CanvasItem, origin: Vector2, length: float, color := EDGE) -> void:
	for dir in [-1, 1]:
		var delta := Vector2(dir, 0)
		canvas.draw_line(origin + delta * 16, origin + delta * length, Color(color, 0.65), 1.0, true)
		canvas.draw_circle(origin + delta * (length + 4), 1.6, color, true, -1, true)
	for radii in [Vector2(12, 4), Vector2(5, 7)]:
		var ellipse := PackedVector2Array()
		for i in 41:
			ellipse.append(origin + Vector2.from_angle(i * TAU / 40.0) * radii)
		canvas.draw_polyline(ellipse, color, 1.1, true)
	canvas.draw_circle(origin, 1.5, color, true, -1, true)


static func rivet(canvas: CanvasItem, point: Vector2, radius: float) -> void:
	canvas.draw_circle(point, radius + 1, Color("291b10"), true, -1, true)
	canvas.draw_circle(point, radius, Color("9c6f38"), true, -1, true)
	canvas.draw_circle(point - Vector2.ONE * radius * 0.23, radius * 0.66, Color("e4bf79"), true, -1, true)
	canvas.draw_circle(point - Vector2.ONE * radius * 0.43, radius * 0.24, Color("fff4d9"), true, -1, true)


static func _shadow() -> StyleBoxFlat:
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = INK
	shadow.shadow_size = 18
	shadow.shadow_color = Color("0d0705aa")
	shadow.shadow_offset = Vector2(0, 5)
	return shadow


static func inset(fill := Color("170f0cd9"), line := Color("856741"), width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = line
	style.set_border_width_all(width)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(0)
	return style


static func title(label: Label, spacing := 2) -> void:
	var type := SystemFont.new()
	type.font_names = PackedStringArray(["Georgia", "Cambria", "DejaVu Serif", "Liberation Serif"])
	var face := FontVariation.new()
	face.base_font = type
	face.spacing_glyph = spacing
	label.add_theme_font_override("font", face)
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_color_override("font_shadow_color", Color("110702c4"))
	label.add_theme_constant_override("shadow_offset_y", 2)


static func slider(control: HSlider) -> void:
	var track := inset(Color("251b14"), Color("947850"))
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	control.add_theme_stylebox_override("slider", track)
	control.add_theme_stylebox_override("grabber_area", inset(Color("ce9b58"), Color("f6d692")))
	control.add_theme_stylebox_override("grabber_area_highlight", inset(GOLD, PAPER))
	control.self_modulate = Color("ffe6bb")


static func close_style(hot := false) -> StyleBoxFlat:
	return inset(Color("55412b"), Color("ecc583")) if hot else inset(Color("281b11"), EDGE)


static func button(b: Button, role := "normal") -> void:
	if role == "primary":
		var px := b.get_theme_font_size("font_size")
		Plate.decorate(b)
		b.add_theme_font_size_override("font_size", px)
		return
	var danger := role == "danger"
	var quiet := role == "quiet"
	var normal := inset(Color("38291c"), Color("a67e48"))
	var hover := inset(Color("55412b"), Color("ecc583"))
	var pressed := inset(Color("281b10"), Color("deb36c"), 2)
	if quiet:
		normal = inset(Color("281e15b0"), Color("745839"))
	if danger:
		normal = inset(Color("3f211c"), Color("af7054"))
		hover = inset(Color("6a3025"), Color("f0aa85"))
		pressed = inset(Color("351913"), Color("f0aa85"), 2)
	if role == "close":
		normal = close_style()
		hover = close_style(true)
	if b.alignment == HORIZONTAL_ALIGNMENT_LEFT:
		for style in [normal, hover, pressed]:
			style.content_margin_left = 14
			style.content_margin_right = 14
	b.flat = false
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("disabled", inset(Color("1d1813"), Color("564639")))
	b.add_theme_stylebox_override("focus", inset(Color.TRANSPARENT, Color("ffd998"), 2))
	b.add_theme_color_override("font_color", Color("ffceaf") if danger else GOLD if role == "close" else PAPER)
	b.add_theme_color_override("font_hover_color", Color("ffefbf"))
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_disabled_color", Color("ab9a88"))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
