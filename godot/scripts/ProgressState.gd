class_name ProgressState
extends Node

signal interface_documents_changed(blueprint_unlocked: bool, map_unlocked: bool)
signal active_slot_changed(slot_index: int)
signal slots_changed

const SAVE_PATH := "user://savegame.cfg"
const SLOT_COUNT := 4
const SAVE_VERSION := 3
const R26 := preload("res://scripts/chapter/r26/ChapterR26.gd")
const SAVE_MAPS := ["interface_documents", "tutorial_flags", "story_flags", "progress_values", "snapshots", "session"]
const PROLOGUE_COMPLETION_UNITS := 14
const TOTAL_COMPLETION_UNITS := 22
const DEFAULT_SESSION := {
	"destination_id": &"",
	"entry_point": &"",
	"scene_id": &"",
}

var persistence_enabled := true
var save_directory := "user://"
var active_slot := 0
var _completion_units := 0
var _play_time_seconds := 0.0
var _dirty := false
var _interface_documents := {
	"blueprint": false,
	"map": false,
}
var _tutorial_flags: Dictionary = {}
var _story_flags: Dictionary = {}
var _progress_values: Dictionary = {}
var _snapshots: Dictionary = {}
var _session: Dictionary = DEFAULT_SESSION.duplicate(true)


func _ready() -> void:
	_migrate_legacy_save()


func _process(delta: float) -> void:
	if active_slot <= 0 or get_tree().paused:
		return
	_play_time_seconds += delta
	_dirty = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		commit_for_exit()


func unlock_blueprint() -> void:
	_set_document_unlocked("blueprint", true)


func unlock_map() -> void:
	_set_document_unlocked("map", true)


func is_blueprint_unlocked() -> bool:
	return bool(_interface_documents.get("blueprint", false))


func is_map_unlocked() -> bool:
	return bool(_interface_documents.get("map", false))


func mark_tutorial_completed(tutorial_id: StringName) -> void:
	if bool(_tutorial_flags.get(tutorial_id, false)):
		return
	_tutorial_flags[tutorial_id] = true
	_dirty = true


func is_tutorial_completed(tutorial_id: StringName) -> bool:
	return bool(_tutorial_flags.get(tutorial_id, false))


func set_story_flag(flag_id: StringName, value: bool = true) -> void:
	if bool(_story_flags.get(flag_id, false)) == value:
		return
	_story_flags[flag_id] = value
	_dirty = true


func story_flag(flag_id: StringName) -> bool:
	return bool(_story_flags.get(flag_id, false))


func set_progress_value(value_id: StringName, value) -> void:
	if _progress_values.get(value_id) == value:
		return
	_progress_values[value_id] = value
	_dirty = true


func progress_value(value_id: StringName, fallback = null):
	return _progress_values.get(value_id, fallback)


func set_snapshot(snapshot_id: StringName, data: Dictionary) -> void:
	_snapshots[snapshot_id] = data.duplicate(true)
	_dirty = true


func snapshot(snapshot_id: StringName) -> Dictionary:
	return _snapshots.get(snapshot_id, {}).duplicate(true)


func set_session_location(destination_id: StringName, entry_point: StringName, scene_id: StringName = &"") -> void:
	var next := {
		"destination_id": destination_id,
		"entry_point": entry_point,
		"scene_id": scene_id,
	}
	if _session == next:
		return
	_session = next
	_dirty = true


func session_location() -> Dictionary:
	return _session.duplicate(true)


func set_completion_units(completed_units: int) -> void:
	var next := clampi(completed_units, 0, TOTAL_COMPLETION_UNITS)
	if _completion_units == next:
		return
	_completion_units = next
	_dirty = true


func completion_percent() -> int:
	return _story_percent(_completion_units, _snapshots)


# Старые слоты хранят 14 единиц пролога и 8 единиц главы. Оставляем
# этот формат на диске. В игре и списке профилей показываем путь по
# основному сюжету. Возврат по Карте и пропущенные дела его не уменьшают.
static func _story_percent(units: int, snapshots: Dictionary) -> int:
	if snapshots.has(&"chapter1.r26"):
		if units >= TOTAL_COMPLETION_UNITS:
			return 100
		var facts = snapshots[&"chapter1.r26"].get("world", {}).get("facts", [])
		if not facts is Array:
			return 0
		for mark in [["clear:d09/B1", 98], ["visited:d09/entry", 94], ["result:S1.3", 91],
				["visited:d08/A1", 88], ["fight:o", 88], ["flag:ready", 85]]:
			if mark[0] in facts:
				return mark[1]
		if "visited:hub" in facts:
			var blue := 65 if "step:S2.2/J1" in facts else 60
			for road in ["cross:W", "cross:N", "cross:E"]:
				if road in facts: blue += 5
			return blue
		for mark in [["visited:town", 55], ["visited:gates", 51], ["visited:camp", 46],
				["visited:beacon", 42], ["visited:d02/entry", 37], ["visited:vh", 30],
				["visited:shore", 25]]:
			if mark[0] in facts:
				return mark[1]
		return 20
	if snapshots.has(&"prologue.voyage"):
		return roundi(20.0 * clampi(units, 0, PROLOGUE_COMPLETION_UNITS) / PROLOGUE_COMPLETION_UNITS)
	return roundi(100.0 * clampi(units, 0, TOTAL_COMPLETION_UNITS) / TOTAL_COMPLETION_UNITS)


