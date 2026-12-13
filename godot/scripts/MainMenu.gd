extends Control

const GAME_SCENE := "res://main.tscn"
const PROLOGUE_SCENE := "res://scenes/PrologueFourRooms.tscn"
const DEVELOPER_ROOM_SCENE := "res://scenes/DeveloperRoom.tscn"
const BACKGROUND := preload("res://assets/ui/main_menu/Ellipsis.png")
const MENU_MUSIC := &"prologue.mood.salt_and_still_water"

const TEXT := {
	"title": {"ru": "ЭЛЛИПС", "en": "ELLIPSE"},
	"play": {"ru": "ИГРАТЬ", "en": "PLAY"},
	"profiles": {"ru": "ВЫБОР ПРОФИЛЯ", "en": "SELECT PROFILE"},
	"slot": {"ru": "СЛОТ", "en": "SLOT"},
	"new_game": {"ru": "НОВАЯ ИГРА", "en": "NEW GAME"},
	"delete": {"ru": "УДАЛИТЬ", "en": "DELETE"},
	"delete_title": {"ru": "УДАЛИТЬ СОХРАНЕНИЕ?", "en": "DELETE SAVE?"},
	"delete_prompt": {"ru": "Прогресс этого профиля будет удалён.", "en": "This profile's progress will be deleted."},
	"back": {"ru": "НАЗАД", "en": "BACK"},
	"developer_room": {"ru": "КОМНАТА РАЗРАБОТЧИКА", "en": "DEVELOPER ROOM"},
	"settings": {"ru": "НАСТРОЙКИ", "en": "SETTINGS"},
	"quit": {"ru": "ВЫХОД", "en": "QUIT"},
	"version": {"ru": "ВЕРСИЯ %s", "en": "VERSION %s"},
}

var _settings
var _progress: ProgressState
var _panel: PanelContainer
var _main_page: VBoxContainer
var _profiles_page: VBoxContainer
var _title: Label
var _version: Label
var _profiles_title: Label
var _play: Button
var _developer_room: Button
var _settings_button: Button
var _quit: Button
var _back: Button
var _slot_buttons: Array[Button] = []
var _delete_buttons: Array[Button] = []
var _delete_dialog: ConfirmationDialog
var _pending_delete_slot := 0


func _ready() -> void:
	(get_node("/root/SceneUI") as SceneUiRuntime).configure(SceneUiContract.SceneType.MAIN_MENU, "0.0", "ГЛАВНОЕ МЕНЮ")
	var audio := get_node_or_null("/root/Audio") as AudioRuntime
	if audio != null:
		audio.play_music(MENU_MUSIC)
	_progress = get_node_or_null("/root/Progress") as ProgressState
	if is_instance_valid(_progress) and _progress.active_slot > 0:
		_progress.deactivate_slot(true)
	_settings = get_node_or_null("/root/Settings")
	if is_instance_valid(_settings):
		_settings.set_menu_button_visible(false)
		_settings.language_changed.connect(_refresh_text)
	_build_ui()
	_refresh_text()
	_show_main_page()


func _build_ui() -> void:
	var background := TextureRect.new()
	background.name = "Background"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.texture = BACKGROUND
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var shade := ColorRect.new()
	shade.name = "ReadabilityShade"
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.008, 0.010, 0.016, 0.38)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	_panel = PanelContainer.new()
	_panel.name = "MenuPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_bottom = 0.5
	_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_bottom", 32)
	_panel.add_child(margin)

	var pages := Control.new()
	margin.add_child(pages)
	_main_page = _build_main_page()
	_profiles_page = _build_profiles_page()
	pages.add_child(_main_page)
	pages.add_child(_profiles_page)

	_delete_dialog = ConfirmationDialog.new()
	_delete_dialog.name = "DeleteSaveDialog"
	_delete_dialog.confirmed.connect(_delete_confirmed)
	add_child(_delete_dialog)


