class_name GameContentCatalog
extends RefCounted

const DEFAULT_DESTINATION := &"old_sluice"
const DESTINATIONS := {
	&"old_sluice": preload("res://scenes/dungeons/OldSluice.tscn"),
}


static func default_destination() -> StringName:
	return DEFAULT_DESTINATION


static func has_destination(destination_id: StringName) -> bool:
	return DESTINATIONS.has(destination_id)


static func scene(destination_id: StringName) -> PackedScene:
	return DESTINATIONS.get(destination_id) as PackedScene
