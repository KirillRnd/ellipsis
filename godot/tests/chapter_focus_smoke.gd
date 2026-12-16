extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/chapter_focus_smoke.gd
const CHAPTER := preload("res://scenes/Chapter.tscn")
const Focus := preload("res://scripts/chapter/ChapterFocus.gd")
var checks := 0
var failures := 0
var host

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func hover(point: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = host.art_space.to_global(point)
	e.global_position = e.position
	root.push_input(e,true)
	await process_frame
	await process_frame

func click(at: Vector2) -> void:
	await hover(host.art_space.to_local(at))
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		root.push_input(event, true)
	await process_frame

func tab(held: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_TAB
	e.physical_keycode = KEY_TAB
	e.pressed = held
	root.push_input(e, true)
	await process_frame
	await process_frame

func room(id: String) -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.reset_for_new_game(false)
	host = CHAPTER.instantiate()
	host.qa_room = id
	host.qa_interactive = true
	root.add_child(host)
	await process_frame
	await process_frame

func leave() -> void:
	host.queue_free()
	await process_frame

func redraw() -> void:
	host.canvas.queue_redraw()
	await process_frame
	await process_frame

func check_placements() -> void:
	var total := 0
	for index in range(1,11):
		var room_id := "zoom-%02d" % index
		await room(room_id)
		var canvas = host.canvas
		var focus: Focus = canvas.focus
		await tab(true)
		if index == 8:
			check(not focus.covers("zoom-08.02"), "no imprint before wax")
			host.model.s.done.append("wax")
			await redraw()
		if index == 4:
			var insert := "zoom-04.06"
			check(focus.covers(insert), "gallery insert visible between shields")
			host.model.act(insert, "take")
			check(not host.model.error.is_empty(), "cannot reach gallery yet")
			host.model.s.done.append("siege.02")
			host.model.s.cleared.append("siege")
			host.model.act(insert, "take")
			await redraw()
			check(host.model.error.is_empty() and not focus.covers(insert), "collected insert vanishes")
		for p in canvas.rm.get("placement", []):
			total += 1
			var id: String = canvas.placed_ids[p.name]
			check(focus.covers(id), id + " via Tab")
			var piece: Node2D = focus._nodes.get(id)
			check(piece != null and piece.is_visible_in_tree(), id + " sprite visible")
			if piece is Focus.Pickup:
				check(piece.outline is AdventureSpriteOutline and piece.outline.visible, id + " prologue outline")
				check(piece.outline._texture == piece.texture and piece.outline._texture_rect == piece.rect, id + " exact alpha and extent")
				check(is_zero_approx(piece.rotation) and piece.texture.resource_path == "res://chapter/props/"+id+".png", id + " retains painted orientation")
				var pos: Vector2 = host.art_space.to_global(canvas.point(host.model._point(id).target))
				if id == "zoom-09.03":
					check(canvas.target_at(host.art_space.to_local(piece.global_position)) == id, "plumb bob hangs from hook")
				else:
					check(piece.global_position.distance_to(pos) < 1.0, id + " original contact")
		await tab(false)
		var old_pin: Vector2 = canvas.point(canvas.rm.routes[0].pin)
		await click(host.art_space.to_global(old_pin))
		check(host.active_id == room_id and host.overlay == "", room_id + " has no invisible return")
		await leave()
	check(total == 23, "all 23 close-up placements")

func check_niche() -> bool:
	for source in ["vh", "iout"]:
		var opposite := "iout" if source == "vh" else "vh"
		for through in [false, true]:
			await room(source)
			host.model.s.done.append("slab")
			for route in host.model.room().routes:
				if route.to == "secret":
					await click(host.art_space.to_global(host.canvas.point(route.pin)))
					break
			check(host.active_id == "secret" and host.detail_return() == source, "enter niche from " + source)
			if through:
				# Resume through the normal snapshot path, without a QA room override.
				await leave()
				host = CHAPTER.instantiate()
				root.add_child(host)
				await process_frame
				check(host.active_id == "secret" and host.detail_return() == source, "resume niche from " + source)
			await tab(true)
			check(host.canvas.exits.keys() == [opposite], "Tab highlights only the other side " + opposite)
			await tab(false)
			if through:
				for route in host.model.room().routes:
					if route.to == opposite:
						await click(host.art_space.to_global(host.canvas.point(route.pin)))
						break
				check(host.active_id == opposite, "cross niche to " + opposite)
			else:
				await click(host.ui.get_node("LeaveDetail").get_global_rect().get_center())
				check(host.active_id == source, "button returns to " + source)
			await leave()
	return true

func check_layers() -> void:
	var count := 0
	for rid in ["ferry","lev","song","camp","court","river","war","line"]:
		await room(rid)
		var focus: Focus = host.canvas.focus
		await tab(true)
		for layer in host.art.layers[rid]:
			if layer.id == "river-crate":
				check(not focus._nodes.has(layer.id), "crate is not an invented contact")
				continue
			count += 1
			var edge := focus._nodes.get(layer.id) as Focus.Glow
			check(edge != null and edge.visible, layer.id + " prologue mask")
			if edge == null: continue
			check(edge.material is ShaderMaterial and edge.mouse_filter == Control.MOUSE_FILTER_IGNORE, layer.id + " input is untouched")
			if layer.id == "song-hawser":
				check(edge.texture.get_width() == 842, "rope stops at mooring")
			else:
				check(edge.texture == host.canvas.texture(layer.path), layer.id + " actual texture")
		if rid == "camp":
			check(focus.covers("camp.03"), "resonator on its stand")
			host.model.act("camp.03", "take")
			await redraw()
			check(not focus.covers("camp.03"), "empty socket retains no item outline")
		if rid == "ferry":
			for id in ["ferry.02", "ferry.03", "ferry.05"]:
				check(focus.covers(id), id + " has independent mask")
			host.canvas.arrival = .5
			host.canvas.outcome = "03"
			await redraw()
			var boat: Control = focus._nodes["ferry.05"]
			var expected: Vector2 = host.art_space.to_global(host.canvas.ferry_rect().get_center())
			check(boat.get_global_rect().get_center().distance_to(expected) < 4.0, "mask follows approaching ferry")
		await tab(false)
		await leave()
	check(count == 11, "all interactive keyed layers")

func _run() -> void:
	root.get_node("Progress").persistence_enabled = false
	await room("zoom-01")
	var canvas = host.canvas
	await hover(Vector2(138,488))
	check(canvas.look_at == "zoom-01.01", "pointer on cotter")
	check(canvas.focus.covers("zoom-01.01"), "cotter highlighted")
	check(not canvas.focus.covers("zoom-01.02"), "spool idle")
	await tab(true)
	check(canvas.focus.covers("zoom-01.02"), "spool via Tab")
	await tab(false)
	check(not canvas.focus.covers("zoom-01.02"), "spool cleared")
	host.model.act("zoom-01.01", "take")
	await redraw()
	check(not canvas.focus.covers("zoom-01.01"), "no ghost under stationary cursor")
	await leave()
	await room("secret")
	await hover(Vector2(554,481))
	check(host.canvas.look_at == "secret.02" and not host.canvas.focus.covers("secret.02"), "visible seam, concealed reward")
	host.model.s.done.append("niche")
	await redraw()
	check(host.canvas.focus.covers("secret.02"), "exposed insert")
	await leave()
	await check_placements()
	check(await check_niche() == true, "niche routes checked")
	await check_layers()
	print("chapter_focus_smoke: %d checks, %d failures" % [checks, failures])
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for n in 20:
		OS.delay_msec(10)
		await process_frame
	quit(1 if failures else 0)
