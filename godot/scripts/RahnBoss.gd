class_name RahnBoss
extends CharacterBody2D

signal hit_points_changed(current: int, maximum: int)
signal defeat_started(boss)
signal defeated(boss)

const RED_RESONATOR_SCENE := preload("res://scenes/RedResonator.tscn")
const METRONOME := preload("res://scripts/resonance/GameplayMetronome.gd")
const ANCHOR_TEXTURE := preload("res://assets/actors/rahn/rahn_anchor.png")
const MOVE_TEXTURE := preload("res://assets/actors/rahn/rahn_move_sheet.png")
const ACTION_TEXTURE := preload("res://assets/actors/rahn/rahn_action_sheet.png")
const DEFEAT_TEXTURE := preload("res://assets/actors/rahn/rahn_defeat_sheet.png")
const ARENA_RECT := SceneUiContract.BOSS_MOVEMENT_RECT
const FRAME_SIZE := Vector2(288.0, 288.0)
const DEFEAT_TIME := ResonatorGameplayRules.T
const MOVE_START_DISTANCE := 18.0
const MOVE_STOP_DISTANCE := 8.0
const TURN_RESPONSE := 4.0 / ResonatorGameplayRules.T
const MOVEMENT_X_PERIOD := 12.0 * ResonatorGameplayRules.T
const MOVEMENT_Y_PERIOD := 16.0 * ResonatorGameplayRules.T

@export var max_hit_points := 70
@export var move_steps_per_beat := 1.5
@export var reposition_period_beats := 12.0
@export var resonator_forward_steps := 1.7
@export var resonator_side_steps := 1.5

@onready var _visual_root: Node2D = $VisualRoot
@onready var _body: AnimatedSprite2D = $VisualRoot/Body
@onready var _audio: AudioRuntime = get_node_or_null("/root/Audio") as AudioRuntime

var initial_phase_beats: Array[float] = [1.0, 2.0, 3.0]
var player
var wave_manager: ArenaResonanceField
var combat_running := false
var hit_points := 70

var _active_resonators: Array[RedResonator] = []
var _placement_count := 0
var _combat_metronome = METRONOME.new()
var _initial_place_index := 0
var _next_volley_beat := INF
var _next_reposition_beat := INF
var _combat_age := 0.0
var _was_running := false
var _moving := false
var _action_playing := false
var _hit_flash := 0.0
var _defeated := false
var _defeat_time_left := 0.0
var _defeat_emitted := false


func configure_encounter(config: Dictionary) -> void:
	var phases: Array = config.get("initial_phase_beats", [])
	if phases.size() >= 3:
		initial_phase_beats = [float(phases[0]), float(phases[1]), float(phases[2])]
	reposition_period_beats = float(config.get("reposition_period_beats", reposition_period_beats))
	move_steps_per_beat = float(config.get("move_steps_per_beat", move_steps_per_beat))


func _ready() -> void:
	_build_sprite_frames()
	_body.animation_finished.connect(_on_animation_finished)
	hit_points = max_hit_points
	_body.play(&"anchor")
	hit_points_changed.emit(hit_points, max_hit_points)


func _exit_tree() -> void:
	_clear_resonators()


func _physics_process(delta: float) -> void:
	_hit_flash = maxf(0.0, _hit_flash - delta)
	if is_instance_valid(_body):
		_body.modulate = Color(1.0, 0.48, 0.48) if _hit_flash > 0.0 else Color.WHITE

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
		_combat_metronome.reset()
		_initial_place_index = 0
		_next_volley_beat = initial_phase_beats[2]
		_next_reposition_beat = initial_phase_beats[1] + reposition_period_beats

	_combat_metronome.advance(delta)
	_combat_age = _combat_metronome.elapsed_seconds
	_update_movement(delta)
	_update_resonator_plan()
	_update_animation()


func _update_movement(delta: float) -> void:
	var target := Vector2(
		640.0 + cos(_combat_age * TAU / MOVEMENT_X_PERIOD) * 270.0,
		250.0 + sin(_combat_age * TAU / MOVEMENT_Y_PERIOD) * 105.0
	)
	var offset := target - global_position
	var distance := offset.length()
	if _moving:
		_moving = distance > MOVE_STOP_DISTANCE
	else:
		_moving = distance > MOVE_START_DISTANCE
	velocity = offset.normalized() * METRONOME.speed(move_steps_per_beat) if _moving else Vector2.ZERO
	move_and_slide()
	global_position = global_position.clamp(ARENA_RECT.position, ARENA_RECT.end)
	if velocity.length_squared() > 1.0:
		var target_rotation := velocity.angle() + PI * 0.5
		_visual_root.rotation = lerp_angle(
			_visual_root.rotation,
			target_rotation,
			clampf(delta * TURN_RESPONSE, 0.0, 1.0)
		)


