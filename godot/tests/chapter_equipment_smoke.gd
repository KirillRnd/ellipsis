extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/chapter_equipment_smoke.gd
const Model := preload("res://scripts/chapter/ChapterState.gd")
const Equipment := preload("res://scripts/chapter/ChapterEquipment.gd")
const Waves := preload("res://scripts/chapter/ChapterWaves.gd")
const Field := preload("res://scripts/chapter/TrialField.gd")
const F := Equipment.VIOLET
const B := Equipment.BLUE
const EMPTY := [&"", &"", &"", &""]
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	var model := Model.new(JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json")))
	model.restore({"room": "bank", "bag": [Model.BLUE_TWO], "tri": ["Ф", "С", "Ф"]})
	_check(model.gear.vertices() == [F[0], B[1], F[2]], "legacy chapter with second blue")
	model.gear.apply([F[0], B[0], F[1]], EMPTY)
	_check(model.gear.vertices() == [F[0], B[1], F[2]], "reject unowned blue")
	model.restore({})
	model.inherit_blueprint([F[2], &"", F[0]])
	_check(model.gear.vertices() == [F[2], F[1], F[0]], "fill unfinished prologue")
	model._give(Model.BLUE_ONE)
	model._give(Model.BLUE_TWO)
	_check(model.gear.vertices() == [F[2], B[1], B[0]], "equip new instruments in order")
	for title in Equipment.INSERTS:
		model._give(title)
	var chosen := [F[1], F[2], F[0]]
	model.gear.apply(chosen, Equipment.INSERTS)
	model.gear.apply([F[0], F[0], F[1]], EMPTY)
	model.gear.apply([F[1], F[0], F[2]], [Equipment.INSERTS[3], "", "", ""])
	var cfg := ConfigFile.new()
	cfg.set_value("save", "state", model.s)
	var saved := cfg.encode_to_text()
	cfg.clear()
	_check(cfg.parse(saved) == OK, "save roundtrip")
	model.restore(cfg.get_value("save", "state"))
	model.inherit_blueprint([F[1], F[0], F[2]])
	_check(model.gear.vertices() == chosen and model.s.amp == Equipment.INSERTS, "retain last legal chapter layout")

	var adventure: Adventure = preload("res://scenes/Adventure.tscn").instantiate()
	var waves := Waves.new()
	var field := Field.new()
	root.add_child(adventure)
	root.add_child(field)
	waves.bind(adventure)
	waves.restore(model.room(), model.s)
	for p in [Vector2(246,284), Vector2(394,304), Vector2(688,422)]:
		_check(waves.place(p, model.s) == "", "place on field")
	var all := F + B
	var count := 0
	for a in all:
		for b in all:
			for c in all:
				if a == b or a == c or b == c:
					continue
				count += 1
				var ids := [a, b, c]
				var previous := {}
				for ball in waves.balls:
					previous[waves.prepared_ids[ball.i]] = ball.p
				model.gear.apply(ids, EMPTY)
				waves.restore(model.room(), model.s)
				field.setup(model.s.tri, model.s.amp, model.s.vertex_ids)
				_check(waves.prepared_ids == ids and waves.balls.size() == 3, "restore three instruments")
				for ball in waves.balls:
					var id: StringName = ids[ball.i]
					_check(id not in previous or previous[id] == ball.p, "position follows instrument")
					var device := field.devices[ball.i]
					_check(device.resonator_instance_id == id and device.color_index == int(id in B), "arena ID")
					_check(device.visual_variant_id == waves.instruments[ball.i].visual_variant_id, "same art")
	_check(count == 60, "all permutations")
	field.free()
	adventure.free()
	# The three real placements have short samples on the mixer thread.
	root.get_node("Audio").stop_all_sfx()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	print("chapter_equipment_smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
