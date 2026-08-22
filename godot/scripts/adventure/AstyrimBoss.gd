class_name AstyrimBoss
extends CharacterBody2D

signal hit_points_changed(current: int, maximum: int)
signal defeat_started(boss)
signal defeated(boss)

const MOVE_TEXTURE := preload("res://assets/prologue/actors/astarim_boss/astarim_move_sheet.png")
const ACTION_TEXTURE := preload("res://assets/prologue/actors/astarim_boss/astarim_resonator_action_sheet.png")
const DEFEAT_TEXTURE := preload("res://assets/prologue/actors/astarim_boss/astarim_defeat_sheet.png")
const METRONOME := preload("res://scripts/resonance/GameplayMetronome.gd")
const ARENA_RECT := SceneUiContract.BOSS_MOVEMENT_RECT
const FRAME_SIZE := Vector2(256.0, 256.0)
const FIRST_PLACE_DELAY := ResonatorGameplayRules.T
const SECOND_PLACE_DELAY := ResonatorGameplayRules.T
const DEFEAT_TIME := ResonatorGameplayRules.T
const MOVE_START_DISTANCE := 18.0
const MOVE_STOP_DISTANCE := 8.0
const TURN_RESPONSE := 4.0 / ResonatorGameplayRules.T
const MOVEMENT_X_PERIOD := 12.0 * ResonatorGameplayRules.T
const MOVEMENT_Y_PERIOD := 16.0 * ResonatorGameplayRules.T
const FIFO_LIMIT := 3
const FIFO_VARIANTS: Array[StringName] = [&"tyrian", &"lissajous", &"standard"]
const ANIMATION_VISUAL_PROFILES := {
	&"anchor": {"scale": 1.0, "offset": Vector2.ZERO},
	&"move": {"scale": 1.0, "offset": Vector2.ZERO},
	# The action source was drawn smaller and lower in its 256 px cells.  This
	# profile aligns its hood keypoint with the move sheet without resampling art.
	&"action": {"scale": 1.3, "offset": Vector2(-19.0, 44.0)},
	&"defeat": {"scale": 1.0, "offset": Vector2.ZERO},
}

@export var max_hit_points := 70
@export var move_steps_per_beat := 1.5
@export var volley_period_beats := 4.0
@export var reposition_period_beats := 12.0
@export var resonator_forward_steps := 1.7
@export var resonator_side_steps := 1.5

var first_place_delay := FIRST_PLACE_DELAY
var second_place_delay := SECOND_PLACE_DELAY
var third_place_delay := SECOND_PLACE_DELAY
var initial_volley_delay := 0.5 * ResonatorGameplayRules.T
var movement_center := Vector2(640.0, 250.0)
var movement_radius := Vector2(270.0, 105.0)
var initial_direction := Vector2.DOWN

var player
var wave_manager
var combat_running := false
var hit_points := 70

var _visual_root: Node2D
var _body: AnimatedSprite2D
var _resonators: Array[GameplayResonator] = []
var _placement_count := 0
var _place_timer := FIRST_PLACE_DELAY
var _volley_timer := 0.0
var _reposition_timer := 0.0
var _combat_age := 0.0
var _was_running := false
var _moving := false
var _action_playing := false
var _hit_flash := 0.0
var _defeated := false
var _defeat_time_left := 0.0
var _defeat_emitted := false
@onready var _audio: AudioRuntime = get_node_or_null("/root/Audio") as AudioRuntime


func configure_encounter(config: Dictionary) -> void:
	var phases: Array = config.get("initial_phase_beats", [])
	if phases.size() >= 4:
		first_place_delay = METRONOME.seconds(float(phases[0]))
		second_place_delay = METRONOME.seconds(float(phases[1]) - float(phases[0]))
		third_place_delay = METRONOME.seconds(float(phases[2]) - float(phases[1]))
		initial_volley_delay = METRONOME.seconds(float(phases[3]) - float(phases[2]))
	volley_period_beats = float(config.get("volley_period_beats", volley_period_beats))
	reposition_period_beats = float(config.get("reposition_period_beats", reposition_period_beats))
	move_steps_per_beat = float(config.get("move_steps_per_beat", move_steps_per_beat))
	movement_center = config.get("movement_center", movement_center)
	movement_radius = config.get("movement_radius", movement_radius)
	initial_direction = config.get("direction", initial_direction)


