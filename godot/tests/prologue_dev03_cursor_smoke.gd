extends "res://tests/prologue_dev01_input_smoke.gd"

var trace: Array[Dictionary] = []

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	baseline = "--baseline" in OS.get_cmdline_user_args()
	output = "res://../review/v8/015_prologue/DEV03/" + ("baseline/" if baseline else "screenshots/")
	if not capture: output = "user://qa/prologue_dev03/headless_trace/"
	_run.call_deferred()

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await frames(2)

func record(label: String) -> void:
	var cursor := p.get_node("PhaseCursor") as PhaseCursor
	var visual_center := cursor._visual.position + cursor._visual.size * 0.5
	var row := {"label":label,"pointer": [cursor._pointer_position.x,cursor._pointer_position.y],"visual_hotspot":[visual_center.x,visual_center.y],"size":[cursor._visual.size.x,cursor._visual.size.y],"mode":cursor.get_input_mode(),"tool_selected":cursor.is_prying_tool_active(),"document_open":settings._document_open}
	trace.append(row)
	if not baseline:
		check(visual_center.is_equal_approx(cursor._pointer_position), "visible compass hotspot equals input: " + label)
		check(cursor._visual.size.is_equal_approx(Vector2(54,54)) and cursor._visual.texture == cursor.CURSOR_TEXTURE and is_equal_approx(cursor._visual.modulate.a, 1.0), "v7 document compass: " + label)
		check(not cursor._hotspot.visible, "v7 compass without extra marker: " + label)

