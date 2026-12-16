extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/adventure_pointer_smoke.gd
## Send neighbouring clicks inside the same old 24-pixel cell through both input paths.

const FIRST := Vector2(247, 284)
const NEXT := FIRST + Vector2(1, 1)
var checks := 0
var failures := 0
var origins: Array[Vector2] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _hover(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)


func _button(point: Vector2, down: bool, code := MOUSE_BUTTON_RIGHT) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = code
	event.pressed = down
	root.push_input(event, true)


func _record(fronts: Array[Dictionary], adventure: Adventure) -> void:
	for front in fronts:
		origins.append(adventure.to_global(front.origin))


func _check_clicks(adventure: Adventure) -> bool:
	var field := adventure.resonance_field()
	var cursor := get_first_node_in_group("phase_cursor") as PhaseCursor
	for point in [FIRST, NEXT]:
		_hover(point)
		await process_frame
		var visual := cursor.get_node("Visual") as TextureRect
		_check((visual.position + visual.pivot_offset).is_equal_approx(point), "compass follows each pixel")
		_button(point, true)
		_button(point, false)
		await process_frame
		# Chapter positions are saved in painting coordinates. The input and
		# the actual rendered instrument must agree to a fraction of a pixel.
		_check(field.placed_count() > 0 and adventure.to_global(field.queue_entries().back().position).distance_to(point) < .001, "exact instrument position")
	_check(field.placed_count() == 2, "independent clicks inside one former grid cell")
	origins.clear()
	field.volley_fired.connect(_record.bind(adventure))
	_button(Vector2(737, 254), true, MOUSE_BUTTON_LEFT)
	_button(Vector2(737, 254), false, MOUSE_BUTTON_LEFT)
	await process_frame
	_check(origins.size() == 2 and origins[0].distance_to(FIRST) < .001 and origins[1].distance_to(NEXT) < .001, "both wave origins agree with the pointer")
	return true


func _ordinary_input() -> bool:
	var cursor := PhaseCursor.new()
	root.add_child(cursor)
	var adventure := preload("res://scenes/Adventure.tscn").instantiate() as Adventure
	root.add_child(adventure)
	var gear: Array[ResonatorInstance] = [
		ResonatorInstance.new(&"violet-a", 0, &"tyrian"),
		ResonatorInstance.new(&"violet-b", 0, &"lissajous"),
		ResonatorInstance.new(&"yellow", 4, &"line"),
	]
	adventure.configure_playable_scene({"id":"pointer"}, gear)
	await process_frame
	_check(await _check_clicks(adventure) == true, "ordinary clicks completed")
	var start := Vector2(575, 389)
	var end := start + Vector2(97, 52)
	_button(start, true)
	_hover(end)
	await process_frame
	_check(adventure._aim_preview.visible and adventure._aim_preview.origin == start, "line preview starts at mouse down")
	_button(end, false)
	var field := adventure.resonance_field()
	var entries := field.queue_entries()
	_check(entries.size() == 3 and entries.back().position == start, "directional instrument keeps exact origin")
	var margin := field.placement_rect.position + Vector2.ONE * ResonatorGameplayRules.PLACEMENT_MARGIN
	_check(field.placement_position(field.placement_rect.position) == margin, "instrument fits at the boundary")
	_check(not field.place(gear[0], Vector2.ZERO), "clicking outside cannot move an instrument")
	adventure.queue_free()
	cursor.queue_free()
	await process_frame
	return true


func _chapter_input() -> bool:
	var host = preload("res://scenes/Chapter.tscn").instantiate()
	root.add_child(host)
	await process_frame
	_check(await _check_clicks(host.adventure) == true, "chapter clicks completed")
	host.waves.restore(host.model.room(), host.model.s, host.canvas.frame_rect)
	var entries: Array = host.adventure.resonance_field().queue_entries()
	_check(entries.size() == 2 and host.adventure.to_global(entries[0].position).distance_to(FIRST) < .001
		and host.adventure.to_global(entries[1].position).distance_to(NEXT) < .001, "room restoration keeps exact positions")
	host.queue_free()
	await process_frame
	return true


func _run() -> void:
	root.get_node("Progress").persistence_enabled = false
	_check(await _ordinary_input() == true, "ordinary scene completed")
	_check(await _chapter_input() == true, "chapter scene completed")
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for i in 30:
		OS.delay_msec(10)
		await process_frame
	print("adventure_pointer_smoke: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
