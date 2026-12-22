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
	_expect(field._sources[0]._sprite.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
			"Arena instruments keep mipmap filtering when drawn outside Adventure")
	_expect(field.queue_entries()[0]["position"] == ResonatorGameplayRules.snap_position(Vector2(500, 360), Arena.ARENA_RECT), "Arena placement uses the same fine snap as Dev Room")
	_expect(field.fire_volley(), "Arena manual volley is emitted by shared ResonanceRuntime")
	field._process(GameplayMetronome.seconds(2.0))
	var snapshot := field.runtime_snapshot()
	_expect((snapshot["waves"] as Array).size() == 2, "one shared-runtime wave exists per placed Arena instance")
	_expect((snapshot["waves"] as Array).all(func(wave): return wave["owner"] == &"player"), "placed Arena instances mark their waves as player-owned gameplay waves")
	var saw_ff: bool = snapshot["groups_by_type"].has("ff")
	_expect(saw_ff, "Arena produces the canonical Dev Room Violet/Violet Resonance")
	if saw_ff:
		var group: Dictionary = snapshot.groups_by_type.ff[0]
		_expect(group.has("contact_path"), "Prologue Arena renders the same electrical discharge as Chapter I")
		var center: Vector2 = (group.first.origin + group.second.origin) * 0.5
		_expect(field._pair_contact(group, center, 0.0, 0.0), "Arena detects the live thread between the two intersections")
	var enemy_instance := ResonatorInstance.new(&"arena-violet-enemy", 0, &"tyrian", ResonatorInstance.OwnershipState.PLACED)
	var enemy_source := GameplayResonator.new()
	enemy_source.position = Vector2(640, 180)
	enemy_source.configure_instance(enemy_instance, -100, 0.0)
	field.add_child(enemy_source)
	_expect(is_equal_approx(enemy_source.effect_radius, ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS), "enemy physical Resonator exposes the same 3.25d radius")
	_expect(field.fire_resonator(enemy_source, &"enemy"), "enemy physical Resonator fires through the shared Arena entry point")
	field._process(0.1)
	_expect((field.runtime_snapshot()["waves"] as Array).any(func(wave): return wave["resonator_instance_id"] == &"arena-violet-enemy" and wave["owner"] == &"enemy"), "enemy wave preserves shared physical identity and ownership")
	field.fire_external(6, Vector2(640, 180), &"enemy-red-001", 0.0, &"enemy")
	field._process(0.1)
	_expect((field.runtime_snapshot()["waves"] as Array).any(func(wave): return wave["color_index"] == 6 and wave["owner"] == &"enemy"), "enemy Arena waves also use the shared color runtime")
	field.deploy_prying_tool(Vector2(640, 300), false)
	_expect((field.runtime_snapshot()["safe_zones"] as Array) != null, "Arena Prying Tool delegates to the shared Safe Zone runtime")
	field.clear_field()
	_expect(field.placed_count() == 0 and (field.runtime_snapshot()["waves"] as Array).is_empty(), "Arena reset clears shared placements and transient waves")
	_check_crossing_fronts(field)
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


func _check_crossing_fronts(field: ArenaResonanceField) -> void:
	# Two circles of radius 120 with their centres 144 apart meet 96 px
	# above and below the midpoint. Test both sides of the same crossing.
	var left := Vector2(568, 360)
	var right := Vector2(712, 360)
	var time := 120.0 / ResonanceCatalog.CIRCLE_FRONT_SPEED
	var player := preload("res://scenes/Player.tscn").instantiate() as PlayerController
	var target := PrologueTrainingTarget.new()
	field.add_child(player)
	field.add_child(target)
	player.position = Vector2(640, 264)
	target.position = Vector2(640, 456)
	field.player = player
	field.set_targets([target])
	field.fire_external(0, left, &"training", 0.0, &"player")
	field.fire_external(0, right, &"opponent", 0.0, &"enemy")
	field._process(time)
	var snapshot := field.runtime_snapshot()
	_expect(snapshot.groups_by_type.is_empty() and snapshot.safe_zones.size() == 2,
			"opposing Violets cut both crossings without producing a shared discharge")
	_expect(field._render_commands.any(func(cmd): return cmd.get("safe_zone_boundary", false)),
			"the crossing renders the old circular edges")
	_expect(player.hit_points == 30 and target.hit_points == target.max_hit_points,
			"the cuts protect both the player and the target")
	player.position = right + Vector2(120, 0)
	target.position = left - Vector2(120, 0)
	field._process(0.0)
	_expect(player.hit_points == 29 and target.hit_points == target.max_hit_points - 1,
			"the rest of both fronts still deals damage")
	field.clear_field()
	field.player = null
	player.free()
	target.free()
	for owner in [&"ally", &"enemy"]:
		field.fire_external(1, right, &"blue", 0.0, owner)
		field.fire_external(0, left, &"violet", 0.0, &"player")
		field._process(time)
		snapshot = field.runtime_snapshot()
		_expect(snapshot.groups_by_type.has("fs") == (owner == &"ally")
				and snapshot.safe_zones.size() == (0 if owner == &"ally" else 2),
				"Violet and Blue only form bolts on the same side: " + str(owner))
		field.clear_field()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
