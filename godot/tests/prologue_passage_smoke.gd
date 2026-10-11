extends SceneTree

var failed := false
func check(value: bool, label: String) -> void:
	if not value:
		failed = true
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func wall_geometry(gate: ExitGate) -> Array:
	var result := []
	for name in ["LeftWall", "RightWall"]:
		var wall := gate.get_node(name) as StaticBody2D
		var shape := wall.get_node("CollisionShape2D") as CollisionShape2D
		result.append([wall.global_transform, (shape.shape as RectangleShape2D).size])
	return result

func run() -> void:
	var old_gate := load("res://scenes/ExitGate.tscn").instantiate() as ExitGate
	root.add_child(old_gate)
	old_gate.configure(Rect2(600,60,80,26))
	var geometry := wall_geometry(old_gate)
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	var game := load("res://scenes/PrologueFourRooms.tscn").instantiate() as PrologueFourRooms
	root.add_child(game)
	for i in range(3): await process_frame
	for room in [3,6,9]:
		game._show_room(room, false)
		var gate := game._exit_gate
		check(wall_geometry(gate) == geometry, "physical side walls unchanged " + str(room))
		check(gate.global_position == Vector2(640,60), "anchor unchanged " + str(room))
		var drawing := gate._passage_visual
		check(drawing != null and drawing.texture.resource_path == "res://assets/prologue/passage/closed.png", "new CLOSED " + str(room))
		check(drawing.texture.get_size() == Vector2(1161,612), "accepted fabric canvas")
		check(is_equal_approx(drawing.global_scale.x, 0.2), "developer fabric drawing scale")
		check(drawing.global_position == Vector2(640,60), "common fabric alignment")
		check(drawing.to_global(Vector2(0,218)).is_equal_approx(Vector2(640,103.6)), "fabric threshold within exit trigger")
		check(drawing.material == null and gate.material == null, "no passage shader")
		var collision_before := wall_geometry(gate)
		gate.set_open(true)
		check(drawing.texture.resource_path == "res://assets/prologue/passage/open.png" and wall_geometry(gate) == collision_before, "OPEN only changes texture")
		check(game._arena_config(room)["exit"]["trigger"] == Rect2(600,90,80,38), "exit trigger unchanged")
	old_gate.set_open(true)
	check(old_gate.frame == 1 and old_gate._passage_visual == null and old_gate.texture.resource_path == "res://assets/arena/gate_two_state_sheet.png", "shared Old Sluice asset unchanged")
	old_gate.queue_free()
	game.queue_free()
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	audio.queue_free()
	for i in range(12): await process_frame
	print("prologue_passage_smoke: ", "FAIL" if failed else "PASS", " (state/geometry check; gameplay separately)")
	quit(1 if failed else 0)
