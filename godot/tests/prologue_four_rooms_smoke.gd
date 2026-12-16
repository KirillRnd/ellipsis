extends SceneTree
## Run with --headless --path godot --fixed-fps 30 --script res://tests/prologue_four_rooms_smoke.gd
## Use scene and combat fixtures for the lessons. All dialogue passes through the viewport.

const PROLOGUE_SCENE := preload("res://scenes/PrologueFourRooms.tscn")
var failures: Array[String] = []
var lines_read := 0
var checks := 0
var progress: ProgressState
var settings: SettingsMenu
var scene_ui: SceneUiRuntime
var audio: AudioRuntime


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	progress = root.get_node("Progress") as ProgressState
	settings = root.get_node("Settings") as SettingsMenu
	scene_ui = root.get_node("SceneUI") as SceneUiRuntime
	audio = root.get_node("Audio") as AudioRuntime
	var saved := progress.serialize()
	var persist := progress.persistence_enabled
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	create_timer(60.0).timeout.connect(func():
		push_error("Prologue smoke timed out at " + scene_ui.current_scene_id)
		quit(1)
	)
	var p := PROLOGUE_SCENE.instantiate() as PrologueFourRooms
	p.perform_scene_transition = false
	root.add_child(p)
	await process_frame
	await process_frame
	await run_route(p)
	p.queue_free()
	await process_frame
	settings._dismiss_interface_for_debug_navigation()
	if failures.is_empty():
		await map_resume(false)
		await map_resume(true)
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	progress.restore(saved, false)
	progress.persistence_enabled = persist
	for i in 30:
		OS.delay_msec(10)
		await process_frame
	var result := "prologue_four_rooms_smoke: PASS" if failures.is_empty() else "prologue_four_rooms_smoke: FAIL"
	print(result, " (", checks, " checks, ", lines_read, " dialogue lines)")
	quit(0 if failures.is_empty() else 1)


func map_resume(accepted: bool) -> void:
	# Two independent save boundaries. No inherited presentation state from the run above.
	progress.reset_for_new_game(false)
	progress.set_progress_value(&"prologue.layout_version", PrologueFourRooms.PROLOGUE_LAYOUT_VERSION)
	progress.set_progress_value(&"prologue.room", 13)
	progress.set_story_flag(&"prologue.violet_legacy_acquired")
	if accepted:
		progress.set_story_flag(&"prologue.astarim_dead")
		progress.set_story_flag(&"prologue.legacy_acquired")
		progress.set_snapshot(&"prologue.first_map.presentation", {"phase":"selection_accepted", "destination_id":"rahn_crossing"})
	var game := PROLOGUE_SCENE.instantiate() as PrologueFourRooms
	game.perform_scene_transition = false
	root.add_child(game)
	await process_frame
	await process_frame
	if accepted:
		check(game.completed and progress.session_location().scene_id == &"bank" and not settings._document_open, "resume accepted destination without replaying the old scene")
	else:
		check(game._first_map_phase == &"entry" and game._scene_dialogue_overlay.is_active(), "direct 4.4 enters map monologue even without a death flag")
		if await read_lines(game._scene_dialogue_overlay, "prologue.first_map.entry"):
			check(settings._document_open and settings._first_map_required, "direct 4.4 opens mandatory map")
			await click(settings._document_host.map.disc_center(&"violet", settings._document_rendered_rect()))
			check(game.completed and game.legacy_acquired, "direct 4.4 completes via Violet disc")
	game.queue_free()
	await process_frame
	settings._dismiss_interface_for_debug_navigation()


