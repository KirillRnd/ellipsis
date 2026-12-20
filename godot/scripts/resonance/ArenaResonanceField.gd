class_name ArenaResonanceField
extends Node2D

signal danger_changed(danger_value: int)

const DIRECT_WAVE_DAMAGE := 1
const SAME_COLOR_RESONANCE_DAMAGE := 7
const MIXED_RESONANCE_DAMAGE := 6
const TARGET_HITBOX_RADIUS := 7.0
const ENEMY_RESONANCE_DAMAGE := 3
const Contact := preload("res://scripts/resonance/ResonanceContact.gd")
var physical_pairs := false
const WAVE_AUDIO_EVENTS := {
	&"violet": &"wave.launch.purple",
	&"blue": &"wave.launch.blue",
	&"red": &"wave.launch.red",
}

var player
var arena_rect := Arena.ARENA_RECT
var _placement_margin := ResonatorGameplayRules.PLACEMENT_MARGIN
var _snap_origin := Arena.ARENA_RECT.position
var _custom_geometry := false

func configure_geometry(geometry: Dictionary) -> void:
	arena_rect = geometry.get("arena_rect", Arena.ARENA_RECT)
	_placement_margin = float(geometry.get("placement_margin", ResonatorGameplayRules.PLACEMENT_MARGIN))
	_snap_origin = geometry.get("snap_origin", arena_rect.position)
	_custom_geometry = not geometry.is_empty()
	_runtime.rebuild_snapshot(arena_rect)
	_snapshot = _runtime.snapshot()
	_rebuild_render_model()

func snap_placement_position(point: Vector2) -> Vector2:
	if not _custom_geometry:
		return ResonatorGameplayRules.snap_position(point, arena_rect)
	var bounds := arena_rect.grow(-_placement_margin)
	var step := ResonatorGameplayRules.SNAP_STEP
	var first := Vector2(ceil((bounds.position.x-_snap_origin.x)/step), ceil((bounds.position.y-_snap_origin.y)/step))
	var last := Vector2(floor((bounds.end.x-_snap_origin.x)/step), floor((bounds.end.y-_snap_origin.y)/step))
	assert(first.x <= last.x and first.y <= last.y, "Placement area must contain valid snap nodes")
	var index := ((point-_snap_origin)/step).round().clamp(first,last)
	return _snap_origin+index*step

var placement_limit := ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT
var _placement_queue := ResonatorPlacementQueue.new()
var _sources: Array[GameplayResonator] = []
var _runtime := ResonanceRuntime.new(false)
var _modifier_runtime := ModifierRuntime.new()
var _snapshot: Dictionary = {}
var _render_commands: Array[Dictionary] = []
var _targets: Array = []
var _wave_damage_marks: Dictionary = {}
var _resonance_damage_marks: Dictionary = {}
var _next_source_id := 1
var _external_source_ids: Dictionary = {}
var _external_instances: Dictionary = {}
var _player_wave_damage_marks: Dictionary = {}
var _player_resonance_damage_marks: Dictionary = {}
var _last_danger_value := 0
var _modifier_commands: Array[Dictionary] = []
var _blueprint_vertex_ids: Array[StringName] = [&"", &"", &""]
var _result_held := false
var collect_timings := false
var last_timings_usec: Dictionary = {}
@onready var _audio: AudioRuntime = get_node_or_null("/root/Audio") as AudioRuntime


func _ready() -> void:
	_placement_queue.limit = placement_limit
	_runtime.rebuild_snapshot(arena_rect)
	_snapshot = _runtime.snapshot()
	_rebuild_render_model()


func _exit_tree() -> void:
	_runtime.finish_async_work()


func _process(delta: float) -> void:
	if _result_held: return
	var started := Time.get_ticks_usec() if collect_timings else 0
	_runtime.advance(delta, arena_rect)
	_consume_runtime_events()
	var simulated := Time.get_ticks_usec() if collect_timings else 0
	_snapshot = _runtime.snapshot()
	var snapshotted := Time.get_ticks_usec() if collect_timings else 0
	_rebuild_render_model()
	var modelled := Time.get_ticks_usec() if collect_timings else 0
	_apply_target_damage()
	if _result_held:
		queue_redraw()
		return
	_apply_player_damage()
	if collect_timings:
		last_timings_usec = {"simulate":simulated-started,"snapshot":snapshotted-simulated,"render_model":modelled-snapshotted,"damage":Time.get_ticks_usec()-modelled}
	queue_redraw()