func _ready() -> void:
	_visual_root = Node2D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.scale = Vector2.ONE * 0.4
	add_child(_visual_root)
	_body = AnimatedSprite2D.new()
	_body.name = "Body"
	_body.rotation = PI
	_visual_root.add_child(_body)
	_build_sprite_frames()
	_body.animation_finished.connect(_on_animation_finished)
	hit_points = max_hit_points
	_play_body_animation(&"anchor")
	hit_points_changed.emit(hit_points, max_hit_points)


func _exit_tree() -> void:
	_clear_resonators()


func _physics_process(delta: float) -> void:
	_hit_flash = maxf(0.0, _hit_flash - delta)
	if is_instance_valid(_body):
		_body.modulate = Color(1.0, 0.45, 0.55) if _hit_flash > 0.0 else Color.WHITE
	if _defeated:
		velocity = Vector2.ZERO
		_moving = false
		_defeat_time_left = maxf(0.0, _defeat_time_left - delta)
		if _defeat_time_left <= 0.0 and not _defeat_emitted:
			_defeat_emitted = true
			defeated.emit(self)
		return
	if not combat_running:
		velocity = Vector2.ZERO
		_moving = false
		_was_running = false
		_update_animation()
		return
	if not _was_running:
		_was_running = true
		_place_timer = first_place_delay
		_volley_timer = _volley_period()
		_reposition_timer = _reposition_period()
	_combat_age += delta
	_update_movement(delta)
	_update_resonator_plan(delta)
	_update_animation()


func _update_movement(delta: float) -> void:
	var target := movement_center + Vector2(
		cos(_combat_age * TAU / MOVEMENT_X_PERIOD) * movement_radius.x,
		sin(_combat_age * TAU / MOVEMENT_Y_PERIOD) * movement_radius.y
	)
	var offset := target - global_position
	var distance := offset.length()
	_moving = distance > (MOVE_STOP_DISTANCE if _moving else MOVE_START_DISTANCE)
	velocity = offset.normalized() * METRONOME.speed(move_steps_per_beat) if _moving else Vector2.ZERO
	move_and_slide()
	global_position = global_position.clamp(ARENA_RECT.position, ARENA_RECT.end)
	if velocity.length_squared() > 1.0:
		_visual_root.rotation = lerp_angle(_visual_root.rotation, velocity.angle() + PI * 0.5, clampf(delta * TURN_RESPONSE, 0.0, 1.0))


func _update_resonator_plan(delta: float) -> void:
	if _resonators.size() < FIFO_LIMIT:
		_place_timer -= delta
		if _place_timer <= 0.0:
			var initial_sides := [1.0, -1.0, 0.0]
			var side: float = initial_sides[_resonators.size()]
			_place_resonator(_resonator_position(side))
			_place_timer = second_place_delay if _resonators.size() == 1 else third_place_delay
			if _resonators.size() == FIFO_LIMIT:
				_volley_timer = initial_volley_delay
				_reposition_timer = _reposition_period()
		return
	_volley_timer -= delta
	_reposition_timer -= delta
	if _volley_timer <= 0.0:
		_fire_volley()
		_volley_timer += _volley_period()
	if _reposition_timer <= 0.0:
		var side := 1.0 if _placement_count % 2 == 0 else -1.0
		_place_resonator(_resonator_position(side))
		_reposition_timer += _reposition_period()


func _resonator_position(side: float) -> Vector2:
	var direction := initial_direction
	if is_instance_valid(player):
		var to_player: Vector2 = player.global_position - global_position
		if to_player.length_squared() > 1.0:
			direction = to_player.normalized()
	var tangent := Vector2(-direction.y, direction.x)
	var target := global_position + direction * (resonator_forward_steps * ResonatorGameplayRules.D) + tangent * (resonator_side_steps * ResonatorGameplayRules.D) * side
	return target.clamp(ARENA_RECT.position, ARENA_RECT.end)


