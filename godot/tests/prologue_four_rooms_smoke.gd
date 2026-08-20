extends SceneTree

const PROLOGUE_SCENE := preload("res://scenes/PrologueFourRooms.tscn")
var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	var settings := root.get_node("Settings") as SettingsMenu
	var audio := root.get_node("Audio") as AudioRuntime
	var saved := progress.serialize()
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	var p := PROLOGUE_SCENE.instantiate() as PrologueFourRooms
	p.perform_scene_transition = false
	root.add_child(p)
	await process_frame
	await process_frame

	check(p.current_room == 0 and p.adventure.item_by_id(&"astarim") != null, "scene 1 is Astarim dialogue")
	check(audio._music_director.get_current_cue_id() == &"prologue.mood.evening_blue", "scene 1 music")
	var opening_overlay := p.adventure.presentation_overlay()
	check(settings._upper_interface_debug_guide != null and settings._upper_interface_debug_guide.visible, "upper interface boundary is visible in development on every scene")
	check(opening_overlay._left.position.y > SettingsMenu.UPPER_INTERFACE_BOUNDARY_Y and opening_overlay._right.position.y > SettingsMenu.UPPER_INTERFACE_BOUNDARY_Y, "interlude characters stay strictly below the upper interface boundary")
	check(opening_overlay._left.size == InterludeOverlay.PORTRAIT_SIZE and opening_overlay._right.size == InterludeOverlay.PORTRAIT_SIZE, "lowering interlude characters does not rescale their portrait containers")
	await close_dialogue(p.adventure)
	p.adventure.apply_item_interaction(&"next")
	await process_frame
	check(p.current_room == 1 and settings._document_open and equipped_count(progress) == 1, "scene 2 is Cyan Blueprint")
	check(p._scene_dialogue_overlay.is_active(), "Cyan Blueprint opens with the 1.2 interlude dialogue")
	await close_scene_dialogue(p)
	check(is_instance_valid(settings._blueprint_diagram), "Blueprint renders static wave edges and vertex safe zones")
	check(settings._blueprint_button.icon == SettingsMenu.BLUEPRINT_SCROLL_TEXTURE and settings._blueprint_button.text.is_empty(), "Blueprint interface button uses the rolled Blueprint asset")
	check(settings._blueprint_button.size == settings._map_button.size, "Blueprint and map icons use identical button bounds")
	check(settings._blueprint_button.get_theme_constant("icon_max_width") == settings._map_button.get_theme_constant("icon_max_width"), "Blueprint and map icons use the same visual scale limit")
	check(settings._blueprint_diagram._required_vertex == 0, "Blueprint placement hint glows inside the required safe-zone circle")
	var ordinary_violet := ResonatorVisualCatalog.VIOLET_THIRD_TEXTURE
	var violet_rect := ResonatorVisualCatalog.rect_for_keypoint_span(ordinary_violet, Vector2(100, 100), 72.0)
	check(is_equal_approx(violet_rect.size.x / violet_rect.size.y, float(ordinary_violet.get_width()) / float(ordinary_violet.get_height())), "ordinary Violet and all catalog Resonators preserve aspect ratio under keypoint sizing")
	check(violet_rect.position + ResonatorVisualCatalog.anchor_px(ordinary_violet) * ResonatorVisualCatalog.scale_for_keypoint_span(ordinary_violet, 72.0) == Vector2(100, 100), "Resonator keypoint sizing keeps the crystal anchor fixed")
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
	p.adventure._on_wave_contact(p.adventure.item_by_id(&"cyan_target"), {"color_index": 2})
	await finish_lesson(p)
	await close_scene_dialogue(p)
	await close_tutorial(p)
	check(p.current_room == 3 and p.arena.visible, "first four scenes are Dialogue/Blueprint/Adventure/Arena")
	check(p.arena._background.resource_path.ends_with("prologue_training_bg.png"), "training.png is used by the prologue Arena, not Adventure")
	p._place_selected(Vector2(430, 320), 0.0)
	fire_short(p)
	p._arena_target.take_damage(999)
	p._evaluate_arena_completion()
	check(p._arena_exit_open, "Arena #1 passes")

	p._show_room(4)
	await process_frame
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
	place_cycle(p, 2)
	p._arena_resonances[&"zg"] = true
	p._arena_target.take_damage(999)
	p._evaluate_arena_completion()
	check(p._arena_exit_open, "Arena #2 repeats Z/G")

	p._show_room(7)
	await process_frame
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
	place_cycle(p, 3)
	fire_short(p)
	fire_cascade(p)
	p._arena_resonances[&"zg"] = true
	p._arena_target.take_damage(999)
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
	check(p._scene_dialogue_overlay.is_active() and not p._astarim_boss.combat_running, "Astarim waits for the 4.2 interlude before starting combat")
	await close_scene_dialogue(p)
	check(p._astarim_boss.combat_running and p.player.controls_enabled, "closing the 4.2 dialogue starts the duel")
	check(p.arena._background.resource_path.ends_with("prologue_astarim_ship_bg.png"), "ship.png is used as Astarim's top-down Arena background")
	check(p._astarim_boss._body.sprite_frames.get_frame_texture(&"move", 0).get_size() == Vector2(256, 256), "Astarim fight uses the new 256px animation sheets")
	p._astarim_boss._physics_process(0.66)
	p._astarim_boss._physics_process(0.59)
	p._astarim_boss._physics_process(0.59)
	check(p._astarim_boss._resonators.size() == 3, "Astarim places all three Violet Resonators before firing")
	check(
		p._astarim_boss._resonators[0].resonator_instance.visual_variant_id == &"tyrian"
		and p._astarim_boss._resonators[1].resonator_instance.visual_variant_id == &"lissajous"
		and p._astarim_boss._resonators[2].resonator_instance.visual_variant_id == &"standard",
		"Astarim's three-place FIFO follows its full Violet variant order"
	)
	p._astarim_boss._physics_process(0.36)
	check(not p.resonance_field.runtime_snapshot().get("waves", []).is_empty(), "Astarim launches Violet waves from its placed FIFO Resonators")
	p._astarim_boss.take_damage(999)
	check(p._astarim_boss._body.animation == &"defeat", "Astarim plays its defeat animation before leaving the Arena")
	p._astarim_boss._physics_process(1.3)
	await process_frame
	await process_frame
	check(p.current_room == 12 and progress.story_flag(&"prologue.astarim_dead"), "defeat advances to the map only after the animation")
	check(settings._document_open and settings._open_document_id == &"map" and not p.adventure.visible, "Astarim is absent: the map opens directly without an Adventure epilogue")
	check(settings._map_button.icon == SettingsMenu.MAP_SCROLL_TEXTURE and settings._map_button.text.is_empty(), "Astarim map button uses its rolled-map icon")
	check(settings._document_sheet.position == Vector2(8, 8) and settings._document_sheet.size == Vector2(1264, 704), "map fills the shared wooden document surface with minimal edge gaps")
	check(settings._map_target_highlight.visible and settings._map_target_rect().has_area(), "the destination blue disc is highlighted")
	check(p._scene_dialogue_overlay.is_active(), "the exact 4.3 Colorless monologue appears over Astarim's map")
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

	audio.stop_music(0.0)
	audio.stop_all_sfx()
	p.queue_free()
	progress.restore(saved, false)
	progress.persistence_enabled = true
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
	for entry in settings._blueprint_card_entries:
		var card_entry: Dictionary = entry.get("entry", {})
		if StringName(card_entry.get("instance_id", &"")) == instance_id:
			card_rect = entry["rect"]
			break
	check(card_rect.has_area(), "card exists: %s" % instance_id)
	if not card_rect.has_area(): return
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = card_rect.get_center()
	settings._handle_blueprint_pointer(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = SettingsMenu.BLUEPRINT_VERTEX_POSITIONS[vertex] + Vector2(18, -12)
	settings._handle_blueprint_pointer(release)

func press_key(settings: SettingsMenu, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	settings._input(event)

func place_cycle(p: PrologueFourRooms, count: int) -> void:
	for index in range(count): p._place_selected(Vector2(380 + index * 170, 300 + index * 55), 0.0)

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