func _draw() -> void:
	DeveloperResonanceRenderer.draw(self, _render_commands)


func set_targets(targets: Array) -> void:
	_targets = targets.duplicate()


func set_placement_limit(next_limit: int) -> void:
	placement_limit = clampi(next_limit, 1, ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT)
	_placement_queue.limit = placement_limit
	while _sources.size() > placement_limit:
		var oldest: Dictionary = _placement_queue.entries()[0]
		var oldest_instance: ResonatorInstance = oldest["instance"]
		_remove_source_for_entry(oldest)
		_placement_queue.remove_instance(oldest_instance.resonator_instance_id)


func place(instance: ResonatorInstance, pointer_position: Vector2, front_angle: float = 0.0) -> bool:
	var position := snap_placement_position(pointer_position)
	if not _custom_geometry and not arena_rect.grow(-_placement_margin).has_point(position):
		return false
	var previous := _placement_queue.remove_instance(instance.resonator_instance_id)
	if not previous.is_empty():
		_remove_source_for_entry(previous)
	var removed := _placement_queue.place(instance, _next_source_id, position, front_angle)
	if not removed.is_empty():
		_remove_source_for_entry(removed)
	var source := GameplayResonator.new()
	source.position = position
	source.configure_instance(instance, _next_source_id, front_angle)
	_next_source_id += 1
	add_child(source)
	_sources.append(source)
	return true


func fire_volley(long_spiral: bool = false, initial_age: float = 0.0) -> bool:
	if _sources.is_empty():
		return false
	for source in _sources:
		source.trigger()
	_runtime.fire_volley(_source_specs(), long_spiral, initial_age)
	if _audio != null:
		_audio.play_2d(&"wave.launch.purple", _sources[-1].position)
	return true


func fire_resonator(source: GameplayResonator, owner: StringName = &"enemy") -> bool:
	if not is_instance_valid(source) or source.resonator_instance == null:
		return false
	source.trigger()
	_runtime.fire_volley([
		source.resonator_instance.runtime_spec(
			source.sequence_id,
			source.global_position,
			source.front_angle,
			owner,
		)
	])
	if _audio != null:
		_audio.play_2d(&"wave.launch.purple", source.global_position)
	return true


func fire_external(color_index: int, origin: Vector2, external_id: StringName, front_angle: float = 0.0, owner: StringName = &"environment") -> void:
	if not _external_source_ids.has(external_id):
		_external_source_ids[external_id] = -1 - _external_source_ids.size()
	_runtime.fire_volley([{
		"source_id": int(_external_source_ids[external_id]),
		"resonator_instance_id": external_id,
		"color_index": color_index,
		"origin": origin,
		"angle": front_angle,
		"owner": owner,
	}])


func fire_combat_wave(source: Object, owner: StringName, wave_kind: String, origin: Vector2, config: Dictionary = {}) -> void:
	var color_index := _color_index_for_wave_kind(wave_kind)
	if color_index < 0:
		push_warning("Unsupported Arena wave kind for shared runtime: %s" % wave_kind)
		return
	var source_key := StringName("arena-source-%d" % source.get_instance_id())
	if not _external_instances.has(source_key):
		_external_instances[source_key] = ResonatorInstance.new(
			source_key,
			color_index,
			StringName("arena-%s" % wave_kind),
			ResonatorInstance.OwnershipState.PLACED
		)
	var angle := float(config.get("angle", PI * 0.5 if color_index in [4, 5] else 0.0))
	fire_external(color_index, origin, source_key, angle, owner)
	var audio_event: StringName = WAVE_AUDIO_EVENTS.get(StringName(wave_kind), &"")
	if _audio != null and not audio_event.is_empty():
		_audio.play_2d(audio_event, origin)


func deploy_prying_tool(contact: Vector2, long_deployment: bool) -> int:
	return _runtime.deploy_prying_tool(contact, long_deployment, arena_rect)


