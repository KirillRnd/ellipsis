extends SceneTree

const DEV_ROOM := preload("res://scenes/DeveloperRoom.tscn")
const OUTPUT_DIR := "user://prologue_capture/developer_room_player_timing_final"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var room = DEV_ROOM.instantiate()
	root.add_child(room)
	await process_frame
	room._select_color(2)
	room._place_resonator(Vector2(486.0, 318.0))
	room._select_color(3)
	room._place_resonator(Vector2(774.0, 342.0))
	room._cursor_position = Vector2(647.0, 427.0)
	room._update_gameplay_hud()
	room.queue_redraw()
	await process_frame
	await process_frame
	var image := root.get_viewport().get_texture().get_image()
	var output_path := OUTPUT_DIR.path_join("01_bpm_grid_colorless.jpg")
	if image == null or image.save_jpg(output_path,0.85) != OK:
		push_error("Could not capture %s" % output_path)
		quit(1)
		return
	print("developer_room_controls_visual_capture: PASS -> %s" % ProjectSettings.globalize_path(OUTPUT_DIR))
	quit(0)
