extends SceneTree

const PROLOGUE_SCENE := preload("res://scenes/PrologueFourRooms.tscn")
var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	var settings := root.get_node("Settings") as SettingsMenu
	var scene_ui := root.get_node("SceneUI") as SceneUiRuntime
	var audio := root.get_node("Audio") as AudioRuntime
	var saved := progress.serialize()
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	var p := PROLOGUE_SCENE.instantiate() as PrologueFourRooms
	p.perform_scene_transition = false
	root.add_child(p)
	await process_frame
	await process_frame

	var workshop_astarim := p.adventure.item_by_id(&"astarim")
	check(p.current_room == 0 and workshop_astarim != null, "scene 1 is Astarim dialogue")
	check(not workshop_astarim.visible, "Adventure Astarim is hidden while his dialogue portrait is visible")
	check(scene_ui.current_scene_id == "1.1", "scene contract exposes the short 1.1 debug identifier")
	check(audio._music_director.get_current_cue_id() == &"prologue.mood.evening_blue", "scene 1 music")
	var opening_overlay := p.adventure.presentation_overlay()
	check(
		scene_ui._debug_root != null and scene_ui._debug_root.visible == SceneUiContract.show_debug_guides(),
		"scene contract guides follow the explicit debug project setting",
	)
	check(opening_overlay._left.position.y > SceneUiContract.TOP_UI_RECT.end.y and opening_overlay._right.position.y > SceneUiContract.TOP_UI_RECT.end.y, "interlude characters stay strictly below the upper interface boundary")
	check(opening_overlay._left.size == InterludeOverlay.PORTRAIT_SIZE and opening_overlay._right.size == InterludeOverlay.PORTRAIT_SIZE, "lowering interlude characters does not rescale their portrait containers")
	await close_dialogue(p.adventure)
	check(workshop_astarim.visible, "Adventure Astarim returns after the dialogue closes")
	workshop_astarim.set_hovered(true)
	check(workshop_astarim._sprite_outline.visible, "textured Adventure characters use an alpha-silhouette hover outline")
	var workshop_door := p.adventure.item_by_id(&"next")
	var workshop_door_quad := PackedVector2Array()
	for point in workshop_door.definition.interaction_quad:
		workshop_door_quad.append(point + workshop_door.definition.rect.position)
	check(
		workshop_door_quad == PackedVector2Array([
			Vector2(735, 110), Vector2(1060, 100), Vector2(1080, 450), Vector2(720, 425),
		]),
		"workshop doorway follows the authored beam, posts, and floor perspective",
	)
	workshop_door.set_hovered(true)
	check(not workshop_door._sprite_outline.visible, "doorways keep their authored quadrilateral hover outline")
	workshop_astarim.set_hovered(false)
	workshop_door.set_hovered(false)
	p.adventure.apply_item_interaction(&"next")
	await process_frame
	check(p.current_room == 1 and settings._document_open and equipped_count(progress) == 1, "scene 2 is Cyan Blueprint")
	check(audio.current_music_cue_id() == &"prologue.mood.salt_and_still_water", "Cyan Blueprint plays Salt and Still Water")
	check(scene_ui.current_scene_id == "1.2" and scene_ui.current_scene_type == SceneUiContract.SceneType.DOCUMENT, "Blueprint uses the fixed DOCUMENT type and short ID")
	check(p._scene_dialogue_overlay.is_active(), "Cyan Blueprint opens with the 1.2 interlude dialogue")
	await close_scene_dialogue(p)
	check(is_instance_valid(settings._blueprint_diagram), "Blueprint renders static wave edges and vertex safe zones")
	var expected_inventory_heading := "ДОСТУПНЫЕ РЕЗОНАТОРЫ" if settings.current_language == "ru" else "AVAILABLE RESONATORS"
	check(settings._document_inventory.get_children().any(func(child): return child is Label and (child as Label).text == expected_inventory_heading), "Blueprint inventory uses the player-facing Available Resonators heading")
	check(settings._blueprint_button.icon == SettingsMenu.BLUEPRINT_SCROLL_TEXTURE and settings._blueprint_button.text.is_empty(), "Blueprint interface button uses the rolled Blueprint asset")
	check(settings._blueprint_button.size == settings._map_button.size, "Blueprint and map icons use identical button bounds")
	check(settings._blueprint_button.get_theme_constant("icon_max_width") == settings._map_button.get_theme_constant("icon_max_width"), "Blueprint and map icons use the same visual scale limit")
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
	await close_dialogue(p.adventure)
	check(p.current_room == 2 and colors(p._equipped_resonators()) == [2], "scene 3 is Cyan Adventure")
	press_key(settings, KEY_P)
	await process_frame
	check(p.current_room == 1 and settings._document_open, "P returns to the previous prologue scene")
	press_key(settings, KEY_N)
	await process_frame
	check(p.current_room == 2 and not settings._document_open, "N advances from a paused document scene")
	check(p.adventure._background.texture.resource_path.ends_with("astarim_training_ground_16x9.png"), "Adventure keeps its authored perspective training-ground background")
	p.adventure.place_selected_resonator(Vector2(470, 360))
	check(p.adventure.resonance_field().runtime_snapshot().get("waves", []).is_empty(), "Adventure placement does not start an automatic cascade")
	p.adventure._advance_volley_input(true)
	check(not p.adventure.resonance_field().runtime_snapshot().get("waves", []).is_empty(), "Adventure LMB control launches the normal Resonator volley")
	p.adventure._advance_volley_input(false)
	check(p.adventure.item_by_id(&"cyan_target").definition.health_bar, "scene 1.3 introduces the same world health bar used by Old Sluice targets")
	p.adventure._on_wave_contact(p.adventure.item_by_id(&"cyan_target"), {"color_index": 2})
	await finish_lesson(p)
	await close_scene_dialogue(p)
	await close_tutorial(p)
	check(p.current_room == 3 and p.arena.visible, "first four scenes are Dialogue/Blueprint/Adventure/Arena")
	check(p.player.global_position == Vector2(640, 560), "1.4 starts Colorless at the shared lower-center anchor")
	check(p._arena_target.position == Vector2(640, 215) and p._enemy_source_states.size() == 1 and p._enemy_resonator_targets.is_empty(), "1.4 has one Violet target source and a clear lower approach")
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
	await close_scene_dialogue(p)
	drag_card(settings, &"prologue-green-celtic", 1)
	settings.close_document()
	await process_frame
	await close_dialogue(p.adventure)
	check(p.current_room == 5 and p.adventure.item_by_id(&"resonance_target") != null and colors(p._equipped_resonators()) == [2, 3], "Z/G lesson follows Green acquisition immediately")
	p.adventure.place_selected_resonator(Vector2(410, 330))
	p.adventure.place_selected_resonator(Vector2(560, 330))
	p.adventure.apply_resonance_to_item(&"resonance_target", &"zg")
	await finish_lesson(p)
	await process_frame
	await close_scene_dialogue(p)
	await close_tutorial(p)
	check(p.current_room == 6 and p.arena.visible, "Astarim praise advances directly into the Z/G arena")
	check(p.player.global_position == Vector2(640, 560), "2.3 preserves the Colorless spawn contract")
	check(p._arena_target.position == Vector2(875, 245) and p._enemy_source_states.size() == 2 and p._enemy_resonator_targets.size() == 1, "2.3 brackets the Z/G construction area with two phased damageable sources")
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
	await close_scene_dialogue(p)
	drag_card(settings, &"prologue-yellow-helios", 2)
	settings.close_document()
	await process_frame
	await close_dialogue(p.adventure)
	check(p.current_room == 8 and colors(p._equipped_resonators()) == [2, 3, 4], "Yellow is third: G/Z/Y")
	for index in range(3):
		p.adventure.place_selected_resonator(Vector2(370 + index * 170, 330), 0.0)
	p.adventure._on_wave_contact(p.adventure.item_by_id(&"yellow_target"), {"color_index": 4})
	await finish_lesson(p)
	await close_scene_dialogue(p)
	await close_tutorial(p)
	check(p.current_room == 9 and p.arena.visible, "Yellow praise advances directly into the full-trio arena")
	check(p.player.global_position == Vector2(640, 560), "3.3 preserves the Colorless spawn contract")
	check(p._arena_target.position == Vector2(640, 175) and p._enemy_source_states.size() == 3 and p._enemy_resonator_targets.size() == 2, "3.3 creates three damageable center-and-flank sources")
	check(p._enemy_resonator_targets.all(func(target): return target.max_hit_points == 8), "3.3 flank sources expose individual health bars and HP")
	p._place_selected(Vector2(440, 390), 0.0)
	p._place_selected(Vector2(600, 390), 0.0)
	var yellow_origin := Vector2(780, 410)
	p._place_selected(yellow_origin, (p._arena_target.global_position - yellow_origin).angle())
	check(p._arena_directional_aim_satisfied, "Arena #3 requires Yellow to be aimed through the central target")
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
	await close_dialogue(p.adventure)
	check(p.adventure._background.texture.resource_path.ends_with("astarim_final_ship_16x9.png"), "final Adventure keeps its authored perspective ship background")
	check(colors(p._equipped_resonators()) == [2, 4, 3], "reordered Blueprint immediately drives Adventure")
	p.adventure.apply_resonance_to_item(&"ordered_target", &"yz")
	await finish_lesson(p)
	check(p.current_room == 11 and is_instance_valid(p._astarim_boss) and p._astarim_boss._body is AnimatedSprite2D, "Y/Z praise advances directly to the animated Astarim fight")
	check(p.player.global_position == Vector2(640, 560), "4.2 preserves the Colorless spawn contract")
	check(p._astarim_boss.position == Vector2(586, 300), "4.2 opens with Astarim at the center of the composition")
	check(p._scene_dialogue_overlay.is_active() and not p._astarim_boss.combat_running, "Astarim waits for the 4.2 interlude before starting combat")
	await close_scene_dialogue(p)
	check(p._astarim_boss.combat_running and p.player.controls_enabled, "closing the 4.2 dialogue starts the duel")
	check(p.arena._background.resource_path.ends_with("prologue_astarim_ship_bg.png"), "ship.png is used as Astarim's top-down Arena background")
	check(p._astarim_boss._body.sprite_frames.get_frame_texture(&"move", 0).get_size() == Vector2(256, 256), "Astarim fight uses the new 256px animation sheets")
	p._astarim_boss._physics_process(GameplayMetronome.seconds(1.1))
	p._astarim_boss._physics_process(GameplayMetronome.seconds(1.0))
	p._astarim_boss._physics_process(GameplayMetronome.seconds(1.0))
	check(p._astarim_boss._resonators.size() == 3, "Astarim places all three Violet Resonators before firing")
	check(
		p._astarim_boss._resonators[0].resonator_instance.visual_variant_id == &"tyrian"
		and p._astarim_boss._resonators[1].resonator_instance.visual_variant_id == &"lissajous"
		and p._astarim_boss._resonators[2].resonator_instance.visual_variant_id == &"standard",
		"Astarim's three-place FIFO follows its full Violet variant order"
	)
	check(p._astarim_boss._resonators.all(func(source): return is_equal_approx(source.effect_radius, ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS)), "Astarim's complete Violet trio displays the shared 3.25d radius")
	check(is_equal_approx(p._astarim_boss._next_volley_beat, 3.5), "Astarim schedules the first volley on the shared metronome")
	p._astarim_boss._physics_process(GameplayMetronome.seconds(0.5))
	check(is_equal_approx(p._astarim_boss._next_volley_beat, 4.5), "Astarim advances automatic volleys by exactly one shared T")
	check(not p.resonance_field.runtime_snapshot().get("waves", []).is_empty(), "Astarim launches Violet waves from its placed FIFO Resonators")
	p._astarim_boss.take_damage(999)
	check(p._astarim_boss._body.animation == &"defeat", "Astarim plays its defeat animation before leaving the Arena")
	p._astarim_boss._physics_process(GameplayMetronome.seconds(1.1))
	await process_frame
	await process_frame
	check(p.current_room == 12 and progress.story_flag(&"prologue.astarim_dead"), "defeat advances to the F/F/F Blueprint only after the animation")
	check(audio.current_music_cue_id() == &"prologue.mood.salt_and_still_water", "inherited Blueprint plays Salt and Still Water")
	check(settings._document_open and settings._open_document_id == &"blueprint" and not p.adventure.visible, "the F/F/F Blueprint opens before Astarim's map")
	check(scene_ui.current_scene_id == "4.3" and scene_ui.current_scene_type == SceneUiContract.SceneType.DOCUMENT, "the inherited F/F/F Blueprint owns short ID 4.3")
	check(p.violet_legacy_acquired and not p.legacy_acquired, "three physical Violet Resonators are received before the map")
	check(progress.snapshot(&"blueprint.layout").get("vertex_instance_ids", []) == [&"", &"", &""], "F/F/F is not installed automatically")
	check(settings._blueprint_card_entries.size() == 3, "all three inherited Violet Resonators appear under Available Resonators")
	var inheritance_line := String(PrologueFourRoomCatalog.scene_dialogue(12)["messages"][0]["text"]["ru"])
	check(p._scene_dialogue_overlay.is_active() and "полный комплект" in inheritance_line and not "ФФФ" in inheritance_line, "Colorless plainly comments on receiving Astarim's complete Violet set")
	var inherited_card: Dictionary = settings._blueprint_card_entries[0]
	var inherited_hover := InputEventMouseMotion.new()
	inherited_hover.position = (inherited_card["rect"] as Rect2).get_center()
	settings._handle_blueprint_pointer(inherited_hover)
	var inherited_violet := (inherited_card["control"] as Control).get_node("Sprite") as ResonatorPortrait
	check(inherited_violet.hovered and inherited_violet._hover_glow.visible, "inherited Resonators glow while still available in inventory")
	await close_scene_dialogue(p)
	settings.close_document()
	await process_frame
	check(p.current_room == 13 and settings._open_document_id == &"map", "closing the empty F/F/F Blueprint advances to Astarim's map without mandatory placement")
	check(audio.current_music_cue_id() == &"prologue.mood.salt_and_still_water", "Astarim's map plays Salt and Still Water")
	check(scene_ui.current_scene_id == "4.4" and scene_ui.current_scene_type == SceneUiContract.SceneType.DOCUMENT, "Astarim map follows as DOCUMENT scene 4.4")
	check(scene_ui._context_label.text == "Нажмите на подсвеченный синий диск.", "map target instruction uses the shared context entity")
	check(settings._map_button.icon == SettingsMenu.MAP_SCROLL_TEXTURE and settings._map_button.text.is_empty(), "Astarim map button uses its rolled-map icon")
	check(Rect2(settings._document_sheet.position, settings._document_sheet.size) == SceneUiContract.MAP_SHEET_RECT, "map fills the contract document surface with minimal side gaps")
	check(settings._map_target_highlight.visible and settings._map_target_rect().has_area(), "the destination blue disc is highlighted")
	check(settings._map_target_highlight.texture.resource_path.ends_with("11_blue.png"), "the map uses the Blue disc alpha silhouette instead of a rounded rectangle")
	var glow_rect := Rect2(settings._map_target_highlight.position, settings._map_target_highlight.size)
	var rendered_map_rect := settings._document_rendered_rect()
	check(glow_rect.position.is_equal_approx(rendered_map_rect.position) and glow_rect.size.is_equal_approx(rendered_map_rect.size), "the disc glow mask stays aligned to the rendered map sheet: %s vs %s" % [glow_rect, rendered_map_rect])
	var hover_disc_id: StringName = &"red"
	var map_hover := InputEventMouseMotion.new()
	map_hover.position = settings._document_host.map.disc_center(hover_disc_id, rendered_map_rect)
	settings._handle_map_pointer(map_hover)
	check(settings._map_hover_disc_id.is_empty() and not settings._map_hover_highlight.visible, "locked non-destination discs do not advertise navigation")
	map_hover.position = settings._document_host.map.disc_center(&"blue", rendered_map_rect)
	settings._handle_map_pointer(map_hover)
	check(settings._map_hover_disc_id == &"blue" and settings._map_hover_highlight.visible, "the available Blue destination has an independent hover glow")
	check(settings._map_hover_highlight.texture.resource_path.ends_with("11_blue.png") and settings._map_target_highlight.visible, "hover and unfinished-content hint share the authored Blue alpha silhouette")
	check(p._scene_dialogue_overlay.is_active(), "the exact 4.4 Colorless monologue appears over Astarim's map")
	await close_scene_dialogue(p)
	settings.close_document()
	check(settings._document_open, "the required map cannot be closed before selecting the blue disc")
	var map_click := InputEventMouseButton.new()
	map_click.button_index = MOUSE_BUTTON_LEFT
	map_click.pressed = true
	map_click.position = settings._map_target_rect().get_center()
	settings._handle_map_pointer(map_click)
	await process_frame
	check(p.legacy_acquired and settings.is_map_unlocked(), "selecting the blue disc awards Astarim's legacy")
	check(p.completed and progress.story_flag(&"prologue.completed"), "the prologue transitions only after the blue disc click")

	# Debug navigation and migrated saves may enter 4.4 without the death flag. The authored
	# scene is still the map; the removed Adventure inheritance tableau must never return.
	p.legacy_acquired = false
	p.completed = false
	progress.set_story_flag(&"prologue.astarim_dead", false)
	progress.set_story_flag(&"prologue.completed", false)
	p._show_room(PrologueFourRooms.ROOM_EPILOGUE, false)
	await process_frame
	check(settings._document_open and settings._open_document_id == &"map" and not p.adventure.visible, "direct entry to 4.4 cannot fall back to an obsolete Adventure scene")
	p._dismiss_scene_dialogue()
	var debug_map_click := InputEventMouseButton.new()
	debug_map_click.button_index = MOUSE_BUTTON_LEFT
	debug_map_click.pressed = true
	debug_map_click.position = settings._map_target_rect().get_center()
	settings._handle_map_pointer(debug_map_click)
	await process_frame
	check(p.legacy_acquired and p.completed and progress.story_flag(&"prologue.astarim_dead"), "direct 4.4 entry still completes only through the blue-disc click")

	audio.stop_music(0.0)
	audio.stop_all_sfx()
	audio.queue_free()
	p.queue_free()
	progress.restore(saved, false)
	progress.persistence_enabled = true
	# AudioServer releases stopped playback objects asynchronously. Give the server and
	# queued scene frees a few frames before SceneTree teardown so leak diagnostics stay real.
	for _frame in range(12):
		await process_frame
	if failures.is_empty():
		print("prologue_four_rooms_smoke: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)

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

func close_dialogue(adventure: Adventure) -> void:
	for _step in range(12):
		if not adventure.is_playable_dialogue_active(): return
		adventure.presentation_overlay().advance()
		await process_frame

func close_tutorial(p: PrologueFourRooms) -> void:
	await process_frame
	if p._tutorial_overlay != null and p._tutorial_overlay.is_active(): p._tutorial_overlay.close_card()
	await process_frame

func close_scene_dialogue(p: PrologueFourRooms) -> void:
	for _step in range(16):
		if p._scene_dialogue_overlay == null or not p._scene_dialogue_overlay.is_active(): return
		p._scene_dialogue_overlay.advance()
		await process_frame

func finish_lesson(p: PrologueFourRooms) -> void:
	await process_frame
	if p.adventure.is_playable_dialogue_active(): await close_dialogue(p.adventure)
	await process_frame
	await process_frame

func equipped_count(progress: ProgressState) -> int:
	return progress.snapshot(&"blueprint.resonators").get("equipped", []).size()

func colors(instances: Array[ResonatorInstance]) -> Array[int]:
	var result: Array[int] = []
	for instance in instances: result.append(instance.color_index)
	return result

func check(condition: bool, message: String) -> void:
	if not condition: failures.append(message)
