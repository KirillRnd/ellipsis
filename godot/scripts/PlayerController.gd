class_name PlayerController
extends CharacterBody2D

signal crossbar_short_committed(origin: Vector2)
signal crossbar_long_committed(origin: Vector2, direction: Vector2)
signal crossbar_action_started(animation_name: StringName)
signal crossbar_drive_impact(origin: Vector2, direction: Vector2, is_oriented: bool)
signal crossbar_aim_cancelled
signal hit_points_changed(hit_points: int)
signal defeat_started
signal died

enum CrossbarInputState {
	READY,
	PRESSING,
	AIMING,
	RECOVERING,
	CANCELLED,
}

const ARENA_RECT := SceneUiContract.ACTOR_MOVEMENT_RECT
const MOVE_STEPS_PER_BEAT := 2.7
const SPEED := MOVE_STEPS_PER_BEAT * ResonatorGameplayRules.D / ResonatorGameplayRules.T
const DASH_TIME := 0.25 * ResonatorGameplayRules.T
const DASH_DISTANCE := 1.25 * ResonatorGameplayRules.D
const DASH_SPEED := DASH_DISTANCE / DASH_TIME
const DASH_COOLDOWN := ResonatorGameplayRules.T
const INVULNERABLE_TIME := 2.0 * ResonatorGameplayRules.T
const CROSSBAR_HOLD_BEATS := ResonatorGameplayRules.PRY_HOLD_THRESHOLD / ResonatorGameplayRules.T
const DASH_FRAME_OFFSETS := [
	Vector2(4.0, -43.0),
	Vector2(0.0, -18.0),
	Vector2(0.0, -16.0),
]
# В координатах поля, с учётом VisualRoot и смещений атласа. При повороте
# кончик удерживаемой Ковырялки описывает окружность радиуса 57. В первой
# позе рывка опорная окружность у ступней сдвинута назад на 17.
const POSE_RADIUS := 59.0
const DASH_REAR := 17.0
const CROSSBAR_HOLD_THRESHOLD := ResonatorGameplayRules.PRY_HOLD_THRESHOLD
const CROSSBAR_AIM_SPEED_FACTOR := 0.55
const CROSSBAR_HOLD_FRAME := 2
const CROSSBAR_IMPACT_FRAME := 3
const DEFEAT_TIME := ResonatorGameplayRules.T
const ANIMATION_BEATS := {
	&"idle": 2.0,
	&"move": 1.0,
	&"hit": 0.5,
	&"dash": 0.25,
	&"place_resonator": 0.75,
	&"crossbar_aim": 0.75,
	&"crossbar_drive": 0.75,
	&"defeat": 1.0,
}

@onready var _visual_root: Node2D = $VisualRoot
@onready var _crossbar_pivot: Node2D = $VisualRoot/CrossbarPivot
@onready var _body: AnimatedSprite2D = $VisualRoot/Body

var hit_points := 30
var crossbar_enabled := true
var dash_enabled := true
var controls_enabled := true
var gameplay_speed_scale := 1.0
var movement_bounds := ARENA_RECT
var _surface_centers := Rect2()
var timing_period := ResonatorGameplayRules.T
var spatial_step := ResonatorGameplayRules.D
var _dash_time_left := 0.0
var _dash_distance_left := 0.0
var _dash_cooldown := 0.0
var _invulnerable_left := 0.0
var _last_move_dir := Vector2.UP
var _dash_was_down := false
var _base_animation := &"idle"
var _action_animation := &""
var _crossbar_state := CrossbarInputState.READY
var _crossbar_hold_time := 0.0
var _crossbar_was_down := false
var _crossbar_aim_direction := Vector2.UP
var _crossbar_impact_pending := false
var _crossbar_impact_origin := Vector2.ZERO
var _crossbar_impact_direction := Vector2.UP
var _crossbar_impact_is_oriented := false
var _defeated := false
var _defeat_time_left := 0.0
var _death_emitted := false


func _ready() -> void:
	_configure_metronome_animations()
	_body.animation_finished.connect(_on_body_animation_finished)
	_body.frame_changed.connect(_on_body_frame_changed)
	_crossbar_pivot.visible = false
	_body.play(&"idle")
	hit_points_changed.emit(hit_points)


