extends SceneTree
## Run with a private Godot user profile and --headless --path godot
## --fixed-fps 30 --script res://tests/menu_appearance_smoke.gd

var progress: ProgressState
var settings: SettingsMenu
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok


func _settle() -> void:
	for i in 4:
		await process_frame


func _click(control: Control) -> void:
	if not _check(control.is_visible_in_tree() and control.get_global_rect().has_area(), "clickable " + str(control.name)):
		return
	var point := control.get_global_rect().get_center()
	var viewport := control.get_viewport()
	if viewport != root and viewport is Window and viewport.is_embedded():
		point += Vector2(viewport.position)
		viewport = root
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		viewport.push_input(event, true)
	await _settle()


func _layout(panel: Control, scroll: ScrollContainer = null) -> void:
	var bounds := panel.get_global_rect()
	_check(panel.is_visible_in_tree() and root.get_visible_rect().encloses(bounds), "panel inside viewport: " + str(panel.name))
	var buttons: Array[Control] = []
	for child in panel.find_children("*", "Control", true, false):
		var item := child as Control
		if not item.is_visible_in_tree() or not (item is Button or item is Label or item is Slider):
			continue
		var rect := item.get_global_rect()
		var scrolling := scroll != null and scroll.is_ancestor_of(item)
		if not scrolling:
			_check(bounds.grow(1).encloses(rect), "%s leaves %s: %s" % [item.name, panel.name, rect])
		if item is Label or item is Button:
			var font := item.get_theme_font("font")
			var px := item.get_theme_font_size("font_size")
			var needed := font.get_multiline_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
			if item is Button:
				needed += item.get_theme_stylebox("normal").get_minimum_size()
			_check(needed.x <= rect.size.x + 1 and needed.y <= rect.size.y + 1,
				"%s clipped: %s needs %s in %s" % [item.name, item.text, needed, rect.size])
		if scrolling and not scroll.get_global_rect().encloses(rect):
			continue
		if item is Button or item is Slider:
			for other in buttons:
				if other.get_global_rect().intersects(rect):
					_check(false, "overlap: %s / %s" % [item.name, other.name])
					break
			buttons.append(item)


func _backing(panel: Control) -> void:
	var surface := panel.get_node_or_null("MenuSurface") as Control
	if not _check(surface != null and surface.is_visible_in_tree(), "menu surface on " + str(panel.name)): return
	_check(surface.mouse_filter == Control.MOUSE_FILTER_IGNORE, "surface passes clicks through")
	_check(surface.get_global_rect().is_equal_approx(panel.get_global_rect()), "frame fits " + str(panel.name))


func _settings_page(language: String) -> void:
	var menu = current_scene
	await _click(menu._settings_button)
	if not _check(settings.is_open() and paused, "settings pause the main menu"): return
	_check(not settings._main_menu_button.visible and not settings._material_picker.visible, "no slot controls before play")
	var selector := settings._language_option
	await _click(selector._main_button)
	if not _check(selector._popup.visible, "language list opens"): return
	var choices: Array = selector._popup.find_children("*", "Button", false, false)
	if not _check(choices.size() == 2, "both languages selectable"): return
	_layout(selector._popup)
	await _click(choices[0 if language == "ru" else 1])
	var closed := not selector._popup.visible and not settings._screen_option._popup.visible
	if not _check(settings.current_language == language and closed, "language selection " + language): return
	_check(menu._play.text.to_upper() == ("ИГРАТЬ" if language == "ru" else "PLAY"), "localized play button")
	var screen := settings._screen_option
	await _click(screen._main_button)
	if not _check(screen._popup.visible, "screen modes open"): return
	_layout(screen._popup)
	var modes := screen._popup.find_children("*", "Button", false, false)
	if not _check(modes.size() == 2 and screen.selected in [0, 1], "windowed and fullscreen options"): return
	await _click(modes[screen.selected])
	_check(not screen._popup.visible, "screen mode click closes the list")
	_backing(settings._panel)
	_layout(settings._panel)
	await _click(settings._bindings_button)
	if not _check(settings._bindings_panel.visible and not settings._panel.visible and paused, "bindings panel"): return
	_backing(settings._bindings_panel)
	var rows: Array = settings._binding_buttons.values()
	var containers := settings._bindings_panel.find_children("*", "ScrollContainer", true, false)
	if not _check(containers.size() == 1 and not rows.is_empty(), "scrollable binding list"): return
	var scroll := containers.front() as ScrollContainer
	_check(not scroll.get_h_scroll_bar().visible, "control bindings fit without horizontal scrolling")
	for row in rows:
		scroll.ensure_control_visible(row)
		await process_frame
		_check(scroll.get_global_rect().encloses(row.get_global_rect()), "binding reachable: " + str(row.name))
	_layout(settings._bindings_panel, scroll)
	var left: Button = settings._binding_buttons[&"move_left"]
	scroll.ensure_control_visible(left)
	await _settle()
	var original := left.text
	await _click(left)
	var key := InputMap.action_get_events(&"move_right").front().duplicate() as InputEventKey
	key.pressed = true
	root.push_input(key, true)
	await _settle()
	var offered := settings._binding_cancel_button.is_visible_in_tree() and settings._binding_confirm_button.is_visible_in_tree()
	if not _check(offered, "binding conflict offers both actions"): return
	_layout(settings._bindings_panel, scroll)
	await _click(settings._binding_cancel_button)
	_check(left.text == original and not settings._binding_cancel_button.visible, "cancel keeps original binding")
	await _click(settings._binding_back_button)
	_check(settings._panel.visible and paused, "return to general settings keeps pause")
	await _click(settings._close_button)
	_check(not settings.is_open() and not paused, "close settings")


