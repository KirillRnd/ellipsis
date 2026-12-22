class_name AdventureResonanceField
extends Node2D

signal volley_fired(fronts: Array[Dictionary])
signal queue_changed(entries: Array[Dictionary])
signal wave_contact(item: AdventureItem, wave: Dictionary)
signal resonance_contact(item: AdventureItem, resonance_id: StringName, group: Dictionary)

var placement_rect := SceneUiContract.ADVENTURE_PLACEMENT_RECT
var placement_limit := ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT
const Contact := preload("res://scripts/resonance/ResonanceContact.gd")
var physical_pairs := false
var instrument_scale := 1.0

var _placement_queue := ResonatorPlacementQueue.new()
var _sources: Array[GameplayResonator] = []
var _ally: GameplayResonator
var _runtime := ResonanceRuntime.new(false)
var _modifier_runtime := ModifierRuntime.new()
var _snapshot: Dictionary = {}
var _render_commands: Array[Dictionary] = []
var _items: Array[AdventureItem] = []
var _wave_marks: Dictionary = {}
var _resonance_marks: Dictionary = {}
var _modifier_commands: Array[Dictionary] = []
var _blueprint_vertex_ids: Array[StringName] = [&"", &"", &""]
var _modifier_flashes: Array[Dictionary] = []
var _next_source_id := 1


func _ready() -> void:
	_placement_queue.limit = placement_limit
	_runtime.rebuild_snapshot(placement_rect)
	_snapshot = _runtime.snapshot()
	_rebuild_render_model()


func _exit_tree() -> void:
	_runtime.finish_async_work()


func _process(delta: float) -> void:
	_runtime.advance(delta, placement_rect)
	_consume_runtime_events()
	_snapshot = _runtime.snapshot()
	_rebuild_render_model()
	_apply_item_reactions()
	_prune_reaction_marks()
	_update_modifier_flashes(delta)
	queue_redraw()


func _draw() -> void:
	DeveloperResonanceRenderer.draw(self, _render_commands)
	for flash in _modifier_flashes:
		var age := float(flash.get("age", 0.0))
		var strength := float(flash.get("multiplier", 1.0))
		var alpha := clampf(1.0 - age / 0.55, 0.0, 1.0)
		var radius := 18.0 + age * 88.0 * strength
		draw_circle(Vector2(flash.get("position", Vector2.ZERO)), radius * 0.42, Color(0.58, 0.30, 1.0, alpha * 0.18))
		draw_arc(Vector2(flash.get("position", Vector2.ZERO)), radius, 0.0, TAU, 40, Color(0.92, 0.79, 1.0, alpha), 4.0, true)


func configure(next_rect: Rect2, next_limit: int = ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT) -> void:
	placement_rect = next_rect
	placement_limit = clampi(next_limit, 1, ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT)
	_placement_queue.limit = placement_limit
	_runtime.rebuild_snapshot(placement_rect)
	_snapshot = _runtime.snapshot()
	_rebuild_render_model()


func set_items(items: Array[AdventureItem]) -> void:
	_items = items.duplicate()


## In Adventure only the footprint of the instrument limits its centre.
## Directional aiming, restored positions and emitted waves use the same point.
func placement_position(pointer_position: Vector2) -> Vector2:
	var usable := placement_rect.grow(-ResonatorGameplayRules.PLACEMENT_MARGIN)
	return pointer_position.clamp(usable.position, usable.end)


func place(instance: ResonatorInstance, pointer_position: Vector2, front_angle: float = 0.0) -> bool:
	if not placement_rect.has_point(pointer_position):
		return false
	var position := placement_position(pointer_position)
	var previous := _placement_queue.remove_instance(instance.resonator_instance_id)
	if not previous.is_empty():
		_remove_source_for_entry(previous)
	var removed := _placement_queue.place(instance, _next_source_id, position, front_angle)
	if not removed.is_empty():
		_remove_source_for_entry(removed)
	var source := GameplayResonator.new()
	source.position = position
	source.art_scale = instrument_scale
	source.configure_instance(instance, _next_source_id, front_angle)
	_next_source_id += 1
	add_child(source)
	_sources.append(source)
	queue_changed.emit(queue_entries())
	return true


## A companion can join a volley without consuming a vertex or a place in FIFO.
func place_ally(instance: ResonatorInstance, point: Vector2) -> void:
	if is_instance_valid(_ally): _ally.queue_free()
	_ally = GameplayResonator.new()
	_ally.position = placement_position(point)
	_ally.art_scale = instrument_scale
	_ally.configure_instance(instance, -1, 0.0)
	add_child(_ally)


