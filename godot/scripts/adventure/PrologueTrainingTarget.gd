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
	var visual_rect := ResonatorVisualCatalog.rect_for_keypoint_span(_texture, Vector2.ZERO, 84.0)
	draw_texture_rect(_texture, visual_rect, false)
	_draw_hp_bar()


func _draw_hp_bar() -> void:
	var width := 54.0
	var height := 5.0
	var ratio := 0.0 if max_hit_points <= 0 else float(hit_points) / float(max_hit_points)
	var background := Rect2(Vector2(-width * 0.5, -55.0), Vector2(width, height))
	draw_rect(background, Color(0.02, 0.015, 0.025, 0.85))
	draw_rect(Rect2(background.position, Vector2(width * ratio, height)), Color(0.26, 0.78, 1.0, 0.90))
	draw_rect(background, Color(0.82, 0.92, 1.0, 0.55), false, 1.0)