func _update_resonator_plan() -> void:
	var combat_beat := _combat_metronome.beat()
	var initial_sides := [1.0, -1.0]
	while _initial_place_index < 2 and combat_beat + 0.00001 >= initial_phase_beats[_initial_place_index]:
		_place_resonator(_resonator_position(initial_sides[_initial_place_index]))
		_initial_place_index += 1
	if _initial_place_index < 2:
		return
	while combat_beat + 0.00001 >= _next_volley_beat:
		_fire_volley()
		_next_volley_beat += ResonatorGameplayRules.AUTOMATIC_RESONATOR_VOLLEY_BEATS
	while combat_beat + 0.00001 >= _next_reposition_beat:
		var side := 1.0 if _placement_count % 2 == 0 else -1.0
		_place_resonator(_resonator_position(side))
		_next_reposition_beat += reposition_period_beats


func _resonator_position(side: float) -> Vector2:
	var direction := Vector2.DOWN
	if is_instance_valid(player):
		var to_player: Vector2 = player.global_position - global_position
		if to_player.length_squared() > 1.0:
			direction = to_player.normalized()
	var tangent := Vector2(-direction.y, direction.x)
	var target := (
		global_position
		+ direction * (resonator_forward_steps * ResonatorGameplayRules.D)
		+ tangent * (resonator_side_steps * ResonatorGameplayRules.D) * side
	)
	return target.clamp(ARENA_RECT.position, ARENA_RECT.end)


func _place_resonator(target: Vector2) -> void:
	if _active_resonators.size() >= 2:
		var oldest: RedResonator = _active_resonators.pop_front()
		if is_instance_valid(oldest):
			oldest.visible = false
			oldest.queue_free()
	var resonator: RedResonator = RED_RESONATOR_SCENE.instantiate()
	resonator.name = "RahnResonator%d" % (_placement_count + 1)
	resonator.hostile = true
	resonator.global_position = target
	resonator.configure_instance(
		ResonatorInstance.new(
			StringName("rahn-red-%d" % (_placement_count + 1)),
			6,
			&"standard",
			ResonatorInstance.OwnershipState.PLACED,
		),
		-3000 - _placement_count,
		0.0,
	)
	get_parent().add_child(resonator)
	_active_resonators.append(resonator)
	if _audio != null:
		_audio.play_2d(&"resonator.place.enemy", target)
	_placement_count += 1
	_play_action()


func _fire_volley() -> void:
	if not is_instance_valid(wave_manager):
		return
	for resonator in _active_resonators:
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
	_clear_resonators()
	_body.modulate = Color.WHITE
	_body.play(&"defeat")
	defeat_started.emit(self)


func _clear_resonators() -> void:
	for resonator in _active_resonators:
		if is_instance_valid(resonator):
			resonator.visible = false
			resonator.queue_free()
	_active_resonators.clear()


func _play_action() -> void:
	if _defeated or _action_playing:
		return
	_action_playing = true
	_body.play(&"action")


func _update_animation() -> void:
	if _action_playing or _defeated:
		return
	var next := &"move" if _moving else &"anchor"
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
	_add_animation(frames, &"move", MOVE_TEXTURE, 4, 1.0, true)
	_add_animation(frames, &"action", ACTION_TEXTURE, 5, 1.0, false)
	_add_animation(frames, &"defeat", DEFEAT_TEXTURE, 1, 1.0, false)
	_body.sprite_frames = frames


func _add_animation(
	frames: SpriteFrames,
	name: StringName,
	texture: Texture2D,
	frame_count: int,
	duration_beats: float,
	looped: bool
) -> void:
	frames.add_animation(name)
	frames.set_animation_speed(name, float(frame_count) / METRONOME.seconds(duration_beats))
	frames.set_animation_loop(name, looped)
	for index in range(frame_count):
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(Vector2(index * FRAME_SIZE.x, 0.0), FRAME_SIZE)
		frames.add_frame(name, atlas)
