extends SceneTree

const OUTPUT := "user://v8_scroll_capture"


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	var scene := preload("res://scenes/PrologueFourRooms.tscn").instantiate() as PrologueFourRooms
	scene.perform_scene_transition = false
	root.add_child(scene)
	await process_frame
	scene.cyan_acquired = true
	scene.green_acquired = true
	scene.yellow_acquired = true
	progress.set_snapshot(&"blueprint.resonators", scene._resonator_snapshot(scene._available_blueprint_resonators()))
	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": [&"prologue-cyan-babylon", &"prologue-green-celtic", &"prologue-yellow-helios"]})
	scene._show_room(10)
	await process_frame
	for _step in range(24):
		if not scene.adventure.is_playable_dialogue_active():
			break
		scene.adventure.presentation_overlay().advance()
		await process_frame
	var settings := root.get_node("Settings") as SettingsMenu
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	await capture("01_scroll_idle.jpg")
	settings._blueprint_button.mouse_entered.emit()
	await capture("02_scroll_hover.jpg")
	settings._blueprint_button.mouse_exited.emit()
	# Capture setup uses a checkpoint. Opening itself uses an actual pointer event.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = settings._blueprint_button.get_global_rect().get_center()
	click.pressed = true
	root.push_input(click)
	await process_frame
	click = click.duplicate()
	click.pressed = false
	root.push_input(click)
	await process_frame
	var opened := settings._document_open and settings._open_document_id == &"blueprint"
	await capture("03_document_opened.jpg")
	settings.close_document()
	progress.unlock_map()
	await process_frame
	await capture("04_both_documents.jpg")
	settings._navigation_hud.set_language("en")
	await capture("05_english_caption.jpg")
	settings._navigation_hud.set_language("ru")
	scene._show_room(3)
	await process_frame
	for _step in range(24):
		if not scene.adventure.is_playable_dialogue_active():
			break
		scene.adventure.presentation_overlay().advance()
		await process_frame
	await capture("06_arena.jpg")
	(root.get_node("Audio") as AudioRuntime).stop_music(0.0)
	(root.get_node("Audio") as AudioRuntime).stop_all_sfx()
	scene.queue_free()
	for _frame in range(12):
		await process_frame
	if not opened:
		push_error("Scroll pointer input failed to open the blueprint")
	print("v8_scroll_visual_capture: %s -> %s" % ["PASS" if opened else "FAIL", ProjectSettings.globalize_path(OUTPUT)])
	quit(0 if opened else 1)


func capture(filename: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_jpg(OUTPUT.path_join(filename),0.85)
	if result != OK:
		push_error("Capture failed: %s" % filename)
