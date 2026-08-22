class_name ProgressState
extends Node

signal interface_documents_changed(blueprint_unlocked: bool, map_unlocked: bool)

const SAVE_PATH := "user://savegame.cfg"
const SAVE_VERSION := 2
const DEFAULT_SESSION := {
	"destination_id": &"",
	"entry_point": &"",
	"scene_id": &"",
}

var persistence_enabled := true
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
	load_from_disk()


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
	save_to_disk()


func is_tutorial_completed(tutorial_id: StringName) -> bool:
	return bool(_tutorial_flags.get(tutorial_id, false))


func set_story_flag(flag_id: StringName, value: bool = true) -> void:
	if bool(_story_flags.get(flag_id, false)) == value:
		return
	_story_flags[flag_id] = value
	save_to_disk()


func story_flag(flag_id: StringName) -> bool:
	return bool(_story_flags.get(flag_id, false))


func set_progress_value(value_id: StringName, value) -> void:
	if _progress_values.get(value_id) == value:
		return
	_progress_values[value_id] = value
	save_to_disk()


func progress_value(value_id: StringName, fallback = null):
	return _progress_values.get(value_id, fallback)


func set_snapshot(snapshot_id: StringName, data: Dictionary) -> void:
	_snapshots[snapshot_id] = data.duplicate(true)
	save_to_disk()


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
	save_to_disk()


func session_location() -> Dictionary:
	return _session.duplicate(true)


func serialize() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"interface_documents": _interface_documents.duplicate(true),
		"tutorial_flags": _tutorial_flags.duplicate(true),
		"story_flags": _story_flags.duplicate(true),
		"progress_values": _progress_values.duplicate(true),
		"snapshots": _snapshots.duplicate(true),
		"session": _session.duplicate(true),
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
	interface_documents_changed.emit(is_blueprint_unlocked(), is_map_unlocked())
	if write_to_disk:
		save_to_disk()


func reset_for_new_game(write_to_disk: bool = true) -> void:
	restore({}, write_to_disk)


func save_to_disk(path: String = SAVE_PATH) -> Error:
	if not persistence_enabled:
		return OK
	var config := ConfigFile.new()
	var data := serialize()
	config.set_value("save", "version", data["version"])
	config.set_value("save", "interface_documents", data["interface_documents"])
	config.set_value("save", "tutorial_flags", data["tutorial_flags"])
	config.set_value("save", "story_flags", data["story_flags"])
	config.set_value("save", "progress_values", data["progress_values"])
	config.set_value("save", "snapshots", data["snapshots"])
	config.set_value("save", "session", data["session"])
	return config.save(path)


func load_from_disk(path: String = SAVE_PATH) -> Error:
	if not persistence_enabled:
		return OK
	var config := ConfigFile.new()
	var error := config.load(path)
	if error == ERR_FILE_NOT_FOUND:
		return OK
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
	})
	return OK


func _set_document_unlocked(document_id: String, unlocked: bool) -> void:
	if bool(_interface_documents.get(document_id, false)) == unlocked:
		return
	_interface_documents[document_id] = unlocked
	interface_documents_changed.emit(is_blueprint_unlocked(), is_map_unlocked())
	save_to_disk()
