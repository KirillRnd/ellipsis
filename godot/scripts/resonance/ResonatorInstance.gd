class_name ResonatorInstance
extends RefCounted

enum OwnershipState {
	WORLD,
	INVENTORY,
	BLUEPRINT,
	PLACED,
}

var resonator_instance_id: StringName
var color_index: int
var visual_variant_id: StringName
var ownership_state: OwnershipState
var color_data: Dictionary


func _init(
	instance_id: StringName,
	instance_color_index: int,
	visual_variant: StringName = &"standard",
	initial_ownership: OwnershipState = OwnershipState.INVENTORY,
	instance_color_data: Dictionary = {},
) -> void:
	assert(not String(instance_id).is_empty(), "A Resonator instance requires a stable ID.")
	resonator_instance_id = instance_id
	color_index = instance_color_index
	visual_variant_id = visual_variant
	ownership_state = initial_ownership
	color_data = instance_color_data.duplicate(true)


func set_ownership(next_state: OwnershipState) -> void:
	ownership_state = next_state


func effect_radius() -> float:
	if color_index == 0 and color_data.get("training_violet", false):
		return ResonatorGameplayRules.TRAINING_VIOLET_RADIUS
	return ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS


func runtime_spec(source_id: int, origin: Vector2, front_angle: float, owner: StringName = &"neutral") -> Dictionary:
	var spec := {
		"source_id": source_id,
		"resonator_instance_id": resonator_instance_id,
		"color_index": color_index,
		"origin": origin,
		"angle": front_angle,
		"owner": owner,
	}
	if effect_radius() != ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS:
		spec["effect_radius"] = effect_radius()
	if owner == &"enemy" and color_data.has("gap_half_angle"):
		spec["gap_half_angle"] = color_data.gap_half_angle
	return spec


func serialize() -> Dictionary:
	return {
		"resonator_instance_id": String(resonator_instance_id),
		"color_index": color_index,
		"visual_variant_id": String(visual_variant_id),
		"ownership_state": ownership_state,
		"color_data": color_data.duplicate(true),
	}
