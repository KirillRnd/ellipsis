class_name ResonatorPlacementQueue
extends RefCounted

var limit: int
var _entries: Array[Dictionary] = []


func _init(queue_limit: int = ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT) -> void:
	assert(queue_limit > 0, "A placement FIFO requires a positive limit.")
	limit = queue_limit


func place(instance: ResonatorInstance, source_id: int, position: Vector2, front_angle: float) -> Dictionary:
	assert(instance != null, "A placement FIFO stores physical Resonator instances.")
	for entry in _entries:
		var placed_instance: ResonatorInstance = entry["instance"]
		assert(placed_instance.resonator_instance_id != instance.resonator_instance_id, "One physical Resonator instance cannot occupy two placements.")
	var removed := {}
	if _entries.size() >= limit:
		removed = _entries.pop_front()
		var removed_instance: ResonatorInstance = removed["instance"]
		removed_instance.set_ownership(ResonatorInstance.OwnershipState.INVENTORY)
	instance.set_ownership(ResonatorInstance.OwnershipState.PLACED)
	_entries.append({
		"instance": instance,
		"source_id": source_id,
		"position": position,
		"front_angle": front_angle,
	})
	return removed


func remove_newest() -> Dictionary:
	if _entries.is_empty():
		return {}
	var removed: Dictionary = _entries.pop_back()
	var instance: ResonatorInstance = removed["instance"]
	instance.set_ownership(ResonatorInstance.OwnershipState.INVENTORY)
	return removed


func remove_instance(instance_id: StringName) -> Dictionary:
	for index in range(_entries.size()):
		var instance: ResonatorInstance = _entries[index]["instance"]
		if instance.resonator_instance_id != instance_id:
			continue
		var removed: Dictionary = _entries[index]
		_entries.remove_at(index)
		instance.set_ownership(ResonatorInstance.OwnershipState.INVENTORY)
		return removed
	return {}


func clear() -> void:
	for entry in _entries:
		var instance: ResonatorInstance = entry["instance"]
		instance.set_ownership(ResonatorInstance.OwnershipState.INVENTORY)
	_entries.clear()


func entries() -> Array[Dictionary]:
	return _entries.duplicate()


func instances() -> Array[ResonatorInstance]:
	var result: Array[ResonatorInstance] = []
	for entry in _entries:
		result.append(entry["instance"])
	return result


func size() -> int:
	return _entries.size()


func is_empty() -> bool:
	return _entries.is_empty()


func replacement_instance_id() -> StringName:
	if _entries.size() < limit:
		return &""
	var instance: ResonatorInstance = _entries[0]["instance"]
	return instance.resonator_instance_id
