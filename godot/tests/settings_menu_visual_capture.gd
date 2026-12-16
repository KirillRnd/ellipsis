extends SceneTree

const PROLOGUE := preload("res://scenes/PrologueFourRooms.tscn")
const OUTPUT_DIR := "user://prologue_capture/settings_main_menu_button"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var progress := root.get_node("Progress") as ProgressState
	var saved_progress := progress.serialize()
	var saved_persistence := progress.persistence_enabled
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	var prologue := PROLOGUE.instantiate() as PrologueFourRooms
	prologue.perform_scene_transition = false
	root.add_child(prologue)
	await process_frame
	var settings := root.get_node("Settings") as SettingsMenu
	settings.open_settings()
	await process_frame
	await process_frame
	var label := "current"
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		label = String(args[0]).validate_filename()
	var output_path := OUTPUT_DIR.path_join("settings_menu_%s.jpg" % label)
	var image := root.get_viewport().get_texture().get_image()
	if image == null or image.save_jpg(output_path,0.85) != OK:
		push_error("Could not capture %s" % output_path)
		quit(1)
		return
	settings.close_settings()
	(root.get_node("Audio") as AudioRuntime).stop_music(0.0)
	(root.get_node("Audio") as AudioRuntime).stop_all_sfx()
	prologue.queue_free()
	progress.restore(saved_progress, false)
	progress.persistence_enabled = saved_persistence
	for _frame in range(8):
		await process_frame
	print("settings_menu_visual_capture: PASS -> %s" % ProjectSettings.globalize_path(output_path))
	quit(0)
