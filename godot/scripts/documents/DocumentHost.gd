class_name DocumentHost
extends RefCounted

const BLUEPRINT_DOCUMENT_SCRIPT := preload("res://scripts/documents/BlueprintDocument.gd")
const MAP_DOCUMENT_SCRIPT := preload("res://scripts/documents/MapDocument.gd")

var is_open := false
var document_id: StringName = &""
var blueprint = BLUEPRINT_DOCUMENT_SCRIPT.new()
var map = MAP_DOCUMENT_SCRIPT.new()


func open(id: StringName) -> bool:
	if is_open:
		return false
	is_open = true
	document_id = id
	return true


func close() -> StringName:
	var closed_id := document_id
	is_open = false
	document_id = &""
	return closed_id


func reset() -> void:
	is_open = false
	document_id = &""
	map.target_required = false
	blueprint.require_placement(false)
