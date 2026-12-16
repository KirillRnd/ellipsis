extends SceneTree

const MAIN_SCENE := preload("res://main.tscn")
const SHOWCASE_SCENE := preload("res://scenes/AdventureShowcase.tscn")
const OUTPUT_DIR := "user://prologue_capture/stage10_11_final"

var failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var progress := root.get_node("Progress") as ProgressState
	var settings := root.get_node("Settings") as SettingsMenu
	var saved := progress.serialize()
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	progress.set_story_flag(&"prologue.completed")
	progress.unlock_blueprint()
	progress.set_snapshot(&"blueprint.resonators", {"equipped": [
		{"instance_id": &"violet-a", "color_index": 0, "visual_variant_id": &"ring"},
		{"instance_id": &"violet-b", "color_index": 0, "visual_variant_id": &"fork"},
		{"instance_id": &"violet-c", "color_index": 0, "visual_variant_id": &"cage"},
	]})
	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": [&"violet-a", &"violet-b", &"violet-c"]})

	var session = MAIN_SCENE.instantiate()
	root.add_child(session)
	await process_frame
	var main = session.active_content
	while main.adventure.presentation_overlay().is_active():
		main.adventure.presentation_overlay().advance()
		await process_frame
	main._load_encounter(0, true)
	await process_frame
	await _capture("01_cron_physical_pickup.jpg")
	main.player.global_position = Vector2(735, 515)
	main._update_pickups()
	await process_frame
	await _capture("02_edge_tutorial_once.jpg")
	if main._tutorial_overlay.is_active():
		main._tutorial_overlay.close_card()
	await process_frame
	settings.open_blueprint()
	await process_frame
	await _capture("03_blueprint_physical_inventory.jpg")
	var entry: Dictionary = settings._blueprint_modifier_card_entries[0]["entry"]
	settings._begin_blueprint_drag(entry, -1, settings._document_inventory.position + Vector2(84, 470))
	settings._finish_blueprint_drag(settings._blueprint_edge_positions()[0])
	await process_frame
	await _capture("04_blueprint_edge_installed.jpg")
	settings.close_document()
	session.queue_free()
	await process_frame

	var showcase := SHOWCASE_SCENE.instantiate() as AdventureShowcase
	showcase.perform_scene_transition = false
	root.add_child(showcase)
	await process_frame
	var adventure := showcase.adventure
	var field := adventure.resonance_field()
	field.place(showcase.equipped_resonators[0], Vector2(500, 305))
	field.place(showcase.equipped_resonators[1], Vector2(800, 305))
	field.fire_volley()
	for _step in range(180):
		field._process(1.0 / 60.0)
		if field.modifier_flash_count() > 0:
			break
	await _capture("05_adventure_amplified_impact.jpg")

	(root.get_node("Audio") as AudioRuntime).stop_music(0.0)
	(root.get_node("Audio") as AudioRuntime).stop_all_sfx()
	showcase.queue_free()
	progress.restore(saved, false)
	progress.persistence_enabled = true
	await process_frame
	print("edge_amplifier_visual_capture: %s -> %s" % ["FAIL" if failed else "PASS", ProjectSettings.globalize_path(OUTPUT_DIR)])
	quit(1 if failed else 0)


func _capture(file_name: String) -> void:
	await process_frame
	await process_frame
	var image := root.get_viewport().get_texture().get_image()
	if image == null or image.save_jpg(OUTPUT_DIR.path_join(file_name),0.85) != OK:
		failed = true
		push_error("Could not capture %s" % file_name)
