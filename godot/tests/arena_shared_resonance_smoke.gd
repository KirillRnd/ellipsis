extends SceneTree

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var field := ArenaResonanceField.new()
	root.add_child(field)
	await process_frame
	field._audio = null
	var first: ResonatorInstance = ResonatorInstance.new(&"arena-violet-001", 0, &"sibling-a")
	var second: ResonatorInstance = ResonatorInstance.new(&"arena-violet-002", 0, &"sibling-b")
	_expect(field.place(first, Vector2(500, 360)), "Arena places first physical Resonator through shared rules")
	_expect(field.place(second, Vector2(780, 360)), "Arena permits a distinct same-color physical instance")
	_expect(field.placed_count() == 2, "Arena field owns the shared physical placement FIFO")
	_expect(field.queue_entries()[0]["position"] == ResonatorGameplayRules.snap_position(Vector2(500, 360), Arena.ARENA_RECT), "Arena placement uses the same fine snap as Dev Room")
	_expect(field.fire_volley(), "Arena manual volley is emitted by shared ResonanceRuntime")
	field._process(1.25)
	var snapshot := field.runtime_snapshot()
	_expect((snapshot["waves"] as Array).size() == 2, "one shared-runtime wave exists per placed Arena instance")
	_expect((snapshot["waves"] as Array).all(func(wave): return wave["owner"] == &"player"), "placed Arena instances mark their waves as player-owned gameplay waves")
	var saw_ff: bool = snapshot["groups_by_type"].has("ff")
	_expect(saw_ff, "Arena produces the canonical Dev Room Violet/Violet Resonance")
	field.fire_external(6, Vector2(640, 180), &"enemy-red-001", 0.0, &"enemy")
	field._process(0.1)
	_expect((field.runtime_snapshot()["waves"] as Array).any(func(wave): return wave["color_index"] == 6 and wave["owner"] == &"enemy"), "enemy Arena waves also use the shared color runtime")
	field.deploy_prying_tool(Vector2(640, 300), false)
	_expect((field.runtime_snapshot()["safe_zones"] as Array) != null, "Arena Prying Tool delegates to the shared Safe Zone runtime")
	field.clear_field()
	_expect(field.placed_count() == 0 and (field.runtime_snapshot()["waves"] as Array).is_empty(), "Arena reset clears shared placements and transient waves")
	field.free()
	var audio := root.get_node_or_null("Audio") as AudioRuntime
	if audio != null:
		audio.stop_all_sfx()
		audio.stop_music(0.0)
	first = null
	second = null
	snapshot.clear()
	await process_frame
	if _failures.is_empty():
		print("arena_shared_resonance_smoke: PASS")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
