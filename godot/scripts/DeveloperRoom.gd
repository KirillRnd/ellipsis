extends Control

const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const SceneCatalog := preload("res://scripts/developer/SceneCatalog.gd")
const MAIN_MENU_SCENE := "res://scenes/MainMenu.tscn"
const PLAYER_SCENE := preload("res://scenes/Player.tscn")
const MAX_RESONATORS := ResonatorGameplayRules.LABORATORY_RESONATOR_LIMIT
const CASCADE_PERIOD := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL
const PRY_HOLD_THRESHOLD := ResonatorGameplayRules.PRY_HOLD_THRESHOLD
const ARENA_RECT := SceneUiContract.DEVELOPER_PLAYFIELD_RECT
const BASE_BPM := 60.0 / ResonatorGameplayRules.T
const MIN_BPM := 30.0
const MAX_BPM := 240.0
const DEFAULT_BPM := 72.0
const MIN_GRID_STEP := 8.0
const MAX_GRID_STEP := 64.0
const DEFAULT_GRID_STEP := 24.0
const MIN_DISTANCE_STEP := 24.0
const MAX_DISTANCE_STEP := 120.0
const DEFAULT_DISTANCE_STEP := 72.0
const PRESETS := [
	{"pair": Vector2i(0, 0), "positions": [Vector2(0.30, 0.55), Vector2(0.70, 0.55)], "angles": [0.0, PI]},
	{"pair": Vector2i(0, 1), "positions": [Vector2(0.30, 0.55), Vector2(0.70, 0.55)], "angles": [0.0, PI]},
	{"pair": Vector2i(1, 1), "positions": [Vector2(0.30, 0.55), Vector2(0.70, 0.55)], "angles": [0.0, PI]},
	{"pair": Vector2i(1, 2), "positions": [Vector2(0.30, 0.55), Vector2(0.70, 0.55)], "angles": [0.0, PI]},
	{"pair": Vector2i(2, 2), "positions": [Vector2(0.43, 0.55), Vector2(0.57, 0.55)], "angles": [0.0, PI]},
	{"pair": Vector2i(2, 3), "positions": [Vector2(0.64, 0.48), Vector2(0.36, 0.58)], "angles": [PI, -0.20]},
	{"pair": Vector2i(3, 3), "positions": [Vector2(0.38, 0.62), Vector2(0.62, 0.62)], "angles": [-0.12, PI + 0.12]},
	{"pair": Vector2i(3, 4), "positions": [Vector2(0.64, 0.52), Vector2(0.36, 0.52)], "angles": [PI, 0.0]},
	{"pair": Vector2i(4, 4), "positions": [Vector2(0.34, 0.72), Vector2(0.66, 0.72)], "angles": [-0.959931, -2.181662]},
	{"pair": Vector2i(4, 5), "positions": [Vector2(0.34, 0.72), Vector2(0.66, 0.72)], "angles": [-1.047198, -2.094395]},
	{"pair": Vector2i(5, 5), "positions": [Vector2(0.36, 0.68), Vector2(0.64, 0.68)], "angles": [-0.488692, -2.059489]},
	{"pair": Vector2i(5, 6), "positions": [Vector2(0.30, 0.66), Vector2(0.70, 0.50)], "angles": [-0.610865, 0.0]},
	{"pair": Vector2i(6, 6), "positions": [Vector2(0.30, 0.55), Vector2(0.70, 0.55)], "angles": [0.0, PI]},
]

var _settings
var _language := "ru"
var _selected_color := 0
var _next_source_id := 1
var _gameplay_mode := true
var _resonators: Array[DeveloperResonator] = []
var _placement_queue := ResonatorPlacementQueue.new()
var _runtime := ResonanceRuntime.new()
var _runtime_snapshot := {}
var _render_commands: Array[Dictionary] = []
var _effects := DeveloperResonanceEffects.new()
var _effect_commands: Array[Dictionary] = []
var _cursor_position := ARENA_RECT.get_center()
var _simulation_paused := false
var _cascade_enabled := false
var _cascade_metronome := GameplayMetronome.new()
var _next_cascade_beat := 1.0
var _volley_was_down := false
var _volley_active := false
var _volley_cooldown := 0.0
var _place_was_down := false
var _place_aim_active := false
var _place_hold_time := 0.0
var _place_cooldown := 0.0
var _place_origin := Vector2.ZERO
var _place_pointer_origin := Vector2.ZERO
var _placement_angle := 0.0
var _last_line_angle := 0.0
var _pry_was_down := false
var _pry_hold_time := 0.0
var _pry_origin := Vector2.ZERO
var _selected_preset := -1
var _bpm := DEFAULT_BPM
var _grid_step := DEFAULT_GRID_STEP
var _distance_step := DEFAULT_DISTANCE_STEP
var _player_speed_scale := 1.0
var _last_resonance_count := 0
var _last_pair_types := {}
var _last_geometry_usec := 0

var _title_label: Label
var _selected_label: Label
var _count_label: Label
var _stats_label: Label
var _pause_button: Button
var _cascade_button: Button
var _mode_button: Button
var _clear_button: Button
var _settings_button: Button
var _back_button: Button
var _preset_menu: MenuButton
var _catalog_button: Button
var _checkpoints_button: Button
var _catalog: SceneCatalog
var _catalog_layer: CanvasLayer
var _ability_hud: AbilityHud
var _gameplay_diag_label: Label
var _prying_tool_visual: DeveloperResonator
var _player: PlayerController
var _bpm_label: Label
var _bpm_slider: HSlider
var _grid_label: Label
var _grid_slider: HSlider
var _distance_label: Label
var _distance_slider: HSlider
var _player_speed_label: Label
var _player_speed_slider: HSlider
var _color_buttons: Array[Button] = []


