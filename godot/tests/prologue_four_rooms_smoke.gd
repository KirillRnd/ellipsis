extends SceneTree

const PROLOGUE_SCENE := preload("res://scenes/PrologueFourRooms.tscn")
const WORKSHOP := preload("res://assets/prologue/backgrounds/astarim_workshop_16x9.png")
const TRAINING_GROUND := preload("res://assets/prologue/backgrounds/astarim_training_ground_16x9.png")
const FINAL_SHIP := preload("res://assets/prologue/backgrounds/astarim_final_ship_16x9.png")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	var settings := root.get_node("Settings") as SettingsMenu
	var audio := root.get_node("Audio") as AudioRuntime
	var saved_progress := progress.serialize()
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	var prologue := PROLOGUE_SCENE.instantiate() as PrologueFourRooms
	prologue.perform_scene_transition = false
	root.add_child(prologue)
	await process_frame
	await process_frame

	_expect(prologue.current_room == 0, "complete prologue starts at Astyrim's workshop")
	_expect(prologue.adventure._background.texture == WORKSHOP, "workshop uses the accepted production background")
	_expect(audio._music_director.get_current_cue_id() == &"prologue.sea_of_debris.salt_whitened_memory", "Salt-Whitened Memory is the Sea of Debris exploration theme")
	_expect(not settings.is_blueprint_unlocked() and not settings.is_map_unlocked(), "interface documents start locked")
	await _close_dialogue(prologue.adventure)
	prologue.adventure.apply_item_interaction(&"next")
	await process_frame
	_expect(prologue.current_room == 1 and settings.is_blueprint_unlocked(), "Blueprint episode permanently unlocks its interface button")
	prologue.adventure.apply_item_interaction(&"yellow_training_set")
	_expect(progress.snapshot(&"blueprint.resonators").get("equipped", []).size() == 3, "Blueprint inventory contains every available Yellow physical instance")
	settings.open_blueprint()
	_expect(settings._document_sheet.position.x < settings._document_inventory.position.x, "Blueprint sheet is laid out on the left of its Resonator inventory")
	_expect(_blueprint_card_count(settings) == 3, "Blueprint renders all three available Yellow Resonators on the right")
	settings.close_document()
	prologue.adventure.apply_item_interaction(&"next")
	await process_frame
	await _close_tutorial(prologue)
	_expect(prologue.current_room == 2 and prologue.arena.visible, "Arena #1 follows Blueprint acquisition")
	_expect(audio._music_director.get_current_cue_id() == &"prologue.sea_of_debris.bleached_coral", "Bleached Coral is the Sea of Debris battle theme")
	_expect(prologue.training_resonators.size() == 5, "training pool contains three Yellow bodies, Green, and Cyan")
	_place_three(prologue)
	_expect(_all_gameplay_sources_have_sprites(prologue), "placed Resonators use dedicated full gameplay sprites instead of DeveloperResonator circles")
	_fire_short(prologue)
	_fire_cascade_steps(prologue, 2)
	prologue._evaluate_arena_completion()
	_expect(prologue._arena_exit_open, "Arena #1 validates placement, precise launch, cascade, and FIFO")

	prologue._show_room(3)
	await process_frame
	await _close_dialogue(prologue.adventure)
	_expect(prologue.adventure._background.texture == TRAINING_GROUND, "Yellow Adventure uses the accepted training ground")
	prologue.adventure.apply_item_interaction(&"shutter_support", &"pry")
	prologue.adventure.apply_item_interaction(&"next")
	await process_frame
	await _close_dialogue(prologue.adventure)
	_expect(prologue.current_room == 4 and prologue._pry_bypass_count == 1, "Prying Tool bypass is accepted and remembered for Astyrim's reaction")
	prologue.adventure.apply_item_interaction(&"green_resonator")
	_expect(progress.snapshot(&"blueprint.resonators").get("equipped", []).size() == 4, "Green is appended to the Blueprint inventory")
	prologue.adventure.apply_item_interaction(&"next")
	await process_frame
	await _close_tutorial(prologue)
	_expect(prologue.current_room == 5 and prologue.green_acquired, "Green acquisition leads to Arena #2")
	_place_three(prologue)
	_fire_short(prologue)
	_fire_short(prologue)
	prologue._arena_target.take_damage(999)
	prologue._evaluate_arena_completion()
	_expect(prologue._arena_exit_open, "Arena #2 checks Yellow/Green switching and target defeat")

	prologue._show_room(6)
	await process_frame
	await _close_dialogue(prologue.adventure)
	prologue.adventure.apply_resonance_to_item(&"resonance_target", &"yz")
	_expect(prologue.adventure.item_by_id(&"next").state == &"open", "first natural Yellow/Green Resonance opens the physical route")
	prologue.adventure.apply_item_interaction(&"next")
	await process_frame
	await _close_tutorial(prologue)
	_place_three(prologue)
	prologue._arena_resonances[&"yz"] = true
	prologue._arena_target.take_damage(999)
	prologue._evaluate_arena_completion()
	_expect(prologue._arena_exit_open, "Arena #3 reproduces Yellow/Green under pressure")

	prologue._show_room(8)
	await process_frame
	await _close_dialogue(prologue.adventure)
	prologue.adventure.apply_item_interaction(&"cyan_resonator")
	_expect(progress.snapshot(&"blueprint.resonators").get("equipped", []).size() == 5, "Cyan is appended to the Blueprint inventory")
	prologue.adventure.apply_item_interaction(&"next")
	await process_frame
	await _close_tutorial(prologue)
	_place_three(prologue)
	_expect(_all_sources_have_sprites(prologue.resonance_field._sources), "Yellow, Green, and Cyan use full sprites together in gameplay")
	_fire_short(prologue)
	prologue._arena_target.take_damage(999)
	prologue._evaluate_arena_completion()
	_expect(prologue._arena_exit_open and prologue.cyan_acquired, "Arena #4 validates the full Yellow/Green/Cyan trio")

	prologue._show_room(10)
	await process_frame
	await _close_dialogue(prologue.adventure)
	prologue.adventure.apply_resonance_to_item(&"distributed_target", &"zg")
	_expect(prologue.adventure.item_by_id(&"next").state == &"open", "full-trio Adventure discovers Green/Cyan without a formula prompt")
	prologue.adventure.apply_item_interaction(&"next")
	await process_frame
	await _close_tutorial(prologue)
	_place_three(prologue)
	_fire_short(prologue)
	_fire_cascade_steps(prologue, 1)
	prologue._arena_resonances[&"zg"] = true
	prologue._arena_target.take_damage(999)
	prologue._evaluate_arena_completion()
	_expect(prologue._arena_exit_open and prologue.player.crossbar_enabled, "Arena #5 combines trio, Resonance, launch modes, FIFO, and Prying Tool")

	prologue._show_room(12)
	await process_frame
	await _close_dialogue(prologue.adventure)
	_expect(prologue.adventure._background.texture == FINAL_SHIP, "prefinal pause uses Astyrim's accepted final ship")
	prologue.adventure.apply_item_interaction(&"next")
	await process_frame
	_expect(prologue.current_room == 13 and is_instance_valid(prologue._astarim_boss), "prefinal pause enters the real Astyrim boss fight")
	_expect(prologue._tutorial_overlay == null or not prologue._tutorial_overlay.is_active(), "Astyrim's exam has no tutorial card")
	prologue._astarim_boss.take_damage(999)
	prologue._astarim_boss._physics_process(1.3)
	await process_frame
	await process_frame
	_expect(prologue.current_room == 14 and progress.story_flag(&"prologue.astarim_dead"), "Astyrim dies definitively and the epilogue begins")
	await _close_dialogue(prologue.adventure)
	prologue.adventure.apply_item_interaction(&"astarim_legacy")
	_expect(prologue.legacy_acquired and settings.is_map_unlocked(), "epilogue awards permanent Violet trio and unlocks Astyrim's map")
	_expect(progress.snapshot(&"player.resonators").get("equipped", []).size() == 3, "save stores exactly three permanent Violet physical instances")
	_expect(progress.snapshot(&"blueprint.resonators").get("equipped", []).size() == 3, "Blueprint replaces temporary training bodies with the permanent Violet trio")
	for slot_index in range(3):
		prologue.adventure.select_resonator_slot(slot_index)
		prologue.adventure.place_selected_resonator(Vector2(420 + slot_index * 170, 360))
	_expect(_all_sources_have_sprites(prologue.adventure._resonance_field._sources), "Violet 1, Violet 2, and Violet 3 use their three full sprites in Adventure")
	prologue.adventure.apply_item_interaction(&"next")
	_expect(prologue.completed and progress.story_flag(&"prologue.completed"), "leaving the Sea of Debris completes the prologue")

	audio.stop_music(0.0)
	audio.stop_all_sfx()
	prologue.queue_free()
	progress.restore(saved_progress, false)
	progress.persistence_enabled = true
	await process_frame
	await process_frame
	if _failures.is_empty():
		print("prologue_four_rooms_smoke: PASS")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _place_three(prologue: PrologueFourRooms) -> void:
	prologue._place_selected(Vector2(380, 250), 0.0)
	prologue._place_selected(Vector2(560, 360), 0.0)
	prologue._place_selected(Vector2(740, 470), 0.0)


