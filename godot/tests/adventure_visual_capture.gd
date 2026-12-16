extends SceneTree

const SHOWCASE_SCENE := preload("res://scenes/AdventureShowcase.tscn")
const OUTPUT_DIR := "user://adventure_visual_capture"

var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var showcase := SHOWCASE_SCENE.instantiate() as AdventureShowcase
	showcase.perform_scene_transition = false
	root.add_child(showcase)
	await process_frame
	await process_frame
	await _capture("01_initial.jpg")

	showcase.adventure.apply_item_interaction(&"npc_teacher")
	await process_frame
	showcase.adventure.presentation_overlay().advance()
	await _capture("02_dialogue.jpg")
	showcase.adventure.presentation_overlay().advance()
	await process_frame

	var field := showcase.adventure.resonance_field()
	field.place(showcase.equipped_resonators[0], Vector2(500.0, 305.0))
	field.place(showcase.equipped_resonators[1], Vector2(800.0, 305.0))
	for _step in range(180):
		field._process(1.0 / 60.0)
		if showcase.adventure.item_by_id(&"exit_door").state == &"open":
			break
	await process_frame
	await _capture("03_resonance_open.jpg")

	showcase.shared_world_state = AdventureWorldState.new()
	showcase.load_showcase()
	await process_frame
	showcase.adventure.apply_item_interaction(&"pry_barrier", &"pry")
	await process_frame
	await _capture("04_prying_open.jpg")

	showcase.queue_free()
	await process_frame
	if _failed:
		quit(1)
		return
	print("adventure_visual_capture: PASS -> %s" % ProjectSettings.globalize_path(OUTPUT_DIR))
	quit(0)


func _capture(file_name: String) -> void:
	await process_frame
	await process_frame
	var image := root.get_viewport().get_texture().get_image()
	if image == null:
		_failed = true
		push_error("Could not capture %s: active renderer did not expose a viewport image" % file_name)
		return
	var error := image.save_jpg(OUTPUT_DIR.path_join(file_name),0.85)
	if error != OK:
		_failed = true
		push_error("Could not save %s: %s" % [file_name, error_string(error)])