func _ready() -> void:
	_scene_ui().configure(SceneUiContract.SceneType.DEVELOPER, "DEV.1", "ЛАБОРАТОРИЯ")
	_settings = get_node_or_null("/root/Settings")
	if is_instance_valid(_settings):
		_settings.set_menu_button_visible(false)
		_language = _settings.current_language
		_settings.language_changed.connect(_on_language_changed)
	_build_prying_tool_visual()
	_build_player()
	_build_ui()
	_runtime.distance_scale = _distance_scale()
	_runtime.rebuild_snapshot(ARENA_RECT)
	_runtime_snapshot = _runtime.snapshot()
	_rebuild_render_model()
	_refresh_text()
	_update_gameplay_hud()
	if get_node("/root/ScenePreview").returning():
		_open_catalog()
	queue_redraw()


func _scene_ui() -> SceneUiRuntime:
	return get_node("/root/SceneUI") as SceneUiRuntime


func _exit_tree() -> void:
	if is_instance_valid(_catalog):
		var ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
		if ui != null: ui.show()
	_runtime.finish_async_work()


func _open_catalog(checkpoints := false) -> void:
	if is_instance_valid(_catalog) or _settings_open(): return
	_cancel_place_input()
	_advance_volley_input(false)
	_scene_ui().hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	# Keep every world item (including elevated character parts) below the
	# picker, without changing draw order or state in the suspended lab.
	_catalog_layer = CanvasLayer.new()
	_catalog_layer.name = "SceneCatalogLayer"
	_catalog_layer.layer = 500
	add_child(_catalog_layer)
	_catalog = SceneCatalog.new()
	_catalog.process_mode = Node.PROCESS_MODE_PAUSABLE
	_catalog.dismissed.connect(_close_catalog)
	_catalog_layer.add_child(_catalog)
	var saved: Dictionary = get_node("/root/ScenePreview").selection
	if checkpoints and saved.get("group") != "saves":
		saved = {"group": "saves"}
	_catalog.open(saved)


func _close_catalog() -> void:
	_catalog_layer.queue_free()
	_catalog_layer = null
	_catalog = null
	process_mode = Node.PROCESS_MODE_INHERIT
	_scene_ui().show()


func _process(delta: float) -> void:
	_track_mouse_cursor()
	var scaled_delta := _scaled_simulation_delta(delta)
	if not _simulation_paused:
		_volley_cooldown = maxf(0.0, _volley_cooldown - scaled_delta)
		_place_cooldown = maxf(0.0, _place_cooldown - scaled_delta)
		_advance_place_input(Input.is_action_pressed("place_resonator"), delta)
		_advance_volley_input(Input.is_action_pressed("resonator_volley"))
		if _cascade_enabled:
			_advance_cascade_metronome(scaled_delta)
		_runtime.advance(scaled_delta, ARENA_RECT)
	else:
		_cancel_place_input()
		_advance_volley_input(false)
	_runtime_snapshot = _runtime.snapshot()
	_sync_prying_tool_visual()
	_effects.consume(_runtime.drain_events())
	_effect_commands = _effects.drain_commands()
	_rebuild_render_model()
	_update_stats()
	_update_gameplay_hud()
	queue_redraw()


func _scaled_simulation_delta(delta: float) -> float:
	return maxf(0.0, delta) * _bpm / BASE_BPM


func _advance_cascade_metronome(delta: float) -> void:
	_cascade_metronome.advance(delta)
	var current_beat := _cascade_metronome.beat()
	while current_beat + 0.00001 >= _next_cascade_beat:
		var subframe_age := GameplayMetronome.seconds(maxf(0.0, current_beat - _next_cascade_beat))
		_fire_cascade_step(subframe_age)
		_next_cascade_beat += 1.0


func _reset_cascade_metronome(immediate: bool) -> void:
	_cascade_metronome.reset(1.0 if immediate else 0.0)
	_next_cascade_beat = 1.0


func _input(event: InputEvent) -> void:
	if _settings_open():
		return
	if event is InputEventKey and event.keycode in [KEY_F6, KEY_F7] and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		_open_catalog(event.keycode == KEY_F7)
		return
	if event is InputEventMouseMotion:
		_update_cursor_from_pointer(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		_cursor_position = _clamp_to_arena(event.position)
		if ARENA_RECT.has_point(event.position):
			_place_resonator(_cursor_position)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("dev_color_previous"):
		_select_color(wrapi(_selected_color - 1, 0, ResonanceCatalog.COLORS.size()))
	elif event.is_action_pressed("dev_color_next"):
		_select_color(wrapi(_selected_color + 1, 0, ResonanceCatalog.COLORS.size()))
	elif event.is_action_pressed("dev_remove_last"):
		_remove_last_resonator()
	elif event.is_action_pressed("dev_clear"):
		_clear_room()
	elif event.is_action_pressed("dev_toggle_simulation"):
		_toggle_simulation()
	elif event.is_action_pressed("dev_slower"):
		_set_bpm(_bpm - 5.0)
	elif event.is_action_pressed("dev_faster"):
		_set_bpm(_bpm + 5.0)


func _track_mouse_cursor() -> void:
	_update_cursor_from_pointer(get_viewport().get_mouse_position())


func _update_cursor_from_pointer(pointer_position: Vector2) -> void:
	if not ARENA_RECT.has_point(pointer_position):
		return
	var next_position := _clamp_to_arena(pointer_position)
	if _cursor_position.is_equal_approx(next_position):
		return
	_cursor_position = next_position
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.010, 0.014, 0.021), true)
	draw_rect(ARENA_RECT, Color(0.020, 0.027, 0.038), true)
	draw_rect(ARENA_RECT, Color(0.42, 0.50, 0.61, 0.82), false, 2.0)
	_draw_grid()
	DeveloperResonanceRenderer.draw(self, _render_commands)
	_draw_cursor()


