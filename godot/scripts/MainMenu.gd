extends Control

const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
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
	"save_unreadable": {"ru": "НЕ УДАЛОСЬ ПРОЧИТАТЬ", "en": "CANNOT READ SAVE"},
	"save_failed": {"ru": "НЕ УДАЛОСЬ СОХРАНИТЬ", "en": "CANNOT CREATE SAVE"},
	"save_version": {"ru": "НЕСОВМЕСТИМАЯ ВЕРСИЯ", "en": "INCOMPATIBLE VERSION"},
	"delete": {"ru": "УДАЛИТЬ", "en": "DELETE"},
	"delete_title": {"ru": "УДАЛИТЬ СОХРАНЕНИЕ?", "en": "DELETE SAVE?"},
	"delete_prompt": {"ru": "Прогресс этого профиля будет удалён.", "en": "This profile's progress will be deleted."},
	"cancel": {"ru": "ОТМЕНА", "en": "CANCEL"},
	"back": {"ru": "НАЗАД", "en": "BACK"},
	"developer_room": {"ru": "КОМНАТА РАЗРАБОТЧИКА", "en": "DEVELOPER ROOM"},
	"settings": {"ru": "НАСТРОЙКИ", "en": "SETTINGS"},
	"quit": {"ru": "ВЫХОД", "en": "QUIT"},
	"version": {"ru": "ВЕРСИЯ %s", "en": "VERSION %s"},
}

var _settings
var _progress: ProgressState
var _panel: PanelContainer
var _main_page: Control
var _shade: ColorRect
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
var _slot_details: Array[Label] = []
var _delete_buttons: Array[Button] = []
var _delete_dialog: ConfirmationDialog
var _pending_delete_slot := 0


func _ready() -> void:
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


func _draw() -> void:
	var illustration := Rect2(20, 20, 1240, 569)
	MenuSkin.Surface.paint(self, "coral", illustration)
	var uv := BACKGROUND.get_size() / SceneUiContract.VIEW_RECT.size
	draw_texture_rect_region(BACKGROUND, illustration, Rect2(illustration.position * uv, illustration.size * uv))
	draw_rect(illustration.grow(3), Color("78502f"), false, 1.5)
	draw_rect(illustration.grow(-3), Color("72472385"), false, 1.0)
	for x in [10, 1270]:
		for y in [10, 599, 710]:
			MenuSkin.rivet(self, Vector2(x, y), 3.8)


func _build_ui() -> void:
	_main_page = Control.new()
	_main_page.name = "MainPage"
	_main_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_main_page)
	_main_page.draw.connect(func(): MenuSkin.divider(_main_page, Vector2(640, 119), 193, Color("79502a")))

	_title = Label.new()
	_title.name = "Title"
	_title.position = Vector2(0, 30)
	_title.size = Vector2(1280, 82)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	MenuSkin.title(_title, 11)
	_title.add_theme_font_size_override("font_size", 57)
	_title.add_theme_color_override("font_color", Color("412611"))
	_title.add_theme_color_override("font_shadow_color", Color("fff7db"))
	_main_page.add_child(_title)

	var actions := HBoxContainer.new()
	actions.name = "Actions"
	actions.position = Vector2(58, 607)
	actions.size = Vector2(1164, 64)
	actions.add_theme_constant_override("separation", 20)
	_main_page.add_child(actions)
	_play = _make_button("PlayButton", _show_profiles, Vector2(286, 64), 23, "primary")
	_settings_button = _make_button("SettingsButton", _open_settings, Vector2(252, 64), 19, "primary")
	_developer_room = _make_button("DeveloperRoomButton", _open_developer_room, Vector2(354, 64), 18, "primary")
	_quit = _make_button("QuitButton", _quit_game, Vector2(212, 64), 19, "primary")
	for button in [_play, _settings_button, _developer_room, _quit]:
		actions.add_child(button)

	_version = Label.new()
	_version.name = "Version"
	_version.position = Vector2(0, 680)
	_version.size = Vector2(1280, 28)
	_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_version.add_theme_font_size_override("font_size", 15)
	MenuSkin.Surface.caption(_version, "coral")
	_main_page.add_child(_version)

	_shade = ColorRect.new()
	_shade.name = "ReadabilityShade"
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.color = MenuSkin.SHADE
	add_child(_shade)

	_panel = PanelContainer.new()
	_panel.name = "MenuPanel"
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -390.0
	_panel.offset_top = -294.0
	_panel.offset_right = 390.0
	_panel.offset_bottom = 294.0
	add_child(_panel)
	MenuSkin.mount(_panel, 20, 88)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_bottom", 32)
	_panel.add_child(margin)
	_profiles_page = _build_profiles_page()
	margin.add_child(_profiles_page)
	_build_delete_dialog()


