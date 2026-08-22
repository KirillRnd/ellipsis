extends SceneTree

const SOURCE_SCENE := preload("res://scenes/ArenaWaveSource.tscn")
const RAHN_SCENE := preload("res://scenes/RahnBoss.tscn")

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var field := ArenaResonanceField.new()
	root.add_child(field)
	await process_frame
	field._audio = null

	var mechanism = SOURCE_SCENE.instantiate()
	mechanism.name = "BackgroundMechanism"
	mechanism.first_beat = 1.0
	mechanism.resonance_field = field
	root.add_child(mechanism)
	await process_frame
	mechanism.advance_to(3.2, true)
	field._process(0.0)
	check((field.runtime_snapshot()["waves"] as Array).size() == 3, "background mechanism emits on beats 1, 2, and 3 using T")

	field.clear_waves()
	var beacon = SOURCE_SCENE.instantiate()
	beacon.name = "BlueBeacon"
	beacon.wave_kind = "blue"
	beacon.visual_kind = "beacon_blue"
	beacon.first_beat = 0.0
	beacon.resonance_field = field
	root.add_child(beacon)
	await process_frame
	beacon.advance_to(3.2, true)
	field._process(0.0)
	check((field.runtime_snapshot()["waves"] as Array).size() == 4, "beat-zero beacon restores exact volleys at 0T, 1T, 2T, and 3T")

	field.clear_waves()
	var resonator = SOURCE_SCENE.instantiate()
	resonator.name = "PhysicalRedResonator"
	resonator.visual_kind = "resonator_red"
	resonator.wave_kind = "red"
	resonator.first_beat = 1.0
	resonator.resonator_instance_id = &"old-sluice-red-test"
	resonator.resonance_field = field
	root.add_child(resonator)
	await process_frame
	check(resonator._resonator_visual.resonator_instance.resonator_instance_id == &"old-sluice-red-test", "Old Sluice red source is a physical Resonator instance")
	check(is_equal_approx(resonator._resonator_visual.effect_radius, ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS), "Old Sluice red Resonator displays the shared 3.25d radius")
	resonator.advance_to(3.2, true)
	field._process(0.0)
	check((field.runtime_snapshot()["waves"] as Array).size() == 3, "Old Sluice physical Resonator emits once per T")

	field.clear_waves()
	var rahn: RahnBoss = RAHN_SCENE.instantiate()
	var player := Node2D.new()
	player.position = Vector2(640, 560)
	rahn.player = player
	rahn.wave_manager = field
	rahn.combat_running = true
	root.add_child(player)
	root.add_child(rahn)
	await process_frame
	rahn._physics_process(GameplayMetronome.seconds(3.1))
	field._process(0.0)
	check(rahn._active_resonators.size() == 2, "Rahn places two physical Red Resonators on shared beats")
	check(rahn._active_resonators.all(func(source): return source.resonator_instance != null and is_equal_approx(source.effect_radius, ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS)), "Rahn's Red Resonators use shared identity and 3.25d radius")
	check(is_equal_approx(rahn._next_volley_beat, 4.0), "Rahn advances his Resonator volley by exactly one T")

	(root.get_node("Audio") as AudioRuntime).stop_music(0.0)
	(root.get_node("Audio") as AudioRuntime).stop_all_sfx()
	field.queue_free()
	mechanism.queue_free()
	beacon.queue_free()
	resonator.queue_free()
	rahn.queue_free()
	player.queue_free()
	await process_frame
	if failures.is_empty():
		print("old_sluice_metronome_smoke: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