func _draw_grid() -> void:
	var step := maxi(1, int(roundf(_grid_step)))
	for x in range(int(ARENA_RECT.position.x) + step, int(ARENA_RECT.end.x), step):
		var x_line_index := int((x - int(ARENA_RECT.position.x)) / step)
		var x_major := x_line_index % 4 == 0
		draw_line(Vector2(x, ARENA_RECT.position.y), Vector2(x, ARENA_RECT.end.y), Color(0.46, 0.57, 0.70, 0.18 if x_major else 0.08), 1.0)
	for y in range(int(ARENA_RECT.position.y) + step, int(ARENA_RECT.end.y), step):
		var y_line_index := int((y - int(ARENA_RECT.position.y)) / step)
		var y_major := y_line_index % 4 == 0
		draw_line(Vector2(ARENA_RECT.position.x, y), Vector2(ARENA_RECT.end.x, y), Color(0.46, 0.57, 0.70, 0.18 if y_major else 0.08), 1.0)


func _rebuild_render_model() -> void:
	_render_commands = DeveloperResonanceGeometry.build_snapshot(_runtime_snapshot, ARENA_RECT)


func _draw_cursor() -> void:
	var color: Color = ResonanceCatalog.color_spec(_selected_color)["color"]
	var preview_position := _placement_preview_position()
	var half_step := _grid_step * 0.5
	draw_rect(Rect2(preview_position - Vector2.ONE * half_step, Vector2.ONE * _grid_step), Color(color, 0.08), true)
	draw_line(_cursor_position, preview_position, Color(color, 0.55), 1.5, true)
	draw_circle(preview_position, 4.0, Color.WHITE)
	if _gameplay_mode:
		draw_circle(preview_position, 22.0, Color(color, 0.08))
		draw_arc(preview_position, 22.0, 0.0, TAU, 32, Color(color, 0.42), 1.0, true)
	if not _gameplay_mode or _is_directional_color(_selected_color):
		draw_circle(_cursor_position, 14.0, Color(color, 0.08))
		draw_arc(_cursor_position, 14.0, 0.0, TAU, 32, Color(color, 0.88), 2.0, true)
		draw_line(_cursor_position - Vector2(20, 0), _cursor_position + Vector2(20, 0), Color(color, 0.62), 1.0)
		draw_line(_cursor_position - Vector2(0, 20), _cursor_position + Vector2(0, 20), Color(color, 0.62), 1.0)
	if _pry_was_down:
		var pry_color := Color(0.84, 0.86, 0.88, 0.90)
		draw_circle(_pry_origin, 5.0, pry_color)
	if _gameplay_mode and _is_directional_color(_selected_color):
		var origin := _place_origin if _place_aim_active else preview_position
		var normal := Vector2.from_angle(_line_preview_angle())
		var tangent := Vector2(-normal.y, normal.x)
		draw_line(origin - tangent * 54.0, origin + tangent * 54.0, Color(color, 0.88), 3.0, true)
		draw_line(origin, origin + normal * 42.0, Color.WHITE, 2.0, true)


func _advance_place_input(place_down: bool, delta: float) -> void:
	if place_down and not _place_was_down:
		_place_hold_time = 0.0
		if _gameplay_mode and _place_cooldown > 0.0:
			_place_aim_active = false
		elif _gameplay_mode and _is_directional_color(_selected_color):
			_place_aim_active = true
			_place_origin = _placement_preview_position()
			_place_pointer_origin = _cursor_position
			_placement_angle = _idle_line_angle()
		elif _place_resonator(_cursor_position) and _gameplay_mode:
			_place_cooldown = ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN
	elif place_down and _place_aim_active:
		_place_hold_time += delta
		_update_placement_angle_from_cursor()
	elif _place_was_down and _place_aim_active:
		_update_placement_angle_from_cursor()
		if _place_resonator(_place_origin, _placement_angle):
			_last_line_angle = _placement_angle
			_place_cooldown = ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN
		_place_aim_active = false
	_place_was_down = place_down


func _update_placement_angle_from_cursor() -> void:
	var aim := _cursor_position - _place_pointer_origin
	if aim.length() >= ResonatorGameplayRules.LINE_AIM_MIN_DISTANCE:
		_placement_angle = aim.angle()


func _idle_line_angle() -> float:
	var radial_aim := _cursor_position - ARENA_RECT.get_center()
	if radial_aim.length() >= ResonatorGameplayRules.LINE_AIM_MIN_DISTANCE:
		return radial_aim.angle()
	return _last_line_angle


func _line_preview_angle() -> float:
	return _placement_angle if _place_aim_active else _idle_line_angle()


func _cancel_place_input() -> void:
	_place_was_down = false
	_place_aim_active = false
	_place_hold_time = 0.0
	_place_pointer_origin = Vector2.ZERO


func _placement_preview_position() -> Vector2:
	return _snap_position(_cursor_position)