func run_route(p: PrologueFourRooms) -> void:
	var field := p.adventure.presentation_overlay()
	var scene := p._scene_dialogue_overlay
	var workshop_astarim := p.adventure.item_by_id(&"astarim")
	if not check(p.current_room == 0 and workshop_astarim != null, "scene 1 is Astarim dialogue"): return
	check(not workshop_astarim.visible, "Adventure Astarim is hidden while his dialogue portrait is visible")
	check(scene_ui.current_scene_id == "1.1", "scene contract exposes the short 1.1 debug identifier")
	check(audio._music_director.get_current_cue_id() == &"prologue.mood.evening_blue", "scene 1 music")
	check(
		scene_ui._debug_root != null and scene_ui._debug_root.visible == SceneUiContract.show_debug_guides(),
		"scene contract guides follow the explicit debug project setting",
	)
	for portrait in [field._left, field._right]:
		var box: Rect2 = portrait.get_global_rect()
		check(SceneUiContract.STAGE_RECT.encloses(box), "intro portraits fit inside the workshop below the header")
		check(portrait.texture != null and box.size == Vector2(462, 440), "cropped opening portrait uses the framed size")
	if not await read_lines(field, "workshop.enter"): return
	check(workshop_astarim.visible, "Adventure Astarim returns after the dialogue closes")
	workshop_astarim.set_hovered(true)
	check(workshop_astarim._sprite_outline.visible, "textured Adventure characters use an alpha-silhouette hover outline")
	var workshop_table := p.adventure.item_by_id(&"blueprint_table")
	var tabletop := SceneUiContract.STAGE_RECT.position + Vector2(390, 410) * SceneUiContract.STAGE_RECT.size / SceneUiContract.VIEW_RECT.size
	if not check(workshop_table != null and workshop_table.hit_test(tabletop), "drawn tabletop opens the first Blueprint"): return
	check(p.adventure.item_by_id(&"next") == null, "street no longer masquerades as Blueprint interaction")
	workshop_table.set_hovered(true)
	check(workshop_table._paper_glow.visible, "paper on the table has a local silhouette glow")
	workshop_astarim.set_hovered(false)
	workshop_table.set_hovered(false)
	await click(tabletop)
	check(p.current_room == 1 and settings._document_open and equipped_count(progress) == 1, "scene 2 is Cyan Blueprint")
	check(audio.current_music_cue_id() == &"prologue.mood.salt_and_still_water", "Cyan Blueprint plays Salt and Still Water")
	check(scene_ui.current_scene_id == "1.2" and scene_ui.current_scene_type == SceneUiContract.SceneType.DOCUMENT, "Blueprint uses the fixed DOCUMENT type and short ID")
	check(p._scene_dialogue_overlay.is_active(), "Cyan Blueprint opens with the 1.2 interlude dialogue")
	if not await read_lines(scene, "prologue.first_blueprint.entry"): return
	if not check(is_instance_valid(settings._blueprint_diagram) and not settings._blueprint_card_entries.is_empty(), "Blueprint renders diagram and cyan card"): return
	var expected_inventory_heading := "ДОСТУПНЫЕ РЕЗОНАТОРЫ" if settings.current_language == "ru" else "AVAILABLE RESONATORS"
	check(settings._document_inventory.get_children().any(func(child): return child is Label and (child as Label).text == expected_inventory_heading), "Blueprint inventory uses the player-facing Available Resonators heading")
	check(settings._blueprint_button.icon == SettingsMenu.BLUEPRINT_SCROLL_TEXTURE and settings._blueprint_button.text.is_empty(), "Blueprint interface button uses the rolled Blueprint asset")
	check(settings._blueprint_button.size == settings._map_button.size, "Blueprint and map icons use identical button bounds")
	# v8 gives the Blueprint scroll its own caption and contrast treatment;
	# equal icon scale is no longer part of the navigation contract.
	check(settings._blueprint_diagram._required_vertex == 0, "Blueprint placement hint glows inside the required safe-zone circle")
	check(is_equal_approx(settings._blueprint_diagram._safe_zone_radius, settings._blueprint_slot_radius()), "dark Blueprint slots use the authored circle radius after document scaling")
	var required_slot_glow := settings._blueprint_overlay.get_node_or_null("RequiredSlotGlow") as Control
	check(required_slot_glow != null and required_slot_glow.size.is_equal_approx(Vector2.ONE * settings._blueprint_slot_radius() * 2.0), "required-slot shader glow stays inside the authored circle bounds")
	var blueprint_vertices := settings._blueprint_vertex_positions()
	var blueprint_sides := [
		blueprint_vertices[0].distance_to(blueprint_vertices[1]),
		blueprint_vertices[1].distance_to(blueprint_vertices[2]),
		blueprint_vertices[2].distance_to(blueprint_vertices[0]),
	]
	check(maxf(blueprint_sides[0], maxf(blueprint_sides[1], blueprint_sides[2])) - minf(blueprint_sides[0], minf(blueprint_sides[1], blueprint_sides[2])) < 1.0, "Blueprint outer vertices remain an equilateral triangle after document scaling")
	var ordinary_violet := ResonatorVisualCatalog.VIOLET_THIRD_TEXTURE
	var violet_rect := ResonatorVisualCatalog.rect_for_keypoint_span(ordinary_violet, Vector2(100, 100), 72.0)
	check(is_equal_approx(violet_rect.size.x / violet_rect.size.y, float(ordinary_violet.get_width()) / float(ordinary_violet.get_height())), "ordinary Violet and all catalog Resonators preserve aspect ratio under keypoint sizing")
	check(violet_rect.position + ResonatorVisualCatalog.anchor_px(ordinary_violet) * ResonatorVisualCatalog.scale_for_keypoint_span(ordinary_violet, 72.0) == Vector2(100, 100), "Resonator keypoint sizing keeps the crystal anchor fixed")
	var cyan_card: Dictionary = settings._blueprint_card_entries[0]
	var cyan_hover := InputEventMouseMotion.new()
	cyan_hover.position = (cyan_card["rect"] as Rect2).get_center()
	settings._handle_blueprint_pointer(cyan_hover)
	var cyan_portrait := (cyan_card["control"] as Control).get_node("Sprite") as ResonatorPortrait
	check(cyan_portrait.hovered and cyan_portrait._hover_glow.visible, "Blueprint Resonators receive shader silhouette glow on hover")
	check(Color((cyan_portrait._hover_glow.material as ShaderMaterial).get_shader_parameter("outline_color")).is_equal_approx(Color(ResonanceCatalog.color_spec(2)["color"], 0.96)), "Resonator hover glow matches its wave color")
	settings.close_document()
	check(settings._document_open, "required Blueprint cannot be skipped")
	drag_card(settings, &"prologue-cyan-babylon", 0)
	settings.close_document()
	await process_frame
	if not await read_lines(field, "prologue.cyan.entry"): return
	check(p.current_room == 2 and colors(p._equipped_resonators()) == [2], "scene 3 is Cyan Adventure")
	press_key(settings, KEY_P)
	await process_frame
	check(p.current_room == 1 and settings._document_open, "P returns to the previous prologue scene")
	press_key(settings, KEY_N)
	await process_frame
	check(p.current_room == 2 and not settings._document_open, "N advances from a paused document scene")
	if not await read_lines(field, "prologue.cyan.entry"): return
	check(p.adventure._background.texture.resource_path.ends_with("astarim_training_ground_16x9.png"), "Adventure keeps its authored perspective training-ground background")
	p.adventure.place_selected_resonator(Vector2(470, 360))
	check(p.adventure.resonance_field().runtime_snapshot().get("waves", []).is_empty(), "Adventure placement does not start an automatic cascade")
	p.adventure._advance_volley_input(true)
	check(not p.adventure.resonance_field().runtime_snapshot().get("waves", []).is_empty(), "Adventure LMB control launches the normal Resonator volley")
	p.adventure._advance_volley_input(false)
	check(p.adventure.item_by_id(&"cyan_target").definition.health_bar, "scene 1.3 introduces the same world health bar used by Old Sluice targets")
	p.adventure._on_wave_contact(p.adventure.item_by_id(&"cyan_target"), {"color_index": 2})
	if not await read_lines(field, "prologue.cyan.completion.wave"): return
	if not await read_lines(scene, "prologue.cyan.arena.entry"): return
	await close_tutorial(p)
	if not check(p.current_room == 3 and p.arena.visible, "first four scenes are Dialogue/Blueprint/Adventure/Arena"): return
	check(p.player.global_position == Vector2(640, 560), "1.4 starts Colorless at the shared lower-center anchor")
	if not check(is_instance_valid(p._arena_target), "1.4 arena target ready"): return
	if not check(p._arena_target.position == Vector2(640, 215) and p._enemy_source_states.size() == 1 and p._enemy_resonator_targets.is_empty(), "1.4 has one Violet target source and a clear lower approach"): return
	check(p._arena_target is GameplayResonator and p._arena_target.resonator_instance != null, "1.4 enemy is a physical shared GameplayResonator")
	check(is_equal_approx(p._arena_target.effect_radius, ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS), "1.4 enemy displays the shared 3.25d effect radius")
	check(not p._enemy_source_states[0].has("period_beats"), "1.4 enemy has no private launch period")
	var volley_count_before := p._enemy_volley_index
	p._enemy_source_states[0]["next_beat"] = 4.0
	p._arena_metronome.reset(3.9)
	p._advance_purple_opposition(3.2 * ResonatorGameplayRules.T)
	check(p._enemy_volley_index == volley_count_before + 4 and is_equal_approx(float(p._enemy_source_states[0]["next_beat"]), 8.0), "1.4 catches every due T-aligned volley without a private frame timer")
	check(p.player.crossbar_enabled, "Kovyryalka is available from the first prologue Arena")
	check(p.arena._background.resource_path.ends_with("prologue_training_bg.png"), "training.png is used by the prologue Arena, not Adventure")
	var pry_origin := Vector2(360.0, 420.0)
	p.player.crossbar_drive_impact.emit(pry_origin, Vector2.UP, false)
	check(is_instance_valid(p._driven_crossbar) and p._driven_crossbar.visible and p._driven_crossbar.global_position == pry_origin, "short E places the physical Kovyryalka in the prologue Arena")
	check(p._driven_crossbar.CONTACT_RADIUS == ResonatorGameplayRules.PRY_CONTACT_RADIUS, "placed Kovyryalka carries the shared gray Safe Zone radius")
	check(p.resonance_field._runtime.prying_tools.size() == 1 and not bool(p.resonance_field._runtime.prying_tools[0]["long_deployment"]), "short physical Kovyryalka creates the short gray Safe Zone")
	p.player.crossbar_drive_impact.emit(pry_origin, Vector2.RIGHT, true)
	check(is_instance_valid(p._driven_crossbar) and p._driven_crossbar.long_deployment, "held E replaces it with the long physical Kovyryalka")
	check(p.resonance_field._runtime.prying_tools.size() == 1 and bool(p.resonance_field._runtime.prying_tools[0]["long_deployment"]), "held E creates the long gray Safe Zone")
	p._clear_driven_crossbar()
	p.resonance_field._runtime.clear_prying_tools()
	p._place_selected(Vector2(430, 320), 0.0)
	fire_short(p)
	defeat_arena_sources(p)
	p._evaluate_arena_completion()
	check(p._arena_exit_open, "Arena #1 passes")

	p._show_room(4)
	await process_frame
	check(audio.current_music_cue_id() == &"prologue.mood.salt_and_still_water", "Green Blueprint plays Salt and Still Water")
	check(p._scene_dialogue_overlay.is_active(), "Green Blueprint opens with the 2.1 interlude dialogue")
	if not await read_lines(scene, "prologue.green.blueprint.entry"): return
	drag_card(settings, &"prologue-green-celtic", 1)
	settings.close_document()
	await process_frame
	if not await read_lines(field, "prologue.zg.entry"): return
	check(p.current_room == 5 and p.adventure.item_by_id(&"resonance_target") != null and colors(p._equipped_resonators()) == [2, 3], "Z/G lesson follows Green acquisition immediately")
	# Reproduce the original failing transition with actual waves, including
	# the hold on the result before the four-line response.
	var zg_center := p.adventure.item_by_id(&"resonance_target").center_position()
	await click(zg_center - Vector2(156, 0), MOUSE_BUTTON_RIGHT)
	await click(zg_center + Vector2(156, 0), MOUSE_BUTTON_RIGHT)
	if not check(p.adventure.resonance_field().placed_count() == 2, "circle and spiral placed around the target"): return
	await click(zg_center + Vector2(-184, 101))
	if not await read_lines(field, "prologue.zg.completion"): return
	await process_frame
	if not await read_lines(scene, "prologue.zg.arena.entry"): return
	await close_tutorial(p)
	if not check(p.current_room == 6 and p.arena.visible, "Astarim praise advances directly into the Z/G arena"): return
	check(p.player.global_position == Vector2(640, 560), "2.3 preserves the Colorless spawn contract")
	if not check(is_instance_valid(p._arena_target), "2.3 arena target ready"): return
	if not check(p._arena_target.position == Vector2(875, 245) and p._enemy_source_states.size() == 2 and p._enemy_resonator_targets.size() == 1, "2.3 brackets the Z/G construction area with two phased damageable sources"): return
	check(p._enemy_resonator_targets[0].max_hit_points == 9, "2.3 side source exposes its own health bar and HP")
	place_cycle(p, 2)
	p._arena_resonances[&"zg"] = true
	p._arena_target.take_damage(999)
	p._evaluate_arena_completion()
	check(not p._arena_exit_open, "Arena #2 remains locked while its side Violet source is active")
	for target in p._enemy_resonator_targets:
		target.take_damage(999)
	p._evaluate_arena_completion()
	check(p._arena_exit_open, "Arena #2 repeats Z/G")

	p._show_room(7)
	await process_frame
	check(audio.current_music_cue_id() == &"prologue.mood.salt_and_still_water", "Yellow Blueprint plays Salt and Still Water")
	check(p._scene_dialogue_overlay.is_active(), "Yellow Blueprint opens with the 3.1 interlude dialogue")
	if not await read_lines(scene, "prologue.yellow.blueprint.entry"): return
	drag_card(settings, &"prologue-yellow-helios", 2)
	settings.close_document()
	await process_frame
	if not await read_lines(field, "prologue.yellow.entry"): return
	check(p.current_room == 8 and colors(p._equipped_resonators()) == [2, 3, 4], "Yellow is third: G/Z/Y")
	for index in range(3):
		p.adventure.place_selected_resonator(Vector2(370 + index * 170, 330), 0.0)
	p.adventure._on_wave_contact(p.adventure.item_by_id(&"yellow_target"), {"color_index": 4})
	# 3.2 holds the result, then the next dialogue belongs to 3.3.
	if not await read_lines(scene, "prologue.trio.entry"): return
	await close_tutorial(p)
	if not check(p.current_room == 9 and p.arena.visible, "Yellow praise advances directly into the full-trio arena"): return
	check(p.player.global_position == Vector2(640, 560), "3.3 preserves the Colorless spawn contract")
	if not check(is_instance_valid(p._arena_target), "3.3 arena target ready"): return
	if not check(p._arena_target.position == Vector2(640, 175) and p._enemy_source_states.size() == 3 and p._enemy_resonator_targets.size() == 2, "3.3 creates three damageable center-and-flank sources"): return
	check(p._enemy_resonator_targets.all(func(target): return target.max_hit_points == 8), "3.3 flank sources expose individual health bars and HP")
	p._place_selected(Vector2(440, 390), 0.0)
	p._place_selected(Vector2(600, 390), 0.0)
	var yellow_origin := Vector2(780, 410)
	p._place_selected(yellow_origin, (p._arena_target.global_position - yellow_origin).angle())
	check(p.resonance_field.placed_count() == 3, "Arena #3 retains its three instruments without an aiming condition")
	fire_short(p)
	fire_cascade(p)
	p._arena_resonances[&"zg"] = true
	p._arena_target.take_damage(999)
	p._evaluate_arena_completion()
	check(not p._arena_exit_open, "Arena #3 remains locked while either flank source is active")
	for target in p._enemy_resonator_targets:
		target.take_damage(999)
	p._evaluate_arena_completion()
	check(not p._arena_exit_open, "Arena #3 remains locked until the player performs a FIFO replacement")
	p._place_selected(Vector2(700, 420), 0.0)
	p._evaluate_arena_completion()
	check(p._arena_exit_open, "Arena #3 passes")

	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": [&"prologue-cyan-babylon", &"prologue-yellow-helios", &"prologue-green-celtic"]})
	p._show_room(10)
	await process_frame
	if not await read_lines(field, "prologue.order.entry"): return
	check(p.adventure._background.texture.resource_path.ends_with("astarim_final_ship_16x9.png"), "final Adventure keeps its authored perspective ship background")
	check(colors(p._equipped_resonators()) == [2, 4, 3], "reordered Blueprint immediately drives Adventure")
	p.adventure.apply_resonance_to_item(&"ordered_target", &"yz")
	if not await read_lines(field, "prologue.order.completion"): return
	if not check(p.current_room == 11 and is_instance_valid(p._astarim_boss) and p._astarim_boss._body is AnimatedSprite2D, "Y/Z praise advances directly to the animated Astarim fight"): return
	check(p.player.global_position == Vector2(640, 560), "4.2 preserves the Colorless spawn contract")
	check(p._astarim_boss.position == Vector2(586, 300), "4.2 opens with Astarim at the center of the composition")
	check(p._scene_dialogue_overlay.is_active() and not p._astarim_boss.combat_running, "Astarim waits for the 4.2 interlude before starting combat")
	if not await read_lines(scene, "prologue.astarim.battle.entry", true): return
	if not check(p._astarim_boss.combat_running and p.player.controls_enabled, "closing the 4.2 dialogue starts the duel"): return
	check(p.arena._background.resource_path.ends_with("prologue_astarim_ship_bg.png"), "ship.png is used as Astarim's top-down Arena background")
	check(p._astarim_boss._body.sprite_frames.get_frame_texture(&"move", 0).get_size() == Vector2(256, 256), "Astarim fight uses the new 256px animation sheets")
	# Observe the real metronome. No manual physics ticks or artificial pause
	# between the last line and the boss's first volley.
	var boss := p._astarim_boss
	var placement_beats: Array = PrologueArenaCatalog.profile(11)["boss"]["initial_phase_beats"]
	var deadline := create_timer(GameplayMetronome.seconds(placement_beats[3] + 2.0))
	while boss._resonators.size() < 3 and deadline.time_left > 0.0:
		await physics_frame
	if not check(boss._resonators.size() == 3 and boss._volleys_fired == 0, "Astarim places all three Violet Resonators before firing"): return
	check(
		boss._resonators[0].resonator_instance.visual_variant_id == &"tyrian"
		and boss._resonators[1].resonator_instance.visual_variant_id == &"lissajous"
		and boss._resonators[2].resonator_instance.visual_variant_id == &"standard",
		"Astarim's three-place FIFO follows its full Violet variant order"
	)
	check(boss._resonators.all(func(source): return is_equal_approx(source.effect_radius, ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS)), "Astarim's complete Violet trio displays the shared 3.25d radius")
	var first_beat := float(placement_beats[3])
	check(is_equal_approx(boss._next_volley_beat, first_beat), "first volley follows the current arena profile")
	while boss._volleys_fired == 0 and deadline.time_left > 0.0:
		await physics_frame
	if not check(boss._volleys_fired == 1, "first volley fired"): return
	check(is_equal_approx(boss._next_volley_beat, first_beat + ResonatorGameplayRules.AUTOMATIC_RESONATOR_VOLLEY_BEATS), "subsequent volleys follow the shared metronome")
	check(not p.resonance_field.runtime_snapshot().get("waves", []).is_empty(), "Astarim launches Violet waves from his FIFO")
	boss.take_damage(boss.max_hit_points)
	check(boss._body.animation == &"defeat" and not progress.story_flag(&"prologue.astarim_dead"), "defeat animation precedes the loss dialogue")
	if not await read_lines(p._scene_dialogue_overlay, "prologue.legacy.loss"): return
	if not check(p.current_room == 11 and progress.story_flag(&"prologue.astarim_dead") and p._legacy_phase == &"pickup_pending", "loss hands control back on the arena"): return
	check(p.player.controls_enabled and not p.violet_legacy_acquired and is_instance_valid(p._legacy_pickup), "inheritance must be picked up")
	var finishes: Array[int] = []
	p._scene_dialogue_overlay.finished.connect(func(): finishes.append(p.current_room))
	await walk_to_pickup(p)
	if not check(p.current_room == 12 and p._legacy_phase == &"received" and not settings._document_open, "4.3 begins with the reaction to the pickup"): return
	check(finishes.is_empty() and p._scene_dialogue_overlay._notice.visible, "single grant notice without synthetic dialogue completion")
	check(audio.current_music_cue_id() == &"prologue.mood.last_tide", "inheritance dialogue plays Last Tide")
	if not await read_lines(p._scene_dialogue_overlay, "prologue.legacy.received", true): return
	check(finishes == [12], "inheritance dialogue finished exactly once")
	if not check(settings._document_open and settings._open_document_id == &"blueprint" and not p.adventure.visible, "the inherited Blueprint opens after the reaction"): return
	check(audio.current_music_cue_id() == &"prologue.mood.salt_and_still_water", "inherited Blueprint plays Salt and Still Water")
	check(scene_ui.current_scene_id == "4.3" and scene_ui.current_scene_type == SceneUiContract.SceneType.DOCUMENT, "the inherited Blueprint owns short ID 4.3")
	check(p.violet_legacy_acquired and not p.legacy_acquired, "three physical Violet Resonators are received before the map")
	check(progress.snapshot(&"blueprint.layout").get("vertex_instance_ids", []) == [&"", &"", &""], "F/F/F is not installed automatically")
	if not check(settings._blueprint_card_entries.size() == 3, "all three inherited Violet Resonators appear under Available Resonators"): return
	var inherited_card: Dictionary = settings._blueprint_card_entries[0]
	var inherited_hover := InputEventMouseMotion.new()
	inherited_hover.position = (inherited_card["rect"] as Rect2).get_center()
	settings._handle_blueprint_pointer(inherited_hover)
	var inherited_violet := (inherited_card["control"] as Control).get_node("Sprite") as ResonatorPortrait
	check(inherited_violet.hovered and inherited_violet._hover_glow.visible, "inherited Resonators glow while still available in inventory")
	await press(KEY_ESCAPE)
	if not check(p.current_room == 13 and not settings._document_open, "closing the empty Blueprint leads to the first map monologue"): return
	if not await read_lines(p._scene_dialogue_overlay, "prologue.first_map.entry"): return
	if not check(settings._document_open and settings._open_document_id == &"map" and settings._first_map_required, "4.4 unlocks the map only after the monologue"): return
	check(audio.current_music_cue_id() == &"prologue.mood.salt_and_still_water", "Astarim's map plays Salt and Still Water")
	check(scene_ui.current_scene_id == "4.4" and scene_ui.current_scene_type == SceneUiContract.SceneType.DOCUMENT, "Astarim map follows as DOCUMENT scene 4.4")
	check(scene_ui._context_label.text == PrologueFourRoomCatalog.first_map_story()["map_context"]["after"][settings.current_language], "map target instruction uses the shared context entity")
	check(settings._map_button.icon == SettingsMenu.MAP_SCROLL_TEXTURE and settings._map_button.text.is_empty(), "Astarim map button uses its rolled-map icon")
	check(Rect2(settings._document_sheet.position, settings._document_sheet.size) == SceneUiContract.MAP_SHEET_RECT, "map fills the contract document surface with minimal side gaps")
	var map: MapDocument = settings._document_host.map
	var rendered := settings._document_rendered_rect()
	var violet := map.disc_center(&"violet", rendered)
	var glow := settings._map_target_highlight as TextureRect
	check(glow.visible and glow.texture == map.disc_glow_mask(&"violet"), "first map highlights the Violet disc silhouette")
	check(glow.position.is_equal_approx(rendered.position) and glow.size.is_equal_approx(rendered.size), "glow mask aligned with map sheet")
	await press(KEY_ESCAPE)
	check(settings._document_open and not p.completed, "map cannot be closed before choosing a destination")
	var motion := InputEventMouseMotion.new()
	for disc in [&"red", &"blue"]:
		motion.position = map.disc_center(disc, rendered)
		root.push_input(motion, true)
		check(settings._map_hover_disc_id.is_empty() and not settings._map_hover_highlight.visible, "locked disc has no hover glow: " + String(disc))
		await click(motion.position)
		check(settings._document_open and not p.completed, "locked disc cannot finish prologue: " + String(disc))
	motion.position = violet
	root.push_input(motion, true)
	check(settings._map_hover_disc_id == &"violet" and settings._map_hover_highlight.visible, "Violet disc has its own hover glow")
	check(settings._map_hover_highlight.texture == glow.texture and glow.visible, "hover matches Violet destination")
	await click(violet)
	check(p.legacy_acquired and settings.is_map_unlocked(), "selecting the Violet disc awards Astarim's legacy")
	check(p.completed and progress.story_flag(&"prologue.completed") and progress.session_location().scene_id == &"bank", "Violet disc leads to chapter one")


