class_name AstyrimBoss
extends CharacterBody2D

signal hit_points_changed(current: int, maximum: int)
signal defeat_started(boss)
signal defeat_midpoint(boss)
signal defeated(boss)
signal pattern_changed(phase: StringName, cycle: int)

const MOVE_TEXTURE := preload("res://assets/prologue/actors/astarim_boss/astarim_move_sheet.png")
const ACTION_TEXTURE := preload("res://assets/prologue/actors/astarim_boss/astarim_resonator_action_sheet.png")
const DEFEAT_TEXTURE := preload("res://assets/prologue/actors/astarim_boss/astarim_defeat_sheet.png")
const METRONOME := preload("res://scripts/resonance/GameplayMetronome.gd")
const ARENA_RECT := SceneUiContract.BOSS_MOVEMENT_RECT
const FRAME_SIZE := Vector2(256.0, 256.0)
const DEFEAT_TIME := 2.0 * ResonatorGameplayRules.T
const MOVE_START_DISTANCE := 18.0
const MOVE_STOP_DISTANCE := 8.0
const TURN_RESPONSE := 4.0 / ResonatorGameplayRules.T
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
@export var reposition_period_beats := 16.0
@export var resonator_forward_steps := 1.7
@export var resonator_side_steps := 1.5

var initial_phase_beats: Array[float] = [3.0, 4.0, 5.0, 7.0]
var movement_center := Vector2(640.0, 250.0)
var initial_direction := Vector2.DOWN
var movement_bounds := ARENA_RECT
var use_field_placement_bounds := false

var player
var wave_manager: ArenaResonanceField
var combat_running := false
var hit_points := 70

var _visual_root: Node2D
var _body: AnimatedSprite2D
var _resonators: Array[GameplayResonator] = []
var _placement_count := 0
var _combat_metronome = METRONOME.new()
var _initial_place_index := 0
var _next_volley_beat := INF
var _was_running := false
var _moving := false
var _action_playing := false
var _hit_flash := 0.0
var _defeated := false
var _defeat_time_left := 0.0
var _defeat_emitted := false
var _defeat_midpoint_emitted := false
var _pattern_cycle := -1
var _pattern_phase: StringName = &""
var _pattern_target := Vector2.ZERO
var _volleys_fired := 0
@onready var _audio: AudioRuntime = get_node_or_null("/root/Audio") as AudioRuntime


func configure_encounter(config: Dictionary) -> void:
	movement_bounds = config.get("movement_bounds", ARENA_RECT)
	use_field_placement_bounds = bool(config.get("use_field_placement_bounds", false))
	var phases: Array = config.get("initial_phase_beats", [])
	if phases.size() >= 4:
		initial_phase_beats = [float(phases[0]), float(phases[1]), float(phases[2]), float(phases[3])]
	reposition_period_beats = float(config.get("reposition_period_beats", reposition_period_beats))
	move_steps_per_beat = float(config.get("move_steps_per_beat", move_steps_per_beat))
	movement_center = config.get("movement_center", movement_center)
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
		if not _defeat_midpoint_emitted and _body.frame >= _body.sprite_frames.get_frame_count(&"defeat") / 2:
			_defeat_midpoint_emitted = true
			defeat_midpoint.emit(self)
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
		_combat_metronome.reset()
		_initial_place_index = 0
		_volleys_fired = 0
		_pattern_cycle = -1
	_combat_metronome.advance(delta)
	_update_movement(delta)
	_update_resonator_plan()
	_update_animation()


func _update_movement(delta: float) -> void:
	var cycle := int(_combat_metronome.beat() / reposition_period_beats)
	if cycle != _pattern_cycle:
		_pattern_cycle = cycle
		_initial_place_index = 0
		_next_volley_beat = cycle * reposition_period_beats + initial_phase_beats[3]
		_pattern_target = movement_center + Vector2(-156.0 if cycle % 2 == 0 else 156.0, -50.0)
		_pattern_target = _pattern_target.clamp(movement_bounds.position, movement_bounds.end)
	var beat := fposmod(_combat_metronome.beat(), reposition_period_beats)
	var recovery_beat := initial_phase_beats[3] + 3.0 * ResonatorGameplayRules.AUTOMATIC_RESONATOR_VOLLEY_BEATS
	var phase: StringName = &"reposition" if beat < initial_phase_beats[0] else &"placement" if beat < initial_phase_beats[3] - 1.0 else &"windup" if beat < initial_phase_beats[3] else &"volley" if beat < recovery_beat else &"recovery"
	if phase != _pattern_phase:
		_pattern_phase = phase
		pattern_changed.emit(phase, cycle)
		if phase == &"windup": _play_action()
	var offset := _pattern_target - global_position
	var distance := offset.length()
	_moving = phase == &"reposition" and distance > (MOVE_STOP_DISTANCE if _moving else MOVE_START_DISTANCE)
	velocity = offset.normalized() * METRONOME.speed(move_steps_per_beat) if _moving else Vector2.ZERO
	move_and_slide()
	global_position = global_position.clamp(movement_bounds.position, movement_bounds.end)
	if velocity.length_squared() > 1.0:
		_visual_root.rotation = lerp_angle(_visual_root.rotation, velocity.angle() + PI * 0.5, clampf(delta * TURN_RESPONSE, 0.0, 1.0))
	elif phase != &"reposition":
		_visual_root.rotation = lerp_angle(_visual_root.rotation, initial_direction.angle() + PI * 0.5, clampf(delta * TURN_RESPONSE, 0.0, 1.0))
	if phase == &"windup":
		for resonator in _resonators:
			if is_instance_valid(resonator): resonator.pulse = maxf(resonator.pulse, 0.45)


func _update_resonator_plan() -> void:
	var combat_beat := _combat_metronome.beat()
	var initial_sides := [1.0, -1.0, 0.0]
	var cycle_beat := fposmod(combat_beat, reposition_period_beats)
	while _initial_place_index < FIFO_LIMIT and cycle_beat + 0.00001 >= initial_phase_beats[_initial_place_index]:
		_place_resonator(_resonator_position(initial_sides[_initial_place_index]))
		_initial_place_index += 1
	if _initial_place_index < FIFO_LIMIT:
		return
	var volley_end := _pattern_cycle * reposition_period_beats + initial_phase_beats[3] + 3.0 * ResonatorGameplayRules.AUTOMATIC_RESONATOR_VOLLEY_BEATS
	while _next_volley_beat < volley_end - 0.00001 and combat_beat + 0.00001 >= _next_volley_beat:
		_fire_volley()
		_next_volley_beat += ResonatorGameplayRules.AUTOMATIC_RESONATOR_VOLLEY_BEATS


func _resonator_position(side: float) -> Vector2:
	var direction := initial_direction
	var tangent := Vector2(-direction.y, direction.x)
	var target := global_position + direction * (resonator_forward_steps * ResonatorGameplayRules.D) + tangent * (resonator_side_steps * ResonatorGameplayRules.D) * side
	if use_field_placement_bounds and is_instance_valid(wave_manager):
		return wave_manager.snap_placement_position(target)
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
	resonator.hostile = true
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
	_volleys_fired += 1
	for resonator in _resonators:
		if not is_instance_valid(resonator):
			continue
		wave_manager.fire_resonator(resonator, &"enemy")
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
	_defeat_midpoint_emitted = false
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