func play_time_seconds() -> float:
	return _play_time_seconds


func serialize() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"interface_documents": _interface_documents.duplicate(true),
		"tutorial_flags": _tutorial_flags.duplicate(true),
		"story_flags": _story_flags.duplicate(true),
		"progress_values": _progress_values.duplicate(true),
		"snapshots": _snapshots.duplicate(true),
		"session": _session.duplicate(true),
		"completion_units": _completion_units,
		"play_time_seconds": _play_time_seconds,
	}


func restore(data: Dictionary, write_to_disk: bool = false) -> void:
	var documents = data.get("interface_documents", {})
	_interface_documents = {
		"blueprint": bool(documents.get("blueprint", false)),
		"map": bool(documents.get("map", false)),
	}
	_tutorial_flags = data.get("tutorial_flags", {}).duplicate(true)
	_story_flags = data.get("story_flags", {}).duplicate(true)
	_progress_values = data.get("progress_values", {}).duplicate(true)
	_snapshots = data.get("snapshots", {}).duplicate(true)
	var stored_session = data.get("session", {})
	_session = DEFAULT_SESSION.duplicate(true)
	if stored_session is Dictionary:
		_session["destination_id"] = StringName(stored_session.get("destination_id", &""))
		_session["entry_point"] = StringName(stored_session.get("entry_point", &""))
		_session["scene_id"] = StringName(stored_session.get("scene_id", &""))
	_completion_units = clampi(int(data.get("completion_units", 0)), 0, TOTAL_COMPLETION_UNITS)
	_play_time_seconds = maxf(0.0, float(data.get("play_time_seconds", 0.0)))
	_dirty = true
	interface_documents_changed.emit(is_blueprint_unlocked(), is_map_unlocked())
	if write_to_disk:
		save_to_disk()


func reset_for_new_game(write_to_disk: bool = true) -> void:
	restore({}, false)
	if write_to_disk:
		save_to_disk()


func create_slot(slot_index: int) -> Error:
	if not _valid_slot(slot_index):
		return ERR_INVALID_PARAMETER
	# Explicit restarts may replace a supported profile, never an unreadable
	# save or the only backup left by an interrupted file replacement.
	var path := slot_save_path(slot_index)
	if persistence_enabled and _slot_occupied(path):
		var validation := _read_profile(ConfigFile.new(), path)
		if validation != OK:
			return validation
	active_slot = slot_index
	reset_for_new_game(false)
	_dirty = true
	var error := save_to_disk()
	if error == OK:
		active_slot_changed.emit(active_slot)
		slots_changed.emit()
	return error


func activate_slot(slot_index: int) -> Error:
	if not _valid_slot(slot_index):
		return ERR_INVALID_PARAMETER
	var path := slot_save_path(slot_index)
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var previous_slot := active_slot
	active_slot = slot_index
	var error := load_from_disk(path)
	if error != OK:
		active_slot = previous_slot
		return error
	_dirty = false
	active_slot_changed.emit(active_slot)
	return OK


func deactivate_slot(save_before_deactivate: bool = true) -> Error:
	var error := OK
	if save_before_deactivate and active_slot > 0:
		error = commit_for_exit()
	active_slot = 0
	reset_for_new_game(false)
	_dirty = false
	active_slot_changed.emit(active_slot)
	return error


func delete_slot(slot_index: int) -> Error:
	if not _valid_slot(slot_index):
		return ERR_INVALID_PARAMETER
	if active_slot == slot_index:
		deactivate_slot(false)
	var absolute_path := ProjectSettings.globalize_path(slot_save_path(slot_index))
	var error := OK
	if FileAccess.file_exists(absolute_path):
		error = DirAccess.remove_absolute(absolute_path)
	var backup_path := absolute_path + ".bak"
	if FileAccess.file_exists(backup_path):
		DirAccess.remove_absolute(backup_path)
	if error == OK:
		slots_changed.emit()
	return error