func drag_card(settings: SettingsMenu, instance_id: StringName, vertex: int) -> void:
	var card_rect := Rect2()
	var card_control: Control
	for entry in settings._blueprint_card_entries:
		var card_entry: Dictionary = entry.get("entry", {})
		if StringName(card_entry.get("instance_id", &"")) == instance_id:
			card_rect = entry["rect"]
			card_control = entry.get("control") as Control
			break
	check(card_rect.has_area(), "card exists: %s" % instance_id)
	if not card_rect.has_area(): return
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = card_rect.get_center()
	settings._handle_blueprint_pointer(press)
	check(card_control != null and not card_control.visible, "dragging a Resonator hides its inventory source instead of leaving a visible copy")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = settings._blueprint_vertex_positions()[vertex] + Vector2(18, -12)
	settings._handle_blueprint_pointer(release)

func press_key(settings: SettingsMenu, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	settings._input(event)

func place_cycle(p: PrologueFourRooms, count: int) -> void:
	for index in range(count): p._place_selected(Vector2(380 + index * 170, 300 + index * 55), 0.0)

func defeat_arena_sources(p: PrologueFourRooms) -> void:
	p._arena_target.take_damage(999)
	for target in p._enemy_resonator_targets:
		target.take_damage(999)

func fire_short(p: PrologueFourRooms) -> void:
	p._advance_volley_input(false)
	p._advance_volley_input(true)
	p._advance_volley_input(false)

func fire_cascade(p: PrologueFourRooms) -> void:
	p._advance_volley_input(true)
	p._volley_cooldown = 0.0
	p._advance_volley_input(true)
	p._advance_volley_input(false)

func press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame


func click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame


func pause_during_line(overlay: InterludeOverlay) -> void:
	var index := overlay._message_index
	await click(settings._menu_button.get_global_rect().get_center())
	if not check(settings._is_open and paused, "Menu button opens settings during dialogue"):
		return
	check(overlay.layer < settings.layer, "the menu covers the portraits")
	var count := overlay._dialogue.visible_characters
	# Click in unoccupied panel space, including after the line would have been revealed.
	for i in 6:
		await click(settings._panel.get_global_rect().position + Vector2(30, 147))
	check(settings._is_open and overlay.is_active() and overlay._message_index == index, "menu clicks stay in settings")
	check(overlay._dialogue.visible_characters == count, "typewriter pauses with the menu")
	await press(KEY_ESCAPE)
	check(not settings._is_open and not paused and overlay._message_index == index, "Esc returns to the same line")
	await press(KEY_ESCAPE)
	check(settings._is_open and paused, "Esc opens settings on a dialogue")
	var was_typing := overlay.is_typing()
	await press(KEY_ENTER)
	check(overlay.is_active() and overlay._message_index == index and overlay.is_typing() == was_typing, "confirming the focused menu button does not advance dialogue")
	if settings._is_open: await press(KEY_ESCAPE)


func read_lines(overlay: InterludeOverlay, event: String, pause_menu := false) -> bool:
	# A lesson holds its result on screen before the reply. Wait for the
	# actual overlay, with a deadline for a missing event or a blocked scene.
	var deadline := create_timer(5.0)
	while not overlay.is_active() and deadline.time_left > 0.0:
		await process_frame
	if not check(overlay.is_active() and overlay._dialogue.is_visible_in_tree(), event + " did not start"): return false
	var lines: Array = PrologueFourRoomCatalog.story09()["events"][event]["messages"]
	if not check(not lines.is_empty() and overlay._messages.size() == lines.size(), event + " line count"): return false
	if pause_menu:
		await pause_during_line(overlay)
	for i in lines.size():
		var id := String(lines[i]["id"])
		if not check(overlay.is_active() and overlay._message_index == i and overlay._messages[i]["id"] == id, "expected " + id): return false
		if not check(overlay._dialogue.text == lines[i]["text"][settings.current_language] and not overlay._dialogue.text.is_empty(), "rendered text " + id): return false
		if overlay.is_typing():
			await press(KEY_ENTER)
			if not check(overlay.is_active() and not overlay.is_typing() and overlay._message_index == i, "reveal before advancing " + id): return false
		await press(KEY_ENTER)
		lines_read += 1
	print(event, "  ", lines.size())
	return check(not overlay.is_active(), event + " closes after its last line")


func close_tutorial(p: PrologueFourRooms) -> void:
	if p._tutorial_overlay.is_active():
		await press(KEY_ENTER)
	check(not p._tutorial_overlay.is_active() and p.player.controls_enabled, "arena ready for input after tutorial")


func walk_to_pickup(p: PrologueFourRooms) -> void:
	var deadline := create_timer(6.0)
	while p._legacy_phase == &"pickup_pending" and deadline.time_left > 0.0:
		var offset := p._legacy_death_position - p.player.global_position
		var direction := "move_right" if offset.x > 0 else "move_left"
		if absf(offset.y) > absf(offset.x):
			direction = "move_down" if offset.y > 0 else "move_up"
		Input.action_press(direction)
		await physics_frame
		Input.action_release(direction)
	await process_frame
	await process_frame

func equipped_count(progress: ProgressState) -> int:
	return progress.snapshot(&"blueprint.resonators").get("equipped", []).size()

func colors(instances: Array[ResonatorInstance]) -> Array[int]:
	var result: Array[int] = []
	for instance in instances: result.append(instance.color_index)
	return result

func check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)
	return condition