func _fire_short(prologue: PrologueFourRooms) -> void:
	prologue._advance_volley_input(false)
	prologue._advance_volley_input(true)
	prologue._advance_volley_input(false)


func _fire_cascade_steps(prologue: PrologueFourRooms, count: int) -> void:
	prologue._advance_volley_input(true)
	for _index in range(count):
		prologue._volley_cooldown = 0.0
		prologue._advance_volley_input(true)
	prologue._advance_volley_input(false)


func _close_dialogue(adventure: Adventure) -> void:
	for _step in range(12):
		if not adventure.is_playable_dialogue_active():
			return
		adventure.presentation_overlay().advance()
		await process_frame


func _close_tutorial(prologue: PrologueFourRooms) -> void:
	await process_frame
	if prologue._tutorial_overlay != null and prologue._tutorial_overlay.is_active():
		prologue._tutorial_overlay.close_card()
	await process_frame


func _blueprint_card_count(settings: SettingsMenu) -> int:
	var count := 0
	for child in settings._document_inventory.get_children():
		if child.name.begins_with("Resonator"):
			count += 1
	return count


func _all_gameplay_sources_have_sprites(prologue: PrologueFourRooms) -> bool:
	return _all_sources_have_sprites(prologue.resonance_field._sources)


func _all_sources_have_sprites(sources: Array) -> bool:
	if sources.is_empty():
		return false
	for source in sources:
		if not source is GameplayResonator or not is_instance_valid(source._sprite):
			return false
	return true


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
