class_name ModifierRuntime
extends RefCounted

var _installed: Array[Dictionary] = []
var _state_by_item_instance: Dictionary = {}


func install(item_instance_id: StringName, definition_id: StringName, edge_index: int = -1) -> void:
	assert(not String(item_instance_id).is_empty())
	assert(ModifierCatalog.has_definition(definition_id))
	var definition := ModifierCatalog.definition(definition_id)
	var scope := StringName(definition["scope"])
	assert((scope == &"edge" and edge_index >= 0 and edge_index < 3) or (scope == &"global" and edge_index == -1))
	uninstall(item_instance_id)
	# A Blueprint owns one item per physical edge and one global item place.
	for index in range(_installed.size() - 1, -1, -1):
		var occupied: Dictionary = _installed[index]
		var occupied_definition := ModifierCatalog.definition(occupied["definition_id"])
		if occupied_definition["scope"] == scope and int(occupied["edge_index"]) == edge_index:
			_state_by_item_instance.erase(occupied["item_instance_id"])
			_installed.remove_at(index)
	_installed.append({
		"item_instance_id": item_instance_id,
		"definition_id": definition_id,
		"edge_index": edge_index,
	})
	_state_by_item_instance[item_instance_id] = {"charge": 0}


func uninstall(item_instance_id: StringName) -> void:
	for index in range(_installed.size() - 1, -1, -1):
		if _installed[index]["item_instance_id"] == item_instance_id:
			_installed.remove_at(index)
	_state_by_item_instance.erase(item_instance_id)


func consume(event: Dictionary) -> Array[Dictionary]:
	var commands: Array[Dictionary] = []
	# Чужой залп не расходует заряд на Чертёже. Поглощение чужой волны
	# Ковырялкой остаётся собственным действием игрока.
	if event.get("side", &"player") != &"player":
		return commands
	var event_type := StringName(event.get("type", &""))
	for installed in _installed:
		var definition := ModifierCatalog.definition(installed["definition_id"])
		if definition["scope"] == &"edge" and int(event.get("edge_index", -1)) != int(installed["edge_index"]):
			continue
		for subscription in definition["subscriptions"]:
			if StringName(subscription["event"]) != event_type:
				continue
			if bool(subscription.get("requires_incompatible_pair", false)) and bool(event.get("compatible_pair", true)):
				continue
			_apply_action(installed, subscription, event, commands)
	return commands


func state(item_instance_id: StringName) -> Dictionary:
	return (_state_by_item_instance.get(item_instance_id, {}) as Dictionary).duplicate(true)


func clear_transient_state() -> void:
	for item_instance_id in _state_by_item_instance:
		_state_by_item_instance[item_instance_id] = {"charge": 0}


func _apply_action(installed: Dictionary, action: Dictionary, event: Dictionary, commands: Array[Dictionary]) -> void:
	var item_instance_id: StringName = installed["item_instance_id"]
	var state: Dictionary = _state_by_item_instance[item_instance_id]
	var base_command := {
		"item_instance_id": item_instance_id,
		"definition_id": installed["definition_id"],
		"edge_index": installed["edge_index"],
		"event_type": event.get("type", &""),
	}
	match StringName(action["action"]):
		&"multiply_impact":
			base_command.merge({"type": &"impact_multiplier", "multiplier": float(action["multiplier"])})
			commands.append(base_command)
		&"apply_status":
			base_command.merge({"type": &"apply_status", "status": action["status"], "multiplier": float(action["multiplier"]), "duration": float(action["duration"]), "target_id": event.get("target_id", &"")})
			commands.append(base_command)
		&"neutral_impact":
			base_command.merge({"type": &"neutral_impact", "power": float(action["power"]), "position": event.get("position", Vector2.ZERO)})
			commands.append(base_command)
		&"add_charge":
			state["charge"] = mini(int(action["maximum"]), int(state.get("charge", 0)) + 1)
			base_command.merge({"type": &"charge_changed", "charge": state["charge"]})
			commands.append(base_command)
		&"set_charge":
			state["charge"] = int(action["maximum"])
			base_command.merge({"type": &"charge_changed", "charge": state["charge"]})
			commands.append(base_command)
		&"consume_charge_for_impact":
			var charge := int(state.get("charge", 0))
			if charge <= 0:
				return
			state["charge"] = 0
			base_command.merge({"type": &"impact_multiplier", "multiplier": 1.0 + charge * float(action["multiplier_per_charge"]), "consumed_charge": charge})
			commands.append(base_command)
		&"consume_charge_for_climax":
			var charge := int(state.get("charge", 0))
			if charge <= 0:
				return
			state["charge"] = 0
			base_command.merge({"type": &"neutral_climax", "power": float(action["power"]), "visual": action["visual"], "area": event.get("area", {})})
			commands.append(base_command)
