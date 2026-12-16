extends SceneTree

const MAIN_SCENE := preload("res://main.tscn")
const OUTPUT_DIR := "user://prologue_capture/hud_fifo_final"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var progress := root.get_node("Progress") as ProgressState
	var settings := root.get_node("Settings") as SettingsMenu
	var saved := progress.serialize()
	var saved_language := settings.current_language
	settings.current_language = "ru"
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	progress.set_story_flag(&"prologue.completed")
	progress.set_snapshot(&"player.resonators", {"equipped": [
		{"instance_id": &"violet-a", "color_index": 0, "visual_variant_id": &"tyrian"},
		{"instance_id": &"violet-b", "color_index": 0, "visual_variant_id": &"lissajous"},
		{"instance_id": &"violet-c", "color_index": 0, "visual_variant_id": &"violet-sibling-3"},
	]})

	var session = MAIN_SCENE.instantiate()
	root.add_child(session)
	await process_frame
	var main = session.active_content
	while main.adventure.presentation_overlay().is_active():
		main.adventure.presentation_overlay().advance()
		await process_frame
	main._load_encounter(0, true)
	await process_frame
	main._place_resonator(Vector2(500, 470))
	main._place_resonator(Vector2(640, 410))
	main._place_resonator(Vector2(780, 470))
	main._update_ability_hud()
	await process_frame
	await process_frame

	var output_path := ProjectSettings.globalize_path(OUTPUT_DIR.path_join("old_sluice_fifo.jpg"))
	var image := root.get_viewport().get_texture().get_image()
	var error := ERR_CANT_CREATE if image == null else image.save_jpg(output_path,0.85)

	(root.get_node("Audio") as AudioRuntime).stop_music(0.0)
	(root.get_node("Audio") as AudioRuntime).stop_all_sfx()
	session.queue_free()
	progress.restore(saved, false)
	progress.persistence_enabled = true
	settings.current_language = saved_language
	await process_frame
	print("hud_fifo_visual_capture: %s -> %s" % ["PASS" if error == OK else "FAIL", output_path])
	quit(0 if error == OK else 1)