func fire_volley(long_spiral: bool = false, initial_age: float = 0.0, ally_alone := false) -> bool:
	var specs: Array[Dictionary] = []
	if not ally_alone:
		if _sources.is_empty(): return false
		for source in _sources:
			source.trigger()
		specs = _source_specs()
	if is_instance_valid(_ally):
		_ally.trigger()
		specs.append(_ally.resonator_instance.runtime_spec(-1, _ally.position, 0.0, &"player"))
	if specs.is_empty():
		return false
	_runtime.fire_volley(specs, long_spiral, initial_age)
	if volley_fired.has_connections() and not _runtime.waves.is_empty():
		var volley: int = _runtime.waves.back().volley_index
		var fronts: Array[Dictionary] = []
		for wave in _runtime.waves:
			if wave.volley_index == volley:
				fronts.append(wave)
		volley_fired.emit(fronts)
	return true


func remove_persistent_waves() -> void:
	_runtime.remove_persistent_waves(&"player")


func deploy_prying_tool(contact: Vector2) -> int:
	return _runtime.deploy_prying_tool(contact, false, placement_rect)


func clear_temporary_setup() -> void:
	if is_instance_valid(_ally):
		_ally.queue_free()
		_ally = null
	process_mode = Node.PROCESS_MODE_INHERIT
	z_index = 0
	for source in _sources:
		if is_instance_valid(source):
			source.queue_free()
	_sources.clear()
	_placement_queue.clear()
	_runtime.clear()
	_snapshot = _runtime.snapshot()
	_render_commands.clear()
	_wave_marks.clear()
	_resonance_marks.clear()
	_modifier_runtime.clear_transient_state()
	_modifier_commands.clear()
	_modifier_flashes.clear()
	_next_source_id = 1
	queue_changed.emit(queue_entries())
	queue_redraw()


func queue_entries() -> Array[Dictionary]:
	return _placement_queue.entries()


func placed_count() -> int:
	return _placement_queue.size()


func replacement_instance_id() -> StringName:
	return _placement_queue.replacement_instance_id()


func runtime_snapshot() -> Dictionary:
	return _snapshot.duplicate(true)


func freeze_result_presentation() -> Dictionary:
	process_mode = Node.PROCESS_MODE_DISABLED
	z_index = 6 # The accepted contact must remain visible above the lesson target (z=5).
	var sources := []
	for source in _sources:
		sources.append({"instance_id":String(source.resonator_instance.resonator_instance_id),"position":source.position,"front_angle":source.front_angle,"pulse":source.pulse})
	return {"commands":_render_commands.duplicate(true),"sources":sources}


func restore_result_presentation(presentation: Dictionary, instances: Array[ResonatorInstance]) -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	z_index = 6
	for saved in presentation.get("sources", []):
		for instance in instances:
			if String(instance.resonator_instance_id) != String(saved["instance_id"]):
				continue
			if not place(instance, Vector2(saved["position"]), float(saved["front_angle"])):
				continue
			var source := _sources.back() as GameplayResonator
			source.pulse = float(saved.get("pulse",0.0))
			source._process(0.0)
			break
	_render_commands.assign(presentation.get("commands", []))
	queue_redraw()


func install_modifier(item_instance_id: StringName, definition_id: StringName, edge_index: int = -1) -> void:
	_modifier_runtime.install(item_instance_id, definition_id, edge_index)


func configure_blueprint_modifiers(vertex_instance_ids: Array, inventory_items: Array, edge_item_ids: Array) -> void:
	_blueprint_vertex_ids = [&"", &"", &""]
	for index in range(mini(3, vertex_instance_ids.size())):
		_blueprint_vertex_ids[index] = StringName(vertex_instance_ids[index])
	_modifier_runtime = ModifierRuntime.new()
	for edge_index in range(mini(3, edge_item_ids.size())):
		var item_id := StringName(edge_item_ids[edge_index])
		if item_id.is_empty():
			continue
		for item_value in inventory_items:
			var item: Dictionary = item_value
			if StringName(item.get("instance_id", "")) != item_id:
				continue
			install_modifier(item_id, StringName(item.get("definition_id", "")), edge_index)
			break


func drain_modifier_commands() -> Array[Dictionary]:
	var result := _modifier_commands
	_modifier_commands = []
	return result


func consume_adventure_event(event: Dictionary) -> Array[Dictionary]:
	var commands := _modifier_runtime.consume(event)
	_modifier_commands.append_array(commands)
	for command in commands:
		if StringName(command.get("type", &"")) == &"impact_multiplier":
			_modifier_flashes.append({
				"position": event.get("position", Vector2.ZERO),
				"multiplier": command.get("multiplier", 1.0),
				"age": 0.0,
			})
	return commands


