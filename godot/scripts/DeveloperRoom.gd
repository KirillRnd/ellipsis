extends Control

const MAIN_MENU_SCENE := "res://scenes/MainMenu.tscn"
const MAX_RESONATORS := 5
const CASCADE_PERIOD := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL
const PRY_HOLD_THRESHOLD := 0.16
const ARENA_RECT := Rect2(252.0, 72.0, 996.0, 616.0)
const SPEEDS := [0.25, 0.5, 1.0, 2.0]
const PRESETS := [
	{"pair": Vector2i(0, 0), "positions": [Vector2(0.30, 0.55), Vector2(0.70, 0.55)], "angles": [0.0, PI]},
	{"pair": Vector2i(0, 1), "positions": [Vector2(0.30, 0.55), Vector2(0.70, 0.55)], "angles": [0.0, PI]},
	{"pair": Vector2i(1, 1), "positions": [Vector2(0.30, 0.55), Vector2(0.70, 0.55)], "angles": [0.0, PI]},
	{"pair": Vector2i(1, 2), "positions": [Vector2(0.30, 0.55), Vector2(0.70, 0.55)], "angles": [0.0, PI]},
	{"pair": Vector2i(2, 2), "positions": [Vector2(0.30, 0.55), Vector2(0.70, 0.55)], "angles": [0.0, PI]},
	{"pair": Vector2i(2, 3), "positions": [Vector2(0.70, 0.48), Vector2(0.32, 0.58)], "angles": [PI, -0.20]},
	{"pair": Vector2i(3, 3), "positions": [Vector2(0.32, 0.62), Vector2(0.68, 0.62)], "angles": [-0.12, PI + 0.12]},
	{"pair": Vector2i(3, 4), "positions": [Vector2(0.66, 0.52), Vector2(0.28, 0.52)], "angles": [PI, 0.0]},
	{"pair": Vector2i(4, 4), "positions": [Vector2(0.30, 0.72), Vector2(0.70, 0.72)], "angles": [-0.959931, -2.181662]},
	{"pair": Vector2i(4, 5), "positions": [Vector2(0.28, 0.72), Vector2(0.72, 0.72)], "angles": [-1.047198, -2.094395]},
	{"pair": Vector2i(5, 5), "positions": [Vector2(0.28, 0.68), Vector2(0.72, 0.68)], "angles": [-0.488692, -2.059489]},
	{"pair": Vector2i(5, 6), "positions": [Vector2(0.30, 0.66), Vector2(0.70, 0.50)], "angles": [-0.610865, 0.0]},
	{"pair": Vector2i(6, 6), "positions": [Vector2(0.30, 0.55), Vector2(0.70, 0.55)], "angles": [0.0, PI]},
]

var _settings
var _language := "ru"
var _selected_color := 0
var _next_source_id := 1
var _resonators: Array[DeveloperResonator] = []
var _runtime := ResonanceRuntime.new()
var _runtime_snapshot := {}
var _render_commands: Array[Dictionary] = []
var _effects := DeveloperResonanceEffects.new()
var _effect_commands: Array[Dictionary] = []
var _cursor_position := ARENA_RECT.get_center()
var _simulation_paused := false
var _cascade_enabled := false
var _cascade_accumulator := 0.0
var _volley_was_down := false
var _volley_active := false
var _volley_cooldown := 0.0
var _pry_was_down := false
var _pry_hold_time := 0.0
var _pry_origin := Vector2.ZERO
var _pry_direction := Vector2.UP
var _selected_preset := -1
var _speed_index := 2
var _last_resonance_count := 0
var _last_pair_types := {}
var _last_geometry_usec := 0

var _title_label: Label
var _selected_label: Label
var _count_label: Label
var _stats_label: Label
var _help_label: Label
var _pause_button: Button
var _speed_button: Button
var _cascade_button: Button
var _preset_menu: MenuButton
var _color_buttons: Array[Button] = []


func _ready() -> void:
	_settings = get_node_or_null("/root/Settings")
	if is_instance_valid(_settings):
		_settings.set_menu_button_visible(false)
		_language = _settings.current_language
		_settings.language_changed.connect(_on_language_changed)
	_build_ui()
	_runtime.rebuild_snapshot(ARENA_RECT)
	_runtime_snapshot = _runtime.snapshot()
	_rebuild_render_model()
	_refresh_text()
	queue_redraw()


