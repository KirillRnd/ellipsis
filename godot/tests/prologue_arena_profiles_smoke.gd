extends SceneTree

const ARENA_CATALOG := preload("res://scripts/adventure/PrologueArenaCatalog.gd")

var failures: Array[String] = []


func _init() -> void:
	var expected := {
		3: {"scene_id": "1.4", "sources": 1, "objective": &"cyan_short_volley", "tutorial": &"prologue.arena.cyan"},
		6: {"scene_id": "2.3", "sources": 2, "objective": &"zg_under_pressure", "tutorial": &"prologue.arena.zg"},
		9: {"scene_id": "3.3", "sources": 3, "objective": &"full_trio_fifo", "tutorial": &"prologue.arena.trio"},
		11: {"scene_id": "4.2", "sources": 0, "objective": &"defeat_astarim", "tutorial": &"prologue.arena.astarim"},
	}
	var signatures := {}
	for room_index in expected:
		var profile: Dictionary = ARENA_CATALOG.profile(room_index)
		var contract: Dictionary = expected[room_index]
		check(String(profile.get("scene_id", "")) == contract["scene_id"], "room %d keeps scene ID %s" % [room_index, contract["scene_id"]])
		check(Vector2(profile.get("player_spawn", Vector2.ZERO)) == ARENA_CATALOG.BASE_PLAYER_SPAWN, "%s uses the shared lower-center spawn anchor" % contract["scene_id"])
		check(Rect2(profile.get("safe_start_rect", Rect2())).has_point(profile["player_spawn"]), "%s spawn is inside its authored safe start area" % contract["scene_id"])
		check((profile.get("enemy_sources", []) as Array).size() == int(contract["sources"]), "%s has its authored Violet source count" % contract["scene_id"])
		check(StringName(profile.get("objective", &"")) == contract["objective"], "%s has a stable objective" % contract["scene_id"])
		check(StringName(profile.get("tutorial_id", &"")) == contract["tutorial"], "%s has a stable tutorial ID" % contract["scene_id"])
		check(not (profile.get("exit", {}) as Dictionary).is_empty(), "%s defines its exit contract" % contract["scene_id"])
		if StringName((profile.get("exit", {}) as Dictionary).get("mode", &"")) == &"gate":
			var gate: Rect2 = profile["exit"]["rect"]
			var trigger: Rect2 = profile["exit"]["trigger"]
			check(gate == ARENA_CATALOG.FABRIC_EXIT_RECT, "%s uses the prologue fabric gate" % contract["scene_id"])
			check(trigger == ARENA_CATALOG.FABRIC_EXIT_TRIGGER, "%s uses the fabric gate trigger" % contract["scene_id"])
			check(SceneUiContract.ARENA_RECT.encloses(gate) and gate.encloses(trigger), "%s keeps gate and trigger inside the framed playfield" % contract["scene_id"])
		var safe_start: Rect2 = profile["safe_start_rect"]
		for source in profile.get("enemy_sources", []):
			check(Vector2(source.get("direction", Vector2.ZERO)).length_squared() > 0.9, "%s source has a direction" % contract["scene_id"])
			check(float(source.get("first_beat", 0.0)) > 0.0 and is_equal_approx(fposmod(float(source.get("first_beat", 0.0)), 1.0), 0.0), "%s source activates on a whole metronome beat" % contract["scene_id"])
			check(not source.has("period_beats"), "%s cannot author a private Resonator launch period" % contract["scene_id"])
			check(int(source.get("hit_points", 0)) > 0, "%s source is a damageable target with a health bar" % contract["scene_id"])
			check(not safe_start.has_point(Vector2(source.get("position", Vector2.ZERO))), "%s keeps every Violet source outside the safe initial area" % contract["scene_id"])
		signatures["%s|%s|%s" % [profile.get("target", profile.get("boss", {})), profile.get("enemy_sources", []), profile.get("objective", &"")]] = true
	check(signatures.size() == 4, "all four Arena profiles have distinct geometry and lesson signatures")

	var duel: Dictionary = ARENA_CATALOG.profile(11)
	check(not ARENA_CATALOG.profile(9).has("required_directional_color"), "3.3 has no Yellow aiming completion condition")
	var boss: Dictionary = duel["boss"]
	check(Vector2(boss["position"]).distance_to(SceneUiContract.ARENA_RECT.get_center()) < 90.0, "4.2 composes Astarim near the playfield center")
	check((boss.get("initial_phase_beats", []) as Array).size() == 4, "4.2 defines the initial FIFO and volley phases in beats")
	check(not boss.has("volley_period_beats"), "Astarim uses the shared automatic Resonator period")
	check(StringName((duel["exit"] as Dictionary)["mode"]) == &"boss_defeat", "4.2 exits through Astarim's defeat")

	if failures.is_empty():
		print("prologue_arena_profiles_smoke: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