func _build_main_page() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = "MainPage"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 14)

	_title = Label.new()
	_title.name = "Title"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 44)
	_title.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))
	column.add_child(_title)

	_version = Label.new()
	_version.name = "Version"
	_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_version.add_theme_font_size_override("font_size", 15)
	_version.add_theme_color_override("font_color", Color(0.66, 0.72, 0.80))
	column.add_child(_version)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 18.0
	column.add_child(spacer)

	_play = _make_button("PlayButton", _show_profiles)
	_developer_room = _make_button("DeveloperRoomButton", _open_developer_room)
	_settings_button = _make_button("SettingsButton", _open_settings)
	_quit = _make_button("QuitButton", _quit_game)
	column.add_child(_play)
	column.add_child(_developer_room)
	column.add_child(_settings_button)
	column.add_child(_quit)
	return column


func _build_profiles_page() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = "ProfilesPage"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 10)

	_profiles_title = Label.new()
	_profiles_title.name = "ProfilesTitle"
	_profiles_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profiles_title.add_theme_font_size_override("font_size", 32)
	_profiles_title.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))
	column.add_child(_profiles_title)

	for slot_index in range(1, ProgressState.SLOT_COUNT + 1):
		var row := HBoxContainer.new()
		row.name = "ProfileRow%d" % slot_index
		row.add_theme_constant_override("separation", 10)
		column.add_child(row)

		var slot_button := _make_button("ProfileSlotButton%d" % slot_index, _select_slot.bind(slot_index), Vector2(520.0, 88.0), 19)
		slot_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		slot_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(slot_button)
		_slot_buttons.append(slot_button)

		var delete_button := _make_button("DeleteSlotButton%d" % slot_index, _request_delete.bind(slot_index), Vector2(126.0, 88.0), 16)
		delete_button.add_theme_stylebox_override("hover", _button_style(Color(0.20, 0.055, 0.065, 0.98), Color(0.95, 0.48, 0.52), 2))
		delete_button.add_theme_stylebox_override("focus", _button_style(Color(0.17, 0.045, 0.055, 0.98), Color(1.0, 0.65, 0.68), 2))
		row.add_child(delete_button)
		_delete_buttons.append(delete_button)

	_back = _make_button("ProfilesBackButton", _show_main_page, Vector2(440.0, 54.0), 18)
	column.add_child(_back)
	return column


func _make_button(node_name: String, callback: Callable, minimum_size := Vector2(440.0, 62.0), font_size := 22) -> Button:
	var button := Button.new()
	button.name = node_name
	button.custom_minimum_size = minimum_size
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_stylebox_override("normal", _button_style(Color(0.025, 0.035, 0.052, 0.91), Color(0.46, 0.55, 0.68)))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.085, 0.12, 0.17, 0.97), Color(0.68, 0.79, 0.94)))
	button.add_theme_stylebox_override("focus", _button_style(Color(0.075, 0.11, 0.16, 0.98), Color(0.82, 0.90, 1.0), 2))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.14, 0.18, 0.24, 1.0), Color(0.90, 0.94, 1.0), 2))
	button.pressed.connect(callback)
	return button


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.017, 0.027, 0.91)
	style.border_color = Color(0.42, 0.49, 0.60, 0.82)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.72)
	style.shadow_size = 22
	return style


