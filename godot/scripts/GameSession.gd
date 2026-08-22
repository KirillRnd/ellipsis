class_name GameSession
extends Node

const CONTENT_CATALOG := preload("res://scripts/content/GameContentCatalog.gd")

@onready var content_host: Node = $ContentHost

var active_content: Node
var active_destination_id: StringName = &""


func _ready() -> void:
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if settings != null:
		settings.map_destination_selected.connect(_on_map_destination_selected)
	var progress := get_node_or_null("/root/Progress") as ProgressState
	var destination_id: StringName = CONTENT_CATALOG.default_destination()
	var route := {}
	if progress != null:
		var location := progress.session_location()
		destination_id = StringName(location.get("destination_id", CONTENT_CATALOG.default_destination()))
		if destination_id.is_empty():
			destination_id = CONTENT_CATALOG.default_destination()
		if not CONTENT_CATALOG.has_destination(destination_id):
			destination_id = CONTENT_CATALOG.default_destination()
		if not StringName(location.get("entry_point", &"")).is_empty():
			route = MapDocument.new().destination(destination_id)
			route["entry_point"] = StringName(location["entry_point"])
	open_destination(destination_id, route)


func open_destination(destination_id: StringName, destination: Dictionary = {}) -> bool:
	if not CONTENT_CATALOG.has_destination(destination_id):
		push_error("Unknown game destination: %s" % destination_id)
		return false
	var route := destination.duplicate(true)
	if route.is_empty():
		route = MapDocument.new().destination(destination_id)
	var entry_point := StringName(route.get("entry_point", &""))
	var progress := get_node_or_null("/root/Progress") as ProgressState
	if is_instance_valid(active_content) and progress != null:
		progress.commit_scene()
	_replace_content(CONTENT_CATALOG.scene(destination_id), entry_point)
	active_destination_id = destination_id
	if progress != null:
		progress.set_progress_value(&"map.last_destination", destination_id)
	return true


func _replace_content(scene: PackedScene, entry_point: StringName) -> void:
	if is_instance_valid(active_content):
		active_content.free()
	active_content = scene.instantiate()
	if active_content.has_signal("checkpoint_reached"):
		active_content.connect("checkpoint_reached", _on_checkpoint_reached)
	if active_content.has_method("configure_route"):
		active_content.configure_route(entry_point)
	content_host.add_child(active_content)


func _on_checkpoint_reached(destination_id: StringName, entry_point: StringName, scene_id: StringName) -> void:
	var progress := get_node_or_null("/root/Progress") as ProgressState
	if progress != null:
		progress.set_session_location(destination_id, entry_point, scene_id)


func _on_map_destination_selected(destination_id: StringName, destination: Dictionary) -> void:
	var target_scene := String(destination.get("target_scene", ""))
	if CONTENT_CATALOG.has_destination(destination_id):
		open_destination(destination_id, destination)
	elif not target_scene.is_empty():
		get_tree().change_scene_to_file(target_scene)
