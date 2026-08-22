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
	_expect(ResourceLoader.exists("res://assets/ui/main_menu/Ellipsis.png"), "Ellipsis background is available")
	_expect(DEVELOPER_ROOM.can_instantiate(), "DeveloperRoom scene can instantiate")
	_expect(ADVENTURE_SHOWCASE.can_instantiate(), "complete prologue can instantiate from MainMenu")

	for button_name in ["NewGameButton", "DeveloperRoomButton", "AdventureSliceButton", "SettingsButton", "QuitButton"]:
		var button = menu.find_child(button_name, true, false)
		_expect(button is Button, "%s exists" % button_name)
		if button is Button:
			_expect(not button.text.is_empty(), "%s has localized text" % button_name)

	menu.queue_free()
	audio.stop_music(0.0)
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
