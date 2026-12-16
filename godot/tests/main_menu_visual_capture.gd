extends SceneTree

const MAIN_MENU := preload("res://scenes/MainMenu.tscn")
const OUTPUT_DIR := "user://prologue_capture/main_menu_save_slots"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var menu := MAIN_MENU.instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	var label := "current"
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		label = String(args[0]).validate_filename()
	var main_output_path := OUTPUT_DIR.path_join("main_menu_%s.jpg" % label)
	if not _capture(main_output_path):
		push_error("Could not capture %s" % main_output_path)
		quit(1)
		return
	menu._show_profiles()
	await process_frame
	await process_frame
	var profiles_output_path := OUTPUT_DIR.path_join("save_profiles_%s.jpg" % label)
	if not _capture(profiles_output_path):
		push_error("Could not capture %s" % profiles_output_path)
		quit(1)
		return
	(root.get_node("Audio") as AudioRuntime).stop_music(0.0)
	menu.queue_free()
	for _frame in range(6):
		await process_frame
	print("main_menu_visual_capture: PASS -> %s" % ProjectSettings.globalize_path(OUTPUT_DIR))
	quit(0)


func _capture(output_path: String) -> bool:
	var image := root.get_viewport().get_texture().get_image()
	return image != null and image.save_jpg(output_path,0.85) == OK
