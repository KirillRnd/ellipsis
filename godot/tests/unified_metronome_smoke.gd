extends SceneTree

const OLD_SLUICE_CATALOG := preload("res://scripts/dungeons/OldSluiceCatalog.gd")
const PROLOGUE_ARENA_CATALOG := preload("res://scripts/adventure/PrologueArenaCatalog.gd")
const METRONOME := preload("res://scripts/resonance/GameplayMetronome.gd")

var failures: Array[String] = []


func _init() -> void:
	check(is_equal_approx(METRONOME.T, ResonatorGameplayRules.T), "one T is shared by every gameplay runtime")
	check(is_equal_approx(METRONOME.D, ResonatorGameplayRules.D), "one d is shared by every gameplay runtime")
	check(is_equal_approx(ResonanceCatalog.CIRCLE_FRONT_SPEED, METRONOME.speed()), "front speed is exactly d/T")
	check(is_equal_approx(PlayerController.SPEED, METRONOME.speed(PlayerController.MOVE_STEPS_PER_BEAT)), "Colorless speed is derived from d/T")

	var forbidden := [&"game_speed", &"battle_length", &"next_emitter_delay", &"interval", &"initial_delay", &"active_at", &"volley_interval", &"reposition_interval", &"move_speed", &"wave"]
	for encounter_id in OLD_SLUICE_CATALOG.get_dungeon_sequence("old_sluice"):
		var profile: Dictionary = OLD_SLUICE_CATALOG.get_encounter(encounter_id)
		check(float(profile.get("duration_beats", 0.0)) > 0.0, "%s has a beat duration" % encounter_id)
		check(not _contains_key_recursive(profile, forbidden), "%s contains no legacy timing or wave profile" % encounter_id)
		for source in profile.get("emitters", []):
			check(float(source.get("period_beats", 0.0)) > 0.0, "%s source has a metronome period" % encounter_id)

	for room_index in [3, 6, 9]:
		var profile: Dictionary = PROLOGUE_ARENA_CATALOG.profile(room_index)
		for source in profile.get("enemy_sources", []):
			check(float(source.get("period_beats", 0.0)) > 0.0 and source.has("first_beat"), "%s opponent uses beat scheduling" % profile["scene_id"])
	var boss: Dictionary = PROLOGUE_ARENA_CATALOG.profile(11)["boss"]
	check(boss.has("initial_phase_beats") and boss.has("volley_period_beats") and boss.has("reposition_period_beats"), "Astarim uses the shared beat contract")

	if failures.is_empty():
		print("unified_metronome_smoke: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _contains_key_recursive(value, keys: Array) -> bool:
	if value is Dictionary:
		for key in value:
			if StringName(key) in keys or _contains_key_recursive(value[key], keys):
				return true
	elif value is Array:
		for child in value:
			if _contains_key_recursive(child, keys):
				return true
	return false


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