func _configure_metronome_animations() -> void:
	for animation_name in ANIMATION_BEATS:
		if not _body.sprite_frames.has_animation(animation_name):
			continue
		var frames := maxi(1, _body.sprite_frames.get_frame_count(animation_name))
		var duration := float(ANIMATION_BEATS[animation_name]) * timing_period
		_body.sprite_frames.set_animation_speed(animation_name, float(frames) / duration)


func reset_for_encounter(start_position: Vector2, restore_hit_points: bool = true) -> void:
	controls_enabled = true
	if _surface_centers.has_area():
		start_position = start_position.clamp(movement_bounds.position, movement_bounds.end)
	global_position = start_position
	velocity = Vector2.ZERO
	_dash_time_left = 0.0
	_dash_distance_left = 0.0
	_dash_cooldown = 0.0
	_invulnerable_left = 0.0
	_dash_was_down = false
	_action_animation = &""
	_base_animation = &"idle"
	_crossbar_state = CrossbarInputState.READY
	_crossbar_hold_time = 0.0
	_crossbar_was_down = false
	_crossbar_aim_direction = Vector2.UP
	_defeated = false
	_defeat_time_left = 0.0
	_death_emitted = false
	_clear_pending_crossbar_impact()
	if is_instance_valid(_body):
		_body.offset = Vector2.ZERO
		_body.play(&"idle")
	if is_instance_valid(_crossbar_pivot):
		_crossbar_pivot.visible = false
	if restore_hit_points:
		hit_points = 30
		hit_points_changed.emit(hit_points)


func _physics_process(delta: float) -> void:
	var scaled_delta := delta * gameplay_speed_scale
	if _defeated:
		_update_defeat(scaled_delta)
		return
	if not controls_enabled:
		velocity = Vector2.ZERO
		_update_visual_state(Vector2.ZERO)
		return

	_dash_cooldown = maxf(0.0, _dash_cooldown - scaled_delta)
	_invulnerable_left = maxf(0.0, _invulnerable_left - scaled_delta)

	var input_dir := _read_move_input()
	if input_dir.length_squared() > 0.0:
		_last_move_dir = input_dir

	_update_crossbar_input(scaled_delta)

	var dash_down := Input.is_action_pressed("dash")
	var dash_started := (
		dash_enabled
		and dash_down
		and not _dash_was_down
		and _dash_cooldown <= 0.0
		and _crossbar_state != CrossbarInputState.RECOVERING
	)
	if dash_started:
		if _is_crossbar_aim_active():
			_cancel_crossbar_aim()
		_dash_time_left = _dash_time()
		_dash_distance_left = _dash_distance()
		_dash_cooldown = _dash_cooldown_duration()
		play_action(&"dash")
	_dash_was_down = dash_down

	var dash_active := _dash_time_left > 0.0 and _dash_distance_left > 0.0
	if dash_active:
		var dash_step := minf(_dash_speed() * scaled_delta, _dash_distance_left)
		velocity = _last_move_dir * (dash_step / delta) if delta > 0.0 else Vector2.ZERO
		_dash_distance_left = maxf(0.0, _dash_distance_left - dash_step)
		_dash_time_left = maxf(0.0, _dash_time_left - scaled_delta)
	else:
		var move_speed := movement_speed() * gameplay_speed_scale
		if _crossbar_state == CrossbarInputState.AIMING:
			move_speed *= CROSSBAR_AIM_SPEED_FACTOR
		velocity = input_dir * move_speed
	move_and_slide()
	global_position = global_position.clamp(movement_bounds.position, movement_bounds.end)

	_update_visual_state(input_dir)


func set_gameplay_speed_scale(value: float) -> void:
	gameplay_speed_scale = clampf(value, 0.25, 2.5)
	if is_instance_valid(_body):
		_body.speed_scale = gameplay_speed_scale


func configure_timing(period: float, distance_step: float) -> void:
	timing_period = maxf(0.01, period)
	spatial_step = maxf(1.0, distance_step)
	_configure_metronome_animations()
	if is_instance_valid(_body):
		_body.speed_scale = gameplay_speed_scale


