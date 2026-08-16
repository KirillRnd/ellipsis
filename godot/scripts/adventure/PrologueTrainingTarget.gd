class_name PrologueTrainingTarget
extends Node2D

signal hit_points_changed(current: int, maximum: int)
signal defeated(target)

const TEXTURE := preload("res://assets/prologue/items/training_target_alpha_cropped.png")

var max_hit_points := 12
var hit_points := 12
var active := true
var _flash_left := 0.0
var _texture: Texture2D = TEXTURE


func configure(maximum: int, texture_override: Texture2D = null) -> void:
	max_hit_points = maxi(1, maximum)
	_texture = texture_override if texture_override != null else TEXTURE
	hit_points = max_hit_points
	active = true
	visible = true
	hit_points_changed.emit(hit_points, max_hit_points)
	queue_redraw()


func _process(delta: float) -> void:
	_flash_left = maxf(0.0, _flash_left - delta)
	modulate = Color(1.0, 0.55, 0.45) if _flash_left > 0.0 else Color.WHITE


func can_take_damage() -> bool:
	return active


func can_take_direct_damage() -> bool:
	return active


func can_take_resonance_damage() -> bool:
	return active


func get_hitbox_radius() -> float:
	return 34.0


func take_damage(amount: int) -> void:
	if not active:
		return
	hit_points = maxi(0, hit_points - amount)
	_flash_left = 0.14
	hit_points_changed.emit(hit_points, max_hit_points)
	queue_redraw()
	if hit_points <= 0:
		active = false
		modulate = Color(0.45, 0.45, 0.45, 0.55)
		defeated.emit(self)


func _draw() -> void:
	var visual_rect := ResonatorVisualCatalog.rect_for_keypoint_span(_texture, Vector2.ZERO, 112.0)
	draw_texture_rect(_texture, visual_rect, false)
	draw_arc(Vector2.ZERO, 48.0, 0.0, TAU, 48, Color(0.68, 0.36, 0.94, 0.9), 2.0, true)
	draw_string(ThemeDB.fallback_font, Vector2(-50, 75), "%d/%d" % [hit_points, max_hit_points], HORIZONTAL_ALIGNMENT_CENTER, 100, 17, Color.WHITE)