func _snap_position(point: Vector2) -> Vector2:
	return ResonatorGameplayRules.snap_position(
		point,
		ARENA_RECT,
		ResonatorGameplayRules.PLACEMENT_MARGIN,
		_grid_step
	)


func _is_directional_color(color_index: int) -> bool:
	return String(ResonanceCatalog.color_spec(color_index)["geometry"]) == "line"


func _advance_prying_input(pry_down: bool, delta: float) -> void:
	if pry_down and not _pry_was_down:
		_runtime.clear_prying_tools()
		_pry_origin = _cursor_position
		_pry_hold_time = 0.0
	elif pry_down:
		_pry_hold_time += delta
	elif _pry_was_down:
		_runtime.deploy_prying_tool(
			_pry_origin,
			_pry_hold_time >= PRY_HOLD_THRESHOLD,
			ARENA_RECT
		)
	_pry_was_down = pry_down
	_sync_prying_tool_visual()


func _build_prying_tool_visual() -> void:
	_prying_tool_visual = DeveloperResonator.new()
	_prying_tool_visual.name = "DeveloperPryingToolVisual"
	_prying_tool_visual.configure_neutral()
	_prying_tool_visual.effect_radius = ResonatorGameplayRules.PRY_CONTACT_RADIUS * _distance_scale()
	_prying_tool_visual.visible = false
	add_child(_prying_tool_visual)


func _build_player() -> void:
	_player = PLAYER_SCENE.instantiate() as PlayerController
	_player.name = "DeveloperColorless"
	add_child(_player)
	_player.set_movement_bounds(ARENA_RECT.grow(-24.0))
	_player.global_position = ARENA_RECT.get_center()
	_sync_player_timing()
	_player.set_gameplay_speed_scale(_player_speed_scale)
	_player.crossbar_short_committed.connect(_on_player_crossbar_short)
	_player.crossbar_long_committed.connect(_on_player_crossbar_long)


func _on_player_crossbar_short(origin: Vector2) -> void:
	_deploy_player_prying_tool(origin, false)


func _on_player_crossbar_long(origin: Vector2, direction: Vector2) -> void:
	_deploy_player_prying_tool(origin + direction.normalized() * 32.0, true)


func _deploy_player_prying_tool(contact: Vector2, long_deployment: bool) -> void:
	_runtime.deploy_prying_tool(contact.clamp(ARENA_RECT.position, ARENA_RECT.end), long_deployment, ARENA_RECT)
	_sync_prying_tool_visual()


func _sync_prying_tool_visual() -> void:
	if not is_instance_valid(_prying_tool_visual):
		return
	if _pry_was_down:
		_prying_tool_visual.visible = true
		_prying_tool_visual.position = _pry_origin
		_prying_tool_visual.configure_neutral()
		_prying_tool_visual.effect_radius = ResonatorGameplayRules.PRY_CONTACT_RADIUS * _distance_scale()
		return
	if _runtime.prying_tools.is_empty():
		_prying_tool_visual.visible = false
		return
	var tool: Dictionary = _runtime.prying_tools[-1]
	_prying_tool_visual.visible = true
	_prying_tool_visual.position = Vector2(tool["contact"])
	_prying_tool_visual.configure_neutral()
	_prying_tool_visual.effect_radius = ResonatorGameplayRules.PRY_CONTACT_RADIUS * _distance_scale()


func _place_resonator(pointer_position: Vector2, angle_override: float = INF) -> bool:
	var fallback_angle := (pointer_position - ARENA_RECT.get_center()).angle()
	if pointer_position.distance_to(ARENA_RECT.get_center()) < 24.0:
		fallback_angle = float(_next_source_id) * 0.91
	var front_angle := angle_override if not is_inf(angle_override) else fallback_angle
	if _gameplay_mode and _is_directional_color(_selected_color) and is_inf(angle_override):
		front_angle = _last_line_angle
	var placement_position := _snap_position(pointer_position)
	var request := ResonatorGameplayRules.placement_request(
		_selected_color,
		placement_position,
		front_angle,
		ARENA_RECT,
		false
	)
	var position := Vector2(request["position"])
	if not ARENA_RECT.grow(-ResonatorGameplayRules.PLACEMENT_MARGIN).has_point(position):
		return false
	_selected_preset = -1
	var instance := ResonatorInstance.new(
		StringName("dev-%d" % _next_source_id),
		_selected_color,
		StringName("dev-sibling-%d" % ((_next_source_id - 1) % 3))
	)
	var removed := _placement_queue.place(instance, _next_source_id, position, float(request["front_angle"]))
	if not removed.is_empty():
		var oldest: DeveloperResonator = _resonators.pop_front()
		# Gameplay FIFO removes the placed source, not fronts it already emitted.
		# Laboratory source removal keeps its explicit cleanup semantics.
		if not _gameplay_mode:
			_remove_waves_for_source(oldest.sequence_id)
		oldest.queue_free()
	_spawn_resonator(instance, position, float(request["front_angle"]))
	_refresh_preset_menu()
	return true


func _resonator_limit() -> int:
	return ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT if _gameplay_mode else ResonatorGameplayRules.LABORATORY_RESONATOR_LIMIT


func _spawn_resonator(instance: ResonatorInstance, position: Vector2, angle: float) -> void:
	var source := DeveloperResonator.new()
	source.position = position
	source.configure_instance(instance, _next_source_id, angle)
	source.effect_radius = ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS * _distance_scale()
	_next_source_id += 1
	add_child(source)
	move_child(source, 0)
	_resonators.append(source)
	_update_stats()