func _process(delta: float) -> void:
	_track_mouse_cursor()
	var scaled_delta: float = delta * float(SPEEDS[_speed_index])
	if not _simulation_paused:
		_volley_cooldown = maxf(0.0, _volley_cooldown - scaled_delta)
		_advance_volley_input(Input.is_action_pressed("resonator_volley"))
		if _cascade_enabled:
			_cascade_accumulator += scaled_delta
			while _cascade_accumulator >= CASCADE_PERIOD:
				_cascade_accumulator -= CASCADE_PERIOD
				_fire_cascade_step(_cascade_accumulator)
		_runtime.advance(scaled_delta, ARENA_RECT)
	else:
		_advance_volley_input(false)
	_advance_prying_input(Input.is_action_pressed("crossbar"), delta)
	_runtime_snapshot = _runtime.snapshot()
	_effects.consume(_runtime.drain_events())
	_effect_commands = _effects.drain_commands()
	_rebuild_render_model()
	_update_stats()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _settings_open():
		return
	if event is InputEventMouseMotion:
		_update_cursor_from_pointer(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		_cursor_position = _clamp_to_arena(event.position)
		if ARENA_RECT.has_point(event.position):
			_place_resonator(_cursor_position)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("place_resonator"):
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
		_change_speed(-1)
	elif event.is_action_pressed("dev_faster"):
		_change_speed(1)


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
	for x in range(int(ARENA_RECT.position.x) + 32, int(ARENA_RECT.end.x), 32):
		draw_line(Vector2(x, ARENA_RECT.position.y), Vector2(x, ARENA_RECT.end.y), Color(0.30, 0.36, 0.44, 0.08), 1.0)
	for y in range(int(ARENA_RECT.position.y) + 32, int(ARENA_RECT.end.y), 32):
		draw_line(Vector2(ARENA_RECT.position.x, y), Vector2(ARENA_RECT.end.x, y), Color(0.30, 0.36, 0.44, 0.08), 1.0)


func _rebuild_render_model() -> void:
	_render_commands = DeveloperResonanceGeometry.build_snapshot(_runtime_snapshot, ARENA_RECT)


func _draw_cursor() -> void:
	var color: Color = ResonanceCatalog.color_spec(_selected_color)["color"]
	draw_circle(_cursor_position, 14.0, Color(color, 0.08))
	draw_arc(_cursor_position, 14.0, 0.0, TAU, 32, Color(color, 0.88), 2.0, true)
	draw_line(_cursor_position - Vector2(20, 0), _cursor_position + Vector2(20, 0), Color(color, 0.62), 1.0)
	draw_line(_cursor_position - Vector2(0, 20), _cursor_position + Vector2(0, 20), Color(color, 0.62), 1.0)
	if _pry_was_down:
		var oriented := _pry_hold_time >= PRY_HOLD_THRESHOLD
		var pry_color := Color(0.84, 0.86, 0.88, 0.90)
		draw_circle(_pry_origin, ResonanceRuntime.PRY_CONTACT_RADIUS, Color(pry_color, 0.06), false, 2.0)
		if oriented:
			draw_line(_pry_origin, _pry_origin + _pry_direction * 84.0, pry_color, 3.0, true)


func _advance_prying_input(pry_down: bool, delta: float) -> void:
	if pry_down and not _pry_was_down:
		_pry_origin = _cursor_position
		_pry_direction = Vector2.UP
		_pry_hold_time = 0.0
	elif pry_down:
		_pry_hold_time += delta
		var aim := _cursor_position - _pry_origin
		if aim.length_squared() > 1.0:
			_pry_direction = aim.normalized()
	elif _pry_was_down:
		_runtime.apply_prying_tool(
			_pry_origin,
			_pry_direction,
			_pry_hold_time >= PRY_HOLD_THRESHOLD,
			ARENA_RECT
		)
	_pry_was_down = pry_down


func _place_resonator(position: Vector2) -> void:
	if not ARENA_RECT.grow(-32.0).has_point(position):
		return
	_selected_preset = -1
	if _resonators.size() >= MAX_RESONATORS:
		var oldest: DeveloperResonator = _resonators.pop_front()
		_remove_waves_for_source(oldest.sequence_id)
		oldest.queue_free()
	var angle := (position - ARENA_RECT.get_center()).angle()
	if position.distance_to(ARENA_RECT.get_center()) < 24.0:
		angle = float(_next_source_id) * 0.91
	_spawn_resonator(_selected_color, position, angle)
	_refresh_preset_menu()


func _spawn_resonator(color_index: int, position: Vector2, angle: float) -> void:
	var source := DeveloperResonator.new()
	source.position = position
	source.configure(color_index, _next_source_id, angle)
	_next_source_id += 1
	add_child(source)
	move_child(source, 0)
	_resonators.append(source)
	_update_stats()


func _load_preset(index: int) -> void:
	if index < 0 or index >= PRESETS.size():
		return
	_clear_room()
	_selected_preset = index
	var preset: Dictionary = PRESETS[index]
	var pair: Vector2i = preset["pair"]
	var colors := [pair.x, pair.y]
	for source_index in range(2):
		var normalized: Vector2 = preset["positions"][source_index]
		var position := ARENA_RECT.position + normalized * ARENA_RECT.size
		_spawn_resonator(colors[source_index], position, float(preset["angles"][source_index]))
	_selected_color = pair.y
	for button_index in range(_color_buttons.size()):
		_color_buttons[button_index].button_pressed = button_index == _selected_color
	_cascade_accumulator = CASCADE_PERIOD if _cascade_enabled else 0.0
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
			_fire_volley()
			_volley_cooldown += CASCADE_PERIOD
	_volley_was_down = true


func _resonator_specs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for source in _resonators:
		if not is_instance_valid(source):
			continue
		result.append({
			"source_id": source.sequence_id,
			"color_index": source.color_index,
			"origin": source.position,
			"angle": source.front_angle,
		})
	return result


func _remove_last_resonator() -> void:
	if _resonators.is_empty():
		return
	var source: DeveloperResonator = _resonators.pop_back()
	_remove_waves_for_source(source.sequence_id)
	source.queue_free()
	_update_stats()


func _remove_waves_for_source(source_id: int) -> void:
	_runtime.remove_waves_for_source(source_id)


func _clear_room() -> void:
	for source in _resonators:
		source.queue_free()
	_resonators.clear()
	_runtime.clear()
	_runtime_snapshot = _runtime.snapshot()
	_effects.clear()
	_effect_commands.clear()
	_volley_active = false
	_volley_was_down = false
	_volley_cooldown = 0.0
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
	_cascade_accumulator = CASCADE_PERIOD if _cascade_enabled else 0.0
	if not _cascade_enabled:
		_runtime.remove_persistent_waves()
	_refresh_text()


func _change_speed(direction: int) -> void:
	_speed_index = clampi(_speed_index + direction, 0, SPEEDS.size() - 1)
	_refresh_text()


func _build_ui() -> void:
	var side := Panel.new()
	side.name = "DeveloperPanel"
	side.position = Vector2(12, 12)
	side.size = Vector2(226, 696)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.022, 0.028, 0.039, 0.98)
	panel_style.border_color = Color(0.40, 0.47, 0.58, 0.92)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(9)
	side.add_theme_stylebox_override("panel", panel_style)
	add_child(side)

	_title_label = _label(Vector2(14, 12), Vector2(198, 52), 19)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_title_label)
	_selected_label = _label(Vector2(14, 62), Vector2(198, 48), 16)
	_selected_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_selected_label)

	for index in range(ResonanceCatalog.COLORS.size()):
		var spec := ResonanceCatalog.color_spec(index)
		var button := Button.new()
		button.name = "%sColorButton" % spec["id"]
		button.position = Vector2(18, 114 + index * 48)
		button.size = Vector2(190, 42)
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size", 16)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(spec["color"], 0.20)
		style.border_color = Color(spec["color"], 0.82)
		style.set_border_width_all(1)
		style.set_corner_radius_all(5)
		button.add_theme_stylebox_override("normal", style)
		button.pressed.connect(_select_color.bind(index))
		side.add_child(button)
		_color_buttons.append(button)

	_count_label = _label(Vector2(14, 456), Vector2(198, 30), 16)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_count_label)
	_stats_label = _label(Vector2(14, 486), Vector2(198, 48), 14)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_stats_label)

	_cascade_button = _button(Vector2(18, 538), Vector2(190, 38), _toggle_cascade)
	_cascade_button.name = "ContinuousCascadeButton"
	side.add_child(_cascade_button)
	_pause_button = _button(Vector2(18, 582), Vector2(92, 38), _toggle_simulation)
	_pause_button.name = "PauseSimulationButton"
	side.add_child(_pause_button)
	_speed_button = _button(Vector2(116, 582), Vector2(92, 38), _change_speed.bind(1))
	_speed_button.name = "SimulationSpeedButton"
	side.add_child(_speed_button)
	var clear := _button(Vector2(18, 626), Vector2(190, 32), _clear_room)
	clear.name = "ClearButton"
	clear.text = "ОЧИСТИТЬ"
	side.add_child(clear)
	var settings_button := _button(Vector2(18, 664), Vector2(92, 32), _open_settings)
	settings_button.name = "SettingsButton"
	settings_button.text = "⚙"
	side.add_child(settings_button)
	var back := _button(Vector2(116, 664), Vector2(92, 32), _return_to_menu)
	back.name = "BackButton"
	back.text = "←"
	side.add_child(back)

	_preset_menu = MenuButton.new()
	_preset_menu.name = "ResonancePresetMenu"
	_preset_menu.position = Vector2(260, 18)
	_preset_menu.size = Vector2(190, 42)
	_preset_menu.add_theme_font_size_override("font_size", 14)
	_preset_menu.get_popup().id_pressed.connect(_load_preset)
	add_child(_preset_menu)
	_help_label = _label(Vector2(458, 18), Vector2(772, 42), 14)
	_help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_help_label)
	_select_color(0)


