class_name ModifierCatalog
extends RefCounted

const DEFINITIONS := {
	&"edge_power_boost": {
		"scope": &"edge",
		"subscriptions": [{"event": &"resonance_hit", "action": &"multiply_impact", "multiplier": 1.25}],
	},
	&"edge_phase_overheat": {
		"scope": &"edge",
		"subscriptions": [{"event": &"resonance_hit", "action": &"apply_status", "status": &"phase_overheat", "multiplier": 1.20, "duration": 2.35}],
	},
	&"edge_neutral_discharge": {
		"scope": &"edge",
		"subscriptions": [{"event": &"physical_intersection", "action": &"neutral_impact", "power": 1.0, "requires_incompatible_pair": true}],
	},
	&"edge_residue_collector": {
		"scope": &"edge",
		"subscriptions": [
			{"event": &"physical_intersection", "action": &"add_charge", "maximum": 3, "requires_incompatible_pair": true},
			{"event": &"resonance_hit", "action": &"consume_charge_for_impact", "multiplier_per_charge": 0.15},
		],
	},
	&"global_gray_charge": {
		"scope": &"global",
		"subscriptions": [
			{"event": &"prying_success", "action": &"set_charge", "maximum": 1},
			{"event": &"resonance_hit", "action": &"consume_charge_for_impact", "multiplier_per_charge": 0.30},
		],
	},
	&"global_gray_climax": {
		"scope": &"global",
		"subscriptions": [
			{"event": &"prying_success", "action": &"set_charge", "maximum": 1},
			{"event": &"resonance_started", "action": &"consume_charge_for_climax", "power": 1.0, "visual": &"gray_white_climax"},
		],
	},
}


static func definition(definition_id: StringName) -> Dictionary:
	return (DEFINITIONS.get(definition_id, {}) as Dictionary).duplicate(true)


static func has_definition(definition_id: StringName) -> bool:
	return DEFINITIONS.has(definition_id)
