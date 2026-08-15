extends SceneTree

const PROLOGUE_SCENE := preload("res://scenes/PrologueFourRooms.tscn")
const SECOND_FOCUS_BACKGROUND := preload("res://assets/interlude/backgrounds/steel_crossbar.png")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var prologue := PROLOGUE_SCENE.instantiate() as PrologueFourRooms
	prologue.perform_scene_transition = false
	root.add_child(prologue)
	await process_frame
	await process_frame

	_expect(prologue.current_room == PrologueFourRooms.ROOM_ASTARIM, "prologue starts in Astyrim Adventure room")
	_expect(prologue.adventure.is_playable_dialogue_active(), "room 1 opens with Astyrim dialogue inside Adventure")
	await _close_dialogue(prologue.adventure)
	_expect(prologue.adventure._background.texture == SECOND_FOCUS_BACKGROUND, "room 1 uses the second_focus Adventure background")
	_expect(not prologue.adventure._placeholder_background.visible, "room 1 does not expose the placeholder background")
	_expect(prologue.adventure.item_by_id(&"astarim_map") != null, "room 1 exposes Astyrim map as a physical item")
	_expect(prologue.adventure.item_by_id(&"training_rack") != null, "room 1 exposes training equipment as a physical item")
	prologue.adventure.apply_item_interaction(&"blueprint_door")
	await process_frame

	_expect(prologue.current_room == PrologueFourRooms.ROOM_BLUEPRINT, "open room-1 door enters physical Blueprint room")
	_expect(prologue.adventure._background.texture == SECOND_FOCUS_BACKGROUND, "room 2 uses the second_focus Adventure background")
	_expect(prologue.adventure.item_by_id(&"blueprint_slot_a") != null, "Blueprint room has three stable physical vertices")
	prologue.adventure.apply_item_interaction(&"yellow_training_set")
	await process_frame
	_expect(prologue.training_set_acquired, "room 2 grants the Yellow training set")
	_expect(prologue.training_resonators.size() == 3, "training set contains three distinguishable physical Resonator instances")
	_expect(prologue.shared_world_state.has_story_item(&"training_yellow_ring"), "training Resonators persist as physical story inventory")
	_expect(prologue.adventure.item_by_id(&"arena_door").state == &"open", "taking Yellow opens Arena #1")
	prologue.adventure.apply_item_interaction(&"arena_door")
	await process_frame

	_expect(prologue.current_room == PrologueFourRooms.ROOM_ARENA_YELLOW, "room 3 is a real top-down Yellow Arena")
	_expect(prologue.arena.visible and prologue.player.controls_enabled, "Arena room enables the shared PlayerController")
	_expect(prologue.arena._background == Arena.BACKGROUNDS["blue_guides"], "room 3 keeps the dedicated Arena background")
	_expect(prologue._arena_ability_hud.position == Vector2(968.0, 552.0), "Arena uses AbilityHud in exactly the Dev Room location")
	prologue._place_selected_yellow(Vector2(380.0, 250.0), 0.0)
	prologue._place_selected_yellow(Vector2(560.0, 360.0), 0.0)
	prologue._place_selected_yellow(Vector2(740.0, 470.0), 0.0)
	_expect(prologue.resonance_field.queue_entries().size() == 3, "Arena FIFO visibly contains all three physical Yellow Resonators")
	_expect(prologue._arena_ability_hud._queue_strip.visible, "shared Dev FIFO strip is visible for the placed Yellow trio")
	prologue._advance_volley_input(true)
	prologue._volley_cooldown = 0.0
	prologue._advance_volley_input(true)
	prologue._volley_cooldown = 0.0
	prologue._advance_volley_input(true)
	_expect(prologue._arena_short_launches == 1 and prologue._arena_cascade_steps == 2, "Arena teaches manual short and held cascade launch")
	_expect(prologue._arena_exit_open, "Arena lesson opens its physical exit after placement and launch criteria")
	prologue._show_room(PrologueFourRooms.ROOM_ADVENTURE_YELLOW)
	await process_frame
	await process_frame

	_expect(prologue.current_room == PrologueFourRooms.ROOM_ADVENTURE_YELLOW, "room 4 returns Yellow to autonomous Adventure context")
	await _close_dialogue(prologue.adventure)
	_expect(prologue.adventure._background.texture == SECOND_FOCUS_BACKGROUND, "room 4 uses the second_focus Adventure background")
	_expect(prologue.adventure._ability_hud.position == Vector2(968.0, 552.0), "Adventure reuses AbilityHud in exactly the Dev Room location")
	var phase_cursor := prologue.get_node("PhaseCursor") as PhaseCursor
	var crossbar_toggle := InputEventKey.new()
	crossbar_toggle.keycode = KEY_E
	crossbar_toggle.pressed = true
	prologue.adventure._handle_playable_input(crossbar_toggle)
	_expect(prologue.adventure.is_prying_tool_selected(), "E selects the Adventure Prying Tool")
	_expect(phase_cursor.is_prying_tool_active(), "selected Prying Tool replaces the shared pointer sprite")
	_expect(phase_cursor._visual.texture == PhaseCursor.PRYING_TOOL_TEXTURE, "Prying Tool pointer uses the top-down sprite from sprites_orig")
	prologue.adventure._handle_playable_input(crossbar_toggle)
	_expect(not prologue.adventure.is_prying_tool_selected(), "pressing E again deselects the Adventure Prying Tool")
	_expect(not phase_cursor.is_prying_tool_active() and phase_cursor._visual.texture == PhaseCursor.CURSOR_TEXTURE, "second E restores the normal pointer sprite")
	var adventure_field := prologue.adventure.resonance_field()
	adventure_field.place(prologue.training_resonators[0], Vector2(500.0, 315.0), 0.0)
	adventure_field.place(prologue.training_resonators[1], Vector2(520.0, 420.0), -0.2)
	adventure_field.place(prologue.training_resonators[2], Vector2(500.0, 210.0), 0.2)
	_expect(adventure_field.queue_entries().size() == 3, "Adventure FIFO uses the same three physical Yellow instances")
	for _step in range(240):
		adventure_field._process(1.0 / 60.0)
		if prologue.adventure.item_by_id(&"prologue_exit").state == &"open":
			break
	_expect(prologue.adventure.item_by_id(&"yellow_shutter").state == &"activated", "autonomous directed Yellow physically activates the room-4 shutter")
	_expect(prologue.adventure.item_by_id(&"prologue_exit").state == &"open", "room-4 Yellow solution opens the final physical passage")
	prologue.adventure.apply_item_interaction(&"prologue_exit")
	_expect(prologue.completed, "leaving room 4 completes the first prologue block")

	prologue.queue_free()
	await process_frame
	if _failures.is_empty():
		print("prologue_four_rooms_smoke: PASS")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _close_dialogue(adventure: Adventure) -> void:
	for _step in range(10):
		if not adventure.is_playable_dialogue_active():
			return
		adventure.presentation_overlay().advance()
		await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