func slot_metadata(slot_index: int) -> Dictionary:
	var empty := {
		"slot_index": slot_index,
		"exists": false,
		"completion_percent": 0,
		"play_time_seconds": 0.0,
		"error": OK,
	}
	if not _valid_slot(slot_index):
		return empty
	var path := slot_save_path(slot_index)
	if not _slot_occupied(path):
		return empty
	empty.exists = true
	var config := ConfigFile.new()
	empty.error = _read_profile(config, path, false)
	if empty.error != OK:
		return empty
	var units := int(config.get_value("metadata", "completion_units", -1))
	if units < 0:
		units = _legacy_completion_units(config)
	return {
		"slot_index": slot_index,
		"exists": true,
		"error": OK,
		"completion_percent": _story_percent(units, config.get_value("save", "snapshots", {})),
		"play_time_seconds": maxf(0.0, float(config.get_value("metadata", "play_time_seconds", 0.0))),
	}


func slot_save_path(slot_index: int) -> String:
	return save_directory.path_join("savegame_%d.cfg" % slot_index)


func _slot_occupied(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


func commit_scene() -> Error:
	if active_slot <= 0:
		return OK
	return save_to_disk()


func commit_for_exit() -> Error:
	if active_slot <= 0:
		return OK
	return save_to_disk()


func save_to_disk(path: String = "") -> Error:
	if not persistence_enabled:
		return OK
	var target_path := path
	if target_path.is_empty():
		if active_slot <= 0:
			return ERR_UNCONFIGURED
		target_path = slot_save_path(active_slot)
	var config := ConfigFile.new()
	var data := serialize()
	config.set_value("save", "version", data["version"])
	config.set_value("save", "interface_documents", data["interface_documents"])
	config.set_value("save", "tutorial_flags", data["tutorial_flags"])
	config.set_value("save", "story_flags", data["story_flags"])
	config.set_value("save", "progress_values", data["progress_values"])
	config.set_value("save", "snapshots", data["snapshots"])
	config.set_value("save", "session", data["session"])
	config.set_value("metadata", "completion_units", data["completion_units"])
	config.set_value("metadata", "play_time_seconds", data["play_time_seconds"])
	var error := _save_config_atomic(config, target_path)
	if error == OK:
		_dirty = false
		if path.is_empty():
			slots_changed.emit()
	return error


func load_from_disk(path: String = "") -> Error:
	if not persistence_enabled:
		return OK
	var target_path := path
	if target_path.is_empty():
		if active_slot <= 0:
			return ERR_UNCONFIGURED
		target_path = slot_save_path(active_slot)
	var config := ConfigFile.new()
	var error := _read_profile(config, target_path)
	if error != OK:
		return error
	restore({
		"version": int(config.get_value("save", "version", 0)),
		"interface_documents": config.get_value("save", "interface_documents", {}),
		"tutorial_flags": config.get_value("save", "tutorial_flags", {}),
		"story_flags": config.get_value("save", "story_flags", {}),
		"progress_values": config.get_value("save", "progress_values", {}),
		"snapshots": config.get_value("save", "snapshots", {}),
		"session": config.get_value("save", "session", {}),
		"completion_units": int(config.get_value("metadata", "completion_units", _legacy_completion_units(config))),
		"play_time_seconds": float(config.get_value("metadata", "play_time_seconds", 0.0)),
	})
	_dirty = false
	return OK


## Check the file before restore() publishes changes to the rest of the game.
## Browsing the slots only reads the header. Opening one also validates the
## chapter against its actual locations, facts, equipment and arena rules.
func _read_profile(config: ConfigFile, path: String, check_world := true) -> Error:
	var error := config.load(path)
	if error != OK:
		return error
	var version = config.get_value("save", "version", 0)
	if not version is int or version < 0:
		return ERR_FILE_CORRUPT
	if version > SAVE_VERSION:
		return ERR_FILE_UNRECOGNIZED
	# The original single-file format predates some sections and metadata.
	var found := false
	for key in SAVE_MAPS:
		if not config.has_section_key("save", key):
			if version == SAVE_VERSION:
				return ERR_FILE_CORRUPT
			continue
		found = true
		if not config.get_value("save", key) is Dictionary:
			return ERR_FILE_CORRUPT
	if not found:
		return ERR_FILE_CORRUPT
	for field in ["completion_units", "play_time_seconds"]:
		if typeof(config.get_value("metadata", field, 0)) not in [TYPE_INT, TYPE_FLOAT]:
			return ERR_FILE_CORRUPT
	var session: Dictionary = config.get_value("save", "session", {})
	for key in DEFAULT_SESSION:
		if typeof(session.get(key, "")) not in [TYPE_STRING, TYPE_STRING_NAME]:
			return ERR_FILE_CORRUPT
	var snapshots: Dictionary = config.get_value("save", "snapshots", {})
	for key in snapshots:
		if not snapshots[key] is Dictionary:
			return ERR_FILE_CORRUPT
	if not snapshots.has(&"chapter1.r26"):
		# The handoff from the prologue precedes the first autosave on shore.
		if str(session.get("destination_id", "")) == "chapter_one" and snapshots.get(&"chapter1.adventure", {}).is_empty() \
				and str(session.get("scene_id", "")) not in ["bank", "crash"]:
			return ERR_FILE_CORRUPT
		return OK
	var chapter: Dictionary = snapshots[&"chapter1.r26"]
	if not chapter.get("world") is Dictionary:
		return ERR_FILE_CORRUPT
	var schema = chapter.world.get("schema")
	if typeof(schema) not in [TYPE_INT, TYPE_FLOAT]:
		return ERR_FILE_CORRUPT
	if schema != 1 and schema != R26.SAVE_VERSION:
		return ERR_FILE_UNRECOGNIZED
	if check_world:
		var flags: Dictionary = config.get_value("save", "story_flags", {})
		var world := R26.new()
		if not world.load_data(R26.DATA, bool(flags.get(&"voyage.crash", false))):
			return ERR_FILE_CANT_READ
		if not world.restore_state(chapter.world):
			return ERR_FILE_CORRUPT
	return OK


static func format_play_time(seconds: float) -> String:
	var total_seconds := maxi(0, floori(seconds))
	var hours := total_seconds / 3600
	var minutes := (total_seconds % 3600) / 60
	var remaining_seconds := total_seconds % 60
	return "%02d:%02d:%02d" % [hours, minutes, remaining_seconds]


func _set_document_unlocked(document_id: String, unlocked: bool) -> void:
	if bool(_interface_documents.get(document_id, false)) == unlocked:
		return
	_interface_documents[document_id] = unlocked
	_dirty = true
	interface_documents_changed.emit(is_blueprint_unlocked(), is_map_unlocked())


func _valid_slot(slot_index: int) -> bool:
	return slot_index >= 1 and slot_index <= SLOT_COUNT


func _save_config_atomic(config: ConfigFile, path: String) -> Error:
	var absolute_path := ProjectSettings.globalize_path(path)
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute_path.get_base_dir())
	if directory_error != OK:
		return directory_error
	var temporary_path := absolute_path + ".tmp"
	var error := config.save(temporary_path)
	if error != OK:
		return error
	if FileAccess.file_exists(absolute_path):
		var backup_path := absolute_path + ".bak"
		if FileAccess.file_exists(backup_path):
			error = DirAccess.remove_absolute(backup_path)
			if error != OK:
				DirAccess.remove_absolute(temporary_path)
				return error
		error = DirAccess.copy_absolute(absolute_path, backup_path)
		if error != OK:
			DirAccess.remove_absolute(temporary_path)
			return error
		error = DirAccess.remove_absolute(absolute_path)
		if error != OK:
			DirAccess.remove_absolute(temporary_path)
			return error
	return DirAccess.rename_absolute(temporary_path, absolute_path)


