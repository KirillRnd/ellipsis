extends "res://tests/prologue_dev01_input_smoke.gd"

func _workshop(point: Vector2) -> Vector2:
	return SceneUiContract.fit_art(SceneUiContract.VIEW_RECT, SceneUiContract.STAGE_RECT) * point


func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	baseline = "--baseline" in OS.get_cmdline_user_args()
	output = "user://qa/DEV02/" + ("baseline/" if baseline else "screenshots/") + ("en/" if "--english" in OS.get_cmdline_user_args() else "ru/")
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var progress := root.get_node("Progress") as ProgressState
	check(progress.create_slot(1) == OK, "isolated save slot")
	settings = root.get_node("Settings") as SettingsMenu
	settings.set_language("en" if "--english" in OS.get_cmdline_user_args() else "ru")
	p = load("res://scenes/PrologueFourRooms.tscn").instantiate()
	p.perform_scene_transition = false
	root.add_child(p)
	await frames(6)
	await enter()
	await shot("intro")
	await click(_workshop(Vector2(430,382)))
	check(p.current_room == 0, "intro absorbs paper click")
	await drain()
	await click(_workshop(Vector2(610,400)))
	await enter()
	await shot("astarim_reply")
	await drain()
	await click(_workshop(Vector2(610,400)))
	check(p.adventure.presentation_overlay()._messages.size() == 1, "short NPC repeat")
	await drain()
	await reload_boundary()
	check(not p.adventure.is_playable_dialogue_active(), "completed workshop intro stays completed")
	await click(_workshop(Vector2(860,260)))
	check(p.current_room == 0, "street is not document hotspot")
	var paper := p.adventure.item_by_id(&"blueprint_table")
	if not baseline:
		var mask: Image = paper._paper_glow.texture.get_image()
		var pixel_size := paper.definition.rect.size / Vector2(mask.get_size())
		var outside := 0
		for y in range(mask.get_height()):
			for x in range(mask.get_width()):
				if mask.get_pixel(x,y).a > 0.0 and not paper.hit_test(paper.to_global(Vector2(x+0.5,y+0.5) * pixel_size)): outside += 1
		check(outside == 0, "every glow pixel belongs to clickable paper/table")
	for point in [Vector2(430,382),Vector2(367,388),Vector2(400,385),Vector2(424,394),Vector2(200,455),Vector2(489,402),Vector2(448,409)]:
		await hover(_workshop(point))
		if not baseline: check(paper.hit_test(_workshop(point)) and paper.hovered, "paper/table hover %s" % point)
	await hover(_workshop(Vector2(430,382)))
	await shot("paper_upper_hover")
	if capture and not baseline: await paper_transition()
	else: await click(_workshop(Vector2(430,382)))
	print("PAPER_UPPER_CLICK room=",p.current_room)
	if baseline and p.current_room == 0: await click(_workshop(Vector2(424,394)))
	check(p.current_room == 1 and settings._document_open, "paper opens lesson")
	await shot("first_instruction")
	await click(Vector2(1238,40))
	check(p._scene_dialogue_overlay.is_active() and settings._document_open, "dialogue absorbs close click")
	await reload_boundary()
	check(p._scene_dialogue_overlay.is_active(), "unfinished instruction survives reload")
	await drain()
	await reload_boundary()
	if not baseline: check(not p._scene_dialogue_overlay.is_active(), "completed instruction does not replay on empty layout")
	await drain()
	var vertices := settings._blueprint_vertex_positions()
	var card: Rect2 = settings._blueprint_card_entries[0]["rect"]
	await drag(card.get_center(), vertices[1])
	check(not settings._blueprint_lesson_complete(), "wrong vertex incomplete")
	await click(Vector2(1238,40))
	check(settings._document_open and p.current_room == 1, "wrong vertex blocks close")
	await reload_boundary()
	await drain()
	check(not settings._blueprint_lesson_complete(), "wrong layout reload remains incomplete")
	vertices = settings._blueprint_vertex_positions()
	await drag(vertices[1],vertices[0])
	check(settings._blueprint_lesson_complete(), "correct vertex ready")
	# A previously saved DEV01 ready layout has no instruction-complete flag.
	if not baseline: progress.set_story_flag(&"prologue.first_blueprint_instruction_complete",false)
	await reload_boundary()
	print("READY_RELOAD dialogue=",p._scene_dialogue_overlay.is_active())
	await shot("ready_reload")
	if not baseline: check(not p._scene_dialogue_overlay.is_active(), "ready reload has no obsolete instruction")
	await drain()
	check(settings._blueprint_lesson_complete(), "correct layout survives disk reload")
	await drag(vertices[0],vertices[1])
	check(not settings._blueprint_lesson_complete(), "ready edit becomes incomplete")
	await click(Vector2(1238,40))
	check(settings._document_open, "ready edit cannot skip mandatory vertex")
	await drag(vertices[1],vertices[0])
	check(settings._blueprint_lesson_complete(), "ready edit ready restored")
	await hover(Vector2(1238,40))
	if not baseline:
		var cursor := p.get_node("PhaseCursor") as PhaseCursor
		check((cursor._visual.position+cursor._visual.size*0.5).is_equal_approx(cursor._pointer_position) and cursor._visual.size.x == cursor.DOCUMENT_SIZE, "compact compass keeps true document hotspot")
		cursor.set_prying_tool_active(true)
		await frames()
		check(cursor._visual.texture == cursor.CURSOR_TEXTURE, "tool cursor does not cover modal close")
		cursor.set_prying_tool_active(false)
	await shot("close_hover")
	await click(Vector2(1238,40))
	check(p.current_room == 2 and not settings._document_open, "close enters 1.3")
	await enter()
	await shot("cyan_entry")
	await drain()
	await hover(Vector2(600,650))
	if not baseline:
		var scene_ui := root.get_node("SceneUI") as SceneUiRuntime
		check(scene_ui._scene_id_label.get_theme_constant("outline_size") == 2, "1.3 header uses the shared HUD outline")
		if settings.current_language == "en":
			check("CIRCLE" in scene_ui._scene_id_label.text and "Cyan Resonator" in scene_ui._context_label.text, "1.3 EN header and objective localized")
	await shot("cyan_idle")
	var audio := root.get_node("Audio") as AudioRuntime
	var director := audio._get_music_director()
	for repeat in range(2):
		await create_timer(1.6,true).timeout
		var before := director.playback_snapshot()
		await click(Vector2(1080,32))
		check(settings._document_open and not settings._blueprint_placement_required, "free Blueprint reopened")
		check(audio.current_music_cue_id() == settings.DOCUMENT_MUSIC, "accepted document cue")
		await create_timer(0.6,true).timeout
		await hover(Vector2(1238,40))
		await shot("free_close_hover_%d" % repeat)
		await click(Vector2(1238,40))
		await frames(5)
		var after := director.playback_snapshot()
		print("MUSIC_RESUME ",JSON.stringify({"before":before,"after":after,"repeat":repeat}))
		check(after.get("cue") == before.get("cue"), "original scene cue restored")
		if not baseline: check(absf(float(after.get("cursor_seconds",0))-float(before.get("cursor_seconds",0))) < 0.6, "original playback cursor resumed")
		check(p.current_room == 2 and not paused, "free close keeps scene and resumes pause")
	if not baseline:
		await create_timer(0.8,true).timeout
		paused = true
		var before_pause := director.playback_snapshot()
		print("PAUSED_BEFORE ",JSON.stringify(before_pause))
		await click(Vector2(1080,32))
		check(settings._document_open, "free Blueprint opens during existing pause")
		await click(Vector2(1238,40))
		check(paused, "document preserves existing pause")
		paused = false
		await frames(5)
		var after_pause := director.playback_snapshot()
		print("PAUSED_AFTER ",JSON.stringify(after_pause))
		check(after_pause.get("cue") == before_pause.get("cue") and absf(float(after_pause.get("cursor_seconds",0))-float(before_pause.get("cursor_seconds",0))) < 0.6, "paused document restores playback cursor")
	await reload_boundary()
	await drain()
	check(p.current_room == 2 and p.cyan_acquired, "1.3 reload preserves stage")
	await click(Vector2(1188,160))
	check(not settings._document_open, "triangle is not document button")
	# Independent direct route without the optional NPC conversation.
	p.queue_free()
	await frames(4)
	check(progress.create_slot(2) == OK, "direct route isolated slot")
	p = load("res://scenes/PrologueFourRooms.tscn").instantiate()
	p.perform_scene_transition = false
	root.add_child(p)
	await frames(6)
	await drain()
	await click(_workshop(Vector2(200,455)))
	check(p.current_room == 1 and not progress.story_flag(&"prologue.workshop_astarim_spoken"), "bare table direct route without NPC")
	await drain()
	vertices = settings._blueprint_vertex_positions()
	card = settings._blueprint_card_entries[0]["rect"]
	await drag(card.get_center(),vertices[0])
	await click(Vector2(1238,40))
	check(p.current_room == 2, "direct route enters 1.3")
	if not baseline:
		# Supplemental hotspot probes use explicit fixture resets, separate from
		# the two continuous player routes above. Every probe still uses real input.
		await drain()
		for point in [Vector2(430,382),Vector2(367,388),Vector2(400,385),Vector2(424,394),Vector2(200,455),Vector2(489,402),Vector2(448,409)]:
			p._show_room(0)
			await frames()
			await click(_workshop(point))
			check(p.current_room == 1 and settings._document_open, "real click paper/table %s" % point)
			await drain()
			settings._dismiss_interface_for_debug_navigation()
			await frames()
	await finish()

func paper_transition() -> void:
	var dir := ProjectSettings.globalize_path(output).path_join("transition")
	DirAccess.make_dir_recursive_absolute(dir)
	for index in range(24):
		if index in [6,7]:
			var event := InputEventMouseButton.new()
			event.position = root.get_screen_transform() * _workshop(Vector2(430,382))
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = index == 6
			Input.parse_input_event(event)
		await create_timer(1.0/12.0,true).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(dir.path_join("%03d.jpg" % index),0.85)

func finish() -> void:
	print("PROLOGUE DEV02: ", "BASELINE" if baseline else "INPUT", " checks=",checks," failures=", failures.size())
	await super.finish()
