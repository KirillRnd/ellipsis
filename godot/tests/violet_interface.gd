extends "res://tests/violet_presets.gd"
## Real viewport events at the chapter HUD. Rebinding here is in-memory only.

func _press(at: Vector2, down: bool) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = at
	mouse.global_position = at
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = down
	root.push_input(mouse, true)
	for i in 3: await process_frame


func _hotkey(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.pressed = down
	e.keycode = k
	e.physical_keycode = k
	root.push_input(e, true)
	for i in 3: await process_frame


func _bind(action: StringName, k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, e)


func _check_skills(crossbar: AbilitySlot, volley: AbilitySlot, place: AbilitySlot) -> void:
	for slot in [crossbar, volley, place]:
		_check(slot.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "filtered skill icon " + slot.name)
	_check(crossbar.is_visible_in_tree() and crossbar._prompt == AbilityHud.E_TEXTURE, "crossbar keeps E")
	_check(volley.is_visible_in_tree() and volley._prompt == AbilityHud.LMB_TEXTURE, "volley keeps LMB")
	_check(place.is_visible_in_tree() and place._prompt == AbilityHud.RMB_TEXTURE, "resonator keeps RMB")
	_bind(&"crossbar", KEY_K)
	root.get_node("Settings").bindings_changed.emit()
	_check(crossbar._prompt != AbilityHud.E_TEXTURE and (crossbar._prompt != null or crossbar._prompt_text == "K"), "crossbar follows rebinding")
	_bind(&"crossbar", KEY_E)
	root.get_node("Settings").bindings_changed.emit()


func _check_volley(slot: AbilitySlot, arena: bool) -> void:
	var trial = current_scene.trial
	var field = trial.field if arena else current_scene.adventure.resonance_field()
	var driver = preload("res://tests/chapter_trial_input.gd").Driver.new(trial) if arena else null
	var sites := [Vector2(350,370), Vector2(512,366), Vector2(680,374), Vector2(810,375)]
	_check(slot._lit_segments == 0, "empty field starts with dark glass")
	for i in sites.size():
		if arena:
			driver.click(sites[i], MOUSE_BUTTON_RIGHT)
		else:
			await _click(sites[i], MOUSE_BUTTON_RIGHT)
		await create_timer(ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN + 0.1).timeout
		_check(field.placed_count() == mini(i+1, 3) and slot._lit_segments == field.placed_count(),
			"volley lens follows placement and replacement %d" % (i + 1))
	if arena:
		driver.click(Vector2(480,436), MOUSE_BUTTON_LEFT)
		for i in 4: await process_frame
		_check(slot._readiness < 1 and slot._lit_segments == 3, "cooldown keeps all three panes lit")
		driver.release()


func _run() -> void:
	var p := root.get_node("Progress") as ProgressState
	var settings := root.get_node("Settings") as SettingsMenu
	var preview := root.get_node("ScenePreview")
	var nav = settings._navigation_hud
	p.persistence_enabled = false
	InputMap.load_from_project_settings()
	_check(preview.launch({"id":"r26:port", "mode":"action"}), "open street")
	await scene_changed
	for i in 10: await process_frame
	var h = current_scene
	var skills: AbilityHud = h.adventure.get_node("PlayableHud/AbilityHud")
	_check_skills(skills._crossbar_slot, skills._volley_slot, skills._place_slot)
	var lens: Vector2 = nav.magnifier.get_global_rect().get_center()
	var queue := (SceneUiContract.ACTION_QUEUE_RECT.position + SceneUiContract.ACTION_DOCK_RECT.position
		+ SceneUiContract.ACTION_QUEUE_RECT.size * .5)
	_check(nav.blueprint_button.get_global_rect().has_point(queue), "FIFO opens the drawing")
	_check(not nav.blueprint_button.get_node("ScrollArtwork").visible, "no second scroll")
	_check(nav.magnifier.visible and nav.journal_button.visible and nav.menu_button.visible, "panel complete")
	_check(nav.map_button.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "filtered map icon")
	for button in [nav.magnifier, nav.bag_button, nav.journal_button, nav.map_button, nav.menu_button]:
		_check(button.position.x >= 760 and button.position.y < 80, "upper band " + button.name)
	await _hover(queue)
	_check(h.scene_ui._context_label.text.is_empty() and not nav.blueprint_glow.visible
		and h.adventure.field_cursor()._opened, "FIFO hover")
	await _press(queue, true)
	await _press(queue, false)
	_check(h.overlay == "plan" and settings.owns_documents(h.model), "same document")
	await _key(KEY_B)
	_check(h.overlay.is_empty(), "toggle drawing with B")
	for pair in [[KEY_I,"bag"],[KEY_M,"map"],[KEY_J,"book"]]:
		await _key(pair[0])
		_check(h.overlay == pair[1], "open " + pair[1])
		await _key(pair[0])
		_check(h.overlay.is_empty(), "close " + pair[1])
	await _hover(lens)
	await _press(lens, true)
	var points: Dictionary = h.canvas.hint_points.duplicate()
	_check(h.canvas.hint and points.has("o025") and points.has("o026"), "cart and owner marked separately")
	await _hover(Vector2(684,460))
	await _press(Vector2(684,460), false)
	_check(not h.canvas.hint and h.canvas.hint_points.is_empty(), "release outside magnifier")
	await _hotkey(KEY_TAB, true)
	_check(h.canvas.hint and h.canvas.hint_points == points, "Tab equals magnifier")
	await _hover(lens)
	await _press(lens, true)
	await _hotkey(KEY_TAB, false)
	_check(h.canvas.hint, "holding magnifier keeps inspection alive")
	await _press(lens, false)
	_check(not h.canvas.hint, "no sticky inspection")
	_bind(&"show_hotspots", KEY_H)
	_bind(&"open_blueprint", KEY_U)
	settings.bindings_changed.emit()
	_check(nav.blueprint_caption.text=="ЧЕРТЁЖ" and nav.magnifier.get_node("MagnifierCaption").text=="ОСМОТР", "labels name the objects after rebinding")
	_check(nav.map_caption.text=="КАРТА" and nav.journal_button.get_node("JournalCaption").text=="ЖУРНАЛ"
		and nav.bag_button.get_node("BagCaption").text=="СУМКА", "document names")
	await _hotkey(KEY_TAB, true)
	_check(not h.canvas.hint, "old Tab released")
	await _hotkey(KEY_TAB, false)
	await _hotkey(KEY_H, true)
	_check(h.canvas.hint, "new inspection key")
	await _hotkey(KEY_H, false)
	await _key(KEY_B)
	_check(h.overlay.is_empty(), "old B released")
	await _key(KEY_U)
	_check(h.overlay=="plan", "new drawing key")
	await _key(KEY_U)
	_check(h.overlay.is_empty(), "new key closes the drawing too")
	await _hover(Vector2(44,100))
	h.tell("Ответ")
	var line: Label = h.scene_ui._context_label
	_check(h.inspecting() and h.aside._speaker.text=="Бесцветный" and h.aside._dialogue.text=="Ответ", "the hero comments once")
	_check(not h.aside._shade.visible and h.aside._left.size.x < 300 and not h.aside._counter.visible,"compact portrait, no dimmer")
	await _hover(h.art_space.to_global(Vector2(597,495)))
	_check(h.inspecting() and h.note=="Ответ" and line.text.is_empty(), "hover cannot replace an observation")
	h._tick_note(5.0)
	_check(not h.inspecting() and h.note.is_empty(), "expired observation cleared")
	await _click(Vector2(201,415))
	var first: String = h.note
	_check(not first.is_empty() and h.aside.is_typing(), "window observation starts typing")
	await _click(Vector2(201,415))
	_check(h.inspecting() and h.note==first and not h.aside.is_typing()
			and h.aside._dialogue.visible_characters == -1, "second click on window completes the same line")
	await _click(Vector2(597,495))
	_check(not h.inspecting(),"the closing click cannot inspect the cart behind the observation")
	await _click(Vector2(597,495))
	var cart: String = h.note
	_check(cart!=first and h.aside.is_typing(), "cart observation starts normally")
	await _click(Vector2(201,415))
	_check(h.note==cart and not h.aside.is_typing(), "a different object cannot replace the typing line")
	await _click(Vector2(201,415))
	_check(not h.inspecting(),"the whole click belongs to the line")
	await _click(Vector2(201,415))
	var panel: Vector2 = h.aside._panel.get_global_rect().get_center()
	await _press(panel,true)
	await _press(panel,false)
	_check(h.inspecting() and h.note==first and not h.aside.is_typing()
			and h.aside._dialogue.visible_characters == -1, "panel click completes an observation")
	await _press(panel,true)
	await _press(panel,false)
	_check(not h.inspecting(), "next click dismisses the revealed observation")
	await _hover(h.art_space.to_global(Vector2(610,495)))
	_check(line.text.is_empty() and not h.scene_ui._context_panel.visible, "no caption below the field")
	h.ui.announce_path("Другой")
	for i in 12: await process_frame
	var notice = h.ui.get_node("PathPoint")
	_check(notice.visible and notice.modulate.a==1 and notice.text=="Другой путь  +1", "point awarded")
	_check(is_equal_approx(notice.get_global_rect().get_center().x,SceneUiContract.STAGE_RECT.get_center().x)
		and notice.position.y>500, "inside lower part of scenery")
	await _check_volley(skills._volley_slot, false)
	_check(preview.launch({"id":"r26:z01","mode":"action"}), "open closeup")
	await scene_changed
	for i in 8: await process_frame
	_check(current_scene.ui.has_node("LeaveDetail") and not current_scene.ui.has_node("LeaveDetail/BackKey")
		and nav.menu_button.visible and not nav.menu_button.has_node("MenuKey"), "no shortcuts on either button")
	current_scene.tell("По гнезду с каждого конца. Как раз на две пластины.")
	var back := SceneUiContract.DETAIL_BACK.get_center()
	for i in 2:
		await _press(back,true)
		await _press(back,false)
		_check(current_scene.active_id=="z01" and current_scene.inspecting()==(i==0)
				and not current_scene.aside.is_typing(),"read the comment before leaving the close-up")
	await _key(KEY_ESCAPE)
	_check(current_scene.active_id=="vh" and nav.menu_button.visible, "Esc returns to the workshop")
	_check(preview.launch({"id":"r26:d01/A1","mode":"action"}), "open arena")
	await scene_changed
	for i in 8: await process_frame
	var slots = current_scene.trial.hud.slots
	_check_skills(slots[0], slots[1], slots[2])
	await _check_volley(slots[1], true)
	unload_current_scene()
	for i in 5: await process_frame
	_check(nav.blueprint_button.get_rect()==SceneUiContract.BLUEPRINT_BUTTON_RECT and not nav.magnifier.visible, "restore prologue")
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	for i in 20:
		OS.delay_msec(10)
		await process_frame
	print("violet_interface: %d checks, %d failed" % [checks,failures])
	quit(1 if failures else 0)
