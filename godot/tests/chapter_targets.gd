extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/chapter_targets.gd
## Проверяем геометрию реального Canvas при входе без вводного диалога.
## Запертая дверь тоже должна принимать клик, чтобы показать условие.

const SCENE := preload("res://scenes/Chapter.tscn")
var rooms := 0
var points := 0
var exits := 0
var misses: Array[String] = []
var unreachable: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json"))
	for id in data.rooms:
		progress.reset_for_new_game(false)
		var host = SCENE.instantiate()
		host.qa_room = id
		host.qa_interactive = true
		root.add_child(host)
		await process_frame
		if host.active_id != id or not host.canvas.is_visible_in_tree() or host.overlay != "" or host.speech.visible:
			unreachable.append("room " + id)
		else:
			rooms += 1
			var picture: Rect2 = host.canvas.get_global_rect()
			var bounds := Rect2(82, 84, 1008, 567)
			var art: Rect2 = host.canvas.box(data.rooms[id].art)
			var projected: Rect2 = host.art_space.transform * art
			if data.rooms[id].kind != "arena":
				if not picture.grow(.01).encloses(projected) or host.canvas.edges == null:
					unreachable.append("missing art " + id)
				if not is_equal_approx(host.art_space.scale.x, host.art_space.scale.y):
					unreachable.append("distorted " + id)
			if not bounds.is_equal_approx(picture) or not host.surface.window.is_equal_approx(picture):
				unreachable.append("frame " + id + " " + str(picture))
			if id=="bank":
				for item in data.inventory:
					var icon: Texture2D = host.good(item)
					if icon==null or icon.get_width()<=0 or (item==host.State.ORDER and not icon is AtlasTexture):
						unreachable.append("missing icon: "+item)
			for point in data.rooms[id].items:
				# An unrevealed prop has no hit area. Test the empty setting
				# and the actual object in the state where it exists.
				if point.id in ["gates.02","court.05","vh.04","hub.03","zoom-08.02","lev.06","after.02","stores.02"]:
					if host.canvas.target_at(host.canvas.point(point.target)) == point.id:
						misses.append("invisible object " + point.id)
					match point.id:
						"gates.02": host.model.s.done.append("tray")
						"court.05": host.model.s.results.court = "18"
						"vh.04": host.model.s.done.append("vh.01")
						"hub.03": host.model.s.done.append("hub.02")
						"zoom-08.02": host.model.s.done.append("wax")
						"lev.06": host.model.s.done.append("lev.01")
						"after.02": host.model.s.results.line = "23"
						"stores.02": host.model.s.results.lev = "09"
					host.canvas.refresh()
					await process_frame
					await process_frame
				_probe(host.canvas, point.id, point.target, point.hit)
				points += 1
			for door in data.rooms[id].routes:
				if door.to == host.detail_return():
					var back := host.ui.get_node_or_null("LeaveDetail") as Button
					if back == null or not back.is_visible_in_tree() or not bounds.encloses(back.get_global_rect()):
						unreachable.append("missing return " + id + " -> " + door.to)
					if host.canvas.target_at(host.canvas.point(door.pin)) == door.to:
						misses.append("duplicate return " + id + " -> " + door.to)
				else:
					_probe(host.canvas, door.to, door.pin, door.hit)
				exits += 1
		host.queue_free()
		await process_frame
	print("chapter_targets: %d rooms, %d points, %d exits" % [rooms, points, exits])
	print("Missed centres (%d): %s" % [misses.size(), misses])
	print("Unreachable (%d): %s" % [unreachable.size(), unreachable])
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for frame in 30:
		OS.delay_msec(10)
		await process_frame
	quit(0 if [rooms, points, exits] == [46, 185, 90] and misses.is_empty() and unreachable.is_empty() else 1)


func _probe(canvas, id: String, center: Array, hit: Array) -> void:
	var p := Vector2(center[0], center[1])
	var pixel: Vector2 = canvas.get_parent().to_global(p).round()
	if not canvas.get_global_rect().has_point(pixel):
		unreachable.append("outside picture " + canvas.rm.id + " -> " + id)
	var actual: String = canvas.target_at(canvas.get_parent().to_local(pixel))
	if actual == id:
		return
	var label: String = canvas.rm.id + " -> " + id
	var problem := "%s at %s hit '%s'" % [label, p, actual]
	# Ближайшая доступная точка полезнее при исправлении, чем край зоны.
	var best := INF
	var nearest := Vector2.ZERO
	for y in range(int(hit[1]), int(hit[1] + hit[3])):
		for x in range(int(hit[0]), int(hit[0] + hit[2])):
			var q := Vector2(x, y)
			if q.distance_squared_to(p) < best and canvas.target_at(q) == id:
				nearest = q
				best = q.distance_squared_to(p)
	if best == INF:
		unreachable.append(label)
		misses.append(problem)
	else:
		misses.append(problem + ", nearest " + str(nearest))
