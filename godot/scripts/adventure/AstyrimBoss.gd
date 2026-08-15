class_name AstyrimBoss
extends CharacterBody2D

signal hit_points_changed(current: int, maximum: int)
signal defeat_started(boss)
signal defeated(boss)

const BODY_TEXTURE := preload("res://assets/prologue/actors/astarim_topdown_anchor_alpha_cropped.png")
const PURPLE_TYRIAN := preload("res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png")
const PURPLE_LISSAJOUS := preload("res://assets/prologue/resonators/resonator_purple_lissajous_alpha_cropped.png")
const ARENA_RECT := Rect2(Vector2(145, 115), Vector2(990, 430))

var player
var wave_manager
var combat_running := false
var max_hit_points := 54
var hit_points := 54
var move_speed := 150.0
var volley_interval := 2.0

var _body: Sprite2D
var _resonators: Array[Sprite2D] = []
var _age := 0.0
var _volley_left := 0.8
var _hit_flash := 0.0
var _defeated := false
var _defeat_left := 0.0


func _ready() -> void:
	_body = Sprite2D.new()
	_body.texture = BODY_TEXTURE
	_body.scale = Vector2.ONE * 0.22
	add_child(_body)
	for data in [[PURPLE_TYRIAN, Vector2(-92, 42)], [PURPLE_LISSAJOUS, Vector2(92, 42)]]:
		var sprite := Sprite2D.new()
		sprite.texture = data[0]
		sprite.position = data[1]
		var longest := maxf(sprite.texture.get_width(), sprite.texture.get_height())
		sprite.scale = Vector2.ONE * (78.0 / longest)
		add_child(sprite)
		_resonators.append(sprite)
	hit_points = max_hit_points
	hit_points_changed.emit(hit_points, max_hit_points)


func _physics_process(delta: float) -> void:
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_body.modulate = Color(1.0, 0.45, 0.55) if _hit_flash > 0.0 else Color.WHITE
	if _defeated:
		velocity = Vector2.ZERO
		_defeat_left -= delta
		modulate.a = clampf(_defeat_left / 1.25, 0.18, 1.0)
		if _defeat_left <= 0.0:
			defeated.emit(self)
			set_physics_process(false)
		return
	if not combat_running:
		velocity = Vector2.ZERO
		return
	_age += delta
	var target := Vector2(640 + cos(_age * 0.63) * 285, 255 + sin(_age * 0.91) * 105)
	var offset := target - global_position
	velocity = offset.normalized() * move_speed if offset.length() > 8.0 else Vector2.ZERO
	move_and_slide()
	global_position = global_position.clamp(ARENA_RECT.position, ARENA_RECT.end)
	if velocity.length_squared() > 1.0:
		rotation = lerp_angle(rotation, velocity.angle() + PI * 0.5, clampf(delta * 6.0, 0.0, 1.0))
	_volley_left -= delta
	if _volley_left <= 0.0:
		_fire_pair()
		_volley_left += volley_interval


func _fire_pair() -> void:
	if not is_instance_valid(wave_manager):
		return
	for index in range(_resonators.size()):
		var origin := _resonators[index].global_position
		wave_manager.fire_external(0, origin, StringName("astarim-purple-%d" % index), 0.0, &"enemy")


func can_take_damage() -> bool:
	return combat_running and not _defeated


func can_take_direct_damage() -> bool:
	return can_take_damage()


func can_take_resonance_damage() -> bool:
	return can_take_damage()


func get_hitbox_radius() -> float:
	return 28.0


func take_damage(amount: int) -> void:
	if not can_take_damage():
		return
	hit_points = maxi(0, hit_points - amount)
	_hit_flash = 0.16
	hit_points_changed.emit(hit_points, max_hit_points)
	if hit_points <= 0:
		_defeated = true
		combat_running = false
		velocity = Vector2.ZERO
		_defeat_left = 1.25
		defeat_started.emit(self)
