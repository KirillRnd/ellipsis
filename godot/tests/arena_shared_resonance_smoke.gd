extends SceneTree

var _failures: Array[String] = []


## Check real fights independently of the side helper. Both the boss's
## device IDs and the organ IDs are distinct from the player's inventory.
class FrontAudit:
	var player_pairs := 0
	var enemy_pairs := 0
	var cuts := 0
	var invalid := 0

	func observe(field: ArenaResonanceField, enemy_prefix: String) -> void:
		var snapshot := field._snapshot
		var sides := {}
		for wave in snapshot.get("waves", []):
			var hostile := String(wave.resonator_instance_id).begins_with(enemy_prefix)
			if hostile != (wave.owner == &"enemy"):
				invalid += 1
			sides[wave.id] = hostile
		for group in snapshot.get("groups_by_type", {}).get("ff", []):
			if sides[group.first.id] != sides[group.second.id]:
				invalid += 1
			elif sides[group.first.id]:
				enemy_pairs += 1
			else:
				player_pairs += 1
		for zone in snapshot.get("safe_zones", []):
			if zone.source_kind != "incompatible_intersection":
				continue
			var ids: Array = zone.wave_colors.keys()
			if ids.size() != 2 or sides[ids[0]] == sides[ids[1]]:
				invalid += 1
			else:
				cuts += 1

	func report(label: String) -> String:
		return "%s: player %d, enemy %d, opposing cuts %d, invalid %d (frame samples)" % [
				label, player_pairs, enemy_pairs, cuts, invalid]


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
	_check_shared_effects(field)
	_check_projections()
	_check_readability()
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


func _check_shared_effects(field: ArenaResonanceField) -> void:
	var left := Vector2(568, 360)
	var right := Vector2(712, 360)
	var time := 120.0 / ResonanceCatalog.CIRCLE_FRONT_SPEED
	field.install_modifier(&"charge", &"global_gray_climax")
	field._modifier_runtime.consume({"type": &"prying_success"})
	field.fire_external(0, left, &"vein-a", 0.0, &"enemy")
	field.fire_external(0, right, &"vein-b", 0.0, &"enemy")
	field._process(time)
	_expect(field._modifier_runtime.state(&"charge").charge == 1, "enemy arc cannot spend the player's charge")
	var group: Dictionary = field.runtime_snapshot().groups_by_type.ff[0]
	_expect(field._group_is_enemy(group) and not field._group_can_damage_targets(group), "hostile arc hurts only player")
	group.first.owner = &"player"
	_expect(not field._pair_contact(group, left.lerp(right, 0.5), 1.0, 1.0)
			and not field._node_contact(group, group.points[0], 1.0), "mixed cached pair cannot hit a body or node")
	field.fire_external(0, left, &"own", 0.0, &"player")
	field.fire_external(0, right, &"cron", 0.0, &"ally")
	field._process(time)
	_expect(field.drain_modifier_commands().any(func(command): return command.type == &"neutral_climax"),
			"player and Cron still form a valid pair and trigger the modifier")
	field.clear_field()


func _check_readability() -> void:
	const Contact := preload("res://scripts/resonance/ResonanceContact.gd")
	for owner in [&"player", &"ally", &"enemy"]:
		var runtime := ResonanceRuntime.new()
		runtime.fire_volley([
			{"owner": owner, "source_id": 1, "color_index": 0, "angle": 0.0, "origin": Vector2(568, 360)},
			{"owner": owner, "source_id": 2, "color_index": 0, "angle": 0.0, "origin": Vector2(712, 360)},
		])
		runtime.advance(120.0 / ResonanceCatalog.CIRCLE_FRONT_SPEED, Arena.ARENA_RECT)
		var snap := runtime.snapshot()
		var fronts := DeveloperResonanceGeometry.build_snapshot({"waves": snap.waves}, Arena.ARENA_RECT)
		var arcs := Contact.build_snapshot({"groups_by_type": snap.groups_by_type, "simulation_age": snap.simulation_age}, Arena.ARENA_RECT)
		for lines in [fronts, arcs]:
			var barbed: bool = lines.any(func(c): return c.get("visual_role") == &"hostile_teeth")
			_expect(barbed == (owner == &"enemy"), "only enemy fronts and arcs are barbed: " + str(owner))
		var violet: Color = ResonanceCatalog.color_spec(0).color
		_expect(fronts.any(func(c): return c.type == &"polyline" and c.color.is_equal_approx(Color(violet, c.color.a))),
				"the core keeps the instrument's colour on both sides")
		var group: Dictionary = snap.groups_by_type.ff[0].duplicate(true)
		group.second.owner = &"player" if owner == &"enemy" else &"enemy"
		var invalid := Contact.build_snapshot({"groups_by_type": {"ff": [group]}, "simulation_age": 0.0}, Arena.ARENA_RECT)
		_expect(invalid.is_empty() and not Contact.pair_hits(group, group.points[0], 1, 0), "a foreign pair cannot draw or hit")
		runtime.finish_async_work()


func _check_projections() -> void:
	var runtime := ResonanceRuntime.new()
	for owner in [&"player", &"enemy"]:
		var y := 260 if owner == &"enemy" else 450
		runtime.fire_volley([
			{"owner": owner, "source_id": 1, "color_index": 0, "angle": 0.0, "origin": Vector2(568, y)},
			{"owner": owner, "source_id": 2, "color_index": 1, "angle": 0.0, "origin": Vector2(712, y)},
		])
	runtime.advance(120.0 / ResonanceCatalog.CIRCLE_FRONT_SPEED, Arena.ARENA_RECT)
	var snapshot := runtime.snapshot()
	var groups: Array = snapshot.groups_by_type.fs
	_expect(groups.size() == 2, "one projection per team, got %d" % groups.size())
	_expect(groups.size() == 2 and not is_same(groups[0].global_state, groups[1].global_state),
			"overlapping projections share neither an anchor nor a graph")
	_expect(snapshot.safe_zones.size() == 8, "eight enemy crossings, got %d" % snapshot.safe_zones.size())
	runtime.advance(ResonanceRuntime.RADIAL_WAVE_LIFETIME, Arena.ARENA_RECT)
	var events := runtime.drain_events()
	for kind in [&"resonance_started", &"resonance_ended"]:
		var emitted := events.filter(func(e): return e.type == kind)
		_expect(emitted.size() == 2 and emitted[0].side != emitted[1].side, "each side emits only its own " + str(kind))
	runtime.clear()
	for owner in [&"enemy", &"player"]:
		runtime.fire_volley([{"owner": owner, "source_id": 1, "color_index": 3,
				"angle": 0.0, "origin": Vector2(572, 330)}], owner == &"player")
	_expect(runtime.waves.size() == 2 and not runtime.waves[0].persistent and runtime.waves[1].persistent,
			"cascade does not promote another side's spiral when numeric IDs match")
	runtime.fire_volley([{"owner": &"enemy", "source_id": 1, "color_index": 3,
			"angle": 0.0, "origin": Vector2(572, 330)}], true)
	runtime.remove_persistent_waves(&"player")
	_expect(runtime.waves[0].persistent and not runtime.waves[1].persistent,
			"releasing the player's barrage does not release a hostile spiral")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
