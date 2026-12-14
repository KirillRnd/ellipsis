extends SceneTree

var p: PrologueFourRooms
var settings: SettingsMenu
var failures: Array[String] = []
var capture := false
var baseline := false
var checks := 0
var output := "res://../review/v8/015_prologue/DEV01/screenshots/"

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	baseline = "--baseline" in OS.get_cmdline_user_args()
	_run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func frames(count: int = 3) -> void:
	for index in range(count): await process_frame

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = root.get_screen_transform() * point
	Input.parse_input_event(motion)
	await frames(2)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = root.get_screen_transform() * point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await frames(2)

func enter() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.pressed = down
		Input.parse_input_event(event)
		await frames(2)

func hover(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = root.get_screen_transform() * point
	Input.parse_input_event(motion)
	await frames(3)

func reload_boundary() -> void:
	var progress := root.get_node("Progress") as ProgressState
	check(progress.commit_scene() == OK, "isolated boundary saved to disk")
	p.queue_free()
	settings._dismiss_interface_for_debug_navigation()
	await frames(4)
	check(progress.deactivate_slot(false) == OK and progress.activate_slot(1) == OK, "isolated boundary loaded from disk")
	p = load("res://scenes/PrologueFourRooms.tscn").instantiate()
	p.perform_scene_transition = false
	root.add_child(p)
	await frames(6)

func drag(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_screen_transform() * from
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	Input.parse_input_event(event)
	await frames(2)
	var motion := InputEventMouseMotion.new()
	motion.position = root.get_screen_transform() * to
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(motion)
	await frames(3)
	event = InputEventMouseButton.new()
	event.position = root.get_screen_transform() * to
	event.button_index = MOUSE_BUTTON_LEFT
	Input.parse_input_event(event)
	await frames(3)

func drain() -> void:
	var guard := 0
	while (p.adventure.is_playable_dialogue_active() or p._scene_dialogue_overlay.is_active()) and guard < 90:
		await enter()
		guard += 1

func shot(name: String) -> void:
	if not capture: return
	await frames(3)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.get_size() == Vector2i(1280,720), "capture 1280x720")
	image.save_jpg(ProjectSettings.globalize_path(output).path_join(name + ".jpg"),0.85)

func table_transition() -> void:
	if not capture:
		await click(Vector2(390,410))
		return
	var dir := ProjectSettings.globalize_path(output).path_join("transition")
	DirAccess.make_dir_recursive_absolute(dir)
	for index in range(24):
		if index in [6,7]:
			var event := InputEventMouseButton.new()
			event.position = root.get_screen_transform() * Vector2(390,410)
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = index == 6
			Input.parse_input_event(event)
		await create_timer(1.0/12.0, true).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(dir.path_join("%03d.jpg" % index),0.85)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var progress := root.get_node("Progress") as ProgressState
	check(progress.create_slot(1) == OK, "new isolated save slot")
	settings = root.get_node("Settings") as SettingsMenu
	if "--english" in OS.get_cmdline_user_args():
		settings.set_language("en")
		output = "res://../review/v8/015_prologue/DEV01/screenshots/en/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	p = load("res://scenes/PrologueFourRooms.tscn").instantiate()
	p.perform_scene_transition = false
	root.add_child(p)
	await frames(6)
	await enter()
	await shot("before_01_intro" if baseline else "after_01_intro")
	if not baseline:
		await click(Vector2(390,410))
		check(p.current_room == 0 and not settings._document_open, "intro click does not reach tabletop behind it")
	await drain()
	await shot("before_02_workshop" if baseline else "after_02_workshop")
	if not baseline:
		await click(Vector2(610,400))
		check(p.adventure.is_playable_dialogue_active(), "Astarim click starts distinct response")
		await enter()
		await shot("after_03_astarim_reply")
		await drain()
		await click(Vector2(610,400))
		check(p.adventure.presentation_overlay()._messages.size() == 1, "repeat Astarim gives short separate response")
		await enter()
		await shot("after_03b_astarim_repeat")
		await drain()
		check(not p.cyan_acquired and progress.snapshot(&"blueprint.resonators").get("equipped",[]).is_empty(), "NPC repeat does not give instrument or reset lesson")
		await reload_boundary()
		check(p.current_room == 0 and not p.adventure.is_playable_dialogue_active(), "loaded workshop does not repeat completed introduction")
		await click(Vector2(860,260))
		check(p.current_room == 0, "street does not open Blueprint")
		await hover(Vector2(390,410))
		await shot("after_02b_table_hover")
	if baseline: await click(Vector2(390,410))
	else: await table_transition()
	await shot("before_03_table_click" if baseline else "after_03_table_click")
	if not baseline:
		check(p.current_room == 1, "table click enters first Blueprint")
		var queued_before := p.adventure.resonance_field().queue_entries().size()
		await click(Vector2(1238,40))
		check(p.current_room == 1 and settings._document_open, "lesson dialogue consumes click on close underneath")
		await drain()
		await shot("after_04_blueprint_instruction")
		var vertices := settings._blueprint_vertex_positions()
		var inventory: Rect2 = settings._blueprint_card_entries[0]["rect"]
		await drag(inventory.get_center(), vertices[1])
		check(not settings._blueprint_lesson_complete(), "wrong vertex does not complete mandatory lesson")
		await shot("after_05_wrong_vertex")
		await click(Vector2(1238,40))
		check(settings._document_open and p.current_room == 1, "close blocked before required vertex")
		check(p.adventure.resonance_field().queue_entries().size() == queued_before, "document clicks do not place waves in game")
		await reload_boundary()
		await drain()
		check(p.current_room == 1 and not settings._blueprint_lesson_complete(), "wrong layout survives reload and remains incomplete")
		vertices = settings._blueprint_vertex_positions()
		await drag(vertices[1], vertices[0])
		check(settings._blueprint_lesson_complete(), "correct vertex completes lesson before close")
		await shot("after_06_correct_vertex")
		await reload_boundary()
		await drain()
		check(settings._document_open and settings._blueprint_lesson_complete(), "correct layout survives reload with ready feedback")
		await click(Vector2(1238,40))
		check(p.current_room == 2 and not settings._document_open, "close enters 1.3 only after correct layout")
		await enter()
		await shot("after_07_cyan_entry")
		await drain()
		await click(Vector2(1080,32))
		check(settings._document_open and not settings._blueprint_placement_required, "HUD scroll reopens free Blueprint after lesson")
		await shot("after_08_reopen_free_blueprint")
		await click(Vector2(1238,40))
		check(p.current_room == 2, "closing reopened free Blueprint keeps 1.3")
		await reload_boundary()
		await drain()
		check(p.current_room == 2 and p.cyan_acquired, "1.3 boundary restores without repeating first lesson")
		await click(Vector2(1188,160))
		check(not settings._document_open, "combat triangle does not open Blueprint")
		# Independent direct route: no optional NPC exchange is required.
		p.queue_free()
		await frames(4)
		check(progress.create_slot(2) == OK, "second isolated direct-route slot")
		p = load("res://scenes/PrologueFourRooms.tscn").instantiate()
		p.perform_scene_transition = false
		root.add_child(p)
		await frames(6)
		await drain()
		await click(Vector2(390,410))
		check(p.current_room == 1 and not progress.story_flag(&"prologue.workshop_astarim_spoken"), "table opens directly without NPC inspection")
		await drain()
		vertices = settings._blueprint_vertex_positions()
		inventory = settings._blueprint_card_entries[0]["rect"]
		await drag(inventory.get_center(), vertices[0])
		await click(Vector2(1238,40))
		check(p.current_room == 2, "direct route also completes required lesson")
	await finish()

func finish() -> void:
	if settings._document_open:
		settings.require_blueprint_placement(false)
		settings.close_document()
	p.queue_free()
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	await frames(12)
	print("PROLOGUE DEV01: ", "BASELINE" if baseline else "INPUT", " checks=",checks," failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
