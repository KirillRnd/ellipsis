extends SceneTree

# Reproduce the mixed Violet/Cyan/Green field missing from pair-only benchmarks.
# This measures CPU preparation, not GPU rendering or human frame pacing.
const STEP := 1.0 / 60.0
const WARMUP := 180
const SAMPLES := 300
const SOURCES: Array[Dictionary] = [
	{"source_id": 1, "color_index": 0, "origin": Vector2(345, 255), "angle": 0.0, "owner": &"enemy"},
	{"source_id": 2, "color_index": 0, "origin": Vector2(875, 245), "angle": 0.0, "owner": &"enemy"},
	{"source_id": 3, "color_index": 2, "origin": Vector2(488, 252), "angle": 0.0, "owner": &"player"},
	{"source_id": 4, "color_index": 3, "origin": Vector2(728, 252), "angle": 0.0, "owner": &"player"},
]


func _initialize() -> void:
	var runtime := ResonanceRuntime.new()
	var runtime_times: Array[int] = []
	var geometry_times: Array[int] = []
	var combined_times: Array[int] = []
	var clipping_times: Array[int] = []
	var wave_times: Array[int] = []
	var fingerprints: Array[String] = []
	var max_zones := 0
	var max_resonances := 0
	var max_commands := 0
	var elapsed := ResonatorGameplayRules.T
	for frame in range(WARMUP + SAMPLES):
		var begin := Time.get_ticks_usec()
		elapsed += STEP
		if elapsed >= ResonatorGameplayRules.T:
			elapsed -= ResonatorGameplayRules.T
			runtime.fire_volley(SOURCES, true, elapsed)
		runtime.advance(STEP, Arena.ARENA_RECT)
		var snapshot := runtime.snapshot()
		var after_runtime := Time.get_ticks_usec()
		var commands := DeveloperResonanceGeometry.build_snapshot(snapshot, Arena.ARENA_RECT)
		var after_geometry := Time.get_ticks_usec()
		max_zones = maxi(max_zones, (snapshot.get("safe_zones", []) as Array).size())
		max_resonances = maxi(max_resonances, int(snapshot.get("resonance_count", 0)))
		max_commands = maxi(max_commands, commands.size())
		if frame % 30 == 0:
			fingerprints.append(var_to_bytes(commands).hex_encode().sha256_text())
		if frame >= WARMUP:
			runtime_times.append(after_runtime - begin)
			geometry_times.append(after_geometry - after_runtime)
			combined_times.append(after_geometry - begin)
			clipping_times.append(int(DeveloperResonanceGeometry.last_profile.get("resonance_clip_usec", 0)))
			wave_times.append(int(DeveloperResonanceGeometry.last_profile.get("wave_usec", 0)))
	runtime.finish_async_work()
	var result := {
		"scenario": "v8_arena2_suppression", "frames": WARMUP + SAMPLES,
		"sample_frames": SAMPLES, "simulation_seconds": (WARMUP + SAMPLES) * STEP,
		"runtime_p95_us": percentile(runtime_times, 0.95),
		"geometry_p95_us": percentile(geometry_times, 0.95),
		"wave_geometry_p95_us": percentile(wave_times, 0.95),
		"resonance_clip_p95_us": percentile(clipping_times, 0.95),
		"combined_p50_us": percentile(combined_times, 0.50),
		"combined_p95_us": percentile(combined_times, 0.95),
		"combined_p99_us": percentile(combined_times, 0.99),
		"max_safe_zones": max_zones, "max_resonances": max_resonances,
		"max_commands": max_commands, "geometry_fingerprints": fingerprints,
	}
	print(JSON.stringify(result))
	# Coverage is mandatory. Timing is reported, not falsely equated with GPU FPS.
	if max_zones == 0 or max_resonances == 0:
		push_error("Suppression benchmark did not reach its required mixed combat state")
		quit(1)
	else:
		quit(0)


func percentile(samples: Array[int], fraction: float) -> int:
	var ordered := samples.duplicate()
	ordered.sort()
	return ordered[clampi(ceili(ordered.size() * fraction) - 1, 0, ordered.size() - 1)]
