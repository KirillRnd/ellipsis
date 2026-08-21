class_name MapDocument
extends RefCounted

const TARGET_NORMALIZED_RECT := Rect2(0.345, 0.695, 0.125, 0.245)
const TARGET_DISC_ID := &"blue"
const DISC_IDS := [
	&"neutral_wastes", &"infrared_warm_gray", &"gray_red_frontier", &"red",
	&"red_orange", &"gold", &"yellow", &"yellow_green",
	&"green", &"turquoise", &"cyan", &"blue",
	&"blue_violet", &"violet", &"ultraviolet_gray", &"cold_gray",
]
const DISC_GLOW_MASKS := [
	preload("res://assets/prologue/items/map_disc_glow_masks/00_neutral_wastes.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/01_infrared_warm_gray.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/02_gray_red_frontier.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/03_red.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/04_red_orange.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/05_gold.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/06_yellow.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/07_yellow_green.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/08_green.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/09_turquoise.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/10_cyan.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/11_blue.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/12_blue_violet.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/13_violet.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/14_ultraviolet_gray.png"),
	preload("res://assets/prologue/items/map_disc_glow_masks/15_cold_gray.png"),
]
const DISC_NORMALIZED_CENTERS := [
	Vector2(0.806809, 0.423729), Vector2(0.768526, 0.306133),
	Vector2(0.700861, 0.217371), Vector2(0.615075, 0.162877),
	Vector2(0.520790, 0.144573), Vector2(0.426505, 0.162877),
	Vector2(0.340719, 0.217371), Vector2(0.273054, 0.306133),
	Vector2(0.234771, 0.423729), Vector2(0.237675, 0.558118),
	Vector2(0.290141, 0.688047), Vector2(0.390348, 0.784615),
	Vector2(0.520790, 0.820620), Vector2(0.651232, 0.784615),
	Vector2(0.751439, 0.688047), Vector2(0.803905, 0.558118),
]

var target_required := false
var _disc_hit_masks: Array[BitMap] = []


func target_rect(rendered_rect: Rect2) -> Rect2:
	if not rendered_rect.has_area():
		return Rect2()
	return Rect2(
		rendered_rect.position + TARGET_NORMALIZED_RECT.position * rendered_rect.size,
		TARGET_NORMALIZED_RECT.size * rendered_rect.size,
	)


func disc_glow_mask(disc_id: StringName) -> Texture2D:
	var index := DISC_IDS.find(disc_id)
	return DISC_GLOW_MASKS[index] if index >= 0 else null


func target_glow_mask() -> Texture2D:
	return disc_glow_mask(TARGET_DISC_ID)


func disc_center(disc_id: StringName, rendered_rect: Rect2) -> Vector2:
	var index := DISC_IDS.find(disc_id)
	if index < 0 or not rendered_rect.has_area():
		return Vector2.ZERO
	return rendered_rect.position + DISC_NORMALIZED_CENTERS[index] * rendered_rect.size


func disc_at_point(point: Vector2, rendered_rect: Rect2) -> StringName:
	if not rendered_rect.has_area() or not rendered_rect.has_point(point):
		return &""
	_ensure_hit_masks()
	var normalized := (point - rendered_rect.position) / rendered_rect.size
	for index in range(_disc_hit_masks.size()):
		var bitmap := _disc_hit_masks[index]
		var pixel := Vector2i(
			clampi(int(normalized.x * bitmap.get_size().x), 0, bitmap.get_size().x - 1),
			clampi(int(normalized.y * bitmap.get_size().y), 0, bitmap.get_size().y - 1),
		)
		if bitmap.get_bitv(pixel):
			return DISC_IDS[index]
	return &""


func _ensure_hit_masks() -> void:
	if _disc_hit_masks.size() == DISC_GLOW_MASKS.size():
		return
	_disc_hit_masks.clear()
	for texture in DISC_GLOW_MASKS:
		var bitmap := BitMap.new()
		bitmap.create_from_image_alpha(texture.get_image(), 0.5)
		_disc_hit_masks.append(bitmap)


func consume_pointer(event: InputEvent, rendered_rect: Rect2) -> bool:
	if not target_required or not event is InputEventMouseButton:
		return false
	if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return false
	if disc_at_point(event.position, rendered_rect) != TARGET_DISC_ID:
		return false
	target_required = false
	return true
