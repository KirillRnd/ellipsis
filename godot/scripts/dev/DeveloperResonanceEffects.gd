class_name DeveloperResonanceEffects
extends RefCounted

const MAX_RECENT_EVENTS := 24

var recent_events: Array[Dictionary] = []
var _pending_commands: Array[Dictionary] = []
var emitted_wave_count := 0
var started_resonance_count := 0
var ended_resonance_count := 0
var broken_front_count := 0


func consume(events: Array[Dictionary]) -> void:
	for source_event in events:
		var event := source_event.duplicate(true) as Dictionary
		match StringName(event.get("type", &"")):
			&"wave_emitted":
				emitted_wave_count += 1
				_pending_commands.append({
					"type": &"wave_emitted",
					"wave_id": int(event.get("wave_id", 0)),
					"source_id": int(event.get("source_id", 0)),
					"color_index": int(event.get("color_index", -1)),
					"simulation_age": float(event.get("simulation_age", 0.0)),
				})
			&"resonance_started":
				started_resonance_count += 1
				_pending_commands.append({
					"type": &"natural_resonance_started",
					"resonance_id": String(event.get("resonance_id", "")),
					"resonance_key": String(event.get("resonance_key", "")),
					"points": (event.get("points", []) as Array).duplicate(true),
					"simulation_age": float(event.get("simulation_age", 0.0)),
				})
			&"resonance_ended":
				ended_resonance_count += 1
				_pending_commands.append({
					"type": &"natural_resonance_ended",
					"resonance_id": String(event.get("resonance_id", "")),
					"resonance_key": String(event.get("resonance_key", "")),
					"simulation_age": float(event.get("simulation_age", 0.0)),
				})
			&"front_broken":
				broken_front_count += 1
				_pending_commands.append({
					"type": &"prying_success",
					"wave_id": int(event.get("wave_id", 0)),
					"position": Vector2(event.get("contact_point", Vector2.ZERO)),
					"long_deployment": bool(event.get("long_deployment", false)),
					"simulation_age": float(event.get("simulation_age", 0.0)),
				})
		recent_events.append(event)
	while recent_events.size() > MAX_RECENT_EVENTS:
		recent_events.pop_front()


func drain_commands() -> Array[Dictionary]:
	var result := _pending_commands
	_pending_commands = []
	return result


func clear() -> void:
	recent_events.clear()
	_pending_commands.clear()
	emitted_wave_count = 0
	started_resonance_count = 0
	ended_resonance_count = 0
	broken_front_count = 0
