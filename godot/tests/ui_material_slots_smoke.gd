extends SceneTree
## Check real chapter entry, travel, the settings controls, and isolated slot files.

var progress: ProgressState
var settings: SettingsMenu
var checks := 0
var failures := 0
var changes := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)


func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await process_frame


func _load_chapter() -> void:
	_check(change_scene_to_file("res://scenes/Chapter.tscn") == OK, "chapter scene")
	await scene_changed
	await process_frame


func _unload() -> void:
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		await process_frame
		await process_frame
	progress.deactivate_slot(false)


func _run() -> void:
	progress = root.get_node("Progress") as ProgressState
	settings = root.get_node("Settings") as SettingsMenu
	progress.save_directory = OS.get_cache_dir().path_join("ellipse-materials-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(progress.save_directory) != OK:
		quit(2)
		return
	settings.ui_material_changed.connect(func(): changes += 1)
	settings.open_settings()
	_check(not settings._material_picker.is_visible_in_tree(), "no material controls without a save slot")
	settings.close_settings()
	_check(progress.create_slot(1) == OK, "create slot")
	_check(settings.get_ui_material() == "coral", "default material")
	_check(not settings.set_ui_material("tyre"), "locked before first arrival")
	settings.open_settings()
	await process_frame
	var picker := settings._material_picker
	_check(picker.is_visible_in_tree() and picker.get_node("tyre").disabled, "prologue material row")
	_check(settings._panel.get_global_rect().encloses(settings._main_menu_button.get_global_rect()), "settings panel fits main menu button")
	_check(not picker.get_global_rect().intersects(settings._bindings_button.get_global_rect()), "settings material row does not overlap bindings")
	settings.close_settings()
	await _load_chapter()
	_check(settings.get_ui_material() == "tyre", "violet bank")
	_check(not settings.set_ui_material("lapis"), "indigo still locked")
	_check(not settings.set_ui_material("chartres"), "blue still locked")
	_check(not settings.set_ui_material("unknown"), "unknown material")
	current_scene.settings_menu()
	await process_frame
	_check(settings.is_open() and settings._material_picker.is_visible_in_tree(), "chapter settings")
	_check(not picker.get_node("tyre").disabled and picker.get_node("chartres").disabled, "unlocked and locked swatches")
	await _click(picker.get_node("chartres"))
	_check(settings.get_ui_material() == "tyre", "locked button ignores clicks")
	await _click(picker.get_node("coral"))
	_check(settings.get_ui_material() == "coral", "manual selection")
	settings.close_settings()
	await _unload()
	_check(progress.activate_slot(1) == OK, "read manual selection from file")
	await _load_chapter()
	_check(settings.get_ui_material() == "coral", "manual coral survives reload on Violet")
	current_scene.model.s.bag.append("Вставка Варна")
	current_scene.document("plan")
	await process_frame
	var surface = settings._document_surface
	if surface == null:
		_check(false, "blueprint uses the document surface")
	else:
		var heading: Label = surface.captions.front()
		_check(heading.get_theme_color("font_color") == surface.Surface.INK, "blueprint respects manual coral on Violet")
		settings.set_ui_material("tyre")
		_check(heading.get_theme_color("font_color") == surface.Surface.LIGHT, "document contrast follows the active material")
		settings.set_ui_material("coral")
	current_scene.close_page()
	current_scene.settings_menu()
	await process_frame
	await _click(picker.get_node("ByDisc"))
	settings.close_settings()
	_check(settings.get_ui_material() == "tyre", "automatic reapplies current disc immediately")
	await _unload()
	_check(progress.create_slot(2) == OK, "create older save")
	# Pre-material saves contain ordinary chapter history and no UI preference.
	progress.set_snapshot(&"chapter1.adventure", {"room":"hub", "seen":["bank", "vh", "camp", "hub"]})
	_check(progress.commit_scene() == OK, "write old snapshot")
	_check(progress.activate_slot(2) == OK, "read old snapshot")
	await _load_chapter()
	_check(settings.get_ui_material() == "chartres", "restore blue setting from existing history")
	current_scene.travel("indigo")
	_check(settings.get_ui_material() == "lapis", "travel back to indigo")
	current_scene.travel("violet")
	_check(settings.get_ui_material() == "tyre", "travel back to violet")
	_check(settings.set_ui_material("chartres"), "manual unlock remains after leaving disc")
	current_scene.travel("indigo")
	_check(settings.get_ui_material() == "chartres", "manual override survives travel")
	await _unload()
	_check(progress.activate_slot(1) == OK, "load first slot")
	await _load_chapter()
	_check(settings.get_ui_material() == "tyre" and not settings.set_ui_material("chartres"), "slot isolation")
	await _unload()
	_check(progress.activate_slot(2) == OK, "reload second slot")
	await _load_chapter()
	_check(settings.get_ui_material() == "chartres", "manual choice retained")
	_check(settings.set_ui_material("auto") and settings.get_ui_material() == "lapis", "resume automatic at saved location")
	await _unload()
	_check(progress.create_slot(2) == OK and settings.get_ui_material() == "coral", "restarting a slot resets its choice")
	_check(not settings.set_ui_material("tyre") and changes >= 6, "restart locks previously visited discs and notifies HUD")
	progress.deactivate_slot(false)
	root.get_node("Audio").stop_music(0.0)
	root.get_node("Audio").stop_all_sfx()
	# Let the audio thread release the last dialogue and music streams.
	for i in 30:
		OS.delay_msec(10)
		await process_frame
	print("ui_material_slots_smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
