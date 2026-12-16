extends SceneTree

const MAIN_SCENE := preload("res://main.tscn")
const OUTPUT_DIR := "user://prologue_capture/old_sluice_metronome_final"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var progress := root.get_node("Progress") as ProgressState
	var saved := progress.serialize()
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	progress.set_story_flag(&"prologue.completed")

	var session = MAIN_SCENE.instantiate()
	root.add_child(session)
	await process_frame
	var dungeon = session.active_content
	while dungeon.adventure.presentation_overlay().is_active():
		dungeon.adventure.presentation_overlay().advance()
		await process_frame

	dungeon._load_encounter(6, true)
	await process_frame
	await _capture("01_red_pair_shared_radius.jpg")

	dungeon._load_encounter(7, true)
	await process_frame
	dungeon._rahn_boss._physics_process(GameplayMetronome.seconds(3.1))
	dungeon.resonance_field._process(0.0)
	await process_frame
	await _capture("02_rahn_shared_resonators.jpg")

	(root.get_node("Audio") as AudioRuntime).stop_music(0.0)
	(root.get_node("Audio") as AudioRuntime).stop_all_sfx()
	session.queue_free()
	progress.restore(saved, false)
	progress.persistence_enabled = true
	await process_frame
	print("old_sluice_metronome_visual_capture: PASS -> %s" % ProjectSettings.globalize_path(OUTPUT_DIR))
	quit(0)


func _capture(file_name: String) -> void:
	await process_frame
	await process_frame
	var image := root.get_viewport().get_texture().get_image()
	if image == null or image.save_jpg(OUTPUT_DIR.path_join(file_name),0.85) != OK:
		push_error("Could not capture %s" % file_name)
		quit(1)
