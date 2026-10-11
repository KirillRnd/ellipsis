class_name PrologueTrainingTarget
extends GameplayResonator
const CombatTargetFeedback := preload("res://scripts/adventure/CombatTargetFeedback.gd")

signal hit_points_changed(current: int, maximum: int)
signal defeated(target)

var max_hit_points := 12
var hit_points := 12
var active := true
var _flash_left := 0.0
const DEFEAT_FADE := CombatTargetFeedback.DEFEAT_DURATION
var _defeat_left := 0.0


func configure(maximum: int, instance: ResonatorInstance, source_id: int, angle: float = 0.0) -> void:
	configure_instance(instance, source_id, angle)
	if is_instance_valid(_sprite):
		_sprite.material = CombatTargetFeedback.flash_material()
	max_hit_points = maxi(1, maximum)
	hit_points = max_hit_points
	active = true
	_defeat_left = 0.0
	visible = true
	hit_points_changed.emit(hit_points, max_hit_points)
	queue_redraw()


func _process(delta: float) -> void:
	super._process(delta)
	if is_instance_valid(_sprite) and _flash_left > 0.0:
		_sprite.position += CombatTargetFeedback.offset(_flash_left)
	_flash_left = maxf(0.0, _flash_left - delta)
	if is_instance_valid(_sprite):
		CombatTargetFeedback.update_flash(_sprite.material as ShaderMaterial, _flash_left)
	if not active:
		_defeat_left = maxf(0.0, _defeat_left - delta)
		modulate = CombatTargetFeedback.tint(_flash_left, true, _defeat_left)
		if _defeat_left <= 0.0: visible = false
		return
	modulate = CombatTargetFeedback.tint(_flash_left, false, 0.0)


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
	_flash_left = CombatTargetFeedback.HIT_DURATION
	hit_points_changed.emit(hit_points, max_hit_points)
	queue_redraw()
	if hit_points <= 0:
		active = false
		_defeat_left = DEFEAT_FADE
		defeated.emit(self)


func _draw() -> void:
	if not active: return
	super._draw()
	_draw_hp_bar()


func _draw_hp_bar() -> void:
	var width := 54.0
	var height := 5.0
	var ratio := 0.0 if max_hit_points <= 0 else float(hit_points) / float(max_hit_points)
	var background := Rect2(Vector2(-width * 0.5, -55.0), Vector2(width, height))
	draw_rect(background, Color(0.02, 0.015, 0.025, 0.85))
	draw_rect(Rect2(background.position, Vector2(width * ratio, height)), Color(0.26, 0.78, 1.0, 0.90))
	draw_rect(background, Color(0.82, 0.92, 1.0, 0.55), false, 1.0)
