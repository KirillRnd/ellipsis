extends SceneTree

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var first := ResonatorInstance.new(&"violet-001", 0, &"casing-a")
	var second := ResonatorInstance.new(&"violet-002", 0, &"casing-b")
	var third := ResonatorInstance.new(&"violet-003", 0, &"casing-c")
	var fourth := ResonatorInstance.new(&"blue-001", 1)
	_expect(first.color_index == second.color_index, "multiple physical instances may share one color")
	_expect(first.resonator_instance_id != second.resonator_instance_id, "same-color Resonators retain stable distinct identities")
	_expect(first.visual_variant_id != second.visual_variant_id, "same-color Resonators can expose sibling visual variants")

	var queue := ResonatorPlacementQueue.new(3)
	_expect(queue.place(first, 11, Vector2(10, 20), 0.0).is_empty(), "first placement does not evict an instance")
	queue.place(second, 12, Vector2(30, 40), 0.0)
	queue.place(third, 13, Vector2(50, 60), 0.0)
	_expect(queue.replacement_instance_id() == first.resonator_instance_id, "full FIFO identifies its oldest physical instance")
	var removed := queue.place(fourth, 14, Vector2(70, 80), 0.0)
	_expect((removed["instance"] as ResonatorInstance).resonator_instance_id == first.resonator_instance_id, "fourth placement evicts the oldest physical instance")
	_expect(first.ownership_state == ResonatorInstance.OwnershipState.INVENTORY, "evicted instance returns to inventory ownership")
	_expect(fourth.ownership_state == ResonatorInstance.OwnershipState.PLACED, "newest instance owns a physical placement")
	_expect(queue.instances().map(func(instance): return instance.resonator_instance_id) == [&"violet-002", &"violet-003", &"blue-001"], "remaining instances preserve FIFO order")
	var runtime_spec := second.runtime_spec(12, Vector2(30, 40), 0.25)
	_expect(runtime_spec["resonator_instance_id"] == &"violet-002" and runtime_spec["color_index"] == 0, "runtime specs retain physical identity without replacing color behavior")

	var blueprint := ResonatorBlueprint.new()
	blueprint.set_vertex(0, second.resonator_instance_id)
	blueprint.set_vertex(1, third.resonator_instance_id)
	blueprint.set_vertex(2, fourth.resonator_instance_id)
	blueprint.set_edge_item(0, &"edge_power_boost-001")
	blueprint.set_edge_item(1, &"edge_neutral_discharge-001")
	blueprint.set_edge_item(2, &"edge_residue_collector-001")
	blueprint.prying_tool_instance_id = &"prying-tool-001"
	blueprint.global_modifier_item_id = &"global-gray-charge-001"
	blueprint.set_vertex(0, &"gold-001")
	_expect(blueprint.edge_vertices(0) == Vector2i(0, 1) and blueprint.edge_vertices(2) == Vector2i(2, 0), "Blueprint exposes three stable physical edges")
	_expect(blueprint.edge_item_id(0) == &"edge_power_boost-001", "edge item remains on its physical edge after a vertex color changes")
	_expect(blueprint.edge_item_id(1) == &"edge_neutral_discharge-001" and blueprint.edge_item_id(2) == &"edge_residue_collector-001", "all three edge slots are independent physical places")
	_expect(blueprint.prying_tool_instance_id == &"prying-tool-001" and blueprint.global_modifier_item_id == &"global-gray-charge-001", "Blueprint keeps separate Prying Tool and global modifier places")

	var modifiers := ModifierRuntime.new()
	modifiers.install(&"boost-001", &"edge_power_boost", 0)
	modifiers.install(&"residue-001", &"edge_residue_collector", 1)
	modifiers.install(&"climax-001", &"global_gray_climax")
	_expect(ModifierCatalog.DEFINITIONS.size() == 6, "modifier catalog contains exactly the six inherited baseline definitions")
	_expect(modifiers.consume({"type": &"resonance_hit", "edge_index": 0})[0]["multiplier"] == 1.25, "edge power boost changes numeric impact through a universal event")
	_expect(modifiers.consume({"type": &"physical_intersection", "edge_index": 1, "compatible_pair": true}).is_empty(), "residue collector ignores compatible-pair intersections")
	for _index in range(5):
		modifiers.consume({"type": &"physical_intersection", "edge_index": 1, "compatible_pair": false, "position": Vector2.ZERO})
	_expect(modifiers.state(&"residue-001")["charge"] == 3, "residue collector charge is data-capped")
	var residue_commands := modifiers.consume({"type": &"resonance_hit", "edge_index": 1})
	_expect(residue_commands.size() == 1 and residue_commands[0]["consumed_charge"] == 3 and modifiers.state(&"residue-001")["charge"] == 0, "next natural Resonance consumes bounded residue charge")
	modifiers.consume({"type": &"prying_success"})
	var climax_commands := modifiers.consume({"type": &"resonance_started", "area": {"existing_geometry": true}})
	_expect(climax_commands.size() == 1 and climax_commands[0]["type"] == &"neutral_climax", "global climax reacts outside a combat-specific controller")
	_expect(climax_commands[0]["area"] == {"existing_geometry": true}, "modifier reuses an existing impact area instead of defining geometry")
	_expect(modifiers.consume({"type": &"resonance_started"}).is_empty(), "global climax charge is consumed exactly once")

	if _failures.is_empty():
		print("v6_3_foundation_smoke: PASS")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
