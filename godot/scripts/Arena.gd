class_name Arena
extends Node2D

const ARENA_RECT := SceneUiContract.ARENA_RECT
const VIEW_RECT := SceneUiContract.VIEW_RECT
const BACKGROUNDS := {
	"blue_guides": preload("res://assets/arena/arena_blue_guides_bg.png"),
	"red_fault": preload("res://assets/arena/arena_red_fault_bg.png"),
	"gold_boss": preload("res://assets/arena/arena_gold_boss_bg.png"),
	"prologue_training": preload("res://assets/arena/prologue_training_bg.png"),
	"prologue_astarim_ship": preload("res://assets/arena/prologue_astarim_ship_bg.png"),
}

var _background: Texture2D = BACKGROUNDS["blue_guides"]
var _arena_rect := ARENA_RECT
var _draw_guides := true
var framed := false

func configure_geometry(bounds: Rect2 = ARENA_RECT, draw_guides: bool = true) -> void:
	_arena_rect = bounds
	_draw_guides = draw_guides
	texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE if draw_guides else CanvasItem.TEXTURE_FILTER_LINEAR
	queue_redraw()


func set_background(background_id: String) -> void:
	if not BACKGROUNDS.has(background_id):
		push_warning("Unknown arena background: %s" % background_id)
		background_id = "blue_guides"
	_background = BACKGROUNDS[background_id]
	queue_redraw()

func _draw() -> void:
	if framed:
		# Crop only the margins. Arena positions, gates and input stay in screen space.
		var area := Rect2(0, 80, SceneUiContract.ACTION_DOCK_RECT.position.x, 576)
		var ratio := _background.get_size() / VIEW_RECT.size
		draw_texture_rect_region(_background, area, Rect2(area.position * ratio, area.size * ratio))
	else:
		draw_texture_rect(_background, VIEW_RECT, false)
	if _draw_guides:
		_draw_floor_grid()
		_draw_border()


func _draw_floor_grid() -> void:
	var minor_color := Color(0.13, 0.13, 0.18, 0.22)
	var major_color := Color(0.20, 0.19, 0.26, 0.28)
	for x in range(int(ARENA_RECT.position.x), int(ARENA_RECT.end.x) + 1, 40):
		var color := major_color if (x - int(ARENA_RECT.position.x)) % 160 == 0 else minor_color
		draw_line(Vector2(x, ARENA_RECT.position.y), Vector2(x, ARENA_RECT.end.y), color, 1.0)
	for y in range(int(ARENA_RECT.position.y), int(ARENA_RECT.end.y) + 1, 40):
		var color := major_color if (y - int(ARENA_RECT.position.y)) % 160 == 0 else minor_color
		draw_line(Vector2(ARENA_RECT.position.x, y), Vector2(ARENA_RECT.end.x, y), color, 1.0)

	# A few dim floor scars keep motion readable without looking interactive.
	for i in range(28):
		var seed_x := int((i * 137) % int(ARENA_RECT.size.x))
		var seed_y := int((i * 71) % int(ARENA_RECT.size.y))
		var pos := ARENA_RECT.position + Vector2(seed_x, seed_y)
		draw_rect(Rect2(pos, Vector2(22 + (i % 3) * 12, 2)), Color(0.018, 0.017, 0.026, 0.55))


func _draw_border() -> void:
	# The contract stores the outer edge. Drawing inward guarantees that the
	# thick frame never crosses the upper-interface boundary.
	draw_rect(ARENA_RECT.grow(-2.5), Color(0.0, 0.0, 0.0, 0.96), false, 5.0)