func movement_speed() -> float:
	return MOVE_STEPS_PER_BEAT * spatial_step / timing_period


func animation_fps(animation_name: StringName) -> float:
	if not ANIMATION_BEATS.has(animation_name) or not is_instance_valid(_body):
		return 0.0
	var frames := maxi(1, _body.sprite_frames.get_frame_count(animation_name))
	return float(frames) / (float(ANIMATION_BEATS[animation_name]) * timing_period) * gameplay_speed_scale


func _dash_time() -> float:
	return 0.25 * timing_period


func _dash_distance() -> float:
	return 1.25 * spatial_step


func _dash_speed() -> float:
	return _dash_distance() / _dash_time()


func _dash_cooldown_duration() -> float:
	return timing_period


func _invulnerability_time() -> float:
	return 2.0 * timing_period


func _crossbar_hold_threshold() -> float:
	return CROSSBAR_HOLD_BEATS * timing_period


## Край настила относится к рисунку. Проходы, щиты и прочие правила
## ограничивают уже центр игрока, не отнимая радиус фигуры второй раз.
func set_walkable_surface(surface: Rect2, limits: Rect2) -> void:
	_surface_centers = surface.grow(-POSE_RADIUS)
	assert(_surface_centers.has_area(), "Surface too small for the player")
	set_movement_bounds(limits)


func set_movement_bounds(bounds: Rect2) -> void:
	movement_bounds = bounds
	if _surface_centers.has_area():
		movement_bounds = bounds.intersection(_surface_centers)
		assert(movement_bounds.has_area(), "Movement limits outside the walkable surface")
	global_position = global_position.clamp(movement_bounds.position, movement_bounds.end)


func _input(event: InputEvent) -> void:
	if _defeated or not controls_enabled or not crossbar_enabled or get_tree().paused:
		return
	if event.is_action_pressed(&"crossbar"):
		if event is InputEventKey and event.echo:
			return
		_advance_crossbar_input(true, 0.0)
	elif event.is_action_released(&"crossbar"):
		_advance_crossbar_input(false, 0.0)


func _read_move_input() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func _update_crossbar_input(delta: float) -> void:
	var crossbar_down := Input.is_action_pressed("crossbar")
	_advance_crossbar_input(crossbar_down, delta)


func _advance_crossbar_input(crossbar_down: bool, delta: float) -> void:
	if not crossbar_enabled:
		if _is_crossbar_aim_active():
			_cancel_crossbar_aim()
		if _crossbar_state == CrossbarInputState.CANCELLED and not crossbar_down:
			_crossbar_state = CrossbarInputState.READY
		_crossbar_was_down = crossbar_down
		return

	if _crossbar_state == CrossbarInputState.PRESSING and _crossbar_was_down:
		_crossbar_hold_time += delta
		if _crossbar_hold_time >= _crossbar_hold_threshold():
			_crossbar_state = CrossbarInputState.AIMING

	if crossbar_down and not _crossbar_was_down:
		_start_crossbar_aim()
	elif crossbar_down:
		if _is_crossbar_aim_active():
			_hold_crossbar_at_aim_frame()
	elif _crossbar_was_down:
		_release_crossbar()

	_crossbar_was_down = crossbar_down


func _start_crossbar_aim() -> void:
	if _crossbar_state != CrossbarInputState.READY:
		return
	if _dash_time_left > 0.0 or _action_animation != &"":
		return
	_crossbar_state = CrossbarInputState.PRESSING
	_crossbar_hold_time = 0.0
	_clear_pending_crossbar_impact()
	_crossbar_aim_direction = _last_move_dir.normalized() if _last_move_dir.length_squared() > 0.0 else Vector2.UP
	crossbar_action_started.emit(&"crossbar_aim")
	_crossbar_pivot.visible = true
	play_action(&"crossbar_aim", _crossbar_aim_direction)


