extends SceneTree

const PROLOGUE_SCENE := preload("res://scenes/PrologueFourRooms.tscn")
const OUTPUT_DIR := "user://prologue_four_rooms_capture"

var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var prologue := PROLOGUE_SCENE.instantiate() as PrologueFourRooms
	prologue.perform_scene_transition = false
	root.add_child(prologue)
	await process_frame
	await process_frame
	prologue.adventure.presentation_overlay().advance()
	await _capture("01_astarim_adventure.png")
	await _close_dialogue(prologue.adventure)

	prologue._show_room(PrologueFourRooms.ROOM_BLUEPRINT)
	await process_frame
	prologue.adventure.apply_item_interaction(&"yellow_training_set")
	await process_frame
	await _capture("02_blueprint_yellow_trio.png")

	prologue._show_room(PrologueFourRooms.ROOM_ARENA_YELLOW)
	await process_frame
	prologue._place_selected_yellow(Vector2(380.0, 250.0), 0.05)
	prologue._place_selected_yellow(Vector2(560.0, 360.0), 0.0)
	prologue._place_selected_yellow(Vector2(740.0, 470.0), -0.05)
	prologue.resonance_field.fire_volley(false)
	for _step in range(45):
		prologue.resonance_field._process(1.0 / 60.0)
	await _capture("03_yellow_arena_fifo.png")

	prologue._show_room(PrologueFourRooms.ROOM_ADVENTURE_YELLOW)
	await process_frame
	await process_frame
	await _close_dialogue(prologue.adventure)
	var field := prologue.adventure.resonance_field()
	field.place(prologue.training_resonators[0], Vector2(500.0, 315.0), 0.0)
	field.place(prologue.training_resonators[1], Vector2(520.0, 420.0), -0.2)
	field.place(prologue.training_resonators[2], Vector2(500.0, 210.0), 0.2)
	for _step in range(240):
		field._process(1.0 / 60.0)
		if prologue.adventure.item_by_id(&"prologue_exit").state == &"open":
			break
	await _capture("04_yellow_adventure_autonomous.png")
	var phase_cursor := prologue.get_node("PhaseCursor") as PhaseCursor
	var cursor_motion := InputEventMouseMotion.new()
	cursor_motion.position = Vector2(948.0, 410.0)
	phase_cursor._input(cursor_motion)
	prologue.adventure.select_prying_tool()
	await _capture("05_prying_tool_cursor.png")
	prologue.adventure.deselect_prying_tool()

	prologue.queue_free()
	await process_frame
	if _failed:
		quit(1)
		return
	print("prologue_four_rooms_visual_capture: PASS -> %s" % ProjectSettings.globalize_path(OUTPUT_DIR))
	quit(0)


func _close_dialogue(adventure: Adventure) -> void:
	for _step in range(10):
		if not adventure.is_playable_dialogue_active():
			return
		adventure.presentation_overlay().advance()
		await process_frame


func _capture(file_name: String) -> void:
	await process_frame
	await process_frame
	var image := root.get_viewport().get_texture().get_image()
	if image == null:
		_failed = true
		push_error("Could not capture %s: active renderer did not expose a viewport image" % file_name)
		return
	var error := image.save_png(OUTPUT_DIR.path_join(file_name))
	if error != OK:
		_failed = true
		push_error("Could not save %s: %s" % [file_name, error_string(error)])
