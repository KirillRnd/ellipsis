extends "res://tests/prologue_dev01_input_smoke.gd"

var trace: Array[Dictionary] = []
var started := 0
var route := ""
var result_save: Dictionary = {}
var route_slot := 1

func _workshop(point: Vector2) -> Vector2:
	return SceneUiContract.fit_art(SceneUiContract.VIEW_RECT, SceneUiContract.STAGE_RECT) * point


func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	baseline = "--baseline" in OS.get_cmdline_user_args()
	output = "user://qa/DEV04/" + ("baseline/" if baseline else "screenshots/") + ("en/" if "--english" in OS.get_cmdline_user_args() else "ru/")
	if not capture: output = "user://qa/DEV04/logs/headless/"
	_run.call_deferred()

func button(point: Vector2, which: MouseButton) -> void:
	await hover(point)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = root.get_screen_transform()*point
		event.button_index = which
		event.pressed = down
		Input.parse_input_event(event)
		await frames(2)

func event_seen(event: StringName, item: StringName, _payload: Dictionary) -> void:
	trace.append({"type":"item_event","route":route,"seconds":float(Time.get_ticks_msec()-started)/1000.0,"event":String(event),"item":String(item),"room":p.current_room})
	if event in [&"cyan_solved",&"pry_bypass"]:
		result_save = (root.get_node("Progress") as ProgressState).serialize().duplicate(true)

func contact_seen(item: AdventureItem, wave: Dictionary) -> void:
	if item.definition.item_id != &"cyan_target": return
	trace.append({"type":"contact","route":route,"seconds":float(Time.get_ticks_msec()-started)/1000.0,"color":wave.get("color_index",-1),"wave_age":wave.get("age",0),"target_center":[item.center_position().x,item.center_position().y]})

func state_sample(index: int) -> void:
	var item := p.adventure.item_by_id(&"cyan_target")
	trace.append({"type":"frame","route":route,"frame":index,"seconds":float(Time.get_ticks_msec()-started)/1000.0,"room":p.current_room,"target_state":String(item.state) if is_instance_valid(item) else "absent","dialogue":p.adventure.is_playable_dialogue_active(),"arena_dialogue":p._scene_dialogue_overlay.is_active(),"waves":p.adventure.resonance_field().runtime_snapshot().get("waves",[]).size()})

func drain_all() -> void:
	await drain()
	var guard := 0
	while p._tutorial_overlay.is_active() and guard < 30:
		await enter()
		guard += 1

func reach_cyan(slot: int) -> void:
	route_slot = slot
	result_save.clear()
	var progress := root.get_node("Progress") as ProgressState
	check(progress.create_slot(slot) == OK,"fresh isolated route slot")
	p = load("res://scenes/PrologueFourRooms.tscn").instantiate()
	p.perform_scene_transition = false
	root.add_child(p)
	await frames(6)
	await drain()
	await click(_workshop(Vector2(430,382)))
	await drain()
	var card: Rect2 = settings._blueprint_card_entries[0]["rect"]
	await drag(card.get_center(),settings._blueprint_vertex_positions()[0])
	await click(Vector2(1238,40))
	await drain()
	check(p.current_room == 2,"reached 1.3 through prior accepted gameplay")
	p.adventure.item_event.connect(event_seen)
	p.adventure.resonance_field().wave_contact.connect(contact_seen)

func reload_boundary() -> void:
	var progress := root.get_node("Progress") as ProgressState
	check(progress.commit_scene() == OK,"boundary saved to disk")
	p.queue_free()
	settings._dismiss_interface_for_debug_navigation()
	await frames(4)
	check(progress.deactivate_slot(false) == OK and progress.activate_slot(route_slot) == OK,"boundary loaded from isolated disk slot")
	p = load("res://scenes/PrologueFourRooms.tscn").instantiate()
	p.perform_scene_transition = false
	root.add_child(p)
	await frames(6)
	p.adventure.item_event.connect(event_seen)
	p.adventure.resonance_field().wave_contact.connect(contact_seen)

func restore_checkpoint(data: Dictionary) -> void:
	var progress := root.get_node("Progress") as ProgressState
	p.queue_free()
	await frames(4)
	progress.restore(data,true)
	check(progress.deactivate_slot(false) == OK and progress.activate_slot(route_slot) == OK,"own accepted checkpoint reloaded from disk")
	p = load("res://scenes/PrologueFourRooms.tscn").instantiate()
	p.perform_scene_transition = false
	root.add_child(p)
	await frames(6)

