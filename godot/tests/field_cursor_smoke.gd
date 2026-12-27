extends "res://tests/prologue_dev01_input_smoke.gd"
## .\tools\godot.cmd --headless --path godot --fixed-fps 30 --script res://tests/field_cursor_smoke.gd

const DIRECTIONS := {
	"T": Vector2.UP, "R": Vector2.RIGHT, "B": Vector2.DOWN, "L": Vector2.LEFT,
	"TR": Vector2(1,-1), "BR": Vector2(1,1), "BL": Vector2(-1,1), "TL": Vector2(-1,-1),
	"back": Vector2.DOWN
}
var pointer: PhaseCursor
var host
var focus_colour: Color


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)
		await frames(2)


func _aim(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	await frames(2)
	var art := pointer._visual
	check((art.get_global_transform() * art.pivot_offset).distance_to(at) < .001, "exact hotspot even after rotation and zoom")
	check(not pointer._item_sprite.visible, "empty hand leaves only the compass")
	if pointer._needle.visible:
		await frames(8)
		check(pointer._fold == 1.0, "transition finishes at the authored frame")
		check(pointer._needle.to_global(Vector2.ZERO).distance_to(at) < .001, "locked ring on click")


func _bearing(side: String, angle := INF) -> void:
	var needle := pointer._needle
	if side=="arena":
		check(needle.is_visible_in_tree() and pointer._side==&"arena", "A9 at a battle")
		check(pointer._visual.self_modulate.a==0 and not pointer._iris.visible, "no ordinary reticle on arena entry")
		check(is_equal_approx(pointer._visual.rotation, angle), "A9 follows the authored bearing")
		return
	check(needle.is_visible_in_tree() == DIRECTIONS.has(side), "direction only for passages " + side)
	if DIRECTIONS.has(side):
		var axis := (needle.to_global(Vector2.UP * 30) - pointer.get_world_position()).normalized()
		var expected := Vector2.UP.rotated(angle) if is_finite(angle) else Vector2(DIRECTIONS[side]).normalized()
		check(axis.dot(expected) > .9999, "physical arrow follows passage " + side)
		check(pointer._visual.self_modulate.a == 0 and not pointer._iris.visible, "only the folded compass is shown")


func _inspect_exit(side: String, angle: float) -> void:
	var at := pointer.get_world_position()
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_TAB
		event.physical_keycode = KEY_TAB
		event.pressed = down
		root.push_input(event, true)
		await frames(9)
		check(host.canvas.hint == down, "inspection key state")
		_bearing(side, angle)
		check(pointer._fold == 1 and pointer._needle.to_global(Vector2.ZERO).distance_to(at) < .001,
			"the locked joint stays on the click while inspecting exits")


func _prologue(progress: ProgressState) -> void:
	progress.reset_for_new_game(false)
	p = preload("res://scenes/PrologueFourRooms.tscn").instantiate()
	p.perform_scene_transition = false
	root.add_child(p)
	await frames(5)
	pointer = p.adventure.field_cursor()
	await drain()
	var table := p.adventure.item_by_id(&"blueprint_table")
	await _aim(table.center_position())
	focus_colour = pointer._visual.modulate
	check(table.hovered and focus_colour != Color.WHITE, "paper and compass react together")
	_bearing("Z")
	await _aim(Vector2(1111, 352))
	check(not table.hovered and pointer._visual.modulate == Color.WHITE, "HUD has no scene highlight")
	p.queue_free()
	await frames(3)


func _chapter(id: String) -> void:
	host = preload("res://scenes/Chapter.tscn").instantiate()
	host.qa_room = id
	host.qa_interactive = true
	root.add_child(host)
	await frames(2)
	pointer = host.adventure.field_cursor()
	for route in host.model.room().routes:
		await _aim(host.art_space.to_global(host.canvas.point(route.pin)))
		if route.to == host.detail_return():
			check(not pointer._needle.visible and host.canvas.look_at != route.to, "no invisible return on " + id)
			continue
		var side: String = route.side
		if host.model.data.rooms[route.to].kind=="arena" and route.to not in host.model.s.cleared:
			side = "arena"
		var angle := PhaseCursor.route_bearing(route)
		_bearing(side, angle)
		if (id == "port" or side == "arena") and DIRECTIONS.has(route.side):
			await _inspect_exit(side, angle)
		var tint := Color.WHITE if pointer._needle.visible else focus_colour
		check(pointer._visual.modulate == tint, "baked metal only on routes " + id + " -> " + route.to)
	if host.is_detail():
		var leave := host.ui.get_node("LeaveDetail") as Button
		await _aim(leave.get_global_rect().get_center())
		_bearing("back")
		check(pointer._visual.modulate == Color.WHITE, "return uses the original P5 palette on " + id)
	if id == "secret":
		var seam = host.model._point("secret.02")
		var pos: Vector2 = host.art_space.to_global(host.canvas.point(seam.target))
		await _aim(pos)
		check(host.canvas.look_at == seam.id and pointer._visual.modulate == focus_colour, "seam reacts to ordinary hover")
		check(host.ui.object_label(seam) == "Щель под кромкой" and not host.model.taken(seam.name), "seam does not give away the reward")
		await _key(KEY_E)
		await _aim(pos + Vector2(.5,.75))
		check(pointer._visual.texture == PhaseCursor.PRYING_TOOL_TEXTURE and pointer._visual.pivot_offset.x < 2, "working tip touches the seam")
		await _key(KEY_ESCAPE)
		check(host.active_id == "secret" and host.mode.is_empty() and not pointer.is_prying_tool_active(), "Esc first puts the tool away")
		await _key(KEY_J)
		check(host.overlay == "book" and pointer._visual.modulate == Color.WHITE, "journal suspends field cues")
		await _key(KEY_ESCAPE)
		check(host.overlay.is_empty() and pointer._visual.modulate == focus_colour, "focus resumes under a stationary mouse")
		await _key(KEY_ESCAPE)
		check(host.active_id == "vh", "Esc leaves a detail normally")
	host.queue_free()
	await frames(2)


func _run() -> void:
	settings = root.get_node("Settings") as SettingsMenu
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	await _prologue(progress)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json"))
	for id in data.rooms:
		progress.reset_for_new_game(false)
		await _chapter(id)
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for i in 30:
		OS.delay_msec(10)
		await process_frame
	print("field_cursor_smoke: %d checks, %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
