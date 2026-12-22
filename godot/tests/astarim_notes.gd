extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/astarim_notes.gd
## In a graphical run append -- --capture for the three dialogue stills.
const Notes := preload("res://scripts/documents/AstarimNotes.gd")
const Places := preload("res://scripts/adventure/PrologueVoyagePlaces.gd")
const Talk := preload("res://scripts/adventure/PrologueVoyageDialogue.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	root.get_node("Progress").persistence_enabled = false
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1


func _capture(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.resize(992,558,Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute("user://qa/voyage")
	_check(frame.save_jpg("user://qa/voyage/chart_" + label + ".jpg", .78) == OK, label)


func _run() -> void:
	var desk := Places.new()
	for room in ["home", "table"]:
		var before := {}
		for item in desk.make(room, {}, false).items:
			before[item.id] = item
		_check(before.stones.texture == Notes.stone() and before.chart.texture == Notes.sheet(true), room)
		_check(before.chart.effects.outline.size() == 4, "desk projection " + room)
		for release in [{"glass":true}, {"break":true}]:
			var items: Array = desk.make(room, release, false).items
			_check(not items.any(func(item): return item.id in ["chart","stones"]), "taken by Astyrim " + room)
	_check(Notes.sheet() != Notes.sheet(true) and Notes.sheet().get_size() == Notes.PAPER.get_size(), "finished study, unchanged disc geometry")
	var dialogue := Talk.new()
	root.add_child(dialogue)
	dialogue.begin("oath", {"index":1})
	for index in range(1, 6):
		for attempt in 3:
			if dialogue.snapshot().index >= index: break
			dialogue.advance()
		if dialogue._overlay.is_typing(): dialogue.advance()
		await process_frame
		var page := dialogue._sheet
		var stone := dialogue._stone
		_check(page.is_visible_in_tree() and dialogue._overlay._surface.get_global_rect().encloses(page.get_global_rect()), "sheet " + str(index))
		_check(not page.get_global_rect().intersects(dialogue._overlay._panel.get_global_rect()), "caption " + str(index))
		_check(stone.is_visible_in_tree() == (index in [2,3,4]), "stone " + str(index))
		if index == 1: await _capture("tower")
		if index == 2: await _capture("fragment")
		if index == 3:
			await create_timer(.65).timeout
			var city := Notes.project(Notes.CITY, Notes.CITY_MARGIN, Rect2(Vector2.ZERO, page.size))
			var sign := city.position + city.size * Vector2(.34, .32)
			_check(stone.texture == Notes.stone() and stone.size.x < page.size.x * .2, "same palm-sized stone")
			_check(stone.position.x > sign.x + 36 and absf(stone.get_rect().get_center().y - sign.y) < 3,
				"stone and tower signs visible side by side")
			await _capture("match")
		if index == 5: _check(page.texture == Notes.sheet(), "the finished page")
	dialogue.skip()
	dialogue.queue_free()
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	for i in 16:
		OS.delay_msec(10)
		await process_frame
	print("astarim_notes: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
