extends "res://tests/prologue_dev01_input_smoke.gd"
## .\tools\godot.cmd --headless --path godot --fixed-fps 30 --script res://tests/prologue_adventure_frame.gd

const SCENE := preload("res://scenes/PrologueFourRooms.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _right_click(point: Vector2) -> void:
	await hover(point)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = root.get_screen_transform() * point
		event.pressed = down
		event.button_index = MOUSE_BUTTON_RIGHT
		Input.parse_input_event(event)
		await frames(2)


func _check_icon(hud: AbilityHud, expected: ResonatorInstance, label: String) -> void:
	check(hud._place_slot._item == ResonatorVisualCatalog.texture_for_instance(expected), label + " next tool icon")


func _visit(index: int, progress: ProgressState) -> void:
	var label := SceneUiContract.prologue_scene_id(index)
	progress.reset_for_new_game(false)
	progress.set_progress_value(&"prologue.room", index)
	progress.set_progress_value(&"prologue.layout_version", PrologueFourRooms.PROLOGUE_LAYOUT_VERSION)
	var layout := ["", "", ""]
	if index >= 2: layout[0] = "prologue-cyan-babylon"
	if index >= 5: layout[1] = "prologue-green-celtic"
	if index >= 8: layout[2] = "prologue-yellow-helios"
	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids":layout, "edge_item_ids":["","",""]})
	p = SCENE.instantiate()
	p.perform_scene_transition = false
	root.add_child(p)
	await frames(6)
	await drain()
	var equipped := p._equipped_resonators()
	var ui := root.get_node("SceneUI") as SceneUiRuntime
	var expected := SceneUiContract.STAGE_RECT
	check(expected.size.x * 9.0 == expected.size.y * 16.0, label + " stage is exactly 16:9")
	check(p._surface.window.is_equal_approx(expected), label + " material cutout matches stage")
	check(p.adventure.get_parent().get_global_rect().is_equal_approx(expected), label + " fixed Adventure window")
	check((p.arena.get_global_transform_with_canvas() * SceneUiContract.VIEW_RECT).is_equal_approx(expected), label + " fixed arena window")
	check(p._surface.is_visible_in_tree() and p._surface.z_index < p.arena.z_index, label + " material behind arena")
	check(settings.get_ui_material() == "coral", label + " coral on a new playthrough")
	if p._is_arena_room(index):
		if p._tutorial_overlay.is_active():
			p._tutorial_overlay.close_card()
			await frames(3)
		check(p.arena.visible and not p.adventure.visible, label + " arena active")
		var projection := p.arena.get_global_transform_with_canvas()
		var deck := projection * SceneUiContract.VIEW_RECT
		check(p._surface.window.is_equal_approx(deck) and p.arena.get_parent().clip_contents, label + " effects stay in frame")
		check(p.arena.global_transform.is_equal_approx(Transform2D.IDENTITY), label + " collision coordinates unchanged")
		check(ui._player_health_bar.visible and ui._player_health_label.visible, label + " player lens")
		if index == PrologueFourRooms.ROOM_ASTARIM_BOSS:
			check(p._astarim_boss.combat_running and p.player.controls_enabled, label + " duel active after dialogue and tutorial")
			check(ui._boss_health_bar.visible, label + " opponent lens")
			var hp := ui._boss_health_label.text
			await click(SceneUiContract.BLUEPRINT_BUTTON_RECT.get_center())
			check(settings._document_open and not ui._boss_health_bar.visible, label + " blueprint covers boss lens")
			settings.close_document()
			await frames(3)
			check(ui._boss_health_bar.visible and ui._boss_health_label.text == hp, label + " lens restored without another hit")
			p.queue_free()
			await frames(4)
			return
		_check_icon(p._arena_ability_hud, equipped[0], label)
		await _right_click(Vector2(20,300))
		check(p._arena_placements == 0, label + " no placement on frame")
		var target := Vector2(492,393)
		await _right_click(projection * target)
		check(p._arena_placements == 1 and p._arena_pointer_position.distance_to(target) < 1.0, label + " place under pointer")
		_check_icon(p._arena_ability_hud, equipped[1 % equipped.size()], label)
		await click(Vector2(20,300))
		check(p._arena_short_launches == 0, label + " no volley on frame")
		await click(projection * target)
		check(p._arena_short_launches == 1, label + " click inside arena fires")
		p.queue_free()
		await frames(4)
		return
	var adventure := p.adventure
	check(not ui._player_health_bar.visible and not ui._player_health_label.visible, label + " no player HP in Adventure")
	var window := adventure.get_parent() as Control
	var background := adventure.get_node("Background") as TextureRect
	var hud := adventure.get_node("PlayableHud/AbilityHud") as AbilityHud
	check(p.current_room == index and adventure.visible, label + " loaded")
	check(window.clip_contents and window.get_global_rect().is_equal_approx(expected), label + " clipped to frame")
	check(background.get_global_rect().is_equal_approx(expected) and background.stretch_mode == TextureRect.STRETCH_SCALE, label + " full artwork in frame")
	check(adventure.global_transform.is_equal_approx(Transform2D.IDENTITY), label + " screen-space input")
	check(adventure.resonance_field().placement_rect.is_equal_approx(SceneUiContract.ADVENTURE_PLACEMENT_RECT.intersection(expected)), label + " shared placement area")
	check(hud.is_visible_in_tree() == (index != 0), label + " tools available after the workshop")
	if index != 0:
		check(hud.get_global_rect() == SceneUiContract.ACTION_DOCK_RECT, label + " tool dock")
		check(expected.end.x < hud.get_global_rect().position.x, label + " gap before controls")
		_check_icon(hud, equipped[0], label)
	else:
		_check_icon(hud, null, label)
	for item in adventure.adventure_items():
		check(expected.encloses(item.current_rect()), label + " unclipped " + item.name)
		await hover(item.center_position())
		check(item.hovered, label + " hover " + String(item.definition.item_id))
	var mentor := adventure.item_by_id(&"astarim")
	await click(mentor.center_position())
	check(adventure.is_playable_dialogue_active(), label + " mentor click")
	var overlay := adventure.presentation_overlay()
	check(overlay._surface.get_global_rect().is_equal_approx(expected), label + " conversation clipped to field")
	check(hud.is_visible_in_tree() == (index != 0), label + " tool dock unchanged during dialogue")
	await drain()
	check(mentor.visible, label + " mentor restored")
	if index == 0:
		for down in [true, false]:
			var e := InputEventAction.new()
			e.action = &"crossbar"
			e.pressed = down
			root.push_input(e, true)
		check(not adventure.is_prying_tool_selected(), "1.1 tools remain unavailable")
		# This fold of the paper projects above the clickable table quad.
		var paper := expected.position + Vector2(425, 384) * expected.size / SceneUiContract.VIEW_RECT.size
		await hover(paper)
		check(adventure.item_by_id(&"blueprint_table").hovered, "1.1 upper paper contour")
		await click(paper)
		check(p.current_room == 1 and settings._document_open, "1.1 paper enters document")
		var backdrop := settings._document_surface
		check(backdrop.is_visible_in_tree() and backdrop.sheet == settings._document_sheet, "original paper rests on the selected material")
		check(backdrop.get_global_rect().is_equal_approx(settings._document_root.get_global_rect())
				and backdrop.get_global_rect().encloses(settings._document_inventory.get_global_rect()), "sheet and tray share one backdrop")
		check(backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE, "paper shadow passes drags")
		await drain()
	else:
		var point := Vector2(492, 393)
		await _right_click(point)
		var queue := adventure.resonance_field().queue_entries()
		check(queue.size() == 1 and point.distance_to(queue[0].position) < 0.01, label + " right-click stays under pointer")
		check(not queue.is_empty() and queue[0].instance == equipped[0], label + " expected instrument placed")
		_check_icon(hud, equipped[1 % equipped.size()], label)
		var salvos := []
		adventure.resonance_field().volley_fired.connect(func(_fronts): salvos.append(true))
		await click(Vector2(1186, 378))
		await click(Vector2(591, 700))
		check(salvos.is_empty(), label + " no volley on dock or margin")
		if index == 2:
			await frames(32)
			await click(Vector2(584, 289))
			check(salvos.size() == 1, "1.3 field click still fires")
		if equipped.size() > 1:
			await _right_click(Vector2(670, 331))
			_check_icon(hud, equipped[2 % equipped.size()], label)
		if equipped.size() == 3:
			await _right_click(Vector2(746, 291))
			check(adventure.selected_slot() == 2, label + " directional tap does not advance")
			_check_icon(hud, equipped[2], label)
		adventure.set_equipped_resonators([])
		_check_icon(hud, null, label)
		if index == PrologueFourRooms.ROOM_ADVENTURE_YZ:
			# The three starting chapter devices share a colour but have distinct artwork.
			adventure.set_equipped_resonators(p.permanent_resonators)
			for i in p.permanent_resonators.size():
				adventure.select_resonator_slot(i)
				_check_icon(hud, p.permanent_resonators[i], "violet %d" % i)
	p.queue_free()
	settings._dismiss_interface_for_debug_navigation()
	await frames(4)


func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	settings = root.get_node("Settings") as SettingsMenu
	for index in [0, 2, 3, 5, 6, 8, 9, 10, 11]:
		await _visit(index, progress)
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for frame in 30:
		OS.delay_msec(10)
		await process_frame
	print("prologue_adventure_frame: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