func remove_persistent_waves() -> void:
	_runtime.remove_persistent_waves()


func clear_waves() -> void:
	_runtime.clear()
	_snapshot = _runtime.snapshot()
	_render_commands.clear()
	_wave_damage_marks.clear()
	_resonance_damage_marks.clear()
	_modifier_runtime.clear_transient_state()
	_modifier_commands.clear()
	queue_redraw()


func clear_field() -> void:
	_result_held = false
	for source in _sources:
		if is_instance_valid(source):
			source.queue_free()
	_sources.clear()
	_placement_queue.clear()
	_runtime.clear()
	_snapshot = _runtime.snapshot()
	_render_commands.clear()
	_targets.clear()
	_wave_damage_marks.clear()
	_resonance_damage_marks.clear()
	_next_source_id = 1
	_external_source_ids.clear()
	_external_instances.clear()
	_player_wave_damage_marks.clear()
	_player_resonance_damage_marks.clear()
	_last_danger_value = 0
	_modifier_runtime.clear_transient_state()
	_modifier_commands.clear()
	queue_redraw()


func placed_count() -> int:
	return _placement_queue.size()


func hold_result_presentation() -> void:
	# Keep the last actual contact visible, with no further damage or wave age.
	_result_held = true


func queue_entries() -> Array[Dictionary]:
	return _placement_queue.entries()


func runtime_snapshot() -> Dictionary:
	return _snapshot.duplicate(true)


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
			if StringName(item.get("instance_id", "")) == item_id:
				install_modifier(item_id, StringName(item.get("definition_id", "")), edge_index)
				break


func drain_modifier_commands() -> Array[Dictionary]:
	var result := _modifier_commands
	_modifier_commands = []
	return result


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
	_render_commands = Contact.build_snapshot(_snapshot, arena_rect)


func _consume_runtime_events() -> void:
	for source_event in _runtime.drain_events():
		var event := source_event.duplicate(true) as Dictionary
		if StringName(event.get("type", &"")) == &"front_broken":
			event["type"] = &"prying_success"
		_modifier_commands.append_array(_modifier_runtime.consume(event))


func _apply_target_damage() -> void:
	# A lethal hit can clear the field from a synchronous defeat callback.
	var resonance_groups: Dictionary = _snapshot.get("groups_by_type", {})
	for target in _targets:
		if not is_instance_valid(target) or not target.has_method("can_take_damage") or not target.can_take_damage():
			continue
		if Contact.suppressed(_snapshot, target.global_position):
			continue
		var target_id: int = target.get_instance_id()
		var hitbox_radius := TARGET_HITBOX_RADIUS
		if target.has_method("get_hitbox_radius"):
			hitbox_radius = target.get_hitbox_radius()
		var damage := 0
		if target.can_take_direct_damage():
			for wave in _runtime.waves:
				if StringName(wave.get("owner", &"neutral")) not in [&"player", &"environment", &"ally"]:
					continue
				var wave_mark := "%s:%s" % [wave["id"], target_id]
				if _wave_damage_marks.has(wave_mark):
					continue
				if DeveloperWaveGeometry.front_intersects_circle(wave, target.global_position, hitbox_radius):
					_wave_damage_marks[wave_mark] = true
					damage = DIRECT_WAVE_DAMAGE
		for resonance_id in resonance_groups:
			if not target.can_take_resonance_damage():
				break
			for group in resonance_groups[resonance_id]:
				if not _group_can_damage_targets(group):
					continue
				var resonance_mark := "%s:%s" % [group["resonance_key"], target_id]
				if _resonance_damage_marks.has(resonance_mark):
					continue
				if not _pair_contact(group, target.global_position, hitbox_radius, hitbox_radius + 28.0):
					continue
				_resonance_damage_marks[resonance_mark] = true
				var first_color := int(group["first"]["color_index"])
				var second_color := int(group["second"]["color_index"])
				var base_damage := SAME_COLOR_RESONANCE_DAMAGE if first_color == second_color else MIXED_RESONANCE_DAMAGE
				var multiplier := 1.0
				var commands := _modifier_runtime.consume({
					"type": &"resonance_hit",
					"edge_index": _edge_index_for_group(group),
					"target_id": target_id,
					"position": target.global_position,
				})
				_modifier_commands.append_array(commands)
				for command in commands:
					if StringName(command.get("type", &"")) == &"impact_multiplier":
						multiplier *= float(command.get("multiplier", 1.0))
				damage = maxi(damage, maxi(1, roundi(float(base_damage) * multiplier)))
		if damage > 0:
			target.take_damage(damage)