func _label(position: Vector2, label_size: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = position
	label.size = label_size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(position: Vector2, button_size: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.position = position
	button.size = button_size
	button.add_theme_font_size_override("font_size", 15)
	button.pressed.connect(callback)
	return button


func _refresh_text() -> void:
	if not is_instance_valid(_title_label):
		return
	var russian := _language == "ru"
	var spec := ResonanceCatalog.color_spec(_selected_color)
	_title_label.text = "КОМНАТА\nРАЗРАБОТЧИКА" if russian else "DEVELOPER\nROOM"
	_selected_label.text = "%s · %s" % [spec["ru"] if russian else spec["en"], spec["geometry"]]
	for index in range(_color_buttons.size()):
		var color_spec := ResonanceCatalog.color_spec(index)
		_color_buttons[index].text = "%s  %s" % [color_spec["symbol"], color_spec["ru"] if russian else color_spec["en"]]
	_pause_button.text = "ПУСК" if _simulation_paused and russian else "RUN" if _simulation_paused else "ПАУЗА" if russian else "PAUSE"
	_speed_button.text = "×%.2f" % float(SPEEDS[_speed_index])
	_cascade_button.text = ("КАСКАД: ВКЛ" if _cascade_enabled else "КАСКАД: ВЫКЛ") if russian else ("CASCADE: ON" if _cascade_enabled else "CASCADE: OFF")
	_refresh_preset_menu()
	_help_label.text = (
		"E — поставить · ПКМ/удержание — залп · ЛКМ/удержание — Ковырялка · Q/F — цвет · X — удалить · C — очистить · T — пауза · −/+ — скорость"
		if russian
		else "E — place · RMB/hold — volley · LMB tap/hold — Prying Tool · Q/F — color · X — remove · C — clear · T — pause · −/+ — speed"
	)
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
	_count_label.text = ("РЕЗОНАТОРЫ %d/%d" if _language == "ru" else "RESONATORS %d/%d") % [_resonators.size(), MAX_RESONATORS]
	var active_types: Array[String] = []
	for resonance_id in _last_pair_types:
		active_types.append(str(resonance_id).to_upper())
	active_types.sort()
	var type_text := ",".join(active_types) if not active_types.is_empty() else "—"
	_stats_label.text = (
		("Волны %d · Узлы %d · Разрывы %d\n%s · %.2f ms" if _language == "ru" else "Waves %d · Nodes %d · Breaks %d\n%s · %.2f ms")
		% [int((_runtime_snapshot.get("waves", []) as Array).size()), _last_resonance_count, _effects.broken_front_count, type_text, float(_last_geometry_usec) / 1000.0]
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
