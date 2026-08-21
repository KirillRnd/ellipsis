class_name SettingsRuntime
extends RefCounted

const SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_LANGUAGE := "ru"
const SUPPORTED_LANGUAGES := ["ru", "en"]
const INPUT_LAYOUT_VERSION := 2

var current_language := DEFAULT_LANGUAGE
var sfx_volume := 100.0
var music_volume := 100.0
var fullscreen := false
var sfx_base_db := 0.0
var music_base_db := 0.0
var default_input_events := {}
var rebindable_actions: Array[StringName] = []


func initialize(actions: Array[StringName]) -> void:
	rebindable_actions = actions.duplicate()
	_capture_editor_bus_levels()
	_capture_default_input_events()
	_load()


func apply() -> void:
	TranslationServer.set_locale(current_language)
	apply_fullscreen()
	apply_bus_volume(&"SFX", sfx_base_db, sfx_volume)
	apply_bus_volume(&"Music", music_base_db, music_volume)


func normalize_language(language: String) -> String:
	var normalized := language.to_lower()
	return normalized if normalized in SUPPORTED_LANGUAGES else DEFAULT_LANGUAGE


func apply_fullscreen() -> void:
	if DisplayServer.get_name().to_lower() == "headless":
		return
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)


func apply_bus_volume(bus_name: StringName, base_db: float, value: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	var normalized := clampf(value / 100.0, 0.0, 1.0)
	AudioServer.set_bus_mute(bus_index, normalized <= 0.0001)
	if normalized > 0.0001:
		AudioServer.set_bus_volume_db(bus_index, base_db + linear_to_db(normalized))


func save() -> void:
	var config := ConfigFile.new()
	config.set_value("general", "language", current_language)
	config.set_value("general", "input_layout_version", INPUT_LAYOUT_VERSION)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("audio", "music_volume", music_volume)
	for action in rebindable_actions:
		if InputMap.has_action(action):
			config.set_value("input", str(action), InputMap.action_get_events(action))
	config.save(SETTINGS_PATH)


func _capture_editor_bus_levels() -> void:
	var sfx_index := AudioServer.get_bus_index(&"SFX")
	if sfx_index >= 0:
		sfx_base_db = AudioServer.get_bus_volume_db(sfx_index)
	var music_index := AudioServer.get_bus_index(&"Music")
	if music_index >= 0:
		music_base_db = AudioServer.get_bus_volume_db(music_index)


func _capture_default_input_events() -> void:
	default_input_events.clear()
	for action in rebindable_actions:
		if not InputMap.has_action(action):
			continue
		var copies: Array[InputEvent] = []
		for event in InputMap.action_get_events(action):
			copies.append(event.duplicate(true))
		default_input_events[action] = copies


func _load() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	current_language = normalize_language(str(config.get_value("general", "language", DEFAULT_LANGUAGE)))
	fullscreen = bool(config.get_value("display", "fullscreen", false))
	sfx_volume = clampf(float(config.get_value("audio", "sfx_volume", 100.0)), 0.0, 100.0)
	music_volume = clampf(float(config.get_value("audio", "music_volume", 100.0)), 0.0, 100.0)
	var migrate_legacy_controls := (
		int(config.get_value("general", "input_layout_version", 1)) < INPUT_LAYOUT_VERSION
		and _stored_action_is_mouse_button(config, &"crossbar", MOUSE_BUTTON_LEFT)
		and _stored_action_is_key(config, &"place_resonator", KEY_E)
		and _stored_action_is_mouse_button(config, &"resonator_volley", MOUSE_BUTTON_RIGHT)
	)
	for action in rebindable_actions:
		if not InputMap.has_action(action) or not config.has_section_key("input", str(action)):
			continue
		if migrate_legacy_controls and action in [&"crossbar", &"place_resonator", &"resonator_volley"]:
			continue
		var stored_events = config.get_value("input", str(action), [])
		if stored_events is Array:
			InputMap.action_erase_events(action)
			for event in stored_events:
				if event is InputEvent:
					InputMap.action_add_event(action, event)
	if migrate_legacy_controls:
		save()


func _stored_action_is_key(config: ConfigFile, action: StringName, keycode: Key) -> bool:
	var events = config.get_value("input", str(action), [])
	return events is Array and events.size() == 1 and events[0] is InputEventKey and events[0].keycode == keycode


func _stored_action_is_mouse_button(config: ConfigFile, action: StringName, button: MouseButton) -> bool:
	var events = config.get_value("input", str(action), [])
	return events is Array and events.size() == 1 and events[0] is InputEventMouseButton and events[0].button_index == button