func finish_reaction_with_capture(dir: String) -> void:
	var index := 72
	var guard := 0
	while p.current_room == 2 and p.adventure.is_playable_dialogue_active() and guard < 20:
		await enter()
		guard += 1
		for frame in range(8):
			await create_timer(1.0/24.0,true).timeout
			state_sample(index)
			if capture:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(dir.path_join("%03d.jpg"%index),0.85)
			index += 1
	check(p.current_room == 3 and p._scene_dialogue_overlay.is_active(),"reaction advances to authored arena introduction")
	await enter()
	await shot(route+"_arena_intro")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	settings = root.get_node("Settings") as SettingsMenu
	settings.set_language("en" if "--english" in OS.get_cmdline_user_args() else "ru")
	for method in ["wave","pry"]:
		route = method
		await reach_cyan(1 if method == "wave" else 2)
		if not baseline:
			await reload_boundary()
			await drain()
			check(p.current_room == 2 and p._cyan_lesson_outcome.is_empty() and p.adventure.item_by_id(&"cyan_target").state == &"default","pre-attempt reload retains unsolved lesson")
			check(p.adventure.item_by_id(&"cyan_target").apply_wave({"color_index":3}).is_empty(),"negative color fixture does not accept Green as Cyan")
		await hover(Vector2(600,590))
		await shot(method+"_idle")
		var item := p.adventure.item_by_id(&"cyan_target")
		var target_center := item.center_position()
		if method == "wave":
			if not baseline:
				await button(Vector2(220,580),MOUSE_BUTTON_RIGHT)
				await click(Vector2(700,580))
				await create_timer(2.9,true).timeout
				check(p.current_room == 2 and p._cyan_lesson_outcome.is_empty() and item.state == &"default","real distant volley misses target and does not complete lesson")
			await button(target_center+Vector2(-210,20),MOUSE_BUTTON_RIGHT)
			check(p.adventure.resonance_field().queue_entries().size() == 1,"real RMB places Cyan without firing")
			await shot("wave_placed")
		else:
			for down in [true,false]:
				var event := InputEventKey.new()
				event.keycode = KEY_E
				event.pressed = down
				Input.parse_input_event(event)
				await frames(2)
			check(p.adventure.is_prying_tool_selected(),"real E selects tool")
		started = Time.get_ticks_msec()
		trace.append({"type":"attempt","route":route,"seconds":0.0})
		await click(Vector2(700,580) if method == "wave" else target_center)
		var dir := ProjectSettings.globalize_path(output).path_join(method+"_sequence")
		DirAccess.make_dir_recursive_absolute(dir)
		for index in range(72):
			await create_timer(1.0/24.0,true).timeout
			state_sample(index)
			if capture:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(dir.path_join("%03d.jpg"%index),0.85)
		await shot(method+"_reaction")
		var reaction_save: Dictionary = {}
		if not baseline:
			check(p.current_room == 2 and p.adventure.is_playable_dialogue_active(),"result remains before scoped reaction and transition")
			check(not result_save.is_empty(),"accepted actual outcome saved before reaction")
			var expected := &"cyan_solved" if method == "wave" else &"pry_bypass"
			check(p._cyan_lesson_outcome == expected,"reaction follows actual method")
			check(item.apply_wave({"color_index":2}).is_empty() and item.apply_prying_tool().is_empty(),"resolved target cannot emit another success")
			reaction_save = (root.get_node("Progress") as ProgressState).serialize().duplicate(true)
			await finish_reaction_with_capture(dir)
		await drain_all()
		if not baseline or method == "wave":
			check(p.current_room == 3 and p.player.controls_enabled,"1.4 entry completes and existing controls available")
			await shot(method+"_arena_entry")
		if not baseline:
			await button(Vector2(640,560),MOUSE_BUTTON_RIGHT)
			check(p.resonance_field.placed_count() == 1,"real RMB placement is available after 1.4 introduction")
			await reload_boundary()
			await drain_all()
			check(p.current_room == 3 and p.player.controls_enabled,"arena-entry reload preserves completion and controls")
			await click(Vector2(1080,32))
			check(settings._document_open and not settings._blueprint_placement_required,"free document after completed outcome")
			await click(Vector2(1238,40))
			check(p.current_room == 3,"free document does not replay outcome or advance again")
			# Recovery fixture uses the snapshot produced by the actual accepted hit.
			await restore_checkpoint(reaction_save)
			check(p.current_room == 2 and p.adventure.is_playable_dialogue_active() and p._cyan_lesson_outcome == (&"cyan_solved" if method == "wave" else &"pry_bypass"),"post-success reload resumes corresponding reaction without initial task")
			await shot(method+"_reaction_reload")
			await drain_all()
			await restore_checkpoint(result_save)
			check(p.current_room == 2 and p._cyan_lesson_phase == &"result" and not p.adventure.is_playable_dialogue_active(),"result-phase recovery exposes saved target result before conversation")
			await shot(method+"_result_recovery")
			await create_timer(1.1,true).timeout
			await drain_all()
			check(p.current_room == 3 and p._pry_bypass_count == (1 if method == "pry" else 0),"result recovery advances once without duplicate pry reward")
		print("ROUTE ",method," room=",p.current_room," baseline=",baseline)
		p.queue_free()
		await frames(6)
	var file := FileAccess.open(ProjectSettings.globalize_path(output).path_join("events.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(trace,"\t"))
	file.close()
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	await frames(12)
	print("PROLOGUE DEV04 ","BASELINE" if baseline else "INPUT"," checks=",checks," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
