extends SceneTree

const SHOWCASE_SCENE := preload("res://scenes/AdventureShowcase.tscn")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var showcase := SHOWCASE_SCENE.instantiate() as AdventureShowcase
	showcase.perform_scene_transition = false
	root.add_child(showcase)
	await process_frame
	var adventure := showcase.adventure
	var field := adventure.resonance_field()
	_expect(adventure._placeholder_background.visible, "showcase uses a replaceable primitive placeholder background")
	_expect(
		is_equal_approx(
			AdventurePlaceholderBackground.DESIGN_SIZE.x / AdventurePlaceholderBackground.DESIGN_SIZE.y,
			16.0 / 9.0
		),
		"placeholder background is exactly 16:9"
	)
	_expect(adventure.adventure_items().size() == 6, "showcase authors six declarative physical items")
	_expect(adventure.item_by_id(&"exit_door").definition.kind == &"door", "door is a replaceable physical item instead of background geometry")
	_expect(not showcase.completed, "showcase starts before its real exit transition")
	var statue := adventure.item_by_id(&"sealed_statue")
	var lock := adventure.item_by_id(&"resonance_lock")
	statue.position = Vector2(400.0, 250.0)
	lock.position = Vector2(400.0, 250.0)
	_expect(adventure._top_item_at(Vector2(420.0, 270.0)) == lock, "overlapping items choose the physically topmost z-layer")
	adventure._pointer_position = Vector2(420.0, 270.0)
	adventure._update_hover()
	_expect(lock.hovered and not statue.hovered, "hover highlights only the topmost overlapping item")
	statue._sync_state_geometry()
	lock._sync_state_geometry()

	var teacher := adventure.item_by_id(&"npc_teacher")
	adventure.apply_item_interaction(&"npc_teacher")
	_expect(adventure.is_playable_dialogue_active(), "NPC launches the existing InterludeOverlay dialogue runtime")
	_expect(not teacher.visible, "a dialogue actor is hidden from the Adventure scene while represented in the dialogue")
	adventure.presentation_overlay().advance()
	adventure.presentation_overlay().advance()
	await process_frame
	_expect(not adventure.is_playable_dialogue_active(), "finishing NPC dialogue resumes the playable Adventure")
	_expect(teacher.visible, "the dialogue actor returns to the Adventure scene after the dialogue")

	var inspect_result := adventure.apply_item_interaction(&"observation_sign")
	_expect("Ф/Ф" in String(inspect_result.get("text", "")), "ordinary item provides a meaningful inspect response")
	_expect(adventure.world_state().has_discovered_secret(&"violet_pair_clue"), "inspect effects persist discovered secrets")
	var refusal_result := adventure.apply_item_interaction(&"sealed_statue", &"pry")
	_expect(adventure.item_by_id(&"sealed_statue").state == &"default", "physically unsuitable object rejects the Prying Tool")
	_expect("монолитна" in String(refusal_result.get("text", "")), "Prying Tool rejection explains its physical reason")

	var a := showcase.equipped_resonators[0]
	var b := showcase.equipped_resonators[1]
	var c := showcase.equipped_resonators[2]
	var d := ResonatorInstance.new(&"violet-d", 0, &"spokes")
	_expect(field.place(a, Vector2(500.0, 430.0)), "first physical Resonator can be placed in Adventure")
	_expect(field.place(b, Vector2(780.0, 430.0)), "second physical Resonator can be placed in Adventure")
	_expect(field.place(c, Vector2(640.0, 560.0)), "third physical Resonator can be placed in Adventure")
	_expect(field.place(d, Vector2(640.0, 220.0)), "fourth placement is accepted through shared FIFO")
	var queue := field.queue_entries()
	_expect(queue.size() == 3, "Adventure uses the gameplay limit of three physical placements")
	_expect(
		queue[0]["instance"] == b and queue[1]["instance"] == c and queue[2]["instance"] == d,
		"fourth Adventure placement removes the oldest physical instance"
	)
	_expect(a.ownership_state == ResonatorInstance.OwnershipState.INVENTORY, "FIFO returns removed instance to inventory")
	field._process(0.02)
	_expect(field.runtime_snapshot().get("waves", []).is_empty(), "Adventure waits for ordinary player volley input")
	field.fire_volley()
	_expect(not field.runtime_snapshot().get("waves", []).is_empty(), "Adventure launches placed Resonators on manual volley input")

	field.clear_temporary_setup()
	var green := ResonatorInstance.new(&"green-cascade", 3, &"spiral")
	field.place(green, Vector2(640.0, 430.0))
	field.fire_volley(true)
	var has_long_spiral := false
	for wave in field.runtime_snapshot().get("waves", []):
		if wave.get("spiral_mode", "") == "long":
			has_long_spiral = true
			break
	_expect(has_long_spiral, "Adventure hold input promotes short spirals into cascade geometry")
	field.remove_persistent_waves()
	var keeps_active_long_spiral := false
	for wave in field.runtime_snapshot().get("waves", []):
		if wave.get("spiral_mode", "") == "long":
			keeps_active_long_spiral = true
			break
	_expect(not keeps_active_long_spiral, "Adventure release input removes persistent cascade geometry")
	field.clear_temporary_setup()

	var directional := ResonatorInstance.new(&"yellow-directional", 4, &"line")
	field.place(directional, Vector2(640.0, 430.0), 0.75)
	_expect(is_equal_approx(float(field.queue_entries()[0]["front_angle"]), 0.75), "Adventure preserves Yellow and Golden front orientation")
	var queue_before_cancel := field.queue_entries().size()
	var replacement_before_cancel := field.replacement_instance_id()
	adventure._directional_aim_active = true
	adventure.cancel_directional_placement()
	_expect(
		field.queue_entries().size() == queue_before_cancel
		and field.replacement_instance_id() == replacement_before_cancel,
		"cancelling directional placement leaves FIFO unchanged"
	)

	field.clear_temporary_setup()
	field.place(a, Vector2(500.0, 305.0))
	field.place(b, Vector2(800.0, 305.0))
	field.fire_volley()
	for _step in range(180):
		field._process(1.0 / 60.0)
		if adventure.item_by_id(&"exit_door").state == &"open":
			break
	_expect(adventure.item_by_id(&"resonance_lock").state == &"activated", "real shared F/F runtime activates the Adventure mechanism")
	_expect(adventure.item_by_id(&"exit_door").state == &"open", "natural Resonance opens the physical door")
	_expect(adventure.item_by_id(&"exit_door").current_rect().size.x == 130.0, "state changes can replace a physical item hitbox")
	_expect(not adventure.item_by_id(&"pry_barrier").interaction_enabled, "linked effects can disable related objects")
	_expect(adventure.world_state().has_story_item(&"old_sluice_passage"), "physical solutions persist acquired story items")

	showcase.reload_showcase()
	await process_frame
	adventure = showcase.adventure
	_expect(adventure.resonance_field().placed_count() == 0, "leaving Adventure clears temporary Resonators and waves")
	_expect(adventure.item_by_id(&"exit_door").state == &"open", "returning to Adventure preserves permanent world changes")
	_expect(adventure.world_state().has_story_item(&"old_sluice_passage"), "returning to Adventure preserves acquired story items")
	var restored_state := AdventureWorldState.new()
	restored_state.restore(adventure.world_state().serialize())
	_expect(restored_state.item_state(&"adventure_vertical_slice", &"exit_door") == &"open", "world state serializes persistent scene changes")
	_expect(restored_state.has_story_item(&"old_sluice_passage"), "world state serializes story items")

	showcase.shared_world_state = AdventureWorldState.new()
	showcase.load_showcase()
	await process_frame
	adventure = showcase.adventure
	adventure.resonance_field().install_modifier(&"gray-charge-test", &"global_gray_charge")
	var pry_result := adventure.apply_item_interaction(&"pry_barrier", &"pry")
	_expect(bool(pry_result.get("changed", false)), "Prying Tool changes a physically suitable object")
	_expect(adventure.item_by_id(&"pry_barrier").state == &"moved", "Prying Tool removes the barrier")
	_expect(adventure.item_by_id(&"exit_door").state == &"open", "Prying Tool bypass opens the same door without punishment")
	var modifier_commands := adventure.resonance_field().drain_modifier_commands()
	_expect(
		not modifier_commands.is_empty()
		and modifier_commands[-1].get("type", &"") == &"charge_changed",
		"universal modifier runtime consumes Adventure Prying Tool events"
	)
	adventure.apply_item_interaction(&"exit_door")
	_expect(showcase.completed, "open physical door completes the integrated Adventure slice")

	showcase.queue_free()
	await process_frame
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	await create_timer(0.2).timeout
	if _failures.is_empty():
		print("adventure_vertical_slice_smoke: PASS")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