func _edge_index_for_group(group: Dictionary) -> int:
	var first_id := StringName((group.get("first", {}) as Dictionary).get("resonator_instance_id", ""))
	var second_id := StringName((group.get("second", {}) as Dictionary).get("resonator_instance_id", ""))
	for edge_index in range(ResonatorBlueprint.EDGES.size()):
		var vertices: Vector2i = ResonatorBlueprint.EDGES[edge_index]
		var edge_ids := [_blueprint_vertex_ids[vertices.x], _blueprint_vertex_ids[vertices.y]]
		if not first_id.is_empty() and not second_id.is_empty() and edge_ids.has(first_id) and edge_ids.has(second_id):
			return edge_index
	return -1


func _apply_player_damage() -> void:
	if not is_instance_valid(player):
		return
	var point: Vector2 = player.global_position
	if Contact.suppressed(_snapshot, point):
		if _last_danger_value != 0:
			_last_danger_value = 0
			danger_changed.emit(0)
		return
	var danger := 0
	var damage := 0
	for wave in _runtime.waves:
		if StringName(wave.get("owner", &"neutral")) != &"enemy":
			continue
		if not DeveloperWaveGeometry.front_intersects_circle(wave, point, TARGET_HITBOX_RADIUS):
			continue
		danger = maxi(danger, 1)
		var wave_mark := int(wave["id"])
		if not _player_wave_damage_marks.has(wave_mark):
			_player_wave_damage_marks[wave_mark] = true
			damage = DIRECT_WAVE_DAMAGE
	for resonance_id in _snapshot.get("groups_by_type", {}):
		for group in _snapshot["groups_by_type"][resonance_id]:
			if not _group_is_enemy(group):
				continue
			if not _pair_contact(group, point, TARGET_HITBOX_RADIUS, 26.0):
				continue
			danger = maxi(danger, ENEMY_RESONANCE_DAMAGE)
			var resonance_key := String(group["resonance_key"])
			if not _player_resonance_damage_marks.has(resonance_key):
				_player_resonance_damage_marks[resonance_key] = true
				damage = maxi(damage, ENEMY_RESONANCE_DAMAGE)
	# Не включаем неуязвимость от одиночного фронта прежде, чем проверим дугу.
	if damage > 0:
		player.take_hit(damage)
	if danger != _last_danger_value:
		_last_danger_value = danger
		danger_changed.emit(danger)


func _pair_contact(group: Dictionary, point: Vector2, radius: float, legacy_radius: float) -> bool:
	if physical_pairs or group.resonance.id in ["ff", "fs"]:
		return Contact.pair_hits(group, point, radius, _snapshot.simulation_age)
	return _node_contact(group, point, legacy_radius)


func _node_contact(group: Dictionary, point: Vector2, legacy_radius: float) -> bool:
	for p in group.points:
		if Vector2(p).distance_to(point) <= legacy_radius:
			return true
	return false


func _group_can_damage_targets(group: Dictionary) -> bool:
	var owners := [StringName(group["first"].get("owner", &"neutral")), StringName(group["second"].get("owner", &"neutral"))]
	return &"enemy" not in owners and (&"player" in owners or &"environment" in owners or &"ally" in owners)


func _group_is_enemy(group: Dictionary) -> bool:
	return StringName(group["first"].get("owner", &"neutral")) == &"enemy" and StringName(group["second"].get("owner", &"neutral")) == &"enemy"


func _color_index_for_wave_kind(wave_kind: String) -> int:
	match wave_kind:
		"resonator", "violet":
			return 0
		"blue":
			return 1
		"cyan":
			return 2
		"green":
			return 3
		"yellow":
			return 4
		"gold":
			return 5
		"red":
			return 6
	return -1