func edge_index_for_group(group: Dictionary) -> int:
	var first_id := StringName((group.get("first", {}) as Dictionary).get("resonator_instance_id", ""))
	var second_id := StringName((group.get("second", {}) as Dictionary).get("resonator_instance_id", ""))
	if first_id.is_empty() or second_id.is_empty():
		return -1
	for edge_index in range(ResonatorBlueprint.EDGES.size()):
		var vertices: Vector2i = ResonatorBlueprint.EDGES[edge_index]
		var edge_ids := [_blueprint_vertex_ids[vertices.x], _blueprint_vertex_ids[vertices.y]]
		if edge_ids.has(first_id) and edge_ids.has(second_id):
			return edge_index
	return -1


func modifier_flash_count() -> int:
	return _modifier_flashes.size()


func _source_specs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for source in _sources:
		if is_instance_valid(source):
			result.append(source.resonator_instance.runtime_spec(source.sequence_id, source.position, source.front_angle, &"player"))
	return result


func _remove_source_for_entry(entry: Dictionary) -> void:
	var source_id := int(entry.get("source_id", 0))
	for index in range(_sources.size() - 1, -1, -1):
		if _sources[index].sequence_id != source_id:
			continue
		_sources[index].queue_free()
		_sources.remove_at(index)
		return


func _rebuild_render_model() -> void:
	_render_commands = Contact.build_snapshot(_snapshot, placement_rect)


func _consume_runtime_events() -> void:
	for source_event in _runtime.drain_events():
		var event := source_event.duplicate(true) as Dictionary
		_modifier_commands.append_array(_modifier_runtime.consume(event))


func _apply_item_reactions() -> void:
	for item in _items:
		if not is_instance_valid(item) or not item.visible:
			continue
		# Item picking uses viewport coordinates. Wave geometry always lives
		# in this field, including under a fitted Adventure painting.
		var center := to_local(item.center_position())
		if Contact.suppressed(_snapshot, center):
			continue
		for wave in _runtime.waves:
			if ResonanceRuntime.wave_side(wave) != &"player":
				continue
			var wave_mark := "%s:%s" % [wave.get("id", 0), item.definition.item_id]
			if _wave_marks.has(wave_mark):
				continue
			if not DeveloperWaveGeometry.front_intersects_circle(wave, center, item.interaction_radius()):
				continue
			_wave_marks[wave_mark] = true
			wave_contact.emit(item, wave)
		for resonance_id in _snapshot.get("groups_by_type", {}):
			for group in _snapshot["groups_by_type"][resonance_id]:
				if ResonanceRuntime.pair_side(group) != &"player":
					continue
				var resonance_mark := "%s:%s" % [group.get("resonance_key", resonance_id), item.definition.item_id]
				if _resonance_marks.has(resonance_mark):
					continue
				if physical_pairs or resonance_id in ["ff", "fs"]:
					if Contact.pair_hits(group, center, item.interaction_radius(), _snapshot.simulation_age):
						_resonance_marks[resonance_mark] = true
						resonance_contact.emit(item, StringName(resonance_id), group)
					continue
				for point in group.get("points", []):
					if Vector2(point).distance_to(center) > item.interaction_radius() + 28.0:
						continue
					_resonance_marks[resonance_mark] = true
					resonance_contact.emit(item, StringName(resonance_id), group)
					break


func _update_modifier_flashes(delta: float) -> void:
	for index in range(_modifier_flashes.size() - 1, -1, -1):
		_modifier_flashes[index]["age"] = float(_modifier_flashes[index].get("age", 0.0)) + delta
		if float(_modifier_flashes[index]["age"]) >= 0.55:
			_modifier_flashes.remove_at(index)


func _prune_reaction_marks() -> void:
	if _wave_marks.size() > 256:
		var active_wave_ids: Dictionary = {}
		for wave in _runtime.waves:
			active_wave_ids[String(wave.get("id", 0))] = true
		for mark in _wave_marks.keys():
			if not active_wave_ids.has(String(mark).get_slice(":", 0)):
				_wave_marks.erase(mark)
	if _resonance_marks.size() > 256:
		var active_resonance_keys: Dictionary = {}
		for resonance_id in _snapshot.get("groups_by_type", {}):
			for group in _snapshot["groups_by_type"][resonance_id]:
				active_resonance_keys[String(group.get("resonance_key", resonance_id))] = true
		for mark in _resonance_marks.keys():
			var mark_text := String(mark)
			var item_separator := mark_text.rfind(":")
			var resonance_key := mark_text.left(item_separator)
			if not active_resonance_keys.has(resonance_key):
				_resonance_marks.erase(mark)
