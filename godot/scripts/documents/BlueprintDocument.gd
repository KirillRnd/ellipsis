class_name BlueprintDocument
extends RefCounted

var placement_required := false
var required_instance_ids: Array[StringName] = []
var required_vertex := -1
var vertex_instance_ids: Array[StringName] = [&"", &"", &""]


func require_placement(required: bool) -> void:
	placement_required = required
	if not required:
		required_instance_ids.clear()
		required_vertex = -1


func require_instances(instance_ids: Array[StringName], vertex: int = -1) -> void:
	placement_required = not instance_ids.is_empty()
	required_instance_ids = instance_ids.duplicate()
	required_vertex = vertex


func restore_vertex_ids(saved_vertices: Array) -> void:
	vertex_instance_ids.clear()
	for value in saved_vertices:
		vertex_instance_ids.append(StringName(value))
	while vertex_instance_ids.size() < 3:
		vertex_instance_ids.append(&"")
	if vertex_instance_ids.size() > 3:
		vertex_instance_ids.resize(3)


func layout_complete() -> bool:
	if required_instance_ids.is_empty():
		return not placement_required
	for instance_id in required_instance_ids:
		if not vertex_instance_ids.has(instance_id):
			return false
	if required_vertex >= 0:
		return required_vertex < vertex_instance_ids.size() and vertex_instance_ids[required_vertex] in required_instance_ids
	return true