func _profiles() -> void:
	var menu = current_scene
	_layout(menu)
	for button in [menu._play, menu._settings_button, menu._developer_room, menu._quit]:
		_check(button.is_visible_in_tree() and not button.disabled and not button.text.is_empty(), "main button " + str(button.name))
	await _click(menu._play)
	if not _check(menu._profiles_page.is_visible_in_tree() and not menu._main_page.visible, "profile selection"): return
	_backing(menu._panel)
	_layout(menu._panel)
	var ru := settings.current_language == "ru"
	_check(menu._slot_details[0].text.contains("%"), "occupied profile shows progress")
	_check(menu._slot_details[1].text == ("НОВАЯ ИГРА" if ru else "NEW GAME"), "empty profile starts new game")
	_check(menu._delete_buttons[0].visible and not menu._delete_buttons[1].visible, "only occupied slots offer deletion")
	var path := progress.slot_save_path(1)
	var before := FileAccess.get_sha256(path)
	await _click(menu._delete_buttons[0])
	var dialog := menu._delete_dialog as ConfirmationDialog
	if not _check(dialog.visible and dialog.get_cancel_button().visible, "deletion requires confirmation"): return
	for choice in [dialog.get_cancel_button(), dialog.get_ok_button()]:
		_check(choice.size.x >= 120 and choice.size.y >= 40, "confirmation button hit area")
	_check(dialog.get_cancel_button().text == ("ОТМЕНА" if ru else "CANCEL"), "localized cancellation")
	await _click(dialog.get_cancel_button())
	_check(not dialog.visible and not before.is_empty() and FileAccess.get_sha256(path) == before, "cancelling preserves the entire save")
	await _click(menu._back)
	_check(menu._main_page.is_visible_in_tree() and not menu._profiles_page.visible, "back to main page")


func _play(slot: int) -> void:
	await _click(current_scene._play)
	await _click(current_scene._slot_buttons[slot - 1])
	if not _check(current_scene is PrologueFourRooms and progress.active_slot == slot, "enter prologue via slot %d" % slot): return
	_check(progress.story_flag(&"appearance_fixture") == (slot == 1), "new and continued games use different saves")
	await _click(settings._menu_button)
	if not _check(paused and settings.is_open() and settings._material_picker.visible, "pause in game has material controls"): return
	_backing(settings._panel)
	_layout(settings._panel)
	await _click(settings._main_menu_button)
	_check(current_scene != null and current_scene.scene_file_path == SettingsMenu.MAIN_MENU_SCENE and not paused, "resume main menu")
	_check(progress.active_slot == 0 and progress.slot_metadata(slot).exists, "profile saved on return")


func _developer_room() -> void:
	await _click(current_scene._developer_room)
	if not _check(current_scene != null and current_scene.has_node("DeveloperPanel"), "developer room loaded"): return
	var side := current_scene.get_node("DeveloperPanel") as Panel
	_backing(side)
	var scene_ui := root.get_node("SceneUI") as SceneUiRuntime
	for mode in 2:
		var context := scene_ui._context_panel.get_global_rect()
		_check(not context.intersects(side.get_global_rect()), "developer hint leaves navigation free")
		await _click(current_scene._mode_button)
	await _click(side.get_node("SettingsButton"))
	if not _check(settings.is_open() and paused, "settings at bottom of developer panel"): return
	await _click(settings._close_button)
	await _click(side.get_node("BackButton"))
	_check(current_scene != null and current_scene.scene_file_path == SettingsMenu.MAIN_MENU_SCENE, "back from developer room")


func _run() -> void:
	progress = root.get_node("Progress") as ProgressState
	settings = root.get_node("Settings") as SettingsMenu
	var original_language := settings.current_language
	progress.save_directory = OS.get_user_data_dir().path_join("menu-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(progress.save_directory) != OK or progress.create_slot(1) != OK:
		quit(2)
		return
	progress.set_story_flag(&"appearance_fixture")
	progress.deactivate_slot()
	create_timer(30).timeout.connect(func(): quit(2))
	change_scene_to_file(SettingsMenu.MAIN_MENU_SCENE)
	await scene_changed
	await _settle()
	for slot in [1, 2]:
		if not _check(current_scene != null and current_scene.get_script() != null, "main menu loaded"): break
		await _settings_page("en" if slot == 1 else "ru")
		if failures: break
		await _profiles()
		if failures: break
		await _play(slot)
		if failures: break
		await _developer_room()
		if failures: break
	if settings.current_language != original_language: settings.set_language(original_language)
	if is_instance_valid(current_scene): current_scene.queue_free()
	root.get_node("Audio").stop_music(0.0)
	root.get_node("Audio").stop_all_sfx()
	for frame in 30:
		OS.delay_msec(10)
		await process_frame
	print("menu_appearance_smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