func _load_preset(index: int) -> void:
	if index < 0 or index >= PRESETS.size():
		return
	if _gameplay_mode:
		_gameplay_mode = false
		_apply_mode_visibility()
	_clear_room()
	_selected_preset = index
	var preset: Dictionary = PRESETS[index]
	var pair: Vector2i = preset["pair"]
	var colors := [pair.x, pair.y]
	for source_index in range(2):
		var normalized: Vector2 = preset["positions"][source_index]
		var position := ARENA_RECT.position + normalized * ARENA_RECT.size
		var instance := ResonatorInstance.new(StringName("dev-%d" % _next_source_id), colors[source_index])
		_placement_queue.place(instance, _next_source_id, position, float(preset["angles"][source_index]))
		_spawn_resonator(instance, position, float(preset["angles"][source_index]))
	_selected_color = pair.y
	for button_index in range(_color_buttons.size()):
		_color_buttons[button_index].button_pressed = button_index == _selected_color
	_reset_cascade_metronome(_cascade_enabled)
	_refresh_text()
	queue_redraw()


func _fire_volley() -> void:
	for source in _resonators:
		source.trigger()
	_runtime.fire_volley(_resonator_specs())


func _fire_cascade_step(initial_age: float = 0.0) -> void:
	for source in _resonators:
		source.trigger()
	_runtime.fire_volley(_resonator_specs(), true, initial_age)


func _advance_volley_input(volley_down: bool) -> void:
	if not volley_down:
		if _volley_was_down:
			_runtime.remove_persistent_waves()
		_volley_active = false
		_volley_was_down = false
		return
	if not _volley_was_down:
		_volley_active = not _resonators.is_empty()
		if _volley_active:
			_fire_volley()
			_volley_cooldown = CASCADE_PERIOD
	elif _volley_active and _volley_cooldown <= 0.0:
		if _resonators.is_empty():
			_volley_active = false
		else:
			_fire_cascade_step()
			_volley_cooldown += CASCADE_PERIOD
	_volley_was_down = true


func _resonator_specs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for source in _resonators:
		if not is_instance_valid(source):
			continue
		result.append(source.resonator_instance.runtime_spec(source.sequence_id, source.position, source.front_angle))
	return result


func _remove_last_resonator() -> void:
	if _resonators.is_empty():
		return
	var source: DeveloperResonator = _resonators.pop_back()
	_placement_queue.remove_newest()
	_remove_waves_for_source(source.sequence_id)
	source.queue_free()
	_update_stats()


func _remove_waves_for_source(source_id: int) -> void:
	_runtime.remove_waves_for_source(source_id)


func _clear_room() -> void:
	for source in _resonators:
		source.queue_free()
	_resonators.clear()
	_placement_queue.clear()
	_placement_queue.limit = _resonator_limit()
	_next_source_id = 1
	_runtime.clear()
	_runtime_snapshot = _runtime.snapshot()
	_rebuild_render_model()
	_effects.clear()
	_effect_commands.clear()
	_volley_active = false
	_volley_was_down = false
	_volley_cooldown = 0.0
	_place_cooldown = 0.0
	_cancel_place_input()
	_pry_was_down = false
	_pry_hold_time = 0.0
	_sync_prying_tool_visual()
	_update_stats()


func _select_color(index: int) -> void:
	_selected_color = clampi(index, 0, ResonanceCatalog.COLORS.size() - 1)
	for button_index in range(_color_buttons.size()):
		_color_buttons[button_index].button_pressed = button_index == _selected_color
	_refresh_text()
	queue_redraw()


func _toggle_simulation() -> void:
	_simulation_paused = not _simulation_paused
	_refresh_text()


func _toggle_cascade() -> void:
	_cascade_enabled = not _cascade_enabled
	_reset_cascade_metronome(_cascade_enabled)
	if not _cascade_enabled:
		_runtime.remove_persistent_waves()
	_refresh_text()


func _toggle_mode() -> void:
	_set_gameplay_mode(not _gameplay_mode)


func _set_gameplay_mode(enabled: bool) -> void:
	if _gameplay_mode == enabled:
		_apply_mode_visibility()
		_refresh_text()
		return
	_gameplay_mode = enabled
	_cascade_enabled = false
	_reset_cascade_metronome(false)
	_clear_room()
	_apply_mode_visibility()
	_refresh_text()
	_update_gameplay_hud()
	queue_redraw()


func _apply_mode_visibility() -> void:
	if is_instance_valid(_preset_menu):
		_preset_menu.visible = not _gameplay_mode
	if is_instance_valid(_cascade_button):
		_cascade_button.visible = not _gameplay_mode
	if is_instance_valid(_ability_hud):
		_ability_hud.set_scene_local_visible(_gameplay_mode)


func _set_bpm(value: float) -> void:
	_bpm = clampf(value, MIN_BPM, MAX_BPM)
	if is_instance_valid(_bpm_slider) and not is_equal_approx(float(_bpm_slider.value), _bpm):
		_bpm_slider.set_value_no_signal(_bpm)
	_sync_player_timing()
	_refresh_text()


func _set_grid_step(value: float) -> void:
	_grid_step = clampf(value, MIN_GRID_STEP, MAX_GRID_STEP)
	if is_instance_valid(_grid_slider) and not is_equal_approx(float(_grid_slider.value), _grid_step):
		_grid_slider.set_value_no_signal(_grid_step)
	_refresh_text()
	queue_redraw()


