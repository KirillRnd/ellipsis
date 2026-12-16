extends SceneTree

const PROLOGUE_SCENE := preload("res://scenes/PrologueFourRooms.tscn")
const OUTPUT_DIR := "user://prologue_capture/stage5_final"
var failed := false

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var progress := root.get_node("Progress") as ProgressState
	var saved := progress.serialize()
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	var p := PROLOGUE_SCENE.instantiate() as PrologueFourRooms
	p.perform_scene_transition = false
	root.add_child(p)
	await process_frame
	await process_frame
	await close_dialogue(p.adventure)
	await capture("01_dialogue_workshop.jpg")
	var doorway_hover := InputEventMouseMotion.new()
	doorway_hover.position = Vector2(900, 275)
	p.adventure._handle_playable_input(doorway_hover)
	await capture("01a_workshop_door_frame.jpg")
	var settings := root.get_node("Settings") as SettingsMenu
	settings._blueprint_button.mouse_entered.emit()
	await capture("01b_blueprint_icon_glow.jpg")
	settings._blueprint_button.mouse_exited.emit()

	p.adventure.apply_item_interaction(&"next")
	await process_frame
	await capture("02_blueprint_cyan.jpg")
	drag_first_card(settings, 0)
	await capture("02b_blueprint_cyan_snapped.jpg")
	settings.close_document()
	await process_frame
	await close_dialogue(p.adventure)
	p.adventure.place_selected_resonator(Vector2(470, 360))
	p.adventure._advance_volley_input(true)
	await capture("03_adventure_cyan_manual_wave.jpg")
	settings._blueprint_button.mouse_entered.emit()
	await capture("03c_blueprint_icon_glow.jpg")
	settings._blueprint_button.mouse_exited.emit()
	p.adventure._advance_volley_input(false)
	p._show_room(3)
	await process_frame
	await close_scene_dialogue(p)
	await process_frame
	await capture("stage8_1_4_runtime_tutorial.jpg")
	if p._tutorial_overlay.is_active(): p._tutorial_overlay.close_card()
	await process_frame
	await capture("stage5_1_4_control.jpg")

	p.green_acquired = true
	progress.set_snapshot(&"blueprint.resonators", p._resonator_snapshot(p._available_blueprint_resonators()))
	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": [&"prologue-cyan-babylon", &"prologue-green-celtic", &""]})
	p._show_room(5)
	await process_frame
	await close_dialogue(p.adventure)
	p.adventure.place_selected_resonator(Vector2(430, 330), 0.0)
	p.adventure.place_selected_resonator(Vector2(610, 370), 0.0)
	p.adventure._advance_volley_input(true)
	await capture("06_adventure_zg_manual_wave.jpg")
	p.adventure._advance_volley_input(false)
	p._show_room(6)
	await process_frame
	await close_scene_dialogue(p)
	await process_frame
	await capture("stage8_2_3_runtime_tutorial.jpg")
	if p._tutorial_overlay.is_active(): p._tutorial_overlay.close_card()
	await process_frame
	await capture("stage5_2_3_control.jpg")

	p.yellow_acquired = true
	progress.set_snapshot(&"blueprint.resonators", p._resonator_snapshot(p._available_blueprint_resonators()))
	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": [&"prologue-cyan-babylon", &"prologue-green-celtic", &"prologue-yellow-helios"]})
	p._show_room(9)
	await process_frame
	await close_scene_dialogue(p)
	await process_frame
	await capture("stage8_3_3_runtime_tutorial.jpg")
	if p._tutorial_overlay.is_active(): p._tutorial_overlay.close_card()
	await process_frame
	p._place_selected(Vector2(430, 360), 0.0)
	p._place_selected(Vector2(590, 380), 0.0)
	var yellow_origin := Vector2(780, 410)
	p._place_selected(yellow_origin, (p._arena_target.global_position - yellow_origin).angle())
	p._place_selected(Vector2(690, 440), 0.0)
	await capture("stage5_3_3_fifo_replacement.jpg")

	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": [&"prologue-cyan-babylon", &"prologue-yellow-helios", &"prologue-green-celtic"]})
	p._show_room(10)
	await process_frame
	await close_dialogue(p.adventure)
	await capture("11_adventure_reordered_triangle.jpg")
	p._show_room(11)
	await process_frame
	await prepare_arena_control(p)
	await capture("stage5_4_2_control.jpg")
	# Capture all three FIFO placements and the first hand-animated volley.
	await create_timer(2.25).timeout
	await capture("stage5_4_2_three_fifo.jpg")
	p._show_room(12)
	await process_frame
	await capture("12_fff_blueprint_dialogue.jpg")
	await close_scene_dialogue(p)
	var violet_hover := InputEventMouseMotion.new()
	violet_hover.position = (settings._blueprint_card_entries[0]["rect"] as Rect2).get_center()
	settings._handle_blueprint_pointer(violet_hover)
	await capture("12b_fff_blueprint_hover.jpg")
	settings.close_document()
	await process_frame
	await capture("13c_map_blue_glow.jpg")
	var map_rect := settings._document_rendered_rect()
	var map_hover := InputEventMouseMotion.new()
	map_hover.position = settings._document_host.map.disc_center(&"red", map_rect)
	settings._handle_map_pointer(map_hover)
	await capture("13d_map_blue_hint_red_hover.jpg")
	map_hover.position = settings._document_host.map.disc_center(&"blue", map_rect)
	settings._handle_map_pointer(map_hover)
	await capture("13e_map_blue_hint_and_hover.jpg")
	map_hover.position = settings._document_host.map.disc_center(&"cold_gray", map_rect)
	settings._handle_map_pointer(map_hover)
	await capture("13f_map_blue_hint_cold_gray_hover.jpg")
	map_hover.position = settings._document_host.map.disc_center(&"ultraviolet_gray", map_rect)
	settings._handle_map_pointer(map_hover)
	await capture("13g_map_blue_hint_ultraviolet_gray_hover.jpg")

	(root.get_node("Audio") as AudioRuntime).stop_music(0.0)
	(root.get_node("Audio") as AudioRuntime).stop_all_sfx()
	p.queue_free()
	progress.restore(saved, false)
	progress.persistence_enabled = true
	for _frame in range(12):
		await process_frame
	print("prologue_visual_capture: %s -> %s" % ["FAIL" if failed else "PASS", ProjectSettings.globalize_path(OUTPUT_DIR)])
	quit(1 if failed else 0)