func _release_crossbar() -> void:
	if _crossbar_state == CrossbarInputState.PRESSING:
		_crossbar_state = CrossbarInputState.RECOVERING
		_queue_crossbar_impact(false)
		_switch_crossbar_animation(&"crossbar_drive")
		crossbar_short_committed.emit(global_position)
	elif _crossbar_state == CrossbarInputState.AIMING:
		_crossbar_state = CrossbarInputState.RECOVERING
		_queue_crossbar_impact(true)
		_resume_body_animation()
		crossbar_long_committed.emit(global_position, _crossbar_aim_direction)
	elif _crossbar_state == CrossbarInputState.CANCELLED:
		_crossbar_state = CrossbarInputState.READY


func _hold_crossbar_at_aim_frame() -> void:
	if not is_instance_valid(_body):
		return
	if _body.animation == &"crossbar_aim" and _body.frame >= CROSSBAR_HOLD_FRAME:
		_body.set_frame_and_progress(CROSSBAR_HOLD_FRAME, 0.0)
		_body.pause()


func _resume_body_animation() -> void:
	if not is_instance_valid(_body):
		return
	var current_frame := _body.frame
	var current_progress := _body.frame_progress
	_body.play(_body.animation)
	_body.set_frame_and_progress(current_frame, current_progress)


func _switch_crossbar_animation(animation_name: StringName) -> void:
	if not is_instance_valid(_body):
		return
	crossbar_action_started.emit(animation_name)
	var current_frame := _body.frame
	var current_progress := _body.frame_progress
	_action_animation = animation_name
	_body.play(animation_name)
	_body.set_frame_and_progress(current_frame, current_progress)


func _queue_crossbar_impact(is_oriented: bool) -> void:
	_crossbar_impact_pending = true
	_crossbar_impact_origin = global_position
	_crossbar_impact_direction = _crossbar_aim_direction
	_crossbar_impact_is_oriented = is_oriented


func _emit_pending_crossbar_impact() -> void:
	if not _crossbar_impact_pending:
		return
	_crossbar_impact_pending = false
	_crossbar_pivot.visible = false
	crossbar_drive_impact.emit(
		_crossbar_impact_origin,
		_crossbar_impact_direction,
		_crossbar_impact_is_oriented,
	)


func _clear_pending_crossbar_impact() -> void:
	_crossbar_impact_pending = false
	_crossbar_impact_origin = Vector2.ZERO
	_crossbar_impact_direction = Vector2.UP
	_crossbar_impact_is_oriented = false


func _is_crossbar_aim_active() -> bool:
	return (
		_crossbar_state == CrossbarInputState.PRESSING
		or _crossbar_state == CrossbarInputState.AIMING
	)


func _cancel_crossbar_aim() -> void:
	if not _is_crossbar_aim_active():
		return
	_crossbar_state = CrossbarInputState.CANCELLED
	_crossbar_hold_time = 0.0
	_crossbar_pivot.visible = false
	crossbar_aim_cancelled.emit()


func take_hit(amount: int = 1) -> void:
	if _defeated or is_invulnerable():
		return
	if _is_crossbar_aim_active():
		_cancel_crossbar_aim()
	elif _crossbar_state == CrossbarInputState.RECOVERING:
		_crossbar_state = CrossbarInputState.READY
		_crossbar_hold_time = 0.0
		_clear_pending_crossbar_impact()
		_crossbar_pivot.visible = false
	hit_points = max(0, hit_points - amount)
	_invulnerable_left = _invulnerability_time()
	hit_points_changed.emit(hit_points)
	if hit_points <= 0:
		_start_defeat()
	else:
		play_action(&"hit")


func _start_defeat() -> void:
	_defeated = true
	_defeat_time_left = timing_period
	_death_emitted = false
	velocity = Vector2.ZERO
	_dash_time_left = 0.0
	_dash_distance_left = 0.0
	_crossbar_state = CrossbarInputState.READY
	_crossbar_hold_time = 0.0
	_crossbar_was_down = false
	_clear_pending_crossbar_impact()
	_crossbar_pivot.visible = false
	_action_animation = &"defeat"
	_body.offset = Vector2.ZERO
	_body.modulate = Color.WHITE
	_body.play(&"defeat")
	defeat_started.emit()