func _set_distance_step(value: float) -> void:
	_distance_step = clampf(value, MIN_DISTANCE_STEP, MAX_DISTANCE_STEP)
	if is_instance_valid(_distance_slider) and not is_equal_approx(float(_distance_slider.value), _distance_step):
		_distance_slider.set_value_no_signal(_distance_step)
	_runtime.distance_scale = _distance_scale()
	_runtime.clear()
	_runtime_snapshot = _runtime.snapshot()
	_effects.clear()
	_effect_commands.clear()
	for source in _resonators:
		source.effect_radius = ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS * _distance_scale()
	if is_instance_valid(_prying_tool_visual):
		_prying_tool_visual.effect_radius = ResonatorGameplayRules.PRY_CONTACT_RADIUS * _distance_scale()
	_sync_prying_tool_visual()
	_sync_player_timing()
	_refresh_text()
	_rebuild_render_model()
	queue_redraw()


func _distance_scale() -> float:
	return _distance_step / ResonatorGameplayRules.D


func _sync_player_timing() -> void:
	if not is_instance_valid(_player):
		return
	_player.configure_timing(60.0 / _bpm, _distance_step)


func _set_player_speed(value: float) -> void:
	_player_speed_scale = clampf(value, 0.25, 2.5)
	if is_instance_valid(_player_speed_slider) and not is_equal_approx(float(_player_speed_slider.value), _player_speed_scale):
		_player_speed_slider.set_value_no_signal(_player_speed_scale)
	if is_instance_valid(_player):
		_player.set_gameplay_speed_scale(_player_speed_scale)
	_refresh_text()


func _build_ui() -> void:
	var side := Panel.new()
	side.name = "DeveloperPanel"
	side.position = SceneUiContract.DEVELOPER_PANEL_RECT.position
	side.size = SceneUiContract.DEVELOPER_PANEL_RECT.size
	MenuSkin.mount(side, 10)
	add_child(side)

	_title_label = _label(Vector2(14, 13), Vector2(198, 40), 14)
	MenuSkin.title(_title_label, 1)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_title_label)
	_selected_label = _label(Vector2(14, 53), Vector2(198, 24), 14)
	_selected_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_selected_label)

	for index in range(ResonanceCatalog.COLORS.size()):
		var spec := ResonanceCatalog.color_spec(index)
		var button := Button.new()
		button.name = "%sColorButton" % spec["id"]
		button.position = Vector2(18, 82 + index * 39)
		button.size = Vector2(190, 34)
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size", 14)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(spec["color"], 0.20)
		style.border_color = Color(spec["color"], 0.82)
		style.set_border_width_all(1)
		style.set_corner_radius_all(5)
		MenuSkin.button(button)
		button.add_theme_stylebox_override("normal", style)
		var selected := MenuSkin.inset(Color(spec["color"], 0.53), MenuSkin.GOLD, 2)
		button.add_theme_stylebox_override("pressed", selected)
		button.add_theme_stylebox_override("hover_pressed", selected)
		button.pressed.connect(_select_color.bind(index))
		side.add_child(button)
		_color_buttons.append(button)

	_count_label = _label(Vector2(14, 351), Vector2(198, 19), 13)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_count_label)
	_stats_label = _label(Vector2(14, 370), Vector2(198, 32), 11)
	_stats_label.add_theme_constant_override("line_spacing", 0)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_stats_label)

	_cascade_button = _button(Vector2(18, 404), Vector2(190, 30), _toggle_cascade)
	_cascade_button.name = "ContinuousCascadeButton"
	side.add_child(_cascade_button)
	_pause_button = _button(Vector2(18, 438), Vector2(190, 30), _toggle_simulation)
	_pause_button.name = "PauseSimulationButton"
	side.add_child(_pause_button)

	_bpm_label = _label(Vector2(18, 470), Vector2(190, 18), 11)
	side.add_child(_bpm_label)
	_bpm_slider = _slider(Vector2(18, 487), Vector2(190, 18), MIN_BPM, MAX_BPM, 1.0, _bpm, _set_bpm)
	_bpm_slider.name = "MetronomeBpmSlider"
	side.add_child(_bpm_slider)
	_grid_label = _label(Vector2(18, 505), Vector2(190, 18), 11)
	side.add_child(_grid_label)
	_grid_slider = _slider(Vector2(18, 522), Vector2(190, 18), MIN_GRID_STEP, MAX_GRID_STEP, 2.0, _grid_step, _set_grid_step)
	_grid_slider.name = "SnapGridSlider"
	side.add_child(_grid_slider)
	_distance_label = _label(Vector2(18, 540), Vector2(190, 18), 11)
	side.add_child(_distance_label)
	_distance_slider = _slider(Vector2(18, 557), Vector2(190, 18), MIN_DISTANCE_STEP, MAX_DISTANCE_STEP, 0.5, _distance_step, _set_distance_step)
	_distance_slider.name = "DistanceStepSlider"
	side.add_child(_distance_slider)
	_player_speed_label = _label(Vector2(18, 575), Vector2(190, 18), 11)
	side.add_child(_player_speed_label)
	_player_speed_slider = _slider(Vector2(18, 592), Vector2(190, 18), 0.25, 2.5, 0.05, _player_speed_scale, _set_player_speed)
	_player_speed_slider.name = "ColorlessSpeedSlider"
	side.add_child(_player_speed_slider)

	_clear_button = _button(Vector2(18, 616), Vector2(190, 28), _clear_room)
	_clear_button.name = "ClearButton"
	side.add_child(_clear_button)
	_settings_button = _button(Vector2(18, 648), Vector2(92, 28), _open_settings)
	_settings_button.name = "SettingsButton"
	side.add_child(_settings_button)
	_back_button = _button(Vector2(116, 648), Vector2(92, 28), _return_to_menu)
	_back_button.name = "BackButton"
	side.add_child(_back_button)

	_mode_button = _button(SceneUiContract.DEVELOPER_MODE_RECT.position, SceneUiContract.DEVELOPER_MODE_RECT.size, _toggle_mode)
	_mode_button.name = "DeveloperModeButton"
	add_child(_mode_button)
	_catalog_button = _button(Vector2(1126, 18), Vector2(138, 42), _open_catalog)
	_catalog_button.name = "SceneCatalogButton"
	MenuSkin.button(_catalog_button, "primary")
	add_child(_catalog_button)
	_checkpoints_button = _button(Vector2(944, 18), Vector2(174, 42), _open_catalog.bind(true))
	_checkpoints_button.name = "CheckpointsButton"
	MenuSkin.button(_checkpoints_button, "primary")
	add_child(_checkpoints_button)
	_preset_menu = MenuButton.new()
	_preset_menu.name = "ResonancePresetMenu"
	_preset_menu.position = SceneUiContract.DEVELOPER_PRESET_RECT.position
	_preset_menu.size = SceneUiContract.DEVELOPER_PRESET_RECT.size
	_preset_menu.add_theme_font_size_override("font_size", 14)
	MenuSkin.button(_preset_menu)
	var popup_theme := Theme.new()
	popup_theme.set_stylebox("panel", "PopupMenu", MenuSkin.inset(Color("211811"), MenuSkin.EDGE))
	popup_theme.set_stylebox("hover", "PopupMenu", MenuSkin.close_style(true))
	popup_theme.set_color("font_color", "PopupMenu", MenuSkin.PAPER)
	_preset_menu.get_popup().theme = popup_theme
	_preset_menu.get_popup().id_pressed.connect(_load_preset)
	add_child(_preset_menu)
	_gameplay_diag_label = _label(SceneUiContract.DEVELOPER_DIAGNOSTIC_RECT.position, SceneUiContract.DEVELOPER_DIAGNOSTIC_RECT.size, 13)
	_gameplay_diag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_gameplay_diag_label)
	_ability_hud = AbilityHud.new()
	add_child(_ability_hud)
	_apply_mode_visibility()
	_select_color(0)


