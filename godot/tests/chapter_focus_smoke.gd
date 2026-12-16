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


func accepts_visible_pixels(c, id: String, node: CanvasItem) -> bool:
	var mask: Image = node.texture.get_image()
	var bounds: Rect2 = node.rect if node is Focus.Pickup else Rect2(Vector2(4,4),node.size-Vector2(8,8))
	# A single contact can light several objects. Probe each separately at
	# opaque pixels, including thin strokes and mirrored or rotated sprites.
	for j in 17:
		for i in 17:
			var uv := (Vector2(i,j)+Vector2(.5,.5))/17
			var pixel := Vector2i(uv*Vector2(mask.get_size()))
			if mask.get_pixelv(pixel).a < .2: continue
			var projected: Vector2 = node.get_global_transform() * (bounds.position + uv*bounds.size)
			var point: Vector2 = host.art_space.to_local(projected.round())
			if c.target_at(point) == id: return true
	return false


func check_chapter() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json"))
	var totals := {}
	var people := 0
	for rid in data.rooms:
		await room(rid)
		var m = host.model
		var c = host.canvas
		var f: Focus = c.focus
		# Precondition the reveals only after checking the empty locations.
		# This is a focus test, not a way of proving a quest is attainable.
		var hidden := {"vh":"vh.04","hub":"hub.03","lev":"lev.06","stores":"stores.02",
			"after":"after.02","zoom-08":"zoom-08.02","gates":"gates.02","court":"court.05"}
		if hidden.has(rid):
			await tab(true)
			check(not f.covers(hidden[rid]), rid + " no premature highlight")
			await tab(false)
		match rid:
			"vh": m.s.done.append("vh.01")
			"hub": m.s.done.append("hub.02")
			"lev": m.s.done.append("lev.01")
			"stores": m.s.results.lev = "09"
			"after": m.s.results.line = "23"
			"zoom-08": m.s.done.append("wax")
			"gates": m.s.done.append("tray")
			"court": m.s.results.court = "18"
			"secret": m.s.done.append("niche")
		c.refresh()
		await tab(true)
		for x in c.rm.items:
			check(f.covers(x.id), x.id + " Tab: " + x.name)
			for key in f._lit.get(x.id, []):
				check(accepts_visible_pixels(c, x.id, f._nodes[key]), x.id + " no click on mask " + key)
		for actor in c.Cast.COMPANY.get(rid, []):
			var slot: String = "actor/" + actor[0]
			check(f._nodes.has(slot) and f._nodes[slot].is_visible_in_tree(), rid + " Tab: " + slot)
		for slot in f._nodes:
			var node = f._nodes[slot]
			if not node.is_visible_in_tree(): continue
			if node is Focus.Glow:
				check(node.material is ShaderMaterial and node.texture.get_image().get_used_rect().has_area(),
					rid + " nonempty alpha: " + slot)
				check(node.get_global_rect().intersects(c.get_global_rect()), rid + " on screen: " + slot)
		await tab(false)
		for x in c.rm.items:
			totals[x.group] = totals.get(x.group,0) + 1
			var pos: Vector2 = c.marker(x)
			if x.id == "port.01": pos = Vector2(841,292)
			await hover(pos)
			check(c.look_at == x.id, "%s pointer went to %s" % [x.id, c.look_at])
			check(f.covers(x.id) and f._lit.size() == 1, "%s hover %s" % [x.id, f._lit.keys()])
		for actor in c.Cast.COMPANY.get(rid, []):
			var at: Rect2 = actor[2]
			await hover(at.get_center())
			var slot: String = "actor/" + actor[0]
			check(c.look_at == actor[1] and f._nodes.has(slot) and f._nodes[slot].is_visible_in_tree(), rid + " hover " + slot)
			people += 1
		for route in c.rm.routes:
			if route.to == host.detail_return(): continue
			await hover(c.point(route.pin))
			check(c.look_at == route.to, "%s -> %s hover went to %s" % [rid, route.to, c.look_at])
		await hover(Vector2(-100,-100))
		check(f._lit.is_empty(), rid + " pointer left the field")
		await leave()
	print("chapter_focus: %d rooms, %s, %d company figures + dyer in chapter_adventure_input" % [data.rooms.size(),totals,people])


func check_changes() -> void:
	for rid in ["vh","hub","camp","song","cat","varn"]:
		await room(rid)
		var c = host.canvas
		var f: Focus = c.focus
		var m = host.model
		await tab(true)
		if rid in ["vh","hub","camp"]:
			if rid == "camp": m.s.results.camp = "14"
			else: m.s.seen.append("line" if rid == "hub" else "camp")
			c.refresh()
			await redraw()
			var actor := "camp.01" if rid == "camp" else "actor/cron"
			check(not f._nodes[actor].is_visible_in_tree(), rid + " departed actor no longer glows")
			check(f._nodes.has("field/" + rid + ".01/0"), rid + " traces of departure")
		if rid == "varn":
			m.s.cleared.erase("varn")
			c.refresh()
			await redraw()
			check(f._nodes.has("actor/warn") and f._nodes["actor/warn"].visible, "Varn before victory")
			check(not f.covers("varn.02"), "no reward while Varn present")
		for n in {"song":["11","12","13"],"cat":["31","32","33"]}.get(rid,[]):
			m.s.results[rid] = n
			c.refresh()
			await redraw()
			if rid == "song":
				check(f.covers("song.01") and f.covers("song.07"), n + " both pilots")
				check(not f.covers("song.06") and not f._nodes["song-hawser"].visible, n + " old quay cleared")
				check(f.covers("song.04") == (n != "11"), n + " headland visibility")
				for route in c.rm.routes:
					var pin: Vector2 = c.point(route.pin)
					check(c.target_at(pin) == route.to and c.Painted.target(c,pin).is_empty(),
						n + " passage clear of faces: " + route.to)
			else:
				check(f.covers("cat.02") and f.covers("cat.04"), n + " vault details")
			for id in f._lit:
				for key in f._lit[id]:
					check(accepts_visible_pixels(c, id, f._nodes[key]), n + " cannot point to " + key)
		await tab(false)
		await leave()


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
	var focus: Focus = host.canvas.focus
	var seam := "field/secret.02/0"
	check(host.canvas.look_at == "secret.02" and focus._nodes.has(seam) and focus._nodes[seam].visible, "visible seam")
	check(not focus._nodes.has("secret.02"), "no reward silhouette before opening")
	host.model.s.done.append("niche")
	await redraw()
	check(focus._nodes.get("secret.02") is Focus.Pickup and focus._nodes["secret.02"].visible, "exposed insert")
	check(not focus._nodes[seam].visible, "seam replaced by insert")
	await leave()
	await check_placements()
	check(await check_niche() == true, "niche routes checked")
	await check_layers()
	await check_chapter()
	await check_changes()
	print("chapter_focus_smoke: %d checks, %d failures" % [checks, failures])
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for n in 20:
		OS.delay_msec(10)
		await process_frame
	quit(1 if failures else 0)