func _build_delete_dialog() -> void:
	_delete_dialog = ConfirmationDialog.new()
	_delete_dialog.name = "DeleteSaveDialog"
	var skin := Theme.new()
	skin.default_font = MenuSkin.Type.face()
	var frame := MenuSkin.inset(Color("332215"), MenuSkin.EDGE, 2)
	frame.expand_margin_top = 34
	skin.set_stylebox("embedded_border", "Window", frame)
	skin.set_color("title_color", "Window", MenuSkin.GOLD)
	skin.set_color("font_color", "Label", MenuSkin.PAPER)
	var inside := MenuSkin.inset(Color("19130f"), Color("735432"))
	inside.set_content_margin_all(18)
	skin.set_stylebox("panel", "AcceptDialog", inside)
	_delete_dialog.theme = skin
	_delete_dialog.get_label().horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var confirm := _delete_dialog.get_ok_button()
	var cancel := _delete_dialog.get_cancel_button()
	MenuSkin.button(confirm, "danger")
	MenuSkin.button(cancel)
	# AcceptDialog recalculates both minimum sizes on popup.
	for button in [confirm, cancel]:
		for state in ["normal", "hover", "pressed"]:
			var face: StyleBox = button.get_theme_stylebox(state)
			face.content_margin_left = 40
			face.content_margin_right = 40
			face.content_margin_top = 12
			face.content_margin_bottom = 12
	_delete_dialog.confirmed.connect(_delete_confirmed)
	_delete_dialog.canceled.connect(_delete_canceled)
	_delete_dialog.visibility_changed.connect(func():
		_panel.modulate = Color("695e56") if _delete_dialog.visible else Color.WHITE
	)
	add_child(_delete_dialog)


func _build_profiles_page() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = "ProfilesPage"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 10)

	_profiles_title = Label.new()
	_profiles_title.name = "ProfilesTitle"
	_profiles_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profiles_title.add_theme_font_size_override("font_size", 32)
	MenuSkin.title(_profiles_title)
	column.add_child(_profiles_title)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	column.add_child(gap)

	for slot_index in range(1, ProgressState.SLOT_COUNT + 1):
		var row := HBoxContainer.new()
		row.name = "ProfileRow%d" % slot_index
		row.add_theme_constant_override("separation", 10)
		column.add_child(row)

		var slot_button := _make_button("ProfileSlotButton%d" % slot_index, _select_slot.bind(slot_index), Vector2(520.0, 88.0), 19, "slot")
		var detail := Label.new()
		detail.name = "SlotDetails"
		detail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		detail.offset_right = -24
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		detail.add_theme_color_override("font_color", MenuSkin.MUTED)
		detail.add_theme_font_size_override("font_size", 17)
		slot_button.add_child(detail)
		_slot_details.append(detail)
		slot_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(slot_button)
		_slot_buttons.append(slot_button)

		var delete_button := _make_button("DeleteSlotButton%d" % slot_index, _request_delete.bind(slot_index), Vector2(126.0, 88.0), 16, "danger")
		row.add_child(delete_button)
		_delete_buttons.append(delete_button)

	_back = _make_button("ProfilesBackButton", _show_main_page, Vector2(440.0, 54.0), 18, "primary")
	column.add_child(_back)
	return column


