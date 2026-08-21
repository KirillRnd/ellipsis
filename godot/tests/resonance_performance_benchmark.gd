extends SceneTree

const ARENA := Rect2(252.0, 72.0, 996.0, 616.0)
const FRAME_DELTA := 1.0 / 60.0
const QUICK_WARMUP_FRAMES := 18
const QUICK_SAMPLE_FRAMES := 42
const EXHAUSTIVE_WARMUP_FRAMES := 90
const EXHAUSTIVE_SAMPLE_FRAMES := 240
const SOURCE_POSITIONS := [
	Vector2(0.22, 0.34),
	Vector2(0.50, 0.25),
	Vector2(0.78, 0.34),
	Vector2(0.34, 0.72),
	Vector2(0.66, 0.72),
]
const INCOMPATIBLE_PAIRS := [Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4)]
const DEFAULT_ASSERTED_BUDGET_USEC := 7400


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var exhaustive := "--exhaustive" in arguments
	var case_filter := _argument_value(arguments, "--case=")
	var source_count := maxi(1, int(_argument_value(arguments, "--sources=").to_int())) if not _argument_value(arguments, "--sources=").is_empty() else SOURCE_POSITIONS.size()
	var budget_argument := _argument_value(arguments, "--assert-budget-us=")
	var asserted_budget_usec := (
		maxi(0, int(budget_argument.to_int()))
		if not budget_argument.is_empty()
		else DEFAULT_ASSERTED_BUDGET_USEC
	)
	var warmup_frames := EXHAUSTIVE_WARMUP_FRAMES if exhaustive else QUICK_WARMUP_FRAMES
	var sample_frames := EXHAUSTIVE_SAMPLE_FRAMES if exhaustive else QUICK_SAMPLE_FRAMES
	var reports: Array[Dictionary] = []
	for color_index in range(ResonanceCatalog.COLORS.size()):
		if not case_filter.is_empty() and case_filter != "same_%d" % color_index:
			continue
		var report := _benchmark_color(color_index, source_count, warmup_frames, sample_frames)
		reports.append(report)
		print(JSON.stringify(report))
	var mixed_pairs := [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4), Vector2i(4, 5), Vector2i(5, 6)]
	for pair in mixed_pairs:
		if not case_filter.is_empty() and case_filter != "mixed_%d_%d" % [pair.x, pair.y]:
			continue
		var report := _benchmark_pair(pair, source_count, warmup_frames, sample_frames)
		reports.append(report)
		print(JSON.stringify(report))
	for pair in INCOMPATIBLE_PAIRS:
		var case_id := "incompatible_%d_%d" % [pair.x, pair.y]
		if not case_filter.is_empty() and case_filter != case_id:
			continue
		var report := _benchmark_pair(pair, source_count, warmup_frames, sample_frames, case_id)
		reports.append(report)
		print(JSON.stringify(report))
	var over_budget: Array[String] = []
	if asserted_budget_usec > 0:
		for report in reports:
			if int(report["combined_p95_us"]) > asserted_budget_usec:
				over_budget.append("%s=%dus" % [report["case"], int(report["combined_p95_us"])])
	print(JSON.stringify({"benchmark": "resonance_stress_v1", "exhaustive": exhaustive, "sources": source_count, "budget_usec": asserted_budget_usec, "over_budget": over_budget, "reports": reports}))
	if not over_budget.is_empty():
		push_error("resonance performance budget exceeded: %s > %dus" % [", ".join(over_budget), asserted_budget_usec])
		quit(1)
	else:
		quit(0)


func _argument_value(arguments: PackedStringArray, prefix: String) -> String:
	for argument in arguments:
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""


func _benchmark_color(color_index: int, source_count: int, warmup_frames: int, sample_frames: int) -> Dictionary:
	var colors: Array[int] = []
	for _index in range(source_count):
		colors.append(color_index)
	return _run_case("same_%d" % color_index, colors, warmup_frames, sample_frames)


func _benchmark_pair(pair: Vector2i, source_count: int, warmup_frames: int, sample_frames: int, case_id: String = "") -> Dictionary:
	var colors: Array[int] = []
	for index in range(source_count):
		colors.append(pair.x if index % 2 == 0 else pair.y)
	return _run_case(case_id if not case_id.is_empty() else "mixed_%d_%d" % [pair.x, pair.y], colors, warmup_frames, sample_frames)