func scan(label: String) -> void:
	var rect := settings.document_close_rect()
	var c := rect.get_center()
	var points := [Vector2(rect.position.x-1,c.y),Vector2(rect.position.x,c.y),Vector2(rect.position.x+1,c.y),Vector2(c.x-1,c.y),c,Vector2(c.x+1,c.y),Vector2(rect.end.x-1,c.y),Vector2(rect.end.x,c.y),Vector2(rect.end.x+1,c.y),Vector2(c.x,rect.position.y-1),Vector2(c.x,rect.position.y),Vector2(c.x,rect.position.y+1),c,Vector2(c.x,rect.end.y-1),Vector2(c.x,rect.end.y),Vector2(c.x,rect.end.y+1),Vector2(rect.end.x,c.y),Vector2(rect.end.x-1,c.y),Vector2(rect.position.x+1,c.y),Vector2(rect.position.x,c.y),Vector2(rect.position.x-1,c.y),Vector2(600,400),Vector2(1238,40),Vector2(1238,40)]
	var dir := ProjectSettings.globalize_path(output).path_join(label)
	DirAccess.make_dir_recursive_absolute(dir)
	for index in range(points.size()):
		await hover(points[index])
		record("%s_%02d" % [label,index])
		if capture:
			await create_timer(1.0/12.0,true).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(dir.path_join("%03d.jpg" % index),0.85)
	await shot(label + "_center")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var progress := root.get_node("Progress") as ProgressState
	check(progress.create_slot(1) == OK, "isolated DEV03 profile")
	settings = root.get_node("Settings") as SettingsMenu
	settings.set_language("ru")
	p = load("res://scenes/PrologueFourRooms.tscn").instantiate()
	p.perform_scene_transition = false
	root.add_child(p)
	await frames(6)
	await drain()
	var paper := SceneUiContract.STAGE_RECT.position + Vector2(425, 384) * SceneUiContract.STAGE_RECT.size / SceneUiContract.VIEW_RECT.size
	await click(paper)
	check(p.current_room == 1, "continuous paper route enters first document")
	await hover(Vector2(1238,40))
	await shot("instruction_modal")
	await click(Vector2(1238,40))
	check(settings._document_open and p._scene_dialogue_overlay.is_active(), "instruction absorbs close click")
	await drain()
	var vertices := settings._blueprint_vertex_positions()
	var card: Rect2 = settings._blueprint_card_entries[0]["rect"]
	await drag(card.get_center(),vertices[1])
	check(not settings._blueprint_lesson_complete(), "real drag wrong vertex")
	await scan("ordinary_boundaries")
	var close_rect := settings.document_close_rect()
	for point in [close_rect.get_center(),close_rect.position+Vector2(1,1),Vector2(close_rect.end.x-1,close_rect.position.y+1),close_rect.end-Vector2.ONE,Vector2(close_rect.position.x+1,close_rect.end.y-1)]:
		await click(point)
		check(settings._document_open and p.current_room == 1, "wrong document blocks close at center/corner %s" % point)
	await drag(vertices[1],vertices[0])
	check(settings._blueprint_lesson_complete(), "real drag correct vertex")
	await hover(close_rect.get_center())
	await shot("ready_center")
	var cursor := p.get_node("PhaseCursor") as PhaseCursor
	var visible_center := cursor._visual.position+cursor._visual.size*0.5
	await click(visible_center)
	if baseline and settings._document_open: await click(close_rect.get_center())
	check(p.current_room == 2 and not settings._document_open, "click visible hotspot closes ready document into 1.3")
	await drain()
	await key(KEY_E)
	print("WORLD_CURSOR_AFTER_E ",JSON.stringify({"tool":cursor.is_prying_tool_active(),"mode":cursor.get_input_mode(),"size":cursor._visual.size.x,"world_mode":p.adventure._prying_mode,"texture_compass":cursor._visual.texture == cursor.CURSOR_TEXTURE}))
	check(p.adventure._prying_mode and cursor.is_prying_tool_active(), "natural E selects Prying Tool")
	await hover(Vector2(600,400))
	await shot("world_tool_before")
	await click(Vector2(1080,32))
	check(settings._document_open, "natural HUD scroll opens free document with tool selected")
	await scan("tool_boundaries")
	if not baseline:
		# Joystick action injection is a mode fixture; mouse/drag/E above are
		# parsed input events on the uninterrupted player route.
		Input.action_press("cursor_left")
		await frames(3)
		Input.action_release("cursor_left")
		await frames()
		check(cursor.get_input_mode() == cursor.InputMode.GAMEPAD, "gamepad mode supported while document paused")
		record("gamepad_document")
		await shot("gamepad_document")
		var touch := InputEventScreenTouch.new()
		touch.position = root.get_screen_transform()*Vector2(900,400)
		touch.index = 0
		touch.pressed = true
		Input.parse_input_event(touch)
		await frames()
		check(cursor.get_input_mode() == cursor.InputMode.TOUCH, "parsed touch mode supported")
		record("touch_document")
		await shot("touch_document")
		touch = InputEventScreenTouch.new()
		touch.position = root.get_screen_transform()*Vector2(900,400)
		touch.index = 0
		Input.parse_input_event(touch)
		await create_timer(0.25,true).timeout
	await hover(Vector2(1238,40))
	await click(Vector2(1238,40))
	check(not settings._document_open and p.current_room == 2, "free document closes without stage change")
	await frames()
	check(cursor.is_prying_tool_active() and cursor._visual.texture == cursor.PRYING_TOOL_TEXTURE, "selected world tool restored after document closes")
	await hover(Vector2(600,400))
	await shot("world_tool_after")
	await key(KEY_E)
	check(not cursor.is_prying_tool_active() and cursor._visual.texture == cursor.CURSOR_TEXTURE and cursor._visual.size.x == cursor.MOUSE_SIZE, "E restores ordinary world compass")
	print("FINAL_WORLD_CURSOR ",JSON.stringify({"tool":cursor.is_prying_tool_active(),"mode":cursor.get_input_mode(),"size":cursor._visual.size.x,"world_mode":p.adventure._prying_mode,"texture_compass":cursor._visual.texture == cursor.CURSOR_TEXTURE,"touch_active":cursor._touch_active,"grace":cursor._touch_mouse_grace_left}))
	var file := FileAccess.open(ProjectSettings.globalize_path(output).path_join("pointer_trace.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(trace,"\t"))
	file.close()
	p.queue_free()
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	for i in 30:
		OS.delay_msec(10)
		await process_frame
	print("PROLOGUE DEV03 ","BASELINE" if baseline else "INPUT"," checks=",checks," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
