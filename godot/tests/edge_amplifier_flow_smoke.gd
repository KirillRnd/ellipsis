extends SceneTree

const MAIN_SCENE := preload("res://main.tscn")
const SHOWCASE_SCENE := preload("res://scenes/AdventureShowcase.tscn")

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	var settings := root.get_node("Settings") as SettingsMenu
	var saved := progress.serialize()
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	progress.set_story_flag(&"prologue.completed")
	progress.mark_tutorial_completed(&"old_sluice.edge_amplifier")
	progress.unlock_blueprint()
	progress.set_snapshot(&"blueprint.resonators", {"equipped": [
		{"instance_id": &"violet-a", "color_index": 0, "visual_variant_id": &"ring"},
		{"instance_id": &"violet-b", "color_index": 0, "visual_variant_id": &"fork"},
		{"instance_id": &"violet-c", "color_index": 0, "visual_variant_id": &"cage"},
	]})
	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": [&"violet-a", &"violet-b", &"violet-c"]})

	var session = MAIN_SCENE.instantiate()
	root.add_child(session)
	await process_frame
	var main = session.active_content
	main._load_encounter(0, true)
	await process_frame
	var physical_pickup: Array = main._pickup_items.filter(func(entry): return entry.get("kind", "") == "edge_amplifier")
	check(physical_pickup.size() == 1, "Cron amplifier exists as a physical pickup in Old Sluice 5.1")
	main._apply_pickup(physical_pickup[0])
	var inventory_items: Array = progress.snapshot(&"modifier.inventory").get("items", [])
	check(inventory_items.size() == 1, "pickup creates one physical modifier inventory record")
	check(inventory_items[0].get("instance_id", &"") == &"cron-edge-power-001", "pickup preserves the stable item instance ID")
	check(inventory_items[0].get("definition_id", &"") == &"edge_power_boost", "physical item refers to the shared modifier definition")

	var audio := root.get_node("Audio") as AudioRuntime
	var gameplay_music := audio.current_music_cue_id()
	settings.open_blueprint()
	await process_frame
	check(audio.current_music_cue_id() == &"prologue.mood.salt_and_still_water", "opening Blueprint switches to Salt and Still Water")
	check(settings._blueprint_modifier_card_entries.size() == 1, "Blueprint shows the amplifier in its physical inventory")
	var amplifier_hover := InputEventMouseMotion.new()
	amplifier_hover.position = (settings._blueprint_modifier_card_entries[0]["rect"] as Rect2).get_center()
	settings._handle_blueprint_pointer(amplifier_hover)
	var amplifier_visual := (settings._blueprint_modifier_card_entries[0]["control"] as Control).get_node("Amplifier") as TextureRect
	check(amplifier_visual.get_node("HoverGlow").visible, "Blueprint amplifier uses shader glow on hover")
	var modifier_entry: Dictionary = settings._blueprint_modifier_card_entries[0]["entry"]
	var modifier_card := settings._blueprint_modifier_card_entries[0]["control"] as Control
	settings._begin_blueprint_drag(modifier_entry, -1, settings._document_inventory.position + Vector2(80, 470))
	check(not modifier_card.visible, "dragging an amplifier hides its inventory source instead of leaving a visible copy")
	settings._finish_blueprint_drag(settings._blueprint_edge_positions()[0])
	var installed_layout := progress.snapshot(&"blueprint.layout")
	check(installed_layout.get("edge_item_ids", [])[0] == &"cron-edge-power-001", "dragging installs the item on physical edge zero")
	var installed_item: Dictionary = progress.snapshot(&"modifier.inventory").get("items", [])[0]
	check(installed_item.get("ownership", &"") == &"blueprint_edge" and int(installed_item.get("edge_index", -1)) == 0, "physical inventory records ownership by the chosen edge")
	var changed_vertices: Array = installed_layout.get("vertex_instance_ids", []).duplicate()
	changed_vertices[0] = &"violet-replacement"
	progress.set_snapshot(&"blueprint.layout", {
		"vertex_instance_ids": changed_vertices,
		"edge_item_ids": installed_layout.get("edge_item_ids", []).duplicate(),
	})
	settings.close_document()
	check(audio.current_music_cue_id() == gameplay_music, "closing Blueprint restores the gameplay music")
	settings.open_blueprint()
	await process_frame
	check(settings._blueprint_edge_ids[0] == &"cron-edge-power-001", "edge ownership survives a vertex Resonator change and document reopen")
	settings.close_document()

	# Restore the known pair for a real Adventure resonance while retaining the
	# same physical edge-slot record.
	progress.set_snapshot(&"blueprint.layout", {
		"vertex_instance_ids": [&"violet-a", &"violet-b", &"violet-c"],
		"edge_item_ids": [&"cron-edge-power-001", &"", &""],
	})
	var showcase := SHOWCASE_SCENE.instantiate() as AdventureShowcase
	showcase.perform_scene_transition = false
	root.add_child(showcase)
	await process_frame
	var adventure := showcase.adventure
	var field := adventure.resonance_field()
	var a := showcase.equipped_resonators[0]
	var b := showcase.equipped_resonators[1]
	field.place(a, Vector2(500.0, 305.0))
	field.place(b, Vector2(800.0, 305.0))
	field.fire_volley()
	for _step in range(180):
		field._process(1.0 / 60.0)
		if adventure.item_by_id(&"resonance_lock").state == &"activated":
			break
	var lock := adventure.item_by_id(&"resonance_lock")
	check(is_equal_approx(lock.last_resonance_impact, 1.25), "Adventure applies the shared 1.25x edge modifier to a matching natural Resonance")
	check(field.modifier_flash_count() > 0, "the amplified existing impact produces a visible flash without new wave geometry")
	var commands := field.drain_modifier_commands()
	check(commands.any(func(command): return command.get("type", &"") == &"impact_multiplier" and is_equal_approx(float(command.get("multiplier", 0.0)), 1.25)), "Adventure exposes the shared modifier command")

	showcase.reload_showcase()
	await process_frame
	check(progress.snapshot(&"blueprint.layout").get("edge_item_ids", [])[0] == &"cron-edge-power-001", "leaving and returning preserves the item and chosen edge")

	audio.stop_music(0.0)
	audio.stop_all_sfx()
	showcase.queue_free()
	session.queue_free()
	progress.restore(saved, false)
	progress.persistence_enabled = true
	for _frame in range(10):
		await process_frame
	if failures.is_empty():
		print("edge_amplifier_flow_smoke: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
