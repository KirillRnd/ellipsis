class_name AstyrimBoss
extends CharacterBody2D

signal hit_points_changed(current: int, maximum: int)
signal defeat_started(boss)
signal defeated(boss)

## Temporary visual stand-in: Astarim has no generated combat sheets yet.
## Keep mechanics, name, voice, and Violet opposition Astarim-specific.
const ANCHOR_TEXTURE := preload("res://assets/actors/rahn/rahn_anchor.png")
const MOVE_TEXTURE := preload("res://assets/actors/rahn/rahn_move_sheet.png")
const ACTION_TEXTURE := preload("res://assets/actors/rahn/rahn_action_sheet.png")
const DEFEAT_TEXTURE := preload("res://assets/actors/rahn/rahn_defeat_sheet.png")
const PURPLE_TYRIAN := preload("res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png")
const PURPLE_LISSAJOUS := preload("res://assets/prologue/resonators/resonator_purple_lissajous_alpha_cropped.png")
const ARENA_RECT := Rect2(Vector2(145, 115), Vector2(990, 430))
const FRAME_SIZE := Vector2(288, 288)

var player
var wave_manager
var combat_running := false
var max_hit_points := 54
var hit_points := 54
var move_speed := 150.0
var volley_interval := 2.0

var _visual_root: Node2D
var _body: AnimatedSprite2D
var _resonators: Array[Sprite2D] = []
var _age := 0.0
var _volley_left := 0.8
var _hit_flash := 0.0
var _defeated := false
var _defeat_left := 0.0
var _action_playing := false


func _ready() -> void:
	_visual_root = Node2D.new()
	_visual_root.scale = Vector2.ONE * 0.4
	add_child(_visual_root)
	_body = AnimatedSprite2D.new()
	_build_sprite_frames()
	_body.animation_finished.connect(_on_animation_finished)
	_visual_root.add_child(_body)
	_body.play(&"anchor")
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
		if _defeat_left <= 0.0:
			defeated.emit(self)
			set_physics_process(false)
		return
	if not combat_running:
		velocity = Vector2.ZERO
		_update_animation()
		return
	_age += delta
	var target := Vector2(640 + cos(_age * 0.63) * 285, 255 + sin(_age * 0.91) * 105)
	var offset := target - global_position
	velocity = offset.normalized() * move_speed if offset.length() > 8.0 else Vector2.ZERO
	move_and_slide()
	global_position = global_position.clamp(ARENA_RECT.position, ARENA_RECT.end)
	if velocity.length_squared() > 1.0:
		_visual_root.rotation = lerp_angle(_visual_root.rotation, velocity.angle() + PI * 0.5, clampf(delta * 6.0, 0.0, 1.0))
	_volley_left -= delta
	if _volley_left <= 0.0:
		_fire_pair()
		_volley_left += volley_interval
	_update_animation()


func _fire_pair() -> void:
	if not is_instance_valid(wave_manager):
		return
	for index in range(_resonators.size()):
		var origin := _resonators[index].global_position
		wave_manager.fire_external(0, origin, StringName("astarim-purple-%d" % index), 0.0, &"enemy")
	_play_action()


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
		_action_playing = false
		_body.modulate = Color.WHITE
		_body.play(&"defeat")
		defeat_started.emit(self)


func _play_action() -> void:
	if _defeated or _action_playing:
		return
	_action_playing = true
	_body.play(&"action")


func _update_animation() -> void:
	if _action_playing or _defeated:
		return
	var next := &"move" if velocity.length_squared() > 1.0 else &"anchor"
	if _body.animation != next:
		_body.play(next)


func _on_animation_finished() -> void:
	if _defeated or _body.animation != &"action":
		return
	_action_playing = false
	_update_animation()


func _build_sprite_frames() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	_add_animation(frames, &"anchor", ANCHOR_TEXTURE, 1, 1.0, true)
	_add_animation(frames, &"move", MOVE_TEXTURE, 4, 6.5, true)
	_add_animation(frames, &"action", ACTION_TEXTURE, 5, 8.0, false)
	_add_animation(frames, &"defeat", DEFEAT_TEXTURE, 1, 1.0, false)
	_body.sprite_frames = frames


func _add_animation(frames: SpriteFrames, animation_name: StringName, texture: Texture2D, frame_count: int, speed: float, looped: bool) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, speed)
	frames.set_animation_loop(animation_name, looped)
	for index in range(frame_count):
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(Vector2(index * FRAME_SIZE.x, 0.0), FRAME_SIZE)
		frames.add_frame(animation_name, atlas)