func _place_resonator(target: Vector2) -> void:
	if _resonators.size() >= FIFO_LIMIT:
		var oldest: GameplayResonator = _resonators.pop_front()
		if is_instance_valid(oldest):
			oldest.visible = false
			oldest.queue_free()
	var variant := FIFO_VARIANTS[_placement_count % FIFO_VARIANTS.size()]
	var instance_id := StringName("astarim-violet-%d" % (_placement_count + 1))
	var instance := ResonatorInstance.new(instance_id, 0, variant, ResonatorInstance.OwnershipState.PLACED)
	var resonator := GameplayResonator.new()
	resonator.name = "AstyrimResonator%d" % (_placement_count + 1)
	resonator.global_position = target
	resonator.configure_instance(instance, -1000 - _placement_count, 0.0)
	get_parent().add_child(resonator)
	_resonators.append(resonator)
	if _audio != null:
		_audio.play_2d(&"resonator.place.enemy", target)
	_placement_count += 1
	_play_action()


func _fire_volley() -> void:
	if not is_instance_valid(wave_manager):
		return
	for resonator in _resonators:
		if not is_instance_valid(resonator):
			continue
		if wave_manager.has_method("fire_combat_wave"):
			wave_manager.fire_combat_wave(resonator, &"enemy", "violet", resonator.global_position)
		else:
			wave_manager.fire_external(0, resonator.global_position, StringName("astarim-source-%d" % resonator.get_instance_id()), 0.0, &"enemy")
		resonator.trigger()
	_play_action()


func can_take_damage() -> bool:
	return combat_running and not _defeated


func can_take_direct_damage() -> bool:
	return can_take_damage()


func can_take_resonance_damage() -> bool:
	return can_take_damage()


func get_hitbox_radius() -> float:
	return 22.0


func take_damage(amount: int) -> void:
	if not can_take_damage():
		return
	hit_points = maxi(0, hit_points - amount)
	_hit_flash = 0.15
	hit_points_changed.emit(hit_points, max_hit_points)
	if hit_points <= 0:
		_start_defeat()


func _start_defeat() -> void:
	_defeated = true
	combat_running = false
	velocity = Vector2.ZERO
	_action_playing = false
	_defeat_time_left = DEFEAT_TIME
	_defeat_emitted = false
	_clear_resonators()
	_body.modulate = Color.WHITE
	_play_body_animation(&"defeat")
	defeat_started.emit(self)


func _clear_resonators() -> void:
	for resonator in _resonators:
		if is_instance_valid(resonator):
			resonator.visible = false
			resonator.queue_free()
	_resonators.clear()


func _play_action() -> void:
	if _defeated or _action_playing:
		return
	_action_playing = true
	_play_body_animation(&"action")


func _update_animation() -> void:
	if _action_playing or _defeated:
		return
	var next := &"move" if _moving else &"anchor"
	if _body.animation != next:
		_play_body_animation(next)


func _play_body_animation(animation_name: StringName) -> void:
	var profile: Dictionary = ANIMATION_VISUAL_PROFILES.get(animation_name, ANIMATION_VISUAL_PROFILES[&"anchor"])
	_body.scale = Vector2.ONE * float(profile["scale"])
	_body.position = Vector2(profile["offset"])
	_body.play(animation_name)


func _on_animation_finished() -> void:
	if _defeated or _body.animation != &"action":
		return
	_action_playing = false
	_update_animation()


func _build_sprite_frames() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	_add_animation(frames, &"anchor", MOVE_TEXTURE, 1, 1.0, true)
	_add_animation(frames, &"move", MOVE_TEXTURE, 4, 1.0, true)
	_add_animation(frames, &"action", ACTION_TEXTURE, 2, 0.5, false)
	_add_animation(frames, &"defeat", DEFEAT_TEXTURE, 4, 1.0, false)
	_body.sprite_frames = frames


func _add_animation(frames: SpriteFrames, animation_name: StringName, texture: Texture2D, frame_count: int, duration_beats: float, looped: bool) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_speed(animation_name, float(frame_count) / METRONOME.seconds(duration_beats))
	frames.set_animation_loop(animation_name, looped)
	for index in range(frame_count):
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(Vector2(index * FRAME_SIZE.x, 0.0), FRAME_SIZE)
		frames.add_frame(animation_name, atlas)


func _volley_period() -> float:
	return METRONOME.seconds(volley_period_beats)


func _reposition_period() -> float:
	return METRONOME.seconds(reposition_period_beats)