func _label(position: Vector2, label_size: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = position
	label.size = label_size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", MenuSkin.PAPER)
	return label


func _button(position: Vector2, button_size: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.position = position
	button.size = button_size
	button.add_theme_font_size_override("font_size", 15)
	MenuSkin.button(button)
	button.pressed.connect(callback)
	return button


func _slider(
	position: Vector2,
	slider_size: Vector2,
	minimum: float,
	maximum: float,
	step: float,
	value: float,
	callback: Callable,
) -> HSlider:
	var slider := HSlider.new()
	slider.position = position
	slider.size = slider_size
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = value
	MenuSkin.slider(slider)
	slider.value_changed.connect(callback)
	return slider


func _refresh_text() -> void:
	if not is_instance_valid(_title_label):
		return
	var russian := _language == "ru"
	var spec := ResonanceCatalog.color_spec(_selected_color)
	_settings_button.text = "Настройки" if russian else "Settings"
	_back_button.text = "Назад" if russian else "Back"
	_clear_button.text = "ОЧИСТИТЬ" if russian else "CLEAR"
	_title_label.text = "КОМНАТА\nРАЗРАБОТЧИКА" if russian else "DEVELOPER\nROOM"
	_selected_label.text = "%s · %s" % [spec["ru"] if russian else spec["en"], spec["geometry"]]
	for index in range(_color_buttons.size()):
		var color_spec := ResonanceCatalog.color_spec(index)
		_color_buttons[index].text = "%s  %s" % [color_spec["symbol"], color_spec["ru"] if russian else color_spec["en"]]
	_pause_button.text = "ПУСК" if _simulation_paused and russian else "RUN" if _simulation_paused else "ПАУЗА" if russian else "PAUSE"
	_bpm_label.text = ("МЕТРОНОМ  %.0f BPM" if russian else "METRONOME  %.0f BPM") % _bpm
	_grid_label.text = ("СЕТКА  %.0f PX" if russian else "GRID  %.0f PX") % _grid_step
	_distance_label.text = "d  %.1f PX" % _distance_step
	_player_speed_label.text = ("БЕСЦВЕТНЫЙ  ×%.2f" if russian else "COLORLESS  ×%.2f") % _player_speed_scale
	_cascade_button.text = ("КАСКАД: ВКЛ" if _cascade_enabled else "КАСКАД: ВЫКЛ") if russian else ("CASCADE: ON" if _cascade_enabled else "CASCADE: OFF")
	_mode_button.text = ("РЕЖИМ: ИГРА" if russian else "MODE: GAMEPLAY") if _gameplay_mode else ("РЕЖИМ: ЛАБ" if russian else "MODE: LAB")
	_catalog_button.text = "Сцены  ·  F6" if russian else "Scenes  ·  F6"
	_checkpoints_button.text = "Сохранения  ·  F7" if russian else "Checkpoints  ·  F7"
	_refresh_preset_menu()
	if _gameplay_mode:
		_scene_ui().set_context(
			"WASD — движение · Space — рывок · E — Ковырялка · ПКМ — поставить · ЛКМ — залп"
			if russian
			else "WASD — move · Space — dash · E — Prying Tool · RMB — place · LMB — volley"
		)
	else:
		_scene_ui().set_context(
			"ПКМ — поставить · ЛКМ/удержание — залп · E — Ковырялка · Q/F — цвет · X — удалить · C — очистить · T — пауза"
			if russian
			else "RMB — place · LMB/hold — volley · E — Prying Tool · Q/F — color · X — remove · C — clear · T — pause"
		)
	_apply_mode_visibility()
	_update_stats()


func _refresh_preset_menu() -> void:
	if not is_instance_valid(_preset_menu):
		return
	var popup := _preset_menu.get_popup()
	popup.clear()
	for index in range(PRESETS.size()):
		popup.add_item(_preset_label(index), index)
	_preset_menu.text = _preset_label(_selected_preset) if _selected_preset >= 0 else ("ПРЕСЕТЫ (13)" if _language == "ru" else "PRESETS (13)")


func _preset_label(index: int) -> String:
	var preset: Dictionary = PRESETS[index]
	var pair: Vector2i = preset["pair"]
	var first := ResonanceCatalog.color_spec(pair.x)
	var second := ResonanceCatalog.color_spec(pair.y)
	var resonance := ResonanceCatalog.resonance_spec(pair.x, pair.y)
	var name: String = resonance["ru"] if _language == "ru" else resonance["en"]
	return "%s/%s · %s" % [first["symbol"], second["symbol"], name]


func _update_stats() -> void:
	if not is_instance_valid(_count_label):
		return
	_last_resonance_count = int(_runtime_snapshot.get("resonance_count", 0))
	_last_pair_types = _runtime_snapshot.get("active_types", {}) as Dictionary
	_last_geometry_usec = int(_runtime_snapshot.get("geometry_usec", 0))
	_count_label.text = ("РЕЗОНАТОРЫ %d/%d" if _language == "ru" else "RESONATORS %d/%d") % [_resonators.size(), _resonator_limit()]
	var active_types: Array[String] = []
	for resonance_id in _last_pair_types:
		active_types.append(str(resonance_id).to_upper())
	active_types.sort()
	var type_text := ",".join(active_types) if not active_types.is_empty() else "—"
	_stats_label.text = (
		("Волны %d · Узлы %d · Разрывы %d\n%s · %.2f ms" if _language == "ru" else "Waves %d · Nodes %d · Breaks %d\n%s · %.2f ms")
		% [int((_runtime_snapshot.get("waves", []) as Array).size()), _last_resonance_count, _effects.broken_front_count, type_text, float(_last_geometry_usec) / 1000.0]
	)


func _update_gameplay_hud() -> void:
	if not is_instance_valid(_ability_hud):
		return
	_ability_hud.set_scene_local_visible(_gameplay_mode)
	if not _gameplay_mode:
		if is_instance_valid(_gameplay_diag_label):
			_gameplay_diag_label.visible = false
		return
	var volley_readiness := 1.0 - _volley_cooldown / CASCADE_PERIOD
	var pry_readiness := 1.0 if not _pry_was_down else clampf(_pry_hold_time / PRY_HOLD_THRESHOLD, 0.0, 1.0)
	var place_readiness := 1.0 - _place_cooldown / ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN
	if _place_aim_active:
		place_readiness = clampf(_place_hold_time / ResonatorGameplayRules.PLACE_HOLD_THRESHOLD, 0.0, 1.0)
	_ability_hud.set_language(_language)
	_ability_hud.set_state(
		pry_readiness,
		true,
		clampf(volley_readiness, 0.0, 1.0),
		not _resonators.is_empty(),
		place_readiness,
		true,
		_resonators.size()
	)
	var queue_entries: Array[Dictionary] = []
	for source in _resonators:
		var spec := ResonanceCatalog.color_spec(source.color_index)
		queue_entries.append({
			"source_id": source.sequence_id,
			"resonator_instance_id": source.resonator_instance.resonator_instance_id,
			"color": spec["color"],
			"symbol": spec["symbol"],
			"texture": ResonatorVisualCatalog.texture_for_instance(source.resonator_instance),
		})
	var replacement_id := _resonators[0].sequence_id if ResonatorGameplayRules.replacement_required(_resonators.size(), _resonator_limit()) else -1
	_ability_hud.set_resonator_queue(queue_entries, _resonator_limit(), replacement_id)
	if is_instance_valid(_gameplay_diag_label):
		_gameplay_diag_label.visible = true
		var snapped := _placement_preview_position()
		_gameplay_diag_label.text = (
			"SNAP %.0f,%.0f → %.0f,%.0f · DIR %.1f° · FIFO %s"
			% [_cursor_position.x, _cursor_position.y, snapped.x, snapped.y, rad_to_deg(_line_preview_angle()), str(replacement_id if replacement_id >= 0 else "—")]
		)


func _clamp_to_arena(point: Vector2) -> Vector2:
	return Vector2(clampf(point.x, ARENA_RECT.position.x, ARENA_RECT.end.x), clampf(point.y, ARENA_RECT.position.y, ARENA_RECT.end.y))


func _settings_open() -> bool:
	return is_instance_valid(_settings) and _settings.is_open()


func _open_settings() -> void:
	if is_instance_valid(_settings):
		_settings.open_settings()


func _on_language_changed(language: String) -> void:
	_language = language
	_refresh_text()


func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