func _run_case(case_id: String, colors: Array[int], warmup_frames: int, sample_frames: int) -> Dictionary:
	var runtime := ResonanceRuntime.new()
	var sources: Array[Dictionary] = []
	for index in range(colors.size()):
		var normalized: Vector2 = _source_position(index, colors.size())
		var position := ARENA.position + normalized * ARENA.size
		var toward_center := (ARENA.get_center() - position).angle()
		sources.append({
			"source_id": index + 1,
			"color_index": colors[index],
			"origin": position,
			"angle": toward_center,
		})
	var runtime_samples: Array[int] = []
	var render_samples: Array[int] = []
	var safe_zone_samples: Array[int] = []
	var wave_render_samples: Array[int] = []
	var resonance_build_samples: Array[int] = []
	var resonance_clip_samples: Array[int] = []
	var max_commands := 0
	var max_points := 0
	var max_safe_zones := 0
	var max_command_types := {}
	var cascade_accumulator := ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL
	for frame in range(warmup_frames + sample_frames):
		cascade_accumulator += FRAME_DELTA
		if cascade_accumulator >= ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL:
			cascade_accumulator -= ResonanceCatalog.GAME_RESONATOR_VOLLEY_INTERVAL
			runtime.fire_volley(sources, true, cascade_accumulator)
		var runtime_started := Time.get_ticks_usec()
		runtime.advance(FRAME_DELTA, ARENA)
		var runtime_usec := Time.get_ticks_usec() - runtime_started
		var snapshot := runtime.snapshot()
		var render_started := Time.get_ticks_usec()
		var commands := DeveloperResonanceGeometry.build_snapshot(snapshot, ARENA)
		var render_usec := Time.get_ticks_usec() - render_started
		if frame < warmup_frames:
			continue
		runtime_samples.append(runtime_usec)
		render_samples.append(render_usec)
		safe_zone_samples.append(int(snapshot.get("safe_zone_usec", 0)))
		wave_render_samples.append(int(DeveloperResonanceGeometry.last_profile.get("wave_usec", 0)))
		resonance_build_samples.append(int(DeveloperResonanceGeometry.last_profile.get("resonance_build_usec", 0)))
		resonance_clip_samples.append(int(DeveloperResonanceGeometry.last_profile.get("resonance_clip_usec", 0)))
		max_safe_zones = maxi(max_safe_zones, (snapshot.get("safe_zones", []) as Array).size())
		if commands.size() > max_commands:
			max_commands = commands.size()
			max_command_types = _command_type_counts(commands)
		max_points = maxi(max_points, _command_point_count(commands))
	runtime.finish_async_work()
	return {
		"case": case_id,
		"runtime_p50_us": _percentile(runtime_samples, 0.50),
		"runtime_p95_us": _percentile(runtime_samples, 0.95),
		"runtime_p99_us": _percentile(runtime_samples, 0.99),
		"safe_zone_p50_us": _percentile(safe_zone_samples, 0.50),
		"safe_zone_p95_us": _percentile(safe_zone_samples, 0.95),
		"safe_zone_p99_us": _percentile(safe_zone_samples, 0.99),
		"wave_render_p95_us": _percentile(wave_render_samples, 0.95),
		"resonance_build_p95_us": _percentile(resonance_build_samples, 0.95),
		"resonance_clip_p95_us": _percentile(resonance_clip_samples, 0.95),
		"render_p50_us": _percentile(render_samples, 0.50),
		"render_p95_us": _percentile(render_samples, 0.95),
		"render_p99_us": _percentile(render_samples, 0.99),
		"combined_p95_us": _paired_percentile(runtime_samples, render_samples, 0.95),
		"max_commands": max_commands,
		"max_command_types": max_command_types,
		"max_points": max_points,
		"max_safe_zones": max_safe_zones,
	}


func _source_position(index: int, source_count: int) -> Vector2:
	if source_count <= SOURCE_POSITIONS.size():
		return SOURCE_POSITIONS[index]
	# Deterministic sunflower distribution keeps arbitrary source counts
	# separated without changing the benchmark arena or introducing a cap.
	var golden_angle := PI * (3.0 - sqrt(5.0))
	var ratio := sqrt((float(index) + 0.5) / float(source_count))
	return Vector2(0.5, 0.5) + Vector2.from_angle(float(index) * golden_angle) * (0.39 * ratio)


func _command_type_counts(commands: Array[Dictionary]) -> Dictionary:
	var counts := {}
	for command in commands:
		var command_type := String(command.get("type", &"unknown"))
		counts[command_type] = int(counts.get(command_type, 0)) + 1
	return counts


func _command_point_count(commands: Array[Dictionary]) -> int:
	var total := 0
	for command in commands:
		match StringName(command.get("type", &"")):
			&"multiline":
				total += (command["points"] as PackedVector2Array).size()
			&"polyline":
				total += (command["points"] as PackedVector2Array).size()
			&"line":
				total += 2
			&"arc":
				total += int(command["point_count"]) + 1
			&"circle":
				total += 1
	return total


func _percentile(samples: Array[int], ratio: float) -> int:
	if samples.is_empty():
		return 0
	var sorted := samples.duplicate()
	sorted.sort()
	return sorted[clampi(ceili(float(sorted.size()) * ratio) - 1, 0, sorted.size() - 1)]


func _paired_percentile(first: Array[int], second: Array[int], ratio: float) -> int:
	var combined: Array[int] = []
	for index in range(mini(first.size(), second.size())):
		combined.append(first[index] + second[index])
	return _percentile(combined, ratio)
