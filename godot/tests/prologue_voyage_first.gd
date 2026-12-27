extends "res://tests/prologue_voyage_route.gd"
## Exercise the same physical mouse bindings as the chapter, immediately after
## fitting the first instrument. The house and its close-up have separate fields.

func _run() -> void:
	progress = root.get_node("Progress")
	progress.persistence_enabled = false
	menu = root.get_node("Settings")
	await _fresh()
	if failures == 0:
		await _first_fields()
	await _close()
	await _finish_audio()
	print("prologue_voyage_first: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)


func _first_fields() -> void:
	var table := Vector2(740, 412)
	var house := Vector2(734, 524)
	_points({"stones": Vector2(159, 296), "chart": Vector2(255, 393)})
	await _shoot("table", table)
	await _back()
	_points({"stones": Vector2(106, 444), "chart": Vector2(291, 516)})
	await _shoot("home", house)
	await _hit("table")
	_verify_device(table)
	await _back()
	_verify_device(house)
	await _hit("camp")
	await _confirm_lesson("receiver")
	await _read()
	_check(not game.adventure._crossbar_available and not game.adventure._ability_hud._crossbar_slot.visible, "no early Crossbar")
	for binding in InputMap.action_get_events(&"crossbar"):
		if binding is InputEventKey:
			await _key(binding.physical_keycode if binding.physical_keycode != KEY_NONE else binding.keycode)
			break
	_check(game.stage.mode != "pry" and not game.done.has("break"), "no Crossbar shortcut before A3")
	_check(game.adventure.resonance_field().placed_count() == 0, "camp starts with an empty field")
	await _fire("glass", 1)
	_check(game.done.has("glass"), "the same instrument can now release the screen")
	await _read()
	await _ring_lesson()


func _shoot(room: String, local: Vector2) -> void:
	battle = room + "/first"
	var field: AdventureResonanceField = game.adventure.resonance_field()
	_check(game.at == room and game.adventure.get_node("PlayableHud").visible, "controls available")
	_check(field.placed_count() == 0, "a new location starts with a clear board")
	var point: Vector2 = game.stage.art_space.to_global(local).round()
	await _click(point, MOUSE_BUTTON_RIGHT)
	_verify_device(local)
	var shot := Vector2(1096, 551)
	_check(game.stage.canvas.target_at(shot) == "", "unobstructed shot")
	await _click(game.stage.art_space.to_global(shot))
	var fronts: Array = field.runtime_snapshot().waves
	if _check(fronts.size() == 1, "left click fires one wave"):
		_check(fronts[0].origin.distance_to(local) < 1.0, "the wave originates at the clicked position")


func _verify_device(local: Vector2) -> void:
	var queue: Array = game.adventure.resonance_field().queue_entries()
	if _check(queue.size() == 1, "one instrument on the field in " + game.at):
		_check(queue[0].instance.resonator_instance_id == &"voyage-f1", "the fitted handmade Violet")
		_check(ResonatorVisualCatalog.texture_for_instance(queue[0].instance) == Places.Violet, "same homemade instrument on the table and on the field")
		_check(queue[0].position.distance_to(local) < 1.0, "correct room-specific position")
