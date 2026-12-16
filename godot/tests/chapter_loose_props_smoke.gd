extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/chapter_loose_props_smoke.gd
const CHAPTER := preload("res://scenes/Chapter.tscn")
const Props := preload("res://scripts/chapter/ChapterLooseProps.gd")
const Focus := preload("res://scripts/chapter/ChapterFocus.gd")
const PERMISSION := {
	"lev":"lev.01", "river":"river.01", "war":"war.01", "song":"song.01", "cat":"cat.01"
}
var failures := 0
var checks := 0
var host


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _settle() -> void:
	await process_frame
	await process_frame


func _open(room: String) -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.reset_for_new_game(false)
	host = CHAPTER.instantiate()
	host.qa_room = room
	host.qa_interactive = true
	root.add_child(host)
	await _settle()


func _hover(id: String) -> void:
	var c = host.canvas
	var point: Dictionary = host.model._point(id)
	var pos: Vector2 = Props.center(c, point)
	var e := InputEventMouseMotion.new()
	e.position = host.art_space.to_global(pos).round()
	e.global_position = e.position
	root.push_input(e,true)
	await _settle()
	_check(c.look_at == id, id + " accepts a mouse at the visible centre, got " + str(c.look_at))
	_check(c.focus.covers(id), id + " follows cursor without Tab")
	var node = c.focus._nodes.get(id)
	_check(node is Focus.Pickup and node.visible, id + " has an actual cutout")
	if node is Focus.Pickup:
		_check(node.global_position.distance_to(e.position) < 1, id + " cursor and silhouette agree")
		_check(node.outline is AdventureSpriteOutline and node.outline.visible, id + " uses the common outline")
		if id in Props.CUTS:
			_check(node.texture.resource_path == Props.ROOT + id + ".png", id + " uses the scene crop")
		var image: Image = node.texture.get_image()
		_check(image.get_pixel(0,0).a < .05 and image.get_used_rect().has_area(), id + " has a transparent contour")


func _run() -> void:
	root.get_node("Progress").persistence_enabled = false
	# The usual route hands over the receipt in the merchant's dialogue.
	# There must not be a second paper to pick up on the bale.
	await _open("stores")
	host.model.s.done.append("lev.05")
	host.model.choose("09")
	var receipt: Dictionary = host.model._point("stores.02")
	_check(host.model.error.is_empty() and host.model.taken(receipt.name), "automatic receipt")
	_check(not Props.present(host.canvas, receipt), "issued receipt is no longer on the bale")
	host.queue_free()
	await process_frame
	for id in Props.MOUNTS:
		var room: String = id.get_slice(".",0)
		await _open(room)
		var m = host.model
		var point: Dictionary = m._point(id)
		var c = host.canvas
		if room in ["lev","stores","after"]:
			_check(not Props.present(c,point), id + " respects reveal")
		if room in PERMISSION:
			m.act(id,"take")
			_check(not m.error.is_empty() and not m.taken(point.name), id + " does not bypass permission")
			m.s.done.append(PERMISSION[room])
		if room == "after": m.s.results.line = "23"
		# A legacy save can be missing the automatic award at the merchant.
		if room == "stores": m.s.results.lev = "09"
		c.refresh()
		await _settle()
		_check(Props.present(c,point), id + " appears before pickup")
		_check(c.target_at(c.point(point.target)) == id, id + " retains authored point")
		await _hover(id)
		for number in {"cat":["31","32","33"],"song":["11","12","13"],"lev":["08"]}.get(room,[]):
			m.s.results[room] = number
			c.refresh()
			await _settle()
			await _hover(id)
		m.act(id,"take")
		_check(m.error.is_empty() and m.taken(point.name), id + " belongs to the player")
		c.refresh()
		await _settle()
		_check(not Props.present(c,point) and not c.focus.covers(id), id + " disappears on collection")
		_check(Props.target(c,Props.center(c,point)) != id, id + " no sprite contact after collection")
		m.act(id,"take")
		_check(not m.error.is_empty() and m.s.bag.count(point.name) == 1, id + " no duplicate award")
		# Restoring the same save must not paint the object again.
		var state: Dictionary = m.s.duplicate(true)
		m.restore(state)
		_check(not Props.present(c,point), id + " stays collected on restore")
		host.queue_free()
		await process_frame
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0)
	for n in 30:
		OS.delay_msec(10)
		await process_frame
	print("chapter_loose_props_smoke: %d placements, %d checks, %d failures" % [Props.MOUNTS.size(),checks,failures])
	quit(1 if failures else 0)