func _migrate_legacy_save() -> void:
	if save_directory != "user://" or not persistence_enabled:
		return
	if _slot_occupied(slot_save_path(1)) or not FileAccess.file_exists(SAVE_PATH):
		return
	var config := ConfigFile.new()
	if _read_profile(config, SAVE_PATH) != OK:
		return
	config.set_value("metadata", "completion_units", _legacy_completion_units(config))
	config.set_value("metadata", "play_time_seconds", 0.0)
	if _save_config_atomic(config, slot_save_path(1)) == OK:
		slots_changed.emit()


func _legacy_completion_units(config: ConfigFile) -> int:
	var story_flags: Dictionary = config.get_value("save", "story_flags", {})
	if bool(story_flags.get(&"old_sluice.completed", false)):
		return TOTAL_COMPLETION_UNITS
	var progress_values: Dictionary = config.get_value("save", "progress_values", {})
	if bool(story_flags.get(&"prologue.completed", false)):
		var session: Dictionary = config.get_value("save", "session", {})
		var scene_id := String(session.get("scene_id", ""))
		if scene_id.begins_with("5."):
			return clampi(13 + int(scene_id.get_slice(".", 1)), 14, TOTAL_COMPLETION_UNITS - 1)
		return 14
	return clampi(int(progress_values.get(&"prologue.room", 0)), 0, 13)