func _make_button(node_name: String, callback: Callable, minimum_size: Vector2, font_size: int, role: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.custom_minimum_size = minimum_size
	button.add_theme_font_size_override("font_size", font_size)
	if role == "slot":
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	MenuSkin.button(button, role)
	button.pressed.connect(callback)
	return button


func _refresh_text(_language: String = "") -> void:
	if not is_instance_valid(_title):
		return
	var language := _language()
	var page_name := "ГЛАВНОЕ МЕНЮ" if language == "ru" else "MAIN MENU"
	(get_node("/root/SceneUI") as SceneUiRuntime).configure(SceneUiContract.SceneType.MAIN_MENU, "0.0", page_name)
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
	_delete_dialog.ok_button_text = TEXT["delete"][language]
	_delete_dialog.cancel_button_text = TEXT["cancel"][language]
	_refresh_slots()


func _refresh_slots() -> void:
	if not is_instance_valid(_progress):
		return
	var language := _language()
	for slot_offset in range(ProgressState.SLOT_COUNT):
		var slot_index := slot_offset + 1
		var metadata := _progress.slot_metadata(slot_index)
		var occupied := bool(metadata["exists"])
		_slot_buttons[slot_offset].text = "%s %d" % [TEXT["slot"][language], slot_index]
		_slot_details[slot_offset].text = "%d%%    ·    %s" % [
			int(metadata["completion_percent"]),
			ProgressState.format_play_time(float(metadata["play_time_seconds"])),
		] if occupied else TEXT["new_game"][language]
		_delete_buttons[slot_offset].text = TEXT["delete"][language]
		_delete_buttons[slot_offset].visible = occupied
		if metadata.error != OK:
			_show_slot_error(slot_index, metadata.error)


func _show_slot_error(slot_index: int, error: Error) -> void:
	var key := "save_version" if error == ERR_FILE_UNRECOGNIZED else "save_unreadable"
	_slot_details[slot_index - 1].text = TEXT[key][_language()]


func _show_main_page() -> void:
	_main_page.visible = true
	_profiles_page.visible = false
	_panel.hide()
	_shade.hide()
	_play.grab_focus()


func _show_profiles() -> void:
	_refresh_slots()
	_main_page.visible = false
	_profiles_page.visible = true
	_shade.show()
	_panel.show()
	_slot_buttons[0].grab_focus()


func _select_slot(slot_index: int) -> void:
	if not is_instance_valid(_progress) or slot_index < 1 or slot_index > ProgressState.SLOT_COUNT:
		return
	var metadata := _progress.slot_metadata(slot_index)
	var error: Error = metadata.error
	if error == OK:
		error = _progress.activate_slot(slot_index) if metadata.exists else _progress.create_slot(slot_index)
	if error != OK:
		if metadata.exists:
			_show_slot_error(slot_index, error)
		else:
			_slot_details[slot_index - 1].text = TEXT["save_failed"][_language()]
		return
	if _progress.session_location().get("destination_id")==&"chapter_one" and _progress.story_flag(&"prologue.completed"):
		# Old saves keep the complete earlier campaign and its own rules.
		var legacy := _progress.snapshot(&"chapter1.r26").is_empty() and not _progress.snapshot(&"chapter1.adventure").is_empty()
		get_tree().change_scene_to_file("res://scenes/Chapter.tscn" if legacy else "res://scenes/Violet.tscn")
	elif _progress.story_flag(&"prologue.completed"):
		if _progress.story_flag(&"prologue.announcement_reached"):
			get_tree().change_scene_to_file(PROLOGUE_SCENE)
			return
		var destination := StringName(_progress.session_location().get("destination_id", ""))
		get_tree().change_scene_to_file(GAME_SCENE if destination == &"old_sluice" else "res://scenes/RahnCrossing.tscn")
	else:
		# Profiles already in the cyan/green/yellow lessons retain their room
		# and document transaction. A fresh profile starts in Astarim's house.
		var previous: bool = _progress.snapshot(&"prologue.voyage").is_empty() and int(_progress.progress_value(&"prologue.room", -1)) >= 0
		get_tree().change_scene_to_file(PROLOGUE_SCENE if previous else "res://scenes/PrologueVoyage.tscn")


func _request_delete(slot_index: int) -> void:
	_pending_delete_slot = slot_index
	_delete_dialog.dialog_text = "%s %d\n%s" % [TEXT["slot"][_language()], slot_index, TEXT["delete_prompt"][_language()]]
	_delete_dialog.popup_centered(Vector2i(460, 174))
	_delete_dialog.get_cancel_button().grab_focus()


func _delete_canceled() -> void:
	if _pending_delete_slot > 0:
		_delete_buttons[_pending_delete_slot - 1].grab_focus()
	_pending_delete_slot = 0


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
