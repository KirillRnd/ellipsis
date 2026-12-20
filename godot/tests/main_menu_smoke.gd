extends SceneTree

const MAIN_MENU := preload("res://scenes/MainMenu.tscn")
const DEVELOPER_ROOM := preload("res://scenes/DeveloperRoom.tscn")
const ADVENTURE_SHOWCASE := preload("res://scenes/PrologueFourRooms.tscn")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var menu = MAIN_MENU.instantiate()
	root.add_child(menu)
	await process_frame

	_expect(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/MainMenu.tscn", "MainMenu is the project entry scene")
	var audio := root.get_node("Audio") as AudioRuntime
	_expect(audio.current_music_cue_id() == &"prologue.mood.salt_and_still_water", "MainMenu plays Salt and Still Water")
	var settings := root.get_node("Settings") as SettingsMenu
	settings.set_language("ru")
	_expect(menu._version.text == "ВЕРСИЯ 9.2", "Russian menu shows release 9.2")
	settings.set_language("en")
	_expect(menu._version.text == "VERSION 9.2", "English menu shows release 9.2")
	var release_version = ProjectSettings.get_setting("application/config/version")
	ProjectSettings.set_setting("application/config/version", "9.2.1")
	menu._refresh_text()
	_expect(menu._version.text == "VERSION 9.2.1", "menu follows project version including nonzero patch")
	ProjectSettings.set_setting("application/config/version", release_version)
	settings.set_language("ru")
	_expect(not settings._main_menu_button.visible, "in-game Main Menu action is hidden inside the main menu itself")
	_expect(ResourceLoader.exists("res://assets/ui/main_menu/Ellipsis.png"), "Ellipsis background is available")
	_expect(DEVELOPER_ROOM.can_instantiate(), "DeveloperRoom scene can instantiate")
	_expect(ADVENTURE_SHOWCASE.can_instantiate(), "complete prologue can instantiate from MainMenu")

	for button_name in ["PlayButton", "DeveloperRoomButton", "SettingsButton", "QuitButton"]:
		var button = menu.find_child(button_name, true, false)
		_expect(button is Button, "%s exists" % button_name)
		if button is Button:
			_expect(not button.text.is_empty(), "%s has localized text" % button_name)
	menu._show_profiles()
	await process_frame
	for slot_index in range(1, ProgressState.SLOT_COUNT + 1):
		var slot_button = menu.find_child("ProfileSlotButton%d" % slot_index, true, false)
		_expect(slot_button is Button, "profile slot %d exists" % slot_index)
		if slot_button is Button:
			_expect("%d" % slot_index in slot_button.text, "profile slot %d displays its number" % slot_index)
	_expect(menu.find_child("ProfilesBackButton", true, false) is Button, "profile selection can return to the main menu")
	_expect(menu.find_child("DeleteSaveDialog", true, false) is ConfirmationDialog, "save deletion requires confirmation")

	menu.queue_free()
	audio.stop_music(0.0)
	# Let the audio server retire playback resources before the headless exit.
	await create_timer(0.1).timeout
	for _frame in range(5):
		await process_frame

	if _failures.is_empty():
		print("main_menu_smoke: PASS")
		quit(0)
		return
	for failure in _failures:
		push_error("main_menu_smoke: %s" % failure)
	quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
