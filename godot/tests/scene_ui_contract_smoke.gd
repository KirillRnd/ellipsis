extends SceneTree

const OLD_SLUICE_CATALOG := preload("res://scripts/dungeons/OldSluiceCatalog.gd")

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene_ui := root.get_node("SceneUI") as SceneUiRuntime
	check(SceneUiContract.PROFILES.size() == 5, "base scenes use the fixed five-type contract")
	for scene_type in SceneUiContract.PROFILES:
		check(SceneUiContract.is_valid_scene_type(scene_type), "registered scene type is valid: %s" % scene_type)
	check(SceneUiContract.ARENA_RECT.position.y > SceneUiContract.TOP_UI_RECT.end.y, "arena starts below the upper UI boundary")
	check(SceneUiContract.ARENA_RECT.end.x <= SceneUiContract.GAMEPLAY_RECT.end.x, "arena stays inside the dedicated gameplay column")
	check(SceneUiContract.ACTION_DOCK_RECT.position.x - SceneUiContract.GAMEPLAY_RECT.end.x == 16.0, "gameplay and action dock keep the contracted 16 px gap")
	check(SceneUiContract.PLAYFIELD_RECT.encloses(SceneUiContract.ACTION_DOCK_RECT), "action dock stays inside the shared screen body")
	check(SceneUiContract.CONTEXT_RECT.position.y > SceneUiContract.ACTION_DOCK_RECT.end.y, "context line does not overlap the action dock")
	check(SceneUiContract.PLAYER_HEALTH_RECT.end.y <= SceneUiContract.TOP_UI_RECT.end.y, "player health stays in the upper UI band")
	check(SceneUiContract.DEVELOPER_PLAYFIELD_RECT.end.x <= SceneUiContract.GAMEPLAY_RECT.end.x, "Developer gameplay also stops before the shared action dock")
	var old_sluice_exit: Dictionary = OLD_SLUICE_CATALOG.get_encounter("old_sluice_room_01_red_route")["exit"]
	check(PrologueFourRooms.ARENA_EXIT_RECT == old_sluice_exit["door_rect"], "prologue and Old Sluice use the same top-center gate placement")
	check(PrologueFourRooms.ARENA_EXIT_TRIGGER == old_sluice_exit["trigger_rect"], "prologue and Old Sluice use the same top-center exit trigger")
	check(is_equal_approx(SceneUiContract.ACTION_DOCK_RECT.size.x, 156.0), "action dock uses the compact width")
	var fifo_points := ResonatorQueueStrip.TRIANGLE_POINTS
	var fifo_sides := [
		fifo_points[0].distance_to(fifo_points[1]),
		fifo_points[1].distance_to(fifo_points[2]),
		fifo_points[2].distance_to(fifo_points[0]),
	]
	check(maxf(fifo_sides[0], maxf(fifo_sides[1], fifo_sides[2])) - minf(fifo_sides[0], minf(fifo_sides[1], fifo_sides[2])) < 0.001, "FIFO diagram is an equilateral triangle")
	for room_index in [0, 2, 5, 8, 10, 12]:
		check_adventure_items(PrologueFourRoomCatalog.room(room_index), "prologue room %d" % room_index)
	check_adventure_items(AdventureShowcase.showcase_config(), "Adventure showcase")
	var quad_definition := AdventureItemDefinition.from_dict({
		"id": &"quad_probe",
		"quad": PackedVector2Array([Vector2(120, 90), Vector2(210, 120), Vector2(180, 210), Vector2(90, 180)]),
	})
	var quad_item := AdventureItem.new()
	quad_item.configure(quad_definition, &"default")
	root.add_child(quad_item)
	check(quad_item.hit_test(Vector2(150, 150)), "arbitrary Adventure quadrilateral accepts points inside its authored shape")
	check(not quad_item.hit_test(Vector2(95, 95)), "arbitrary Adventure quadrilateral rejects bounding-box corners outside its authored shape")
	quad_item.queue_free()

	scene_ui.configure(SceneUiContract.SceneType.ARENA, "T.1", "КОНТРАКТ")
	scene_ui.set_player_health(17, 30)
	scene_ui.set_context("Цель")
	var ability_hud := AbilityHud.new()
	root.add_child(ability_hud)
	await process_frame
	check(ability_hud.position == SceneUiContract.ACTION_DOCK_RECT.position and ability_hud.size == SceneUiContract.ACTION_DOCK_RECT.size, "shared actions occupy the fixed right dock")
	check(ability_hud._queue_strip.position == SceneUiContract.ACTION_QUEUE_RECT.position, "FIFO diagram occupies the top of the action dock")
	check(ability_hud._crossbar_slot.position == SceneUiContract.ACTION_CROSSBAR_RECT.position, "E action occupies the first vertical row")
	check(ability_hud._volley_slot.position == SceneUiContract.ACTION_VOLLEY_RECT.position, "LMB action occupies the second vertical row")
	check(ability_hud._place_slot.position == SceneUiContract.ACTION_PLACE_RECT.position, "RMB action occupies the third vertical row")
	check(scene_ui._scene_id_label.text.begins_with("T.1"), "debug scene identifier is always rendered by the runtime")
	check(scene_ui._player_hp == 17 and scene_ui._player_max == 30, "lens tracks the current and maximum health")
	check(scene_ui._player_health_bar.visible and not scene_ui.has_node("SceneUiRoot/PlayerHealthText"), "arena shows only the player lens")
	check(scene_ui._player_health_bar.position.x == 24 and scene_ui._player_health_bar.get_rect().end.x == 503, "player lens uses the former counter space")
	scene_ui.set_boss_health("АСТАРИМ", 43, 70)
	scene_ui.begin_document("Чертёж")
	check(not scene_ui._boss_health_bar.visible and not scene_ui._player_health_bar.visible, "document covers both lenses")
	scene_ui.end_document()
	check(scene_ui._boss_health_bar.visible and scene_ui._boss_health_label.text.contains("43/70"), "return from blueprint preserves boss state")
	check(scene_ui._context_label.text == "Цель", "objective uses the single context entity")
	scene_ui.set_focus_context("ДВЕРЬ")
	check(scene_ui._context_label.text == "ДВЕРЬ", "focused Adventure object uses the shared lower context entity")
	scene_ui.show_feedback("Событие", 1.0)
	scene_ui.set_objective("Новая цель")
	check(scene_ui._context_label.text == "Событие", "brief feedback temporarily replaces the objective in the same entity")
	scene_ui._process(2.0)
	check(scene_ui._context_label.text == "ДВЕРЬ", "focused object returns after brief feedback")
	scene_ui.clear_focus_context()
	check(scene_ui._context_label.text == "Новая цель", "objective returns after focus leaves the object")

	var old_sluice_sequence := OLD_SLUICE_CATALOG.get_dungeon_sequence("old_sluice")
	check(old_sluice_sequence.size() == 8, "Old Sluice exposes all eight directed scenes")
	for index in range(old_sluice_sequence.size()):
		var encounter := OLD_SLUICE_CATALOG.get_encounter(old_sluice_sequence[index])
		check(encounter.get("ui_id", "") == "5.%d" % (index + 1), "Old Sluice scene keeps stable short ID 5.%d" % (index + 1))

	scene_ui.set_overlay_active(SceneUiContract.OverlayType.INTERLUDE, true)
	check(not scene_ui._context_panel.visible, "interlude suppresses the context line instead of overlapping it")
	check(not ability_hud.visible, "interlude suppresses the shared ability slot instead of overlapping it")
	check(scene_ui._scene_id_label.visible, "debug scene identifier remains observable over every overlay")
	scene_ui.set_overlay_active(SceneUiContract.OverlayType.INTERLUDE, false)
	check(scene_ui._context_panel.visible, "base scene UI returns after the overlay")
	check(ability_hud.visible, "base scene ability slot returns after the overlay")
	scene_ui.configure(SceneUiContract.SceneType.ADVENTURE, "2.2", "Test")
	scene_ui.set_player_health(3, 30)
	check(not scene_ui._player_health_bar.visible, "Adventure never shows health")
	check(not scene_ui._boss_present and not scene_ui._boss_health_bar.visible, "leaving Arena clears boss state")
	check(scene_ui._scene_id_label.position == SceneUiContract.ADVENTURE_TITLE_RECT.position, "Adventure title centered in header")
	ability_hud.queue_free()

	if failures.is_empty():
		print("scene_ui_contract_smoke: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_adventure_items(config: Dictionary, source: String) -> void:
	for item_data in config.get("items", []):
		var definition := AdventureItemDefinition.from_dict(item_data)
		var item_rect := definition.rect
		check(item_rect.end.x <= SceneUiContract.GAMEPLAY_RECT.end.x, "%s item %s stays left of the action dock" % [source, item_data.get("id", &"")])
		if item_data.has("quad"):
			check(definition.interaction_quad.size() == 4, "%s item %s keeps an authored four-point hotspot" % [source, item_data.get("id", &"")])
		if item_data.get("texture") == PrologueFourRoomCatalog.TRAINING_TARGET:
			check(bool(item_data.get("health_bar", false)), "%s training target %s uses the shared Old Sluice health bar" % [source, item_data.get("id", &"")])
			check(bool(item_data.get("grounded", false)), "%s training target %s is grounded on the illustrated stage" % [source, item_data.get("id", &"")])
		for state_rect in Dictionary(item_data.get("state_rects", {})).values():
			check(Rect2(state_rect).end.x <= SceneUiContract.GAMEPLAY_RECT.end.x, "%s state of item %s stays left of the action dock" % [source, item_data.get("id", &"")])
