extends SceneTree

const DEV_ROOM := preload("res://scenes/DeveloperRoom.tscn")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	_expect(ResonanceCatalog.COLORS.size() == 7, "catalog contains seven colors")
	_expect(ResonanceCatalog.RESONANCES.size() == 13, "catalog contains thirteen resonances")
	var wave_visual_layers := ResonanceVisualStyle.wave_layers(Color.WHITE)
	_expect(wave_visual_layers.size() == 3 and is_equal_approx(float(wave_visual_layers[0]["width"]), ResonanceVisualStyle.WAVE_GLOW_WIDTH), "all wave geometries use the shared glow-envelope constant")
	_expect(is_equal_approx(float(wave_visual_layers[1]["width"]), ResonanceVisualStyle.WAVE_GLOW_WIDTH * ResonanceVisualStyle.MAIN_WIDTH_RATIO) and is_equal_approx(float(wave_visual_layers[2]["width"]), ResonanceVisualStyle.CORE_WIDTH), "wave main and core widths derive from the shared visual standard")
	var resonance_visual_commands := DeveloperResonanceGeometry._standardize_resonance_strokes([{
		"type": &"line",
		"from": Vector2.ZERO,
		"to": Vector2.RIGHT,
		"color": Color(0.2, 0.4, 0.8, 0.5),
		"width": 99.0,
		"antialiased": true,
	}])
	_expect(resonance_visual_commands.size() == 3 and is_equal_approx(float(resonance_visual_commands[0]["width"]), ResonanceVisualStyle.RESONANCE_GLOW_WIDTH), "all resonance contours replace source widths with the shared glow-envelope constant")
	_expect(is_equal_approx(float(resonance_visual_commands[1]["width"]), ResonanceVisualStyle.RESONANCE_GLOW_WIDTH * ResonanceVisualStyle.MAIN_WIDTH_RATIO) and is_equal_approx(float(resonance_visual_commands[2]["width"]), ResonanceVisualStyle.CORE_WIDTH), "resonance main and core widths derive from the shared visual standard")
	_expect(is_equal_approx(Color(resonance_visual_commands[0]["color"]).a, 0.05) and is_equal_approx(Color(resonance_visual_commands[1]["color"]).a, 0.39) and is_equal_approx(Color(resonance_visual_commands[2]["color"]).a, 0.21), "resonance strokes preserve the main-game glow/main/core brightness distribution")
	var eight_point_star := DeveloperResonanceGeometry._inflation_star_polygon(Vector2.ZERO, 10.0, 5.2, -PI * 0.5)
	_expect(DeveloperResonanceGeometry.KG_STAR_POINTS == 8 and eight_point_star.size() == 17, "inflation stars use eight outer points and eight inner notches plus closure")
	_expect(eight_point_star[0].is_equal_approx(eight_point_star[-1]), "eight-point inflation star polygon closes exactly")
	_expect(DeveloperResonanceGeometry.KG_STAGE_COUNT == 2 and DeveloperResonanceGeometry.KG_INNER_RADIUS_RATIOS == [0.60, 0.78], "gold-red inflation uses two coarse steps and a shield-like outer contour")
	var kk_segment := DeveloperResonanceGeometry._base_voronoi_segment(Vector2.ZERO, Vector2(-200.0, 0.0), Vector2(200.0, 0.0))
	_expect(kk_segment.size() == 2 and is_zero_approx(kk_segment[0].y) and is_zero_approx(kk_segment[1].y) and is_equal_approx(kk_segment[0].distance_to(kk_segment[1]), 400.0 * 2.0 * DeveloperResonanceGeometry.KK_BASE_SEGMENT_HALF_LENGTH_RATIO), "base red-red Voronoi figure is one short straight segment centered between both resonators")
	_expect(is_equal_approx(ResonatorGameplayRules.GAMEPLAY_BPM, 72.0) and is_equal_approx(ResonatorGameplayRules.METRONOME_PERIOD, 60.0 / 72.0), "shared gameplay rules expose the accepted 72 BPM metronome")
	_expect(is_equal_approx(ResonatorGameplayRules.WAVE_STEP_DISTANCE, 72.0), "shared gameplay rules expose the accepted 72 px front-step distance")
	_expect(is_equal_approx(ResonatorGameplayRules.SNAP_STEP, 24.0), "shared gameplay rules expose the accepted 24 px snap grid")
	_expect(is_equal_approx(ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS, 3.25 * ResonatorGameplayRules.WAVE_STEP_DISTANCE), "resonator effect radius derives from the shared front step")
	_expect(is_equal_approx(ResonatorGameplayRules.RESONATOR_WAVE_LIFETIME, 3.25 * ResonatorGameplayRules.METRONOME_PERIOD), "resonator wave lifetime preserves three full cascade steps plus one quarter-step")
	_expect(is_equal_approx(ResonatorGameplayRules.SPIRAL_DRAIN_TIME, 1.5 * ResonatorGameplayRules.METRONOME_PERIOD), "short green spiral drains its tail for exactly one and a half cascade periods")
	_expect(is_equal_approx(ResonatorGameplayRules.SPIRAL_SHORT_LIFETIME, 4.75 * ResonatorGameplayRules.METRONOME_PERIOD), "short green spiral keeps its full travel and drain phases")
	_expect(is_equal_approx(ResonatorGameplayRules.PRY_CONTACT_RADIUS, 0.65 * ResonatorGameplayRules.WAVE_STEP_DISTANCE), "Prying Tool effect radius derives from the shared front step")
	var directional_triangle := ResonatorGameplayRules.directional_effect_triangle(0.0)
	_expect(directional_triangle.size() == 3, "yellow/gold effect area is triangular")
	_expect(is_equal_approx(directional_triangle[0].distance_to(directional_triangle[1]), directional_triangle[1].distance_to(directional_triangle[2])) and is_equal_approx(directional_triangle[1].distance_to(directional_triangle[2]), directional_triangle[2].distance_to(directional_triangle[0])), "yellow/gold effect area is an equilateral triangle")
	_expect(is_equal_approx(ResonatorGameplayRules.DIRECTIONAL_EFFECT_DEPTH, 7.25 * ResonatorGameplayRules.WAVE_STEP_DISTANCE), "yellow/gold triangle depth preserves seven full cascade steps plus one quarter-step")
	var circular_zone_wave := {"geometry": "circle", "origin": Vector2.ZERO, "angle": 0.0}
	_expect(ResonatorGameplayRules.point_in_wave_effect_zone(Vector2.RIGHT * ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS, circular_zone_wave), "circular effect-zone predicate includes its displayed boundary")
	_expect(not ResonatorGameplayRules.point_in_wave_effect_zone(Vector2.RIGHT * (ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS + 1.0), circular_zone_wave), "circular effect-zone predicate rejects points beyond its displayed boundary")
	var directional_zone_wave := {"geometry": "line", "origin": Vector2.ZERO, "angle": 0.0}
	_expect(ResonatorGameplayRules.point_in_wave_effect_zone(Vector2.RIGHT * ResonatorGameplayRules.DIRECTIONAL_EFFECT_DEPTH, directional_zone_wave), "triangular effect-zone predicate includes its displayed base")
	_expect(not ResonatorGameplayRules.point_in_wave_effect_zone(Vector2.LEFT, directional_zone_wave), "triangular effect-zone predicate rejects points behind its apex")
	_expect(not ResonatorGameplayRules.point_in_resonance_domain(Vector2(11.0, 0.0), circular_zone_wave, circular_zone_wave, Rect2(-10.0, -10.0, 20.0, 20.0)), "resonance-domain predicate rejects points outside the arena even when both source zones contain them")
	var gold_spec := ResonanceCatalog.color_spec(5)
	_expect(gold_spec["color"] == Color("d98b32"), "Gold uses the accepted warmer orange display color")
	_expect(gold_spec["id"] == "gold" and gold_spec["symbol"] == "G" and gold_spec["ru"] == "Золотой", "Gold color adjustment does not change its identity or terminology")
	var geometries := {}
	var compatible_pairs := 0
	for first in range(ResonanceCatalog.COLORS.size()):
		geometries[ResonanceCatalog.color_spec(first)["geometry"]] = true
		for second in range(first, ResonanceCatalog.COLORS.size()):
			if ResonanceCatalog.can_resonate(first, second):
				compatible_pairs += 1
				_expect(not ResonanceCatalog.resonance_spec(first, second).is_empty(), "compatible pair %d/%d has a resonance" % [first, second])
			else:
				_expect(ResonanceCatalog.resonance_spec(first, second).is_empty(), "non-neighbor pair %d/%d is rejected" % [first, second])
	_expect(compatible_pairs == 13, "linear color chain produces exactly thirteen pairs")
	_expect(geometries.has("circle") and geometries.has("spiral") and geometries.has("line"), "catalog exposes all three wave geometries")
	var bounded_wave_runtime := ResonanceRuntime.new()
	bounded_wave_runtime.fire_volley([{"source_id": 1, "color_index": 0, "origin": Vector2.ZERO, "angle": 0.0}])
	bounded_wave_runtime.advance(ResonatorGameplayRules.RESONATOR_WAVE_LIFETIME - 0.001, Rect2(-1000.0, -1000.0, 2000.0, 2000.0))
	_expect(bounded_wave_runtime.waves.size() == 1 and float(bounded_wave_runtime.waves[0]["extent"]) < ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS, "resonator front remains visible immediately inside its displayed effect radius")
	bounded_wave_runtime.advance(0.002, Rect2(-1000.0, -1000.0, 2000.0, 2000.0))
	_expect(bounded_wave_runtime.waves.is_empty(), "resonator front expires before it can travel beyond the displayed effect radius")
	var bounded_directional_runtime := ResonanceRuntime.new()
	bounded_directional_runtime.fire_volley([{"source_id": 1, "color_index": 4, "origin": Vector2.ZERO, "angle": 0.0}])
	bounded_directional_runtime.advance(ResonatorGameplayRules.DIRECTIONAL_WAVE_LIFETIME - 0.001, Rect2(-1000.0, -1000.0, 2000.0, 2000.0))
	_expect(bounded_directional_runtime.waves.size() == 1 and absf(float(bounded_directional_runtime.waves[0]["extent"]) - ResonatorGameplayRules.DIRECTIONAL_EFFECT_DEPTH) <= 0.2, "yellow/gold front reaches the base of its enlarged triangular zone")
	bounded_directional_runtime.advance(0.002, Rect2(-1000.0, -1000.0, 2000.0, 2000.0))
	_expect(bounded_directional_runtime.waves.is_empty(), "yellow/gold front expires at the base of its displayed triangular zone")
	for bounded_color_index in range(ResonanceCatalog.COLORS.size()):
		var geometry_runtime := ResonanceRuntime.new()
		geometry_runtime.fire_volley([{"source_id": 1, "color_index": bounded_color_index, "origin": Vector2.ZERO, "angle": 0.37}])
		geometry_runtime.advance(ResonatorGameplayRules.RESONATOR_WAVE_LIFETIME - 0.001, Rect2(-1000.0, -1000.0, 2000.0, 2000.0))
		var geometry_points := DeveloperWaveGeometry.front_points(geometry_runtime.waves[0])
		for geometry_point in geometry_points:
			if ResonanceCatalog.color_spec(bounded_color_index)["geometry"] == "line":
				var normal := Vector2.from_angle(0.37)
				var tangent := Vector2(-normal.y, normal.x)
				var along := geometry_point.dot(normal)
				_expect(along >= -0.01 and along <= ResonatorGameplayRules.DIRECTIONAL_EFFECT_DEPTH + 0.01 and absf(geometry_point.dot(tangent)) <= ResonatorGameplayRules.directional_front_half_width(along) + 0.01, "every yellow/gold front stays inside its displayed equilateral triangle")
			else:
				_expect(geometry_point.length() <= ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS + 0.01, "every radial resonator front stays inside its displayed effect radius")

	for action in ["dev_color_previous", "dev_color_next", "dev_remove_last", "dev_clear", "dev_toggle_simulation", "dev_slower", "dev_faster"]:
		_expect(InputMap.has_action(action), "developer action %s exists" % action)

	var room = DEV_ROOM.instantiate()
	root.add_child(room)
	await process_frame
	_expect(room._gameplay_mode, "Dev Room opens in the game-like three-resonator mode")
	_expect(room._ability_hud is AbilityHud and room._ability_hud.visible, "game-like Dev Room reuses the real game AbilityHud")
	_expect(is_equal_approx(room._bpm, 72.0) and is_equal_approx(room._distance_step, 72.0) and is_equal_approx(room._grid_step, 24.0), "Dev Room opens with the accepted 72 BPM, d=72 px, and 24 px grid defaults")
	_expect(is_equal_approx(room._runtime.distance_scale, 72.0 / ResonatorGameplayRules.D), "default Dev Room runtime applies its local d without changing canonical gameplay d")
	_expect(is_equal_approx(room._cascade_metronome.T, ResonatorGameplayRules.T), "Dev Room continuous cascades use the shared gameplay metronome")
	_expect(room._bpm_slider is HSlider and room._grid_slider is HSlider and room._distance_slider is HSlider and room._player_speed_slider is HSlider, "Dev Room exposes dedicated BPM, snap-grid, d, and Colorless speed sliders")
	room._set_bpm(room.BASE_BPM * 2.0)
	_expect(is_equal_approx(room._scaled_simulation_delta(ResonatorGameplayRules.T * 0.5), ResonatorGameplayRules.T), "BPM control scales metronome and procedural-animation time together")
	room._set_bpm(room.DEFAULT_BPM)
	_expect(room._player is PlayerController and room._player.controls_enabled and room._player.dash_enabled and room._player.crossbar_enabled, "Dev Room contains the real fully controlled Colorless player")
	var dev_period: float = 60.0 / float(room.DEFAULT_BPM)
	_expect(is_equal_approx(room._player.timing_period, dev_period) and is_equal_approx(room._player.spatial_step, room.DEFAULT_DISTANCE_STEP), "Colorless receives Dev Room T and d")
	_expect(is_equal_approx(room._player.movement_speed(), 2.7 * 72.0 / dev_period), "Colorless movement speed is 2.7d/T in Dev Room")
	_expect(is_equal_approx(room._player.movement_speed() * dev_period, 194.4), "Colorless travels 2.7d, or 194.4 px, per Dev Room T")
	_expect(is_equal_approx(room._player.animation_fps(&"idle"), 1.8) and is_equal_approx(room._player.animation_fps(&"move"), 7.2), "Colorless idle and move FPS derive from their N/B values and Dev Room T")
	room._set_player_speed(1.5)
	_expect(is_equal_approx(room._player.gameplay_speed_scale, 1.5) and is_equal_approx(room._player._body.speed_scale, 1.5), "Colorless speed slider scales movement runtime and sprite playback together")
	room._set_player_speed(1.0)
	room._set_distance_step(90.0)
	_expect(is_equal_approx(room._runtime.distance_scale, 90.0 / ResonatorGameplayRules.D), "d slider configures a Dev Room-only spatial scale")
	_expect(is_equal_approx(room._player.spatial_step, 90.0) and is_equal_approx(room._player.movement_speed() * room._player.timing_period, 243.0), "d slider updates Colorless distance per beat")
	var distance_test_sources: Array[Dictionary] = [{"source_id": 900, "color_index": 0, "origin": Vector2.ZERO, "angle": 0.0}]
	room._runtime.fire_volley(distance_test_sources)
	room._runtime.advance(ResonatorGameplayRules.T, room.ARENA_RECT)
	_expect(is_equal_approx(float(room._runtime.waves[0]["extent"]), 90.0), "one metronome beat advances a circular front by the selected d")
	room._set_distance_step(room.DEFAULT_DISTANCE_STEP)
	room._on_player_crossbar_short(room.ARENA_RECT.get_center())
	_expect(room._runtime.prying_tools.size() == 1 and not bool(room._runtime.prying_tools[0]["long_deployment"]), "Colorless short Crossbar action deploys the shared Dev Room Prying Tool")
	room._runtime.clear()
	for color_index in range(ResonanceCatalog.COLORS.size()):
		_expect(room._is_directional_color(color_index) == (color_index in [4, 5]), "directional aiming is exclusive to Yellow and Gold")
	var raw_snap_position := Vector2(365.0, 183.0)
	var expected_snap := ResonatorGameplayRules.snap_position(raw_snap_position, room.ARENA_RECT, ResonatorGameplayRules.PLACEMENT_MARGIN, room.DEFAULT_GRID_STEP)
	room._place_resonator(raw_snap_position)
	_expect(room._resonators[0].position.is_equal_approx(expected_snap), "game-like placement uses the shared fine snap")
	room._clear_room()
	room._set_grid_step(32.0)
	var adjustable_snap := ResonatorGameplayRules.snap_position(raw_snap_position, room.ARENA_RECT, ResonatorGameplayRules.PLACEMENT_MARGIN, 32.0)
	room._place_resonator(raw_snap_position)
	_expect(room._resonators[0].position.is_equal_approx(adjustable_snap), "snap-grid slider changes placement and preview quantization together")
	room._clear_room()
	room._set_grid_step(room.DEFAULT_GRID_STEP)
	room._place_resonator(raw_snap_position)
	_expect(is_equal_approx(room._resonators[0].effect_radius, ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS * 72.0 / ResonatorGameplayRules.D), "every Dev Room resonator displays the selected local-d effect radius")
	var first_gameplay_source_id: int = room._resonators[0].sequence_id
	room._place_resonator(Vector2(520.0, 210.0))
	room._place_resonator(Vector2(680.0, 240.0))
	room._fire_volley()
	room._place_resonator(Vector2(840.0, 270.0))
	_expect(room._resonators.size() == ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT, "game-like mode never exceeds three resonators")
	_expect(room._resonators[0].sequence_id != first_gameplay_source_id, "fourth game-like placement replaces the oldest FIFO entry")
	var retained_source_wave := false
	for wave in room._runtime.waves:
		if int(wave["source_id"]) == first_gameplay_source_id:
			retained_source_wave = true
	_expect(retained_source_wave, "Gameplay FIFO preserves fronts already emitted by the replaced physical resonator")
	room._update_gameplay_hud()
	_expect(room._ability_hud._queue_strip.visible and room._ability_hud._queue_strip._cycle_entries.size() == 3, "real AbilityHud exposes the three-entry FIFO cycle")
	_expect(room._ability_hud._queue_strip._cycle_entries.all(func(entry): return entry.get("texture") != null), "Developer FIFO uses physical Resonator miniatures")
	_expect(room._ability_hud._queue_strip._replacement_source_id == room._resonators[0].sequence_id, "AbilityHud marks the next FIFO replacement")

	room._clear_room()
	room._select_color(0)
	room._place_resonator(room.ARENA_RECT.get_center())
	room._advance_volley_input(true)
	var first_hold_wave_count: int = room._runtime.waves.size()
	room._volley_cooldown = 0.0
	room._advance_volley_input(true)
	room._advance_volley_input(false)
	_expect(first_hold_wave_count == 1 and room._runtime.waves.size() == 2, "held LMB emits another volley after the shared cascade interval")
	room._runtime.advance(1.0, room.ARENA_RECT)
	var room_pry_contact := Vector2(room._runtime.waves[0]["origin"]) + Vector2.RIGHT * float(room._runtime.waves[0]["extent"])
	room._cursor_position = room_pry_contact
	room._advance_prying_input(true, 0.0)
	_expect(room._prying_tool_visual.visible and room._prying_tool_visual.neutral_visual, "Dev Room displays the Prying Tool as a neutral gray resonator")
	_expect(is_equal_approx(room._prying_tool_visual.effect_radius, ResonatorGameplayRules.PRY_CONTACT_RADIUS * room.DEFAULT_DISTANCE_STEP / ResonatorGameplayRules.D), "gray Prying Tool displays the selected local-d contact radius")
	_expect(room._prying_tool_visual.position.is_equal_approx(room_pry_contact), "gray Prying Tool resonator appears at the contact origin")
	room._advance_prying_input(false, 0.0)
	_expect(room._runtime.prying_tools.size() == 1 and not bool(room._runtime.prying_tools[0]["long_deployment"]), "short E deploys the ordinary Prying Tool")
	_expect(room._prying_tool_visual.visible and not room._prying_tool_visual.show_orientation, "gray Prying Tool never displays a selectable direction")
	var room_safe_zones: Array = room._runtime.snapshot()["safe_zones"]
	_expect(room_safe_zones.size() == 1 and room_safe_zones[0]["source_kind"] == "prying_tool", "short E creates one world-space Prying Tool Safe Zone")
	var short_pried_fronts := 0
	for wave in room._runtime.waves:
		var clipped_front := SafeZoneGeometry.clip_polyline(DeveloperWaveGeometry.front_points(wave), room_safe_zones, Color.WHITE, int(wave["id"]))
		if clipped_front["boundaries"].size() == 2 and not clipped_front["visible_segments"].is_empty():
			short_pried_fronts += 1
	_expect(short_pried_fronts == 2, "short E clips every coincident front through the same local Safe Zone")
	room._runtime.advance(ResonatorGameplayRules.PRY_SHORT_LIFETIME + 0.01, room.ARENA_RECT)
	room._advance_prying_input(false, 0.0)
	_expect(room._runtime.prying_tools.is_empty() and not room._prying_tool_visual.visible, "ordinary gray Prying Tool expires after the short E lifetime")

	room_pry_contact = Vector2(room._runtime.waves[0]["origin"]) + Vector2.RIGHT * float(room._runtime.waves[0]["extent"])
	room._cursor_position = room_pry_contact
	room._advance_prying_input(true, 0.0)
	room._cursor_position = room_pry_contact + Vector2.RIGHT * 96.0
	room._advance_prying_input(true, ResonatorGameplayRules.PRY_HOLD_THRESHOLD + 0.01)
	_expect(not room._prying_tool_visual.show_orientation, "moving the pointer during held E cannot select a Prying Tool direction")
	room._advance_prying_input(false, 0.0)
	_expect(room._runtime.prying_tools.size() == 1 and bool(room._runtime.prying_tools[0]["long_deployment"]), "held E deploys the long-lived Prying Tool without orientation")
	_expect(room._prying_tool_visual.visible and not room._prying_tool_visual.show_orientation, "long-lived gray Prying Tool remains visually unoriented after E release")
	room._runtime.advance(ResonatorGameplayRules.PRY_LONG_LIFETIME + 0.01, room.ARENA_RECT)
	room._advance_prying_input(false, 0.0)
	_expect(room._runtime.prying_tools.is_empty() and not room._prying_tool_visual.visible, "held-E gray Prying Tool expires after the long gameplay lifetime")

	room._clear_room()
	room._select_color(4) # Yellow line front.
	room._cursor_position = room.ARENA_RECT.get_center() + Vector2.RIGHT * 150.0
	_expect(is_equal_approx(room._line_preview_angle(), 0.0), "idle yellow/gold preview follows the mouse before placement starts")
	room._advance_place_input(true, 0.0)
	room._advance_place_input(false, 0.0)
	_expect(room._resonators.size() == 1 and is_equal_approx(room._resonators[0].front_angle, 0.0), "short RMB commits the direction preselected with the mouse")
	room._clear_room()
	room._cursor_position = Vector2(520.0, 300.0)
	room._advance_place_input(true, 0.0)
	room._cursor_position = room._place_pointer_origin + Vector2.RIGHT * 96.0
	room._advance_place_input(true, ResonatorGameplayRules.PLACE_HOLD_THRESHOLD + 0.01)
	room._advance_place_input(false, 0.0)
	_expect(room._resonators.size() == 1 and is_equal_approx(room._resonators[0].front_angle, 0.0), "held RMB commits the chosen yellow/gold propagation direction")
	room._fire_volley()
	room._runtime.advance(0.5, room.ARENA_RECT)
	var horizontal_front := DeveloperWaveGeometry.front_points(room._runtime.waves[0])
	var horizontal_center := (horizontal_front[0] + horizontal_front[1]) * 0.5
	_expect(horizontal_center.x > room._resonators[0].position.x and is_equal_approx(horizontal_center.y, room._resonators[0].position.y), "chosen line angle controls the emitted front normal, not only its preview")
	room._clear_room()
	room._select_color(4)
	room._cursor_position = Vector2(520.0, 300.0)
	room._advance_place_input(true, 0.0)
	room._cursor_position = room._place_pointer_origin + Vector2.DOWN * 96.0
	room._advance_place_input(false, 0.0)
	_expect(room._resonators.size() == 1 and is_equal_approx(room._resonators[0].front_angle, PI * 0.5), "RMB release commits the final pointer direction even without another held process frame")
	room._clear_room()
	room._place_cooldown = 0.0
	room._cursor_position = Vector2(520.0, 300.0)
	Input.action_press(&"place_resonator")
	await process_frame
	room._cursor_position = room._place_pointer_origin + Vector2.DOWN * 96.0
	await process_frame
	Input.action_release(&"place_resonator")
	await process_frame
	_expect(room._resonators.size() == 1 and is_equal_approx(room._resonators[0].front_angle, PI * 0.5), "real RMB action, pointer aim, and release commit the selected line direction")
	room._fire_volley()
	room._runtime.advance(0.5, room.ARENA_RECT)
	var vertical_front := DeveloperWaveGeometry.front_points(room._runtime.waves[0])
	var vertical_center := (vertical_front[0] + vertical_front[1]) * 0.5
	_expect(vertical_center.y > room._resonators[0].position.y and is_equal_approx(vertical_center.x, room._resonators[0].position.x), "real input direction reaches emitted wave geometry")
	room._place_cooldown = 0.0
	room._cursor_position = room.ARENA_RECT.get_center()
	room._advance_place_input(true, 0.0)
	room._advance_place_input(false, 0.0)
	_expect(room._resonators.size() == 2 and is_equal_approx(room._resonators[1].front_angle, PI * 0.5), "short RMB in the neutral center reuses the last chosen yellow/gold direction")
	room._set_gameplay_mode(false)
	_expect(not room._ability_hud.visible and room._preset_menu.visible, "Laboratory mode restores presets and hides the gameplay HUD")
	_expect(room._resonators.is_empty() and room._runtime.waves.is_empty(), "mode changes clear incompatible gameplay state")
	room._set_grid_step(32.0)
	room._cursor_position = Vector2(503.0, 311.0)
	_expect(room._placement_preview_position().is_equal_approx(room._snap_position(room._cursor_position)), "laboratory placement keeps the adjustable snap visualization active")
	room._set_grid_step(room.DEFAULT_GRID_STEP)
	var positions := [Vector2(320, 180), Vector2(450, 210), Vector2(580, 240), Vector2(710, 270), Vector2(840, 300), Vector2(970, 360)]
	for index in range(positions.size()):
		room._select_color(index % ResonanceCatalog.COLORS.size())
		room._place_resonator(positions[index])
	_expect(room._resonators.size() == room.MAX_RESONATORS, "sixth placement keeps the five-resonator limit")
	_expect(room._resonators[0].sequence_id == 2, "sixth placement removes the oldest resonator by FIFO")
	room._fire_volley()
	_expect(room._runtime.waves.size() == room.MAX_RESONATORS, "volley creates one wave per active resonator")
	for wave in room._runtime.waves:
		if wave["geometry"] == "spiral":
			_expect(wave["spiral_mode"] == "short" and not wave["persistent"], "manual volley creates the short attached spiral")
	room._clear_room()
	_expect(room._resonators.is_empty() and room._runtime.waves.is_empty(), "clear removes sources and waves")
	room._load_preset(6) # Z/Z
	room._reset_cascade_metronome(false)
	room._advance_cascade_metronome(ResonatorGameplayRules.T - 0.001)
	_expect(room._runtime.waves.is_empty(), "Dev Room continuous cascade waits for the next shared beat")
	room._advance_cascade_metronome(0.001)
	_expect(room._runtime.waves.size() == 2, "Dev Room continuous cascade emits once on the next shared beat")
	room._runtime.clear()
	room._fire_cascade_step()
	_expect(room._runtime.waves.size() == 2, "continuous Z/Z starts one long spiral per resonator")
	room._fire_cascade_step()
	_expect(room._runtime.waves.size() == 2, "continuous green cascade does not stack beat-shaped waves")
	for wave in room._runtime.waves:
		_expect(wave["spiral_mode"] == "long" and wave["persistent"], "green cascade is represented by one persistent rotating long spiral per source")
		_expect(is_equal_approx(float(wave["spiral_chirality"]), -1.0), "direct long cascade uses the canonical mirrored Godot chirality")
	room._clear_room()
	room._set_gameplay_mode(true)
	room._select_color(3)
	room._place_resonator(room.ARENA_RECT.get_center())
	room._advance_volley_input(true)
	_expect(room._runtime.waves.size() == 1 and room._runtime.waves[0]["spiral_mode"] == "short", "ordinary green RMB press starts the rotating short launch")
	room._runtime.advance(ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 0.75, room.ARENA_RECT)
	var pre_promotion_wave_id: int = room._runtime.waves[0]["id"]
	var pre_promotion_points := DeveloperWaveGeometry.front_points(room._runtime.waves[0])
	room._volley_cooldown = 0.0
	room._advance_volley_input(true)
	_expect(room._runtime.waves.size() == 1 and room._runtime.waves[0]["spiral_mode"] == "long" and room._runtime.waves[0]["persistent"], "held green RMB promotes the existing launch into the persistent long-spiral cascade")
	_expect(int(room._runtime.waves[0]["id"]) == pre_promotion_wave_id and DeveloperWaveGeometry.front_points(room._runtime.waves[0]) == pre_promotion_points, "short-to-long promotion preserves id, age, chirality and exact visible geometry")
	room._volley_cooldown = 0.0
	room._advance_volley_input(true)
	_expect(room._runtime.waves.size() == 1, "held green RMB lets long-spiral rotation imitate later cascade beats")
	room._advance_volley_input(false)
	_expect(room._runtime.waves.size() == 1 and room._runtime.waves[0]["spiral_mode"] == "long_drain" and not room._runtime.waves[0]["persistent"], "releasing green RMB starts the long spiral's tail-drain phase instead of deleting it")
	room._set_gameplay_mode(false)
	for preset_index in [8, 10]: # Zh/Zh and G/G
		room._clear_room()
		room._load_preset(preset_index)
		room._fire_cascade_step()
		room._fire_cascade_step()
		_expect(room._runtime.waves.size() == 4, "each straight resonator emits one line per cascade step")
	room._clear_room()
	room._load_preset(8) # Zh/Zh
	room._fire_cascade_step()
	room._fire_cascade_step()
	_expect(room._runtime.waves[0]["volley_index"] == room._runtime.waves[1]["volley_index"], "corresponding straight waves share one volley index")
	_expect(room._runtime.waves[0]["volley_index"] != room._runtime.waves[2]["volley_index"], "successive straight cascades receive distinct volley indices")
	_expect(ResonanceCatalog.can_resonate(room._runtime.waves[0]["color_index"], room._runtime.waves[3]["color_index"]), "yellow resonance accepts real intersections across different cascade indices")
	room._clear_room()
	room._load_preset(9) # Zh/G
	room._fire_cascade_step(0.125)
	_expect(is_equal_approx(float(room._runtime.waves[0]["age"]), 0.125) and is_equal_approx(float(room._runtime.waves[0]["extent"]), 0.125 * ResonanceCatalog.LINE_FRONT_NORMAL_SPEED * room.DEFAULT_DISTANCE_STEP / ResonatorGameplayRules.D), "cascade waves preserve their exact sub-frame launch age at the selected local d")

	var pry_arena := Rect2(-1000.0, -1000.0, 2000.0, 2000.0)
	var clip_groups := [{
		"first": {"geometry": "circle", "origin": Vector2.ZERO, "angle": 0.0},
		"second": {"geometry": "circle", "origin": Vector2.ZERO, "angle": 0.0},
	}]
	var local_safe_zones := [SafeZoneGeometry.make_zone("test", Vector2.ZERO, ResonatorGameplayRules.PRY_CONTACT_RADIUS, Color(0.56, 0.57, 0.58), "prying_tool")]
	var clipped_resonance := DeveloperResonanceGeometry._clip_resonance_commands([{
		"type": &"line",
		"from": Vector2(-100.0, 0.0),
		"to": Vector2(100.0, 0.0),
		"color": Color.WHITE,
		"width": 1.0,
		"antialiased": true,
	}], clip_groups, local_safe_zones, Rect2(-80.0, -40.0, 160.0, 80.0))
	var clipped_resonance_bodies := []
	var clipped_resonance_boundaries := []
	for clipped_command in clipped_resonance:
		if clipped_command["type"] == &"polyline":
			clipped_resonance_bodies.append(clipped_command)
		else:
			clipped_resonance_boundaries.append(clipped_command)
	_expect(clipped_resonance_bodies.size() == 2, "Prying Tool cuts only its local interval out of resonance geometry")
	_expect(clipped_resonance_boundaries.size() == 12, "both Safe Zone ends receive two colored three-layer boundaries")
	_expect(is_equal_approx(SafeZoneGeometry.BOUNDARY_GLOW_WIDTH, ResonanceVisualStyle.WAVE_GLOW_WIDTH * 0.5), "each Safe Zone glow half is exactly half of the standardized wave glow width")
	_expect(is_equal_approx(SafeZoneGeometry.BOUNDARY_LINE_WIDTH, ResonanceVisualStyle.WAVE_GLOW_WIDTH * ResonanceVisualStyle.MAIN_WIDTH_RATIO * 0.5), "each Safe Zone main half is exactly half of the standardized wave main width")
	_expect(is_equal_approx(SafeZoneGeometry.BOUNDARY_CORE_WIDTH, ResonanceVisualStyle.CORE_WIDTH * 0.5), "each Safe Zone core half is exactly half of the standardized wave core width")
	for boundary_command in clipped_resonance_boundaries:
		_expect(boundary_command["type"] == &"arc", "Safe Zone boundaries follow circular arcs instead of straight bars")
		_expect(not boundary_command.has("visual_role"), "Safe Zone boundary halves bypass resonance stroke standardization")
		_expect(Vector2(boundary_command["center"]).is_equal_approx(Vector2.ZERO), "Safe Zone boundary curvature uses the Safe Zone circle center")
		var centerline_arc_length := ResonatorGameplayRules.PRY_CONTACT_RADIUS * (float(boundary_command["end_angle"]) - float(boundary_command["start_angle"]))
		_expect(is_equal_approx(centerline_arc_length, SafeZoneGeometry.BOUNDARY_HALF_LENGTH * 2.0), "Safe Zone boundaries are exactly three times shorter along the Safe Zone radius")
	for half_width in [SafeZoneGeometry.BOUNDARY_GLOW_WIDTH, SafeZoneGeometry.BOUNDARY_LINE_WIDTH, SafeZoneGeometry.BOUNDARY_CORE_WIDTH]:
		var outer_half_count := 0
		var inner_half_count := 0
		for boundary_command in clipped_resonance_boundaries:
			if not is_equal_approx(float(boundary_command["width"]), half_width):
				continue
			if is_equal_approx(float(boundary_command["radius"]), ResonatorGameplayRules.PRY_CONTACT_RADIUS + half_width * 0.5):
				outer_half_count += 1
			elif is_equal_approx(float(boundary_command["radius"]), ResonatorGameplayRules.PRY_CONTACT_RADIUS - half_width * 0.5):
				inner_half_count += 1
		_expect(outer_half_count == 2 and inner_half_count == 2, "each Safe Zone end retains separate outer and inner halves for every brightness layer")
	var retained_left_resonance := false
	var retained_right_resonance := false
	var retained_outside_arena := false
	for clipped_command in clipped_resonance_bodies:
		for clipped_point in clipped_command["points"]:
			_expect(clipped_point.distance_to(Vector2.ZERO) >= ResonatorGameplayRules.PRY_CONTACT_RADIUS - 0.01, "Prying Tool never propagates resonance suppression beyond its radius")
			retained_left_resonance = retained_left_resonance or clipped_point.x < -ResonatorGameplayRules.PRY_CONTACT_RADIUS
			retained_right_resonance = retained_right_resonance or clipped_point.x > ResonatorGameplayRules.PRY_CONTACT_RADIUS
			retained_outside_arena = retained_outside_arena or absf(clipped_point.x) > 80.0
	_expect(retained_left_resonance and retained_right_resonance, "resonance geometry outside both sides of the Prying Tool radius remains active")
	_expect(retained_outside_arena, "an accepted resonance figure is not hard-clipped at the arena boundary")
	var source_accepted_figure := DeveloperResonanceGeometry._clip_resonance_commands([{
		"type": &"line",
		"from": Vector2(200.0, 0.0),
		"to": Vector2(400.0, 0.0),
		"figure_origin": Vector2.ZERO,
		"color": Color.WHITE,
		"width": 1.0,
		"antialiased": true,
	}], clip_groups, [], Rect2(-80.0, -40.0, 160.0, 80.0))
	_expect(source_accepted_figure.size() == 1 and source_accepted_figure[0]["type"] == &"line", "a figure whose explicit source is allowed renders whole even when all of its geometry lies outside the domain")
	var source_rejected_figure := DeveloperResonanceGeometry._clip_resonance_commands([{
		"type": &"line",
		"from": Vector2(-20.0, 0.0),
		"to": Vector2(20.0, 0.0),
		"figure_origin": Vector2(90.0, 0.0),
		"color": Color.WHITE,
		"width": 1.0,
		"antialiased": true,
	}], clip_groups, [], Rect2(-80.0, -40.0, 160.0, 80.0))
	_expect(source_rejected_figure.is_empty(), "a figure whose source is outside the domain is rejected whole even when its geometry crosses the arena")
	var local_resonance_runtime := ResonanceRuntime.new()
	local_resonance_runtime.fire_volley([
		{"source_id": 1, "color_index": 0, "origin": Vector2(-50.0, 0.0), "angle": 0.0},
		{"source_id": 2, "color_index": 0, "origin": Vector2(50.0, 0.0), "angle": 0.0},
	])
	local_resonance_runtime.advance(1.0, pry_arena)
	var natural_resonance_points: Array = local_resonance_runtime.snapshot()["groups_by_type"]["ff"][0]["points"]
	local_resonance_runtime.deploy_prying_tool(Vector2(natural_resonance_points[0]), false, pry_arena)
	var pried_resonance_points: Array = local_resonance_runtime.snapshot()["groups_by_type"]["ff"][0]["points"]
	_expect(pried_resonance_points.size() == natural_resonance_points.size(), "local Prying Tool mask does not destroy an entire resonance pair outside its radius")
	var stale_persistent_commands := DeveloperResonanceGeometry.build_snapshot({
		"waves": [],
		"groups_by_type": {},
		"persistent_global_states": {"gy": {"anchor": Vector2.ZERO}},
		"prying_tools": [],
		"safe_zones": [],
		"simulation_age": 0.0,
	}, pry_arena)
	_expect(stale_persistent_commands.is_empty(), "persistent resonance geometry cannot remain after its active wave groups leave their zones")
	var pry_runtime := ResonanceRuntime.new()
	pry_runtime.fire_volley([{"source_id": 1, "color_index": 0, "origin": Vector2.ZERO, "angle": 0.0}])
	pry_runtime.advance(1.0, pry_arena)
	pry_runtime.drain_events()
	var pry_contact := Vector2.RIGHT * ResonanceCatalog.CIRCLE_FRONT_SPEED
	_expect(pry_runtime.deploy_prying_tool(pry_contact, false, pry_arena) == 1, "short E prying suppresses the nearby front")
	var pry_safe_zones: Array = pry_runtime.snapshot()["safe_zones"]
	_expect(pry_safe_zones.size() == 1 and not pry_runtime.waves[0].has("gaps"), "successful prying keeps one world-space Safe Zone instead of a wave-attached gap")
	var clipped_pry_front := SafeZoneGeometry.clip_polyline(DeveloperWaveGeometry.front_points(pry_runtime.waves[0]), pry_safe_zones, Color.WHITE, int(pry_runtime.waves[0]["id"]))
	_expect(not clipped_pry_front["visible_segments"].is_empty() and clipped_pry_front["boundaries"].size() == 2, "renderer geometry receives an exactly clipped front with both cut boundaries")
	for segment in clipped_pry_front["visible_segments"]:
		for front_point in segment:
			_expect(front_point.distance_to(pry_contact) >= ResonatorGameplayRules.PRY_CONTACT_RADIUS - 0.05, "Prying Tool wave suppression never extends beyond its circular radius")
	var pry_events := pry_runtime.drain_events()
	_expect(pry_events.size() == 1 and pry_events[0]["type"] == &"front_broken", "successful prying emits the universal front_broken event")
	var isolated_effects := DeveloperResonanceEffects.new()
	isolated_effects.consume(pry_events)
	pry_events[0]["contact_point"] = Vector2(999.0, 999.0)
	var prying_commands := isolated_effects.drain_commands()
	_expect(prying_commands.size() == 1 and prying_commands[0]["type"] == &"prying_success", "gameplay effects translate semantic runtime events into independent commands")
	_expect(Vector2(prying_commands[0]["position"]) != Vector2(999.0, 999.0), "gameplay effect commands do not retain mutable references to runtime events")
	_expect(not prying_commands[0].has("wave") and not prying_commands[0].has("global_state"), "gameplay effect commands cannot mutate wave or geometry state")
	pry_runtime.advance(ResonanceRuntime.PRY_SHORT_LIFETIME + 0.01, pry_arena)
	_expect((pry_runtime.snapshot()["safe_zones"] as Array).is_empty(), "short Prying Tool Safe Zone expires without leaving a wave-attached remnant")
	var waiting_pry_runtime := ResonanceRuntime.new()
	waiting_pry_runtime.fire_volley([{"source_id": 1, "color_index": 0, "origin": Vector2.ZERO, "angle": 0.0}])
	var waiting_contact := Vector2.RIGHT * 50.0
	_expect(waiting_pry_runtime.deploy_prying_tool(waiting_contact, false, pry_arena) == 0, "ordinary deployed Prying Tool can wait when no front is in contact")
	waiting_pry_runtime.advance(50.0 / ResonanceCatalog.CIRCLE_FRONT_SPEED, pry_arena)
	_expect(waiting_pry_runtime.drain_events().any(func(event): return event["type"] == &"front_broken"), "ordinary deployed Prying Tool catches a front that arrives during its lifetime")

	var long_pry_runtime := ResonanceRuntime.new()
	long_pry_runtime.fire_volley([
		{"source_id": 1, "color_index": 0, "origin": Vector2.ZERO, "angle": 0.0},
		{"source_id": 2, "color_index": 1, "origin": Vector2.ZERO, "angle": 0.0},
		{"source_id": 3, "color_index": 2, "origin": Vector2.ZERO, "angle": 0.0},
	])
	_expect(long_pry_runtime.deploy_prying_tool(pry_contact, true, pry_arena) == 0, "held E deploys before distant fronts arrive")
	long_pry_runtime.advance(1.0, pry_arena)
	var long_pry_events := long_pry_runtime.drain_events().filter(func(event): return event["type"] == &"front_broken")
	_expect(long_pry_events.size() == 3, "held E Prying Tool suppresses every coincident front without a count limit")

	var incompatible_runtime := ResonanceRuntime.new()
	incompatible_runtime.fire_volley([
		{"source_id": 1, "color_index": 0, "origin": Vector2.ZERO, "angle": 0.0}, # Violet / F.
		{"source_id": 2, "color_index": 3, "origin": Vector2.ZERO, "angle": 0.0}, # Green / Z.
	])
	incompatible_runtime.advance(1.0, pry_arena)
	var incompatible_snapshot := incompatible_runtime.snapshot()
	var incompatible_zones: Array = incompatible_snapshot["safe_zones"]
	_expect(not incompatible_zones.is_empty() and incompatible_zones.all(func(zone): return zone["source_kind"] == "incompatible_intersection"), "every active Violet/Green non-pair intersection becomes a Safe Zone")
	_expect((incompatible_snapshot["groups_by_type"] as Dictionary).is_empty(), "an incompatible Safe Zone cannot also survive as a resonance")
	if not incompatible_zones.is_empty():
		var first_incompatible_wave: Dictionary = incompatible_runtime.waves[0]
		var incompatible_clip := SafeZoneGeometry.clip_polyline(
			DeveloperWaveGeometry.front_points(first_incompatible_wave),
			incompatible_zones,
			ResonanceCatalog.color_spec(0)["color"],
			int(first_incompatible_wave["id"])
		)
		_expect(not incompatible_clip["boundaries"].is_empty(), "incompatible Safe Zone cuts the participating front at exact world-space boundaries")
		for boundary in incompatible_clip["boundaries"]:
			_expect(Color(boundary["safe_zone_color"]) == Color(ResonanceCatalog.color_spec(3)["color"]), "Violet/Green Safe Zone uses the opposing front color on the inner boundary half")

	var base_spiral := {"geometry": "spiral", "origin": Vector2.ZERO, "angle": 0.0, "age": DeveloperWaveGeometry.SPIRAL_GROW_TIME, "spiral_chirality": 1.0}
	_expect(is_equal_approx(DeveloperWaveGeometry.SPIRAL_OMEGA * ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL, TAU), "each spiral crosses a fixed point once per circle cascade period")
	_expect(is_equal_approx(DeveloperWaveGeometry.SPIRAL_OMEGA * ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 2.0, TAU * 2.0), "two green resonators produce two fixed-point crossings per cascade period")
	_expect(is_equal_approx(DeveloperWaveGeometry.SPIRAL_PITCH * TAU, ResonanceCatalog.SPIRAL_HEAD_RADIAL_SPEED * ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL), "spiral turn spacing derives from its own radial head speed")
	_expect(is_equal_approx(DeveloperWaveGeometry.SPIRAL_PITCH * DeveloperWaveGeometry.SPIRAL_OMEGA, ResonanceCatalog.SPIRAL_HEAD_RADIAL_SPEED), "spiral pitch and angular speed reproduce its radial head speed")
	var short_spiral := base_spiral.duplicate()
	short_spiral["spiral_mode"] = "short"
	var short_points := DeveloperWaveGeometry.front_points(short_spiral)
	_expect(is_equal_approx(short_points[-1].length() - short_points[0].length(), DeveloperWaveGeometry.SPIRAL_PITCH * TAU * 1.5), "short spiral window remains exactly 1.5 turns")
	_expect(short_points[0].length() > 0.0, "short spiral tail detaches from the center after erasing begins")
	_expect(absf(short_points[-1].y) < 0.001 and short_points[-1].x > 0.0, "short spiral head moves on its straight emission ray")
	var one_period := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL
	var one_beat_spiral := {"geometry": "spiral", "origin": Vector2.ZERO, "angle": 0.0, "age": one_period * 2.0, "spiral_mode": "short", "spiral_chirality": 1.0, "spiral_stop_age": ResonatorGameplayRules.SPIRAL_HEAD_STOP_AGE}
	var next_beat_spiral := one_beat_spiral.duplicate()
	next_beat_spiral["age"] = one_period * 3.0
	var one_beat_points := DeveloperWaveGeometry.front_points(one_beat_spiral)
	var next_beat_points := DeveloperWaveGeometry.front_points(next_beat_spiral)
	var turn_samples := roundi(DeveloperWaveGeometry.SPIRAL_SAMPLES_PER_TURN)
	_expect(absf(one_beat_points[0].distance_to(one_beat_points[turn_samples]) - ResonanceCatalog.GAME_CASCADE_SPACING) <= 0.01, "adjacent short-spiral turns stay exactly d apart")
	_expect(one_beat_points[turn_samples * 5 / 4].distance_to(next_beat_points[turn_samples / 4]) <= 0.01, "two consecutive short-spiral sections pass the same screen point exactly one T apart")
	_expect(absf(one_beat_points[-1].distance_to(next_beat_points[-1]) - ResonanceCatalog.GAME_CASCADE_SPACING) <= 0.01, "short spiral head moves straight by exactly d during one T")
	var long_spiral := base_spiral.duplicate()
	long_spiral["spiral_mode"] = "long"
	long_spiral["spiral_chirality"] = -1.0
	var long_points := DeveloperWaveGeometry.front_points(long_spiral)
	_expect(absf(long_points[-1].length() - ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS) <= 0.01, "long spiral grows strictly to the displayed effect boundary")
	var long_growth_a := {"geometry": "spiral", "origin": Vector2.ZERO, "angle": 0.0, "age": ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 2.0, "spiral_mode": "long", "spiral_chirality": -1.0}
	var long_growth_b := long_growth_a.duplicate()
	long_growth_b["age"] = ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 3.0
	var long_growth_points_a := DeveloperWaveGeometry.front_points(long_growth_a)
	var long_growth_points_b := DeveloperWaveGeometry.front_points(long_growth_b)
	_expect(absf(long_growth_points_a[-1].distance_to(long_growth_points_b[-1]) - ResonanceCatalog.GAME_CASCADE_SPACING) <= 0.01, "long spiral head grows straight by exactly d during one T")
	_expect(absf(long_growth_points_b[-1].y) <= 0.01 and long_growth_points_b[-1].x > 0.0, "long spiral growth head stays on its straight emission ray")
	_expect(long_growth_points_b[1].angle() < 0.0, "long spiral uses the accepted counter-clockwise outward winding")
	var long_boundary := long_growth_b.duplicate()
	long_boundary["age"] = ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 3.25
	var long_boundary_head := DeveloperWaveGeometry.front_points(long_boundary)[-1]
	var long_rotation := long_boundary.duplicate()
	long_rotation["age"] = ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 3.5
	var long_rotation_head := DeveloperWaveGeometry.front_points(long_rotation)[-1]
	var expected_long_rotation_head := long_boundary_head.rotated(DeveloperWaveGeometry.SPIRAL_OMEGA * ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 0.25)
	_expect(long_rotation_head.distance_to(expected_long_rotation_head) <= 0.02, "grown long spiral rotates clockwise at exactly one turn per T")
	var long_release_runtime := ResonanceRuntime.new()
	long_release_runtime.fire_volley([{"source_id": 1, "color_index": 3, "origin": Vector2.ZERO, "angle": 0.0}], true)
	long_release_runtime.advance(DeveloperWaveGeometry.SPIRAL_GROW_TIME, pry_arena)
	var release_boundary_points := DeveloperWaveGeometry.front_points(long_release_runtime.waves[0])
	long_release_runtime.remove_persistent_waves()
	_expect(DeveloperWaveGeometry.front_points(long_release_runtime.waves[0]) == release_boundary_points, "releasing a long spiral preserves its exact boundary geometry without a phase jump")
	long_release_runtime.advance(ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 0.5, pry_arena)
	var long_drain_a := DeveloperWaveGeometry.front_points(long_release_runtime.waves[0])
	long_release_runtime.advance(ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 0.5, pry_arena)
	var long_drain_b := DeveloperWaveGeometry.front_points(long_release_runtime.waves[0])
	_expect(absf(angle_difference(long_drain_a[0].angle(), long_drain_b[0].angle())) <= 0.001, "released long spiral tail moves on one straight ray")
	_expect(absf(long_drain_a[0].distance_to(long_drain_b[0]) - ResonanceCatalog.GAME_CASCADE_SPACING * 0.5) <= 0.02, "released long spiral tail advances straight at d per T")
	_expect(absf(long_drain_b[-1].length() - ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS) <= 0.01, "released long spiral head stays on the effect boundary while the figure rotates")
	var animated_spiral_runtime := ResonanceRuntime.new()
	animated_spiral_runtime.fire_volley([{"source_id": 1, "color_index": 3, "origin": Vector2.ZERO, "angle": 0.0}])
	animated_spiral_runtime.advance(ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 0.75, pry_arena)
	var appearing_spiral_points := DeveloperWaveGeometry.front_points(animated_spiral_runtime.waves[0])
	_expect(absf(appearing_spiral_points[-1].length() - ResonanceCatalog.GAME_CASCADE_SPACING * 0.75) <= 0.01, "short green spiral appears by growing its head from the resonator")
	animated_spiral_runtime.advance(ResonatorGameplayRules.SPIRAL_HEAD_STOP_AGE - ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 0.75, pry_arena)
	var stopped_spiral_points := DeveloperWaveGeometry.front_points(animated_spiral_runtime.waves[0])
	var stopped_spiral_head := stopped_spiral_points[-1]
	var stopped_spiral_tail := stopped_spiral_points[0]
	_expect(absf(stopped_spiral_head.length() - ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS) <= 0.01, "short green spiral head reaches and stops at the displayed effect boundary")
	animated_spiral_runtime.advance(ResonatorGameplayRules.SPIRAL_DRAIN_TIME * 0.5, pry_arena)
	var draining_spiral_points := DeveloperWaveGeometry.front_points(animated_spiral_runtime.waves[0])
	var draining_spiral_head := draining_spiral_points[-1]
	var draining_spiral_tail := draining_spiral_points[0]
	_expect(absf(draining_spiral_head.length() - stopped_spiral_head.length()) <= 0.01, "short green spiral head keeps its boundary radius during tail drainage")
	var expected_draining_head := stopped_spiral_head.rotated(-DeveloperWaveGeometry.SPIRAL_OMEGA * ResonatorGameplayRules.SPIRAL_DRAIN_TIME * 0.5)
	_expect(draining_spiral_head.distance_to(expected_draining_head) <= 0.02, "short green spiral rotates around the boundary during its drain phase")
	_expect(absf(angle_difference(stopped_spiral_tail.angle(), draining_spiral_tail.angle())) <= 0.001, "short green spiral tail moves on one straight ray during drainage")
	_expect(absf(stopped_spiral_tail.distance_to(draining_spiral_tail) - ResonanceCatalog.GAME_CASCADE_SPACING * 0.75) <= 0.02, "short green spiral tail advances straight by the drained turn distance")
	_expect(absf(draining_spiral_points[-1].length() - draining_spiral_points[0].length() - ResonanceCatalog.GAME_CASCADE_SPACING * 0.75) <= 0.02, "short green spiral drains half of its one-and-a-half-turn tail in half the drain phase")
	animated_spiral_runtime.advance(ResonatorGameplayRules.SPIRAL_DRAIN_TIME * 0.5 + 0.001, pry_arena)
	_expect(animated_spiral_runtime.waves.is_empty(), "short green spiral disappears only after its tail has fully drained")
	var first_line := {"geometry": "line", "origin": Vector2.ZERO, "angle": 0.0, "extent": 0.0}
	var next_line := first_line.duplicate()
	next_line["extent"] = ResonanceCatalog.GAME_CASCADE_SPACING
	var first_line_points := DeveloperWaveGeometry.front_points(first_line)
	var next_line_points := DeveloperWaveGeometry.front_points(next_line)
	var first_line_center := (first_line_points[0] + first_line_points[1]) * 0.5
	var next_line_center := (next_line_points[0] + next_line_points[1]) * 0.5
	_expect(is_equal_approx(first_line_center.distance_to(next_line_center), ResonanceCatalog.GAME_CASCADE_SPACING), "straight cascade fronts use the shared circle spacing")
	var solved_grid_velocity := ResonancePersistentGeometry._solve_normal_system(Vector2.RIGHT, Vector2.DOWN, Vector2(118.0, 118.0))
	_expect(solved_grid_velocity.is_equal_approx(Vector2(118.0, 118.0)), "global straight-wave grids solve both normal velocity constraints")
	var cascade_step_a := ResonancePersistentGeometry._solve_normal_system(Vector2.RIGHT, Vector2.DOWN, Vector2(ResonanceCatalog.GAME_CASCADE_SPACING, 0.0))
	var cascade_step_b := ResonancePersistentGeometry._solve_normal_system(Vector2.RIGHT, Vector2.DOWN, Vector2(0.0, ResonanceCatalog.GAME_CASCADE_SPACING))
	_expect((cascade_step_a / 3.0 * 3.0).is_equal_approx(cascade_step_a) and (cascade_step_b / 3.0 * 3.0).is_equal_approx(cascade_step_b), "repeated rhomb cascades land exactly three grid edges apart")
	var lattice_u := Vector2(12.0, 0.0)
	var lattice_v := Vector2(4.0, 9.0)
	var irregular_intersection := 2.0 * lattice_u - lattice_v + Vector2(3.2, -2.1)
	var irregular_seed := ResonancePersistentGeometry._nearest_lattice_vertex(irregular_intersection, lattice_u, lattice_v)
	_expect(irregular_seed == Vector2i(2, -1), "rhomb grid finds the nearest lattice vertex for an irregular manual volley")
	var irregular_offset := ResonancePersistentGeometry._lattice_vertex_offset(irregular_intersection, irregular_seed, lattice_u, lattice_v)
	var corrected_vertex := float(irregular_seed.x) * lattice_u + float(irregular_seed.y) * lattice_v + irregular_offset
	_expect(corrected_vertex.is_equal_approx(irregular_intersection), "off-phase manual volleys remain exactly vertex-anchored")
	_expect(ResonancePersistentGeometry._lattice_vertex_offset(2.0 * lattice_u - lattice_v, Vector2i(2, -1), lattice_u, lattice_v).is_zero_approx(), "fixed-period cascades continue sharing the common rhomb lattice")
	var yy_a0 := {"volley_index": 0}
	var yy_a1 := {"volley_index": 1}
	var yy_b0 := {"volley_index": 0}
	var yy_b1 := {"volley_index": 1}
	_expect(not DeveloperResonanceGeometry._yy_reverse_sweep(yy_a0, yy_b0), "yellow checkerboard starts with an A-to-B sweep")
	_expect(DeveloperResonanceGeometry._yy_reverse_sweep(yy_a0, yy_b1) and DeveloperResonanceGeometry._yy_reverse_sweep(yy_a1, yy_b0), "yellow checkerboard reverses adjacent intersections to B-to-A")
	_expect(not DeveloperResonanceGeometry._yy_reverse_sweep(yy_a1, yy_b1), "yellow checkerboard returns diagonal intersections to A-to-B")
	_expect(is_equal_approx(DeveloperResonanceGeometry.YY_CYCLE_TIME, 2.0 * ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL), "yellow fan pulse cycle lasts exactly two cascade periods")
	_expect(is_equal_approx(DeveloperResonanceGeometry.YY_PLATEAU_TIME + DeveloperResonanceGeometry.YY_FADE_TIME, DeveloperResonanceGeometry.YY_CYCLE_TIME), "yellow fan appearance and fade exactly fill its pulse cycle")
	_expect(is_equal_approx(DeveloperResonanceGeometry.YY_PARENT_HALF_LENGTH, 0.88 * (24.0 + 92.0 * DeveloperResonanceGeometry.YY_PLATEAU_TIME)), "all yellow fan rows use the accepted bottom-row size")
	var kg_final_diameter := 2.0 * DeveloperResonanceGeometry.KG_BASE_OUTER_RADIUS * pow(DeveloperResonanceGeometry.GOLDEN_RATIO, 1.0)
	_expect(is_equal_approx(kg_final_diameter, ResonanceCatalog.GAME_CASCADE_SPACING * DeveloperResonanceGeometry.KG_FINAL_DIAMETER_TO_CASCADE_SPACING), "final gold-red stars nearly touch across one cascade step")
	_expect(DeveloperResonanceGeometry.LISSAJOUS_RATIOS == [Vector2i(2, 1)], "Lissajous resonances use only the accepted 2-to-1 frequency ratio")
	var lissajous_group := {"first": {"volley_index": 2, "source_id": 1}, "second": {"volley_index": 5, "source_id": 2}}
	var reversed_lissajous_group := {"first": lissajous_group["second"], "second": lissajous_group["first"]}
	_expect(DeveloperResonanceGeometry._lissajous_ratio(lissajous_group) == DeveloperResonanceGeometry._lissajous_ratio(reversed_lissajous_group) and is_equal_approx(DeveloperResonanceGeometry._lissajous_phase_offset(lissajous_group), DeveloperResonanceGeometry._lissajous_phase_offset(reversed_lissajous_group)), "Lissajous mode and phase are stable under source ordering")
	var lissajous_period := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL
	_expect(is_equal_approx(DeveloperResonanceGeometry._lissajous_clock(lissajous_period * 2.0, lissajous_group) - DeveloperResonanceGeometry._lissajous_clock(0.0, lissajous_group), TAU), "Lissajous projection parameter completes one cycle per two cascade periods")
	_expect(is_equal_approx(DeveloperResonanceGeometry._lissajous_precession(lissajous_period * 8.0, lissajous_group) - DeveloperResonanceGeometry._lissajous_precession(0.0, lissajous_group), TAU), "Lissajous phase precession completes one turn per eight cascade periods")
	_expect(is_equal_approx(DeveloperResonanceGeometry._lissajous_fast_coordinate(Vector2i(2, 1), PI * 0.25, 0.0), 1.0), "F/S projection uses the fast coordinate of the shared Lissajous oscillator")
	_expect(DeveloperResonanceGeometry._lissajous_position(Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, 4.0, 10.0, Vector2i(2, 1), PI * 0.5, 0.0).is_equal_approx(Vector2(10.0, 0.0)), "base 2-to-1 Lissajous geometry retains its node-aligned slow extremum")
	var mst_points: Array[Vector2] = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	var mst_candidates: Array[Dictionary] = [
		{"first": Vector2.ZERO, "second": Vector2.RIGHT},
		{"first": Vector2.RIGHT, "second": Vector2.ONE},
		{"first": Vector2.ONE, "second": Vector2.DOWN},
		{"first": Vector2.DOWN, "second": Vector2.ZERO},
		{"first": Vector2.ZERO, "second": Vector2.ONE},
	]
	var mst_edges := ResonanceGraphGeometry._minimum_spanning_forest(mst_candidates, mst_points)
	_expect(mst_edges.size() == mst_points.size() - 1, "F/F and F/S minimum spanning tree connects each cloud without cyclic resonance edges")
	var mst_uses_diagonal := false
	for edge in mst_edges:
		var first: Vector2 = edge["first"]
		var second: Vector2 = edge["second"]
		if (first == Vector2.ZERO and second == Vector2.ONE) or (first == Vector2.ONE and second == Vector2.ZERO):
			mst_uses_diagonal = true
	_expect(not mst_uses_diagonal, "F/F and F/S Kruskal selection prefers shorter Delaunay edges")
	var fs_identity_groups := [{
		"points": [Vector2(0.0, -3.0), Vector2(0.0, 3.0)],
		"first": {"origin": Vector2(-2.0, 0.0), "id": 3},
		"second": {"origin": Vector2(2.0, 0.0), "id": 7},
		"resonance_key": "fs:3:7",
	}]
	_expect(ResonanceGraphGeometry._point_resonance_identity(Vector2(0.0, -1.0), fs_identity_groups) != ResonanceGraphGeometry._point_resonance_identity(Vector2(0.0, 1.0), fs_identity_groups), "F/S history distinguishes the two intersection branches of one wave pair")
	var fs_retention := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * DeveloperResonanceGeometry.FS_EDGE_RETENTION_PERIODS
	_expect(is_equal_approx(DeveloperResonanceGeometry._fs_history_alpha(0.0), 1.0) and is_zero_approx(DeveloperResonanceGeometry._fs_history_alpha(fs_retention)), "departed F/S MST runners fade for exactly one cascade period")
	var fs_state := {"fs_edges": {}}
	var fs_groups := [{
		"points": [Vector2(0.0, -3.0), Vector2(0.0, 3.0)],
		"first": {"origin": Vector2(-2.0, 0.0), "id": 3, "volley_index": 1, "source_id": 1},
		"second": {"origin": Vector2(2.0, 0.0), "id": 7, "volley_index": 1, "source_id": 2},
		"resonance_key": "fs:3:7",
		"effect_age": 0.25,
	}]
	ResonancePersistentGeometry.advance({"fs": fs_groups}, {"fs": fs_state}, Rect2(), 1.0)
	_expect(not fs_state["fs_edges"].is_empty(), "F/S history is advanced by runtime geometry without a render pass")
	ResonancePersistentGeometry.advance({}, {"fs": fs_state}, Rect2(), 1.001 + fs_retention)
	_expect(fs_state["fs_edges"].is_empty(), "F/S history expires in runtime geometry without a render pass")
	var delaunay_groups := [{"first": {"origin": Vector2(-10.0, 0.0)}, "second": {"origin": Vector2(10.0, 0.0)}}]
	var delaunay_points: Array[Vector2] = [Vector2(-4.0, -4.0), Vector2(0.0, -6.0), Vector2(4.0, -4.0), Vector2(-4.0, 4.0), Vector2(0.0, 6.0), Vector2(4.0, 4.0)]
	var delaunay_clouds := DeveloperResonanceGeometry._split_intersection_clouds(delaunay_points, delaunay_groups)
	_expect(delaunay_clouds.size() == 2 and delaunay_clouds[0].size() == 3 and delaunay_clouds[1].size() == 3, "blue Delaunay stages split intersections into the same upper and lower clouds as red Voronoi")
	var guarded_stages := DeveloperResonanceGeometry._guarded_delaunay_stages(delaunay_points, delaunay_groups)
	_expect(guarded_stages.size() == 2, "blue edges and circumcircles share the guarded Delaunay stage")
	var many_delaunay_points: Array[Vector2] = []
	for point_index in range(65):
		many_delaunay_points.append(Vector2(float(point_index) * 8.0, 0.0))
	var complete_delaunay_points := DeveloperResonanceGeometry._unique_points([{"points": many_delaunay_points}])
	_expect(complete_delaunay_points.size() == 65, "Delaunay resonances retain every active unique intersection beyond the old display cap")
	var close_effect_points := [Vector2(100.0, 100.0), Vector2(101.0, 100.0)]
	var green_pair_group := {
		"points": close_effect_points,
		"first": {"origin": Vector2(60.0, 100.0), "color_index": 3, "age": 2.0},
		"second": {"origin": Vector2(140.0, 100.0), "color_index": 3, "age": 2.0},
		"effect_age": 2.0,
	}
	var leaf_model := ResonanceRenderModel.new()
	DeveloperResonanceGeometry._append_gielis_leaves(leaf_model, [green_pair_group], 0.0)
	_expect(leaf_model.seal().size() == close_effect_points.size() * 4, "dense Green intersections each retain all four Gielis leaf stages")
	var fourier_group := green_pair_group.duplicate(true)
	fourier_group["first"]["color_index"] = 2
	var fourier_model := ResonanceRenderModel.new()
	DeveloperResonanceGeometry._append_radial_fourier(fourier_model, [fourier_group], 0.0)
	_expect(fourier_model.seal().size() >= close_effect_points.size(), "dense Cyan/Green intersections each retain a radial Fourier figure")
	var bush_group := green_pair_group.duplicate(true)
	bush_group["second"]["color_index"] = 4
	bush_group["second"]["angle"] = 0.0
	var one_bush_model := ResonanceRenderModel.new()
	var one_bush_group := bush_group.duplicate(true)
	one_bush_group["points"] = [close_effect_points[0]]
	DeveloperResonanceGeometry._append_branching_bushes(one_bush_model, [one_bush_group])
	var dense_bush_model := ResonanceRenderModel.new()
	DeveloperResonanceGeometry._append_branching_bushes(dense_bush_model, [bush_group])
	_expect(dense_bush_model.seal().size() == one_bush_model.seal().size() * close_effect_points.size(), "dense Green/Yellow intersections never merge branching bushes")
	var star_group := green_pair_group.duplicate(true)
	star_group["first"]["color_index"] = 5
	star_group["second"]["color_index"] = 6
	var star_model := ResonanceRenderModel.new()
	DeveloperResonanceGeometry._append_inflation_stars(star_model, [star_group], 0.0)
	_expect(star_model.seal().size() == close_effect_points.size() * DeveloperResonanceGeometry.KG_STAGE_COUNT, "dense Gold/Red intersections each retain every inflation-star stage")
	var fs_dense_state := {"fs_edges": {
		"a": {"first": Vector2(0.0, 0.0), "second": Vector2(20.0, 0.0), "seed": 1, "birth_time": 0.0, "last_seen": 1.0},
		"b": {"first": Vector2(1.0, 0.0), "second": Vector2(21.0, 0.0), "seed": 2, "birth_time": 0.0, "last_seen": 1.0},
	}}
	var fs_dense_model := ResonanceRenderModel.new()
	DeveloperResonanceGeometry._append_persistent_lissajous_projections(fs_dense_model, fs_dense_state, 1.0)
	_expect(fs_dense_model.seal().size() == 4, "nearby Violet/Blue history edges retain two independent runners")
	_expect(DeveloperResonanceGeometry._triangle_uses_only_real_points(Vector3i(0, 1, 2), 3), "cocircular stabilization recognizes an entirely real Delaunay triangle")
	_expect(not DeveloperResonanceGeometry._triangle_uses_only_real_points(Vector3i(0, 1, 3), 3), "cocircular stabilization preserves triangles touching the guard ring")
	var rosette_incircle := DeveloperResonanceGeometry._triangle_incircle(Vector2.ZERO, Vector2(6.0, 0.0), Vector2(0.0, 8.0))
	_expect(Vector2(rosette_incircle["center"]).is_equal_approx(Vector2(2.0, 2.0)) and is_equal_approx(float(rosette_incircle["radius"]), 2.0), "cyan rosettes use the exact incircle of each real Delaunay triangle")
	var adjacent_rosette_incircle := DeveloperResonanceGeometry._triangle_incircle(Vector2(6.0, 0.0), Vector2(6.0, 8.0), Vector2(0.0, 8.0))
	_expect(Vector2(rosette_incircle["center"]).distance_to(Vector2(adjacent_rosette_incircle["center"])) + 0.001 >= float(rosette_incircle["radius"]) + float(adjacent_rosette_incircle["radius"]), "incircles keep cyan rosettes disjoint across a shared Delaunay edge")
	var cascade_period := DeveloperResonanceGeometry.CYAN_ROSETTE_ANIMATION_PERIOD
	_expect(is_equal_approx(cascade_period, ResonatorGameplayRules.T), "cyan G/G animation follows the shared metronome cadence")
	_expect(DeveloperResonanceGeometry.CYAN_ROSETTE_LAYERS == [1, 3], "cyan rosettes retain only their second and fourth geometric layers")
	_expect(is_equal_approx(DeveloperResonanceGeometry._cyan_rosette_period_progress(cascade_period, 0), 1.0), "cyan rosette second layer completes during the first main-branch animation period")
	_expect(is_zero_approx(DeveloperResonanceGeometry._cyan_rosette_period_progress(cascade_period, 1)), "cyan rosette expansion and new second layer start after the first main-branch animation period")
	_expect(is_equal_approx(DeveloperResonanceGeometry._cyan_rosette_period_progress(cascade_period * 2.0, 1), 1.0), "cyan rosette fourth layer and new second layer complete after two main-branch animation periods")
	var source_layer_two := DeveloperResonanceGeometry._cyan_rosette_front_params(0.86, 1)
	_expect(source_layer_two.is_equal_approx(Vector4(1.2292, 0.14, 0.05, 0.952)), "cyan rosette second-layer parameters exactly match the accepted Python source")
	var source_layer_four := DeveloperResonanceGeometry._cyan_rosette_front_params(0.52, 3)
	_expect(source_layer_four.is_equal_approx(Vector4(0.8144, 0.30, 0.11, 1.414)), "cyan rosette fourth-layer parameters exactly match the accepted Python source")
	var reference_circle := {"center": Vector2.ZERO, "radius_sq": 100.0}
	var equivalent_circle := {"center": Vector2(0.4, -0.3), "radius_sq": 102.01}
	var distinct_circle := {"center": Vector2(5.0, 0.0), "radius_sq": 100.0}
	_expect(DeveloperResonanceGeometry._circumcircles_are_equivalent(reference_circle, equivalent_circle, 10.0), "near-cocircular Delaunay alternatives share one stable visual primitive")
	_expect(not DeveloperResonanceGeometry._circumcircles_are_equivalent(reference_circle, distinct_circle, 10.0), "distinct Delaunay circumcircles remain separate visual primitives")
	var unit_tile := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	_expect(ResonancePersistentGeometry._penrose_tile_center(unit_tile, 2.0, 0.0).is_equal_approx(Vector2.ONE), "Penrose reveal uses transformed global tile centers")
	var near_penrose_tiles: Dictionary = ResonancePersistentGeometry.INFINITE_PENROSE.tiles_around(Vector2.ZERO, 3.0)
	var distant_penrose_tiles: Dictionary = ResonancePersistentGeometry.INFINITE_PENROSE.tiles_around(Vector2(48.0, -31.0), 3.0)
	_expect(not near_penrose_tiles.is_empty() and not distant_penrose_tiles.is_empty(), "Penrose pentagrid generates tiles around arbitrarily distant visible regions")
	var chunked_penrose_tiles := {}
	for pair_index in range(ResonancePersistentGeometry.INFINITE_PENROSE.FAMILY_PAIRS.size()):
		chunked_penrose_tiles.merge(ResonancePersistentGeometry.INFINITE_PENROSE.tiles_around_family_pair(Vector2.ZERO, 3.0, pair_index), true)
	_expect(chunked_penrose_tiles.keys().all(func(key): return near_penrose_tiles.has(key)) and chunked_penrose_tiles.size() == near_penrose_tiles.size(), "incremental Penrose family chunks reproduce the monolithic window exactly")
	var async_penrose_state := {
		"penrose_tiles": near_penrose_tiles,
		"penrose_cache_center": Vector2.ZERO,
		"penrose_cache_radius": 3.0,
	}
	var async_target := Vector2(1.0, 0.0)
	ResonancePersistentGeometry._start_penrose_window_build(async_penrose_state, async_target, 3.0)
	var published_partial_window := false
	var async_poll_count := 0
	while async_penrose_state.has("penrose_build_thread") and async_poll_count < 2000:
		var before_poll_tiles: Dictionary = async_penrose_state["penrose_tiles"]
		ResonancePersistentGeometry._poll_penrose_window_build(async_penrose_state)
		if async_penrose_state.has("penrose_build_thread") and async_penrose_state["penrose_tiles"] != before_poll_tiles:
			published_partial_window = true
		OS.delay_msec(1)
		async_poll_count += 1
	var expected_async_tiles: Dictionary = ResonancePersistentGeometry.INFINITE_PENROSE.tiles_around(async_target, 3.0)
	var actual_async_tiles: Dictionary = async_penrose_state["penrose_tiles"]
	_expect(not published_partial_window and not async_penrose_state.has("penrose_build_thread"), "Penrose belt remains private until every worker chunk completes")
	_expect(actual_async_tiles.keys().all(func(key): return expected_async_tiles.has(key)) and actual_async_tiles.size() == expected_async_tiles.size(), "background Penrose belt atomically reproduces the requested window")
	var bush_segments := DeveloperResonanceGeometry._build_local_bush()
	_expect(DeveloperResonanceGeometry.BUSH_INITIAL_COMPLETED_BRANCHES == 1, "branching bush animation starts directly from its second step")
	for branch_index in range(5):
		var branch_segments: Array[Dictionary] = []
		for segment in bush_segments:
			if int(segment["branch_index"]) == branch_index:
				branch_segments.append(segment)
		_expect(not branch_segments.is_empty(), "branching bush contains all five sequential branches")
		if branch_segments.is_empty():
			continue
		var branch_start: float = branch_segments[0]["birth"]
		var branch_end: float = branch_segments[-1]["birth"] + branch_segments[-1]["growth_duration"]
		_expect(is_equal_approx(branch_start, float(branch_index) * ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL), "each bush branch starts after the previous cascade period")
		_expect(is_equal_approx(branch_end, float(branch_index + 1) * ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL), "each bush branch grows for exactly one cascade period")

	var allowed_render_commands := [&"polyline", &"multiline", &"circle", &"line", &"arc"]
	for preset_index in range(room.PRESETS.size()):
		room._clear_room()
		room._load_preset(preset_index)
		var single_preset: Dictionary = room.PRESETS[preset_index]
		var single_pair: Vector2i = single_preset["pair"]
		var single_resonance_id := String(ResonanceCatalog.resonance_spec(single_pair.x, single_pair.y)["id"])
		room._fire_volley()
		var observed_single_group := false
		var observed_single_figure := false
		for _sample_index in range(18):
			room._runtime.advance(ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 0.20, room.ARENA_RECT)
			room._runtime_snapshot = room._runtime.snapshot()
			var single_groups: Dictionary = room._runtime_snapshot["groups_by_type"]
			observed_single_group = observed_single_group or single_groups.has(single_resonance_id)
			for command in DeveloperResonanceGeometry.build_snapshot(room._runtime_snapshot, room.ARENA_RECT):
				var role := StringName(command.get("visual_role", &""))
				if role in [&"resonance_stroke", &"resonance_effect"] and Color(command["color"]).a > 0.001:
					observed_single_figure = true
		_expect(observed_single_group, "preset %d creates %s from one wave per resonator" % [preset_index, single_resonance_id])
		_expect(observed_single_figure, "preset %d shows a base %s figure from one wave per resonator" % [preset_index, single_resonance_id])

	for preset_index in range(room.PRESETS.size()):
		room._clear_room()
		room._load_preset(preset_index)
		var preset: Dictionary = room.PRESETS[preset_index]
		var pair: Vector2i = preset["pair"]
		var resonance_id := String(ResonanceCatalog.resonance_spec(pair.x, pair.y)["id"])
		var observed_resonance := false
		var observed_resonance_primitives := false
		for _cascade_index in range(6):
			if preset_index == 6: # Z/Z needs the moving short-spiral train for its accepted intersections.
				room._fire_volley()
			else:
				room._fire_cascade_step()
			for _sample_index in range(4):
				room._runtime.advance(ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 0.25, room.ARENA_RECT)
				room._runtime_snapshot = room._runtime.snapshot()
				var preset_groups: Dictionary = room._runtime_snapshot["groups_by_type"]
				observed_resonance = observed_resonance or preset_groups.has(resonance_id)
				var render_commands := DeveloperResonanceGeometry.build_snapshot(room._runtime_snapshot, room.ARENA_RECT)
				observed_resonance_primitives = observed_resonance_primitives or render_commands.size() > (room._runtime.waves.size() * 3)
				for command in render_commands:
					_expect(StringName(command.get("type", &"")) in allowed_render_commands, "preset %d geometry emits only renderer-neutral primitives" % preset_index)
					if StringName(command.get("type", &"")) == &"circle":
						_expect(command.get("visual_role", &"") == &"resonance_effect", "preset %d emits no generic bright marker at a wave intersection" % preset_index)
					if command.get("visual_role", &"") == &"resonance_stroke":
						var standardized_width := float(command["width"])
						_expect(
							is_equal_approx(standardized_width, ResonanceVisualStyle.RESONANCE_GLOW_WIDTH)
							or is_equal_approx(standardized_width, ResonanceVisualStyle.RESONANCE_GLOW_WIDTH * ResonanceVisualStyle.MAIN_WIDTH_RATIO)
							or is_equal_approx(standardized_width, ResonanceVisualStyle.CORE_WIDTH),
							"preset %d emits no resonance contour outside the shared three widths" % preset_index
						)
		_expect(observed_resonance, "preset %d produces its accepted %s resonance geometry before fronts reach their effect-radius limit" % [preset_index, resonance_id])
		_expect(observed_resonance_primitives, "preset %d adds resonance primitives before fronts reach their effect-radius limit" % preset_index)

	room._set_gameplay_mode(true)
	for preset_index in range(room.PRESETS.size()):
		room._clear_room()
		var gameplay_preset: Dictionary = room.PRESETS[preset_index]
		var gameplay_pair: Vector2i = gameplay_preset["pair"]
		for source_index in range(2):
			room._select_color(gameplay_pair[source_index])
			var normalized_position: Vector2 = gameplay_preset["positions"][source_index]
			var gameplay_position: Vector2 = room.ARENA_RECT.position + normalized_position * room.ARENA_RECT.size
			room._place_resonator(gameplay_position, float(gameplay_preset["angles"][source_index]))
		var gameplay_resonance_id := String(ResonanceCatalog.resonance_spec(gameplay_pair.x, gameplay_pair.y)["id"])
		var observed_gameplay_resonance := false
		for _volley_index in range(6):
			room._fire_volley()
			for _sample_index in range(4):
				room._runtime.advance(ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL * 0.25, room.ARENA_RECT)
				var gameplay_groups: Dictionary = room._runtime.snapshot()["groups_by_type"]
				observed_gameplay_resonance = observed_gameplay_resonance or gameplay_groups.has(gameplay_resonance_id)
		_expect(observed_gameplay_resonance, "gameplay placement and manual volleys preserve preset %d resonance %s within the effect-radius limit" % [preset_index, gameplay_resonance_id])

	var renderer_source := FileAccess.get_file_as_string("res://scripts/dev/DeveloperResonanceRenderer.gd")
	_expect(not "ResonanceCatalog" in renderer_source and not "DeveloperWaveGeometry" in renderer_source, "passive renderer has no dependency on gameplay catalogs or wave geometry")
	_expect(not "simulation_age" in renderer_source and not "groups_by_type" in renderer_source, "passive renderer has no simulation or resonance-group inputs")
	room._simulation_paused = true
	await process_frame
	var snapshot_before_draw: Dictionary = room._runtime_snapshot.duplicate(true)
	room.queue_redraw()
	await process_frame
	_expect(room._runtime_snapshot == snapshot_before_draw, "rendering a paused runtime snapshot does not mutate simulation or persistent geometry")
	room.queue_free()
	await process_frame
	_finish()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("developer_room_smoke: PASS")
		quit(0)
		return
	for failure in _failures:
		push_error("developer_room_smoke: %s" % failure)
	quit(1)
