extends SceneTree

const Rules := preload("res://scripts/resonance/ResonatorGameplayRules.gd")
const T := GameplayMetronome.T
var _failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for field in [AdventureResonanceField.new(), ArenaResonanceField.new()]:
		root.add_child(field)
		field.physical_pairs = true
		if field is ArenaResonanceField:
			field._audio = null
		_check_reach(field)
		field.free()
	_check_gap()
	for failure in _failures:
		push_error(failure)
	print("prologue_voyage_fields: ", "PASS" if _failures.is_empty() else "FAIL")
	quit(0 if _failures.is_empty() else 1)


func _check_reach(field) -> void:
	for i in 3:
		var data := {"training_violet": true} if i < 2 else {}
		var device := ResonatorInstance.new(StringName("violet-%d" % i), 0, &"tyrian",
				ResonatorInstance.OwnershipState.BLUEPRINT, data)
		_expect(field.place(device, Vector2([370, 490, 850][i], 348)), "Place violet %d" % i)
	_expect(field.fire_volley(), "Fire a mixed volley of handmade and inherited Violets")
	field._process(T)
	var shot: Dictionary = field.runtime_snapshot()
	_expect(shot.waves.size() == 3, "One wave per device")
	_expect(shot.groups_by_type.has("ff"), "Two handmade Violets still form an arc")
	for wave in shot.waves:
		_expect(is_equal_approx(wave.extent, Rules.D), "One step per beat for every Violet")
	if shot.waves.size() == 3:
		var training: Dictionary = shot.waves[0]
		var original: Dictionary = shot.waves[2]
		_expect(field._sources[0].effect_radius == Rules.TRAINING_VIOLET_RADIUS, "Handmade reach is visible")
		_expect(field._sources[2].effect_radius == Rules.RESONATOR_EFFECT_RADIUS, "Inherited reach is visible")
		var offset := Vector2.RIGHT * (Rules.TRAINING_VIOLET_RADIUS + 1.0)
		_expect(not Rules.point_in_wave_effect_zone(training.origin + offset, training), "Training boundary")
		_expect(Rules.point_in_wave_effect_zone(original.origin + offset, original), "Inherited boundary")
	field._process(1.5 * T)
	shot = field.runtime_snapshot()
	_expect(shot.waves.size() == 1 and shot.waves[0].resonator_instance_id == &"violet-2",
			"Only the inherited Violet reaches 2.5 steps")
	field._process(T)
	_expect(field.runtime_snapshot().waves.is_empty(), "The inherited wave expires at the usual range")


func _check_gap() -> void:
	var runtime := ResonanceRuntime.new(false)
	var target := ResonatorInstance.new(&"training-source", 0, &"tyrian",
			ResonatorInstance.OwnershipState.PLACED, {"gap_half_angle": deg_to_rad(30.0)})
	var other := ResonatorInstance.new(&"full-source", 0)
	var center := Vector2(500, 350)
	runtime.fire_volley([
		target.runtime_spec(-1, center, 0.0, &"enemy"),
		other.runtime_spec(-2, center + Vector2(140, 0), 0.0, &"enemy"),
	])
	runtime.advance(T, Arena.ARENA_RECT)
	var front := runtime.waves[0]
	_expect(not DeveloperWaveGeometry.front_intersects_circle(front, center + Vector2.RIGHT * Rules.D, 7.0),
			"A player can pass through the visible opening")
	_expect(DeveloperWaveGeometry.front_intersects_circle(front, center + Vector2.LEFT * Rules.D, 7.0),
			"The opposite side of the same front is live")
	_expect(not runtime.snapshot().groups_by_type.has("ff"), "No arc forms at a missing piece of front")
	runtime.advance(0.5 * T, Arena.ARENA_RECT)
	_expect(runtime.snapshot().groups_by_type.has("ff"), "The intact edges still resonate")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
