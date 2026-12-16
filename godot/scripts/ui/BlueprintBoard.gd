extends Control
## The paper and the fittings rest on one wooden board. The actual sheet
## remains a separate TextureRect so both modes keep their input geometry.
const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const SHEET := preload("res://assets/prologue/items/blueprint_sheet_alpha.png")

var _paper: Rect2
var _divider_x: float


static func mount(parent: Control, sheet_rect: Rect2, tools_left: float) -> void:
	var board := new()
	board.name = "BlueprintBoard"
	board.mouse_filter = MOUSE_FILTER_IGNORE
	# Match TextureRect.STRETCH_KEEP_ASPECT_CENTERED in both layouts.
	var ratio := sheet_rect.size / SHEET.get_size()
	var paper_size := SHEET.get_size() * minf(ratio.x, ratio.y)
	board._paper = Rect2(sheet_rect.get_center() - paper_size * 0.5, paper_size)
	board._divider_x = (board._paper.end.x + tools_left) * 0.5
	parent.add_child(board)
	board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _draw() -> void:
	var shadow := MenuSkin.inset(Color("170f0b"), Color.TRANSPARENT, 0)
	shadow.shadow_color = Color("080401bd")
	shadow.shadow_size = 8
	shadow.shadow_offset = Vector2(1, 4)
	draw_style_box(shadow, _paper.grow(-6))
	draw_set_transform(Vector2(_divider_x, _paper.get_center().y), PI * 0.5)
	MenuSkin.divider(self, Vector2.ZERO, _paper.size.y * 0.5 - 10)
