extends SceneTree

const PLAYER_SCENE := preload("res://scenes/Player.tscn")

var failures: Array[String] = []
var impacts: Array[Dictionary] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var player := PLAYER_SCENE.instantiate() as PlayerController
	root.add_child(player)
	await process_frame
	player.global_position = Vector2(480.0, 360.0)
	player.crossbar_enabled = true
	player.controls_enabled = true
	player.crossbar_drive_impact.connect(_on_crossbar_impact)

	Input.action_press(&"crossbar")
	player._input(_crossbar_event(true))
	Input.action_release(&"crossbar")
	player._input(_crossbar_event(false))
	await _wait_physics_frames(30)
	check(impacts.size() == 1 and not bool(impacts[0].get("long", true)), "quick real E press commits one short Prying Tool")

	Input.action_press(&"crossbar")
	player._input(_crossbar_event(true))
	await _wait_physics_frames(14)
	Input.action_release(&"crossbar")
	player._input(_crossbar_event(false))
	await _wait_physics_frames(30)
	check(impacts.size() == 2 and bool(impacts[1].get("long", false)), "held real E press commits one long Prying Tool")

	Input.action_release(&"crossbar")
	player.queue_free()
	await process_frame
	if failures.is_empty():
		print("crossbar_input_smoke: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _wait_physics_frames(count: int) -> void:
	for _index in range(count):
		await physics_frame


func _crossbar_event(pressed: bool) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = &"crossbar"
	event.pressed = pressed
	return event


func _on_crossbar_impact(origin: Vector2, direction: Vector2, is_oriented: bool) -> void:
	impacts.append({"origin": origin, "direction": direction, "long": is_oriented})


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