func _update_defeat(delta: float) -> void:
	velocity = Vector2.ZERO
	_defeat_time_left = maxf(0.0, _defeat_time_left - delta)
	if _defeat_time_left <= 0.0 and not _death_emitted:
		_death_emitted = true
		died.emit()


func is_invulnerable() -> bool:
	return _defeated or _invulnerable_left > 0.0


func is_defeated() -> bool:
	return _defeated


func get_crossbar_readiness() -> float:
	if not crossbar_enabled or _defeated:
		return 0.0
	if _crossbar_state in [
		CrossbarInputState.READY,
		CrossbarInputState.PRESSING,
		CrossbarInputState.AIMING,
	]:
		return 1.0
	if _crossbar_state != CrossbarInputState.RECOVERING or not is_instance_valid(_body):
		return 0.0
	var frame_count := _body.sprite_frames.get_frame_count(_body.animation)
	if frame_count <= 1:
		return 0.0
	return clampf(
		(float(_body.frame) + _body.frame_progress) / float(frame_count - 1),
		0.0,
		1.0
	)


func play_action(animation_name: StringName, facing_direction: Vector2 = Vector2.ZERO) -> void:
	if not is_instance_valid(_body):
		return
	if not _body.sprite_frames.has_animation(animation_name):
		return
	if (
		_crossbar_state != CrossbarInputState.READY
		and not animation_name in [&"crossbar_aim", &"crossbar_drive", &"dash", &"hit", &"defeat"]
	):
		return
	if facing_direction.length_squared() > 0.0:
		_last_move_dir = facing_direction.normalized()
		_update_visual_rotation()
	_action_animation = animation_name
	_body.play(animation_name)
	if animation_name == &"dash":
		_update_dash_frame_offset()
	else:
		_body.offset = Vector2.ZERO


func _update_visual_state(input_dir: Vector2) -> void:
	if not is_instance_valid(_visual_root) or not is_instance_valid(_body):
		return
	_update_visual_rotation()
	var blink := is_invulnerable() and int(Time.get_ticks_msec() / 80) % 2 == 0
	_body.modulate.a = 0.45 if blink else 1.0
	_base_animation = &"move" if input_dir.length_squared() > 0.0 or _dash_time_left > 0.0 else &"idle"
	if _action_animation == &"" and _body.animation != _base_animation:
		_body.play(_base_animation)


func _update_visual_rotation() -> void:
	_visual_root.rotation = _last_move_dir.angle() + PI * 0.5
	if _body.animation == &"dash" and _body.frame == 0:
		_update_dash_frame_offset()


func _on_body_animation_finished() -> void:
	if _defeated:
		return
	if _action_animation == &"":
		return
	if _action_animation in [&"crossbar_aim", &"crossbar_drive"]:
		_emit_pending_crossbar_impact()
		_crossbar_state = CrossbarInputState.READY
		_crossbar_hold_time = 0.0
		_crossbar_pivot.visible = false
	_action_animation = &""
	_body.offset = Vector2.ZERO
	_body.play(_base_animation)


func _on_body_frame_changed() -> void:
	if _body.animation == &"dash":
		_update_dash_frame_offset()
	elif _crossbar_state == CrossbarInputState.AIMING:
		_hold_crossbar_at_aim_frame()
	elif (
		_crossbar_state == CrossbarInputState.RECOVERING
		and _body.animation in [&"crossbar_aim", &"crossbar_drive"]
		and _body.frame >= CROSSBAR_IMPACT_FRAME
	):
		_emit_pending_crossbar_impact()


func _update_dash_frame_offset() -> void:
	var frame_index := clampi(_body.frame, 0, DASH_FRAME_OFFSETS.size() - 1)
	_body.offset = DASH_FRAME_OFFSETS[frame_index]
	if frame_index != 0 or not _surface_centers.has_area():
		return
	# При рывке от борта или развороте у угла подбираем ступни в пределах
	# настила. Траектория, скорость, опора и точка удара остаются прежними.
	var rear := global_position + Vector2.DOWN.rotated(_visual_root.rotation) * DASH_REAR
	var shift := rear.clamp(_surface_centers.position, _surface_centers.end) - rear
	_body.offset += shift.rotated(-_visual_root.rotation) / _visual_root.scale
