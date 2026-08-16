extends SceneTree

const PROLOGUE_SCENE := preload("res://scenes/PrologueFourRooms.tscn")
const OUTPUT_DIR := "user://prologue_capture"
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
	await capture("01_dialogue_workshop.png")

	p.adventure.apply_item_interaction(&"next")
	await process_frame
	var settings := root.get_node("Settings") as SettingsMenu
	await capture("02_blueprint_cyan.png")
	drag_first_card(settings, 0)
	await capture("02b_blueprint_cyan_snapped.png")
	settings.close_document()
	await process_frame
	await close_dialogue(p.adventure)
	p.adventure.place_selected_resonator(Vector2(470, 360))
	await capture("03_adventure_cyan_triangle.png")

	p.green_acquired = true
	progress.set_snapshot(&"blueprint.resonators", p._resonator_snapshot(p._available_blueprint_resonators()))
	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": [&"prologue-cyan-babylon", &"prologue-green-celtic", &""]})
	p._show_room(6)
	await process_frame
	if p._tutorial_overlay.is_active(): p._tutorial_overlay.close_card()
	p._place_selected(Vector2(430, 330), 0.0)
	p._place_selected(Vector2(610, 370), 0.0)
	await capture("07_arena_cyan_green_triangle.png")

	p.yellow_acquired = true
	progress.set_snapshot(&"blueprint.resonators", p._resonator_snapshot(p._available_blueprint_resonators()))
	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": [&"prologue-cyan-babylon", &"prologue-green-celtic", &"prologue-yellow-helios"]})
	p._show_room(11)
	await process_frame
	if p._tutorial_overlay.is_active(): p._tutorial_overlay.close_card()
	for index in range(3): p._place_selected(Vector2(390 + index * 180, 280 + index * 65), 0.0)
	await capture("12_arena_full_trio_fifo.png")

	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": [&"prologue-cyan-babylon", &"prologue-yellow-helios", &"prologue-green-celtic"]})
	p._show_room(12)
	await process_frame
	await close_dialogue(p.adventure)
	await capture("13_adventure_reordered_triangle.png")
	p._show_room(13)
	await process_frame
	# Capture the actual Rahn-style boss loop after both FIFO placements and
	# the first hand-animated Violet volley, not the empty spawn frame.
	await create_timer(1.65).timeout
	await capture("14_astarim_placeholder_arena.png")
	p._show_room(14)
	await process_frame
	await close_dialogue(p.adventure)
	await capture("15_inheritance.png")
	p.adventure.apply_item_interaction(&"astarim_legacy")
	await process_frame
	await capture("15b_violet_blueprint.png")

	(root.get_node("Audio") as AudioRuntime).stop_music(0.0)
	(root.get_node("Audio") as AudioRuntime).stop_all_sfx()
	p.queue_free()
	progress.restore(saved, false)
	progress.persistence_enabled = true
	await process_frame
	print("prologue_visual_capture: %s -> %s" % ["FAIL" if failed else "PASS", ProjectSettings.globalize_path(OUTPUT_DIR)])
	quit(1 if failed else 0)

func close_dialogue(adventure: Adventure) -> void:
	for _step in range(12):
		if not adventure.is_playable_dialogue_active(): return
		adventure.presentation_overlay().advance()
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
	release.position = SettingsMenu.BLUEPRINT_VERTEX_POSITIONS[vertex]
	settings._handle_blueprint_pointer(release)

func capture(file_name: String) -> void:
	await process_frame
	await process_frame
	var image := root.get_viewport().get_texture().get_image()
	if image == null or image.save_png(OUTPUT_DIR.path_join(file_name)) != OK:
		failed = true
		push_error("Could not capture %s" % file_name)
