extends SceneTree

const FIXTURE := "res://tests/fixtures/v7_suppression_geometry.json"


func _initialize() -> void:
	var reference_path := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--reference="):
			reference_path = argument.trim_prefix("--reference=")
	var geometry = load(reference_path) if not reference_path.is_empty() else SafeZoneGeometry
	var random := RandomNumberGenerator.new()
	random.seed = 8127306
	var hashes: Array[String] = []
	for case_index in range(256):
		var zones: Array[Dictionary] = []
		for zone_index in range(case_index % 12):
			zones.append(geometry.make_zone(str(zone_index), Vector2(random.randf_range(-60, 60), random.randf_range(-60, 60)), random.randf_range(8, 42), Color(0.3, 0.5, 0.7), "fixture"))
		var points := PackedVector2Array()
		var count: int = [2, 8, 33, 65, 193][case_index % 5]
		var center := Vector2(random.randf_range(-80, 80), random.randf_range(-80, 80))
		var radius := random.randf_range(1, 100)
		for point_index in range(count):
			var angle := TAU * float(point_index) / float(maxi(1, count - 1))
			var point := center + Vector2.from_angle(angle) * radius * (1.0 + 0.2 * sin(angle * 5.0))
			if point_index > 0 and case_index % 9 == 0 and point_index % 7 == 0:
				point = points[-1] # Degenerate edges must keep the old treatment.
			points.append(point)
		var clipped: Dictionary = geometry.clip_polyline(points, geometry.prepare_zones(zones), Color.WHITE)
		hashes.append(var_to_bytes(clipped).hex_encode().sha256_text())
	if not reference_path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/fixtures"))
		var output := FileAccess.open(FIXTURE, FileAccess.WRITE)
		output.store_string(JSON.stringify({"source": "7.0 f8007b3 SafeZoneGeometry", "seed": 8127306, "hashes": hashes}, "\t"))
		output.close()
		print("Recorded accepted v7 clipping fixtures")
		quit(0)
		return
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var failures: Array[int] = []
	for index in range(hashes.size()):
		if index >= expected["hashes"].size() or hashes[index] != expected["hashes"][index]:
			failures.append(index)
	if not failures.is_empty():
		push_error("Suppression geometry differs from accepted v7: %s" % str(failures))
		quit(1)
	else:
		print("v8_suppression_equivalence_smoke: PASS (256 accepted-v7 geometry fixtures)")
		quit(0)