func close_dialogue(adventure: Adventure) -> void:
	for _step in range(12):
		if not adventure.is_playable_dialogue_active(): return
		adventure.presentation_overlay().advance()
		await process_frame

func close_scene_dialogue(p: PrologueFourRooms) -> void:
	for _step in range(16):
		if p._scene_dialogue_overlay == null or not p._scene_dialogue_overlay.is_active(): return
		p._scene_dialogue_overlay.advance()
		await process_frame

func prepare_arena_control(p: PrologueFourRooms) -> void:
	await close_scene_dialogue(p)
	await process_frame
	if p._tutorial_overlay != null and p._tutorial_overlay.is_active():
		p._tutorial_overlay.close_card()
	await process_frame

func drag_first_card(settings: SettingsMenu, vertex: int) -> void:
	var rect: Rect2 = settings._blueprint_card_entries[0]["rect"]
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = rect.get_center()
	settings._handle_blueprint_pointer(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = settings._blueprint_vertex_positions()[vertex]
	settings._handle_blueprint_pointer(release)

func capture(file_name: String) -> void:
	await process_frame
	await process_frame
	var image := root.get_viewport().get_texture().get_image()
	if image == null or image.save_jpg(OUTPUT_DIR.path_join(file_name),0.85) != OK:
		failed = true
		push_error("Could not capture %s" % file_name)
