class_name ResonatorBlueprint
extends RefCounted

const VERTEX_COUNT := 3
const EDGES := [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 0)]

var _vertex_instance_ids: Array[StringName] = [&"", &"", &""]
var _edge_item_ids: Array[StringName] = [&"", &"", &""]
var prying_tool_instance_id: StringName = &""
var global_modifier_item_id: StringName = &""


func set_vertex(vertex_index: int, instance_id: StringName) -> void:
	assert(vertex_index >= 0 and vertex_index < VERTEX_COUNT)
	_vertex_instance_ids[vertex_index] = instance_id


func vertex_instance_id(vertex_index: int) -> StringName:
	assert(vertex_index >= 0 and vertex_index < VERTEX_COUNT)
	return _vertex_instance_ids[vertex_index]


func set_edge_item(edge_index: int, item_id: StringName) -> void:
	assert(edge_index >= 0 and edge_index < EDGES.size())
	_edge_item_ids[edge_index] = item_id


func edge_item_id(edge_index: int) -> StringName:
	assert(edge_index >= 0 and edge_index < EDGES.size())
	return _edge_item_ids[edge_index]


func edge_vertices(edge_index: int) -> Vector2i:
	assert(edge_index >= 0 and edge_index < EDGES.size())
	return EDGES[edge_index]


func serialize() -> Dictionary:
	return {
		"vertex_instance_ids": _vertex_instance_ids.duplicate(),
		"edge_item_ids": _edge_item_ids.duplicate(),
		"prying_tool_instance_id": prying_tool_instance_id,
		"global_modifier_item_id": global_modifier_item_id,
	}