func _button_style(color: Color, border: Color, width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(7)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	return style


func _refresh_text(_language: String = "") -> void:
	if not is_instance_valid(_title):
		return
	var language := _language()
	_title.text = TEXT["title"][language]
	var release_version := String(ProjectSettings.get_setting("application/config/version", ""))
	if release_version.get_slice_count(".") == 3 and release_version.ends_with(".0"):
		release_version = release_version.trim_suffix(".0")
	_version.text = TEXT["version"][language] % release_version
	_profiles_title.text = TEXT["profiles"][language]
	_play.text = TEXT["play"][language]
	_developer_room.text = TEXT["developer_room"][language]
	_settings_button.text = TEXT["settings"][language]
	_quit.text = TEXT["quit"][language]
	_back.text = TEXT["back"][language]
	_delete_dialog.title = TEXT["delete_title"][language]
	_delete_dialog.dialog_text = TEXT["delete_prompt"][language]
	_refresh_slots()


func _refresh_slots() -> void:
	if not is_instance_valid(_progress):
		return
	var language := _language()
	for slot_offset in range(ProgressState.SLOT_COUNT):
		var slot_index := slot_offset + 1
		var metadata := _progress.slot_metadata(slot_index)
		var occupied := bool(metadata["exists"])
		if occupied:
			_slot_buttons[slot_offset].text = "  %s %d                  %d%%\n  %s" % [
				TEXT["slot"][language],
				slot_index,
				int(metadata["completion_percent"]),
				ProgressState.format_play_time(float(metadata["play_time_seconds"])),
			]
		else:
			_slot_buttons[slot_offset].text = "  %s %d\n  %s" % [TEXT["slot"][language], slot_index, TEXT["new_game"][language]]
		_delete_buttons[slot_offset].text = TEXT["delete"][language]
		_delete_buttons[slot_offset].visible = occupied


func _show_main_page() -> void:
	_main_page.visible = true
	_profiles_page.visible = false
	_panel.offset_left = -270.0
	_panel.offset_top = -242.0
	_panel.offset_right = 270.0
	_panel.offset_bottom = 242.0
	_play.grab_focus()


func _show_profiles() -> void:
	_refresh_slots()
	_main_page.visible = false
	_profiles_page.visible = true
	_panel.offset_left = -390.0
	_panel.offset_top = -290.0
	_panel.offset_right = 390.0
	_panel.offset_bottom = 290.0
	_slot_buttons[0].grab_focus()


func _select_slot(slot_index: int) -> void:
	if not is_instance_valid(_progress):
		return
	var metadata := _progress.slot_metadata(slot_index)
	var error := _progress.activate_slot(slot_index) if bool(metadata["exists"]) else _progress.create_slot(slot_index)
	if error != OK:
		push_error("Could not open save slot %d: %s" % [slot_index, error_string(error)])
		return
	if _progress.session_location().get("destination_id")==&"chapter_one" and _progress.story_flag(&"prologue.completed"):
		get_tree().change_scene_to_file("res://scenes/Chapter.tscn")
	elif _progress.story_flag(&"prologue.completed"):
		if _progress.story_flag(&"prologue.announcement_reached"):
			get_tree().change_scene_to_file(PROLOGUE_SCENE)
			return
		var destination := StringName(_progress.session_location().get("destination_id", ""))
		get_tree().change_scene_to_file(GAME_SCENE if destination == &"old_sluice" else "res://scenes/RahnCrossing.tscn")
	else:
		get_tree().change_scene_to_file(PROLOGUE_SCENE)


func _request_delete(slot_index: int) -> void:
	_pending_delete_slot = slot_index
	_delete_dialog.popup_centered(Vector2i(460, 180))


func _delete_confirmed() -> void:
	if _pending_delete_slot <= 0 or not is_instance_valid(_progress):
		return
	var error := _progress.delete_slot(_pending_delete_slot)
	if error != OK:
		push_error("Could not delete save slot %d: %s" % [_pending_delete_slot, error_string(error)])
	_pending_delete_slot = 0
	_refresh_slots()
	_slot_buttons[0].grab_focus()


func _open_developer_room() -> void:
	if is_instance_valid(_progress) and _progress.active_slot > 0:
		_progress.deactivate_slot(true)
	get_tree().change_scene_to_file(DEVELOPER_ROOM_SCENE)


func _open_settings() -> void:
	if is_instance_valid(_settings):
		_settings.open_settings()


func _quit_game() -> void:
	if is_instance_valid(_progress):
		_progress.commit_for_exit()
	get_tree().quit()


func _language() -> String:
	return _settings.current_language if is_instance_valid(_settings) else "ru"
