extends SceneTree

const PROLOGUE_SCENE := preload("res://scenes/PrologueFourRooms.tscn")
const OUTPUT_DIR := "user://prologue_capture"

var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var progress := root.get_node("Progress") as ProgressState
	var saved_progress := progress.serialize()
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	var prologue := PROLOGUE_SCENE.instantiate() as PrologueFourRooms
	prologue.perform_scene_transition = false
	root.add_child(prologue)
	await process_frame
	await process_frame
	await _close_dialogue(prologue.adventure)
	await _capture("01_astarim_workshop.png")

	prologue._show_room(1)
	await process_frame
	prologue.adventure.apply_item_interaction(&"yellow_training_set")
	await _capture("02_blueprint_acquired.png")
	var settings := root.get_node("Settings") as SettingsMenu
	settings.open_blueprint()
	await _capture("02b_blueprint_interface.png")
	settings.close_document()
	await _close_dialogue(prologue.adventure)

	prologue._show_room(2)
	await process_frame
	await _capture("03_arena1_tutorial.png")
	if prologue._tutorial_overlay.is_active():
		prologue._tutorial_overlay.close_card()
	prologue._place_selected(Vector2(360, 235), 0.1)
	prologue._place_selected(Vector2(550, 360), 0.0)
	prologue._place_selected(Vector2(735, 475), -0.1)
	prologue.resonance_field.fire_volley(false)
	await _capture("03b_arena1_fifo.png")

	prologue._show_room(3)
	await process_frame
	await _close_dialogue(prologue.adventure)
	prologue.adventure.select_prying_tool()
	await _capture("04_yellow_adventure_prying.png")
	prologue.adventure.deselect_prying_tool()

	prologue.green_acquired = true
	prologue._show_room(6)
	await process_frame
	await _close_dialogue(prologue.adventure)
	await _capture("07_yellow_green_discovery.png")

	prologue.cyan_acquired = true
	prologue._show_room(9)
	await process_frame
	if prologue._tutorial_overlay.is_active():
		prologue._tutorial_overlay.close_card()
	prologue._place_selected(Vector2(380, 250), 0.0)
	prologue._place_selected(Vector2(560, 360), 0.0)
	prologue._place_selected(Vector2(740, 470), 0.0)
	await _capture("10_full_trio_arena.png")

	prologue._show_room(10)
	await process_frame
	await _close_dialogue(prologue.adventure)
	await _capture("11_full_trio_adventure.png")

	prologue._show_room(12)
	await process_frame
	await _close_dialogue(prologue.adventure)
	await _capture("13_prefinal_ship.png")

	prologue._show_room(13)
	await process_frame
	await _capture("14_astarim_boss.png")

	prologue._show_room(14)
	await process_frame
	await _close_dialogue(prologue.adventure)
	await _capture("15_astarim_legacy.png")
	prologue.adventure.apply_item_interaction(&"astarim_legacy")
	for slot_index in range(3):
		prologue.adventure.select_resonator_slot(slot_index)
		prologue.adventure.place_selected_resonator(Vector2(430 + slot_index * 170, 360))
	await _capture("15b_violet_trio.png")
	settings.open_blueprint()
	await _capture("15c_violet_blueprint.png")
	settings.close_document()

	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	prologue.queue_free()
	progress.restore(saved_progress, false)
	progress.persistence_enabled = true
	await process_frame
	if _failed:
		quit(1)
		return
	print("prologue_visual_capture: PASS -> %s" % ProjectSettings.globalize_path(OUTPUT_DIR))
	quit(0)


func _close_dialogue(adventure: Adventure) -> void:
	for _step in range(12):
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
