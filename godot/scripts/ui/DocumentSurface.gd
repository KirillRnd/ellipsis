extends Control
## The selected material continues under the paper. Keep the original alpha
## edge, including the torn corners, for the contact shadow.
const Surface := preload("res://scripts/ui/HudSurface.gd")
const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const BLUEPRINT := preload("res://assets/prologue/items/blueprint_sheet_alpha.png")
const MAP := preload("res://assets/prologue/items/astarim_map_sheet_alpha.png")
const CLOSE := Rect2(1212, 16, 52, 46)

# Centres of the ink circles in the original 995 × 991 illustration.
const VERTICES := [Vector2(499,108), Vector2(200,625), Vector2(798,625)]
const EDGES := [Vector2(350,358), Vector2(498,626), Vector2(650,358)]
const CENTRE := Vector2(498,457)

var sheet: TextureRect
var captions: Array[Label] = []


func _ready() -> void:
	name = "DocumentSurface"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Surface.watch(self, _refresh)
	get_viewport().size_changed.connect(queue_redraw)


func caption(label: Label) -> void:
	captions.append(label)
	Surface.caption(label, Surface.current(self))


func _refresh() -> void:
	var material := Surface.current(self)
	for label in captions:
		if is_instance_valid(label):
			Surface.caption(label, material)
	queue_redraw()


static func mount_close(parent: Control, close: Callable) -> Button:
	var button := Button.new()
	button.name = "CloseDocumentButton"
	button.text = "×"
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.offset_left = CLOSE.position.x - Surface.VIEW.size.x
	button.offset_top = CLOSE.position.y
	button.offset_right = CLOSE.end.x - Surface.VIEW.size.x
	button.offset_bottom = CLOSE.end.y
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 28)
	MenuSkin.button(button, "close")
	button.pressed.connect(close)
	parent.add_child(button)
	return button


static func fitted(texture: Texture2D, bounds: Rect2) -> Rect2:
	var ratio := bounds.size / texture.get_size()
	var extent := texture.get_size() * minf(ratio.x, ratio.y)
	return Rect2(bounds.get_center() - extent * 0.5, extent)


static func pins(paper: Rect2, points: Array) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	if paper.has_area():
		var scale := paper.size / BLUEPRINT.get_size()
		for point: Vector2 in points:
			positions.append(paper.position + point * scale)
	return positions


static func paint(canvas: CanvasItem, material: String, texture: Texture2D, paper: Rect2) -> void:
	# An expanded window can reveal more than the authored 16:9 play area.
	# Fit the backing separately, keeping both the ink and its hit regions fixed.
	var view := canvas.get_viewport_rect()
	var ratio := view.size / Surface.VIEW.size
	var factor := maxf(ratio.x, ratio.y)
	canvas.draw_set_transform(view.get_center() - Surface.VIEW.get_center() * factor, 0, Vector2.ONE * factor)
	Surface.paint(canvas, material, Rect2())
	canvas.draw_set_transform(Vector2.ZERO)
	for i in range(1, 7):
		var offset := Vector2(0.35, 1) * i
		canvas.draw_texture_rect(texture, Rect2(paper.position + offset, paper.size), false,
			Color(0.04, 0.02, 0.01, 0.18 * (1.0 - i / 7.0)))


func _draw() -> void:
	if not is_instance_valid(sheet) or sheet.texture == null: return
	var bounds := sheet.get_global_rect()
	bounds.position -= global_position
	paint(self, Surface.current(self), sheet.texture, fitted(sheet.texture, bounds))
