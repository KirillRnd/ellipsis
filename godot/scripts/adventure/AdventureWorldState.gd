class_name AdventureWorldState
extends RefCounted

var _scenes: Dictionary = {}
var _story_items: Dictionary = {}
var _secrets: Dictionary = {}


func item_state(scene_id: StringName, item_id: StringName, fallback: StringName = &"default") -> StringName:
	return StringName(_item_record_readonly(scene_id, item_id).get("state", fallback))


func set_item_state(scene_id: StringName, item_id: StringName, state: StringName) -> void:
	_item_record(scene_id, item_id)["state"] = state


func item_enabled(scene_id: StringName, item_id: StringName, fallback: bool = true) -> bool:
	return bool(_item_record_readonly(scene_id, item_id).get("enabled", fallback))


func set_item_enabled(scene_id: StringName, item_id: StringName, enabled: bool) -> void:
	_item_record(scene_id, item_id)["enabled"] = enabled


func item_visible(scene_id: StringName, item_id: StringName, fallback: bool = true) -> bool:
	return bool(_item_record_readonly(scene_id, item_id).get("visible", fallback))


func set_item_visible(scene_id: StringName, item_id: StringName, is_visible: bool) -> void:
	_item_record(scene_id, item_id)["visible"] = is_visible


func scene_state(scene_id: StringName) -> Dictionary:
	return _scenes.get(scene_id, {}).duplicate(true)


func acquire_story_item(item_id: StringName) -> void:
	_story_items[item_id] = true


func has_story_item(item_id: StringName) -> bool:
	return bool(_story_items.get(item_id, false))


func discover_secret(secret_id: StringName) -> void:
	_secrets[secret_id] = true


func has_discovered_secret(secret_id: StringName) -> bool:
	return bool(_secrets.get(secret_id, false))


func serialize() -> Dictionary:
	return {
		"scenes": _scenes.duplicate(true),
		"story_items": _story_items.duplicate(true),
		"secrets": _secrets.duplicate(true),
	}


func restore(data: Dictionary) -> void:
	if data.has("scenes"):
		_scenes = data.get("scenes", {}).duplicate(true)
		_story_items = data.get("story_items", {}).duplicate(true)
		_secrets = data.get("secrets", {}).duplicate(true)
	else:
		# Backward compatibility with the original scene-only snapshot format.
		_scenes = data.duplicate(true)
		_story_items.clear()
		_secrets.clear()


func _item_record(scene_id: StringName, item_id: StringName) -> Dictionary:
	if not _scenes.has(scene_id):
		_scenes[scene_id] = {}
	if not _scenes[scene_id].has(item_id):
		_scenes[scene_id][item_id] = {}
	elif typeof(_scenes[scene_id][item_id]) != TYPE_DICTIONARY:
		_scenes[scene_id][item_id] = {"state": _scenes[scene_id][item_id]}
	return _scenes[scene_id][item_id]


func _item_record_readonly(scene_id: StringName, item_id: StringName) -> Dictionary:
	var stored = _scenes.get(scene_id, {}).get(item_id, {})
	if typeof(stored) == TYPE_DICTIONARY:
		return stored
	return {"state": stored}
