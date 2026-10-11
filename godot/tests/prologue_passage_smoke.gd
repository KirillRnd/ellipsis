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
		check(gate.global_position == Vector2(640,84), "upper rope attachments on arena edge " + str(room))
		var drawing := gate._passage_visual
		check(drawing != null and drawing.texture.resource_path == "res://assets/prologue/passage/closed.png", "new CLOSED " + str(room))
		check(drawing.texture.get_size() == Vector2(1161,612), "accepted fabric canvas")
		check(is_equal_approx(drawing.global_scale.x, 0.35), "fabric enlarged 1.75 times")
		check(drawing.to_global(Vector2(155-580.5,280-306)).is_equal_approx(Vector2(491.075,84)), "author left red peg exactly at edge")
		check(drawing.to_global(Vector2(1009-580.5,280-306)).is_equal_approx(Vector2(789.975,84)), "author right red peg exactly at edge")
		check(drawing.to_global(Vector2(0,218)).is_equal_approx(Vector2(640,169.4)), "fabric ground contact")
		for wall_name in ["LeftWall", "RightWall"]:
			var wall := gate.get_node(wall_name) as StaticBody2D
			var shape := wall.get_node("CollisionShape2D") as CollisionShape2D
			check(is_equal_approx(wall.global_position.y,126.7), "side wall midpoint fits fabric")
			check(is_equal_approx((shape.shape as RectangleShape2D).size.y * gate.scale.y,85.4), "side wall depth fits fabric")
		await process_frame
		check(not gate._closed_curtain.disabled, "closed fabric blocks entrance")
		check(drawing.material == null and gate.material == null, "no passage shader")
		var collision_before := wall_geometry(gate)
		gate.set_open(true)
		await process_frame
		check(gate._closed_curtain.disabled, "open fabric clears entrance")
		check(drawing.texture.resource_path == "res://assets/prologue/passage/open.png" and wall_geometry(gate) == collision_before, "OPEN only changes texture")
		check(game._arena_config(room)["exit"]["trigger"] == Rect2(570,143.4,140,26), "exit trigger matches moved entrance")
	old_gate.set_open(true)
	game._show_room(11, false)
	check(not game._exit_gate.visible and game._exit_gate.get_node("LeftWall").collision_layer == 0 and game._exit_gate.get_node("ClosedCurtain").collision_layer == 0, "boss arena has no hidden passage obstacles")
	game._show_room(4, false)
	check(not game._exit_gate.visible and game._exit_gate.get_node("RightWall").collision_layer == 0, "document scene has no passage obstacles")
	check(wall_geometry(old_gate) == geometry, "Old Sluice physical geometry unchanged")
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
