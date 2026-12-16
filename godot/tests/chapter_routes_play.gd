extends SceneTree
## tools/godot.cmd --headless --fixed-fps 30 --path godot --script res://tests/chapter_routes_play.gd -- full
## С аргументом full проверяется прохождение арен клавишами и мышью в Chapter.tscn.
## Без аргументов проверяется только запуск и возврат по сигналу completed.

const SCENE := preload("res://scenes/Chapter.tscn")
const Routes := preload("res://tests/chapter_state_smoke.gd")
const TrialInput := preload("res://tests/chapter_trial_input.gd")
var full := false
var victories := 0
var dialogue_lines := 0
var host
var progress: ProgressState
var route_index := 0
var token := ""
var clicks := 0
var starts := 0
var volleys := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args != PackedStringArray(["full"]):
		push_error("Expected -- full or no arguments")
		quit(2)
		return
	full = not args.is_empty()
	progress = root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	for index in Routes.ROUTES.size():
		route_index = index
		progress.reset_for_new_game(false)
		host = SCENE.instantiate()
		root.add_child(host)
		await process_frame
		if await _play(Routes.ROUTES[index]) != true:
			failed += 1
		host.queue_free()
		await process_frame
		await process_frame
	# --fixed-fps ускоряет игровое время, но не поток микшера. После выгрузки
	# последней сцены дождёмся освобождения проигрывателей в реальном времени.
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for _i in 30:
		OS.delay_msec(10)
		await process_frame
	if full:
		print("Dialogue lines acknowledged via Enter: %d" % dialogue_lines)
		print("Full trial victories via input: %d / %d" % [victories, starts])
		if victories != starts or starts != 27:
			push_error("Not all expected trials completed by input")
			failed += 1
	print("chapter_routes_play: %d clicks, %d volleys, %d trial starts, %d failed routes" % [
		clicks, volleys, starts, failed,
	])
	quit(1 if failed else 0)


func _fail(reason: String) -> bool:
	push_error("route %d, %s / %s: %s. Scene: %s / %s. Decisions: %s" % [
		route_index + 1, host.active_id, token, reason, host.overlay, host.note, host.model.s.results,
	])
	return false


func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)
	clicks += 1
	await process_frame


func _navigation(button: Button) -> bool:
	if not button.is_visible_in_tree() or button.disabled:
		return _fail("inaccessible navigation button: "+str(button.name))
	await _click(button.get_global_rect().get_center())
	return true


func _press(layer: Control, method: String, args: Array = []) -> bool:
	for candidate in layer.find_children("*", "Button", true, false):
		var button := candidate as Button
		for link in button.pressed.get_connections():
			var callback: Callable = link.callable
			if callback.get_method() != method or callback.get_bound_arguments() != args:
				continue
			var center := button.get_global_rect().get_center()
			if not button.is_visible_in_tree() or button.disabled or not root.get_visible_rect().has_point(center):
				return _fail("inaccessible button %s %s" % [method, args])
			await _click(center)
			return true
	return _fail("no button %s %s" % [method, args])


func _field(id: String, marker: Array, hit: Array) -> bool:
	var p := Vector2(marker[0], marker[1])
	# Вытянутые и вогнутые области могут не включать центр прямоугольника.
	if host.canvas.target_at(p) != id:
		for x in range(int(hit[0]) + 3, int(hit[0] + hit[2]), 5):
			for y in range(int(hit[1]) + 3, int(hit[1] + hit[3]), 5):
				var sample := Vector2(x, y)
				if host.canvas.target_at(sample) == id:
					p = sample
					break
			if host.canvas.target_at(p) == id:
				break
	if host.canvas.target_at(p) != id:
		return _fail("no hit area for " + id)
	await _click(host.art_space.to_global(p).round())
	return true


func _read_line() -> void:
	if not host.speech._overlay.is_typing():
		dialogue_lines += 1
	await _key(KEY_ENTER)


func _settled() -> bool:
	for frame in 2400:
		if host.speech.visible:
			if not full:
				host.speech.skip()
			elif host.speech._options.is_empty():
				await _read_line()
			else:
				# Optional talk after an action. Explicit decisions go through _choice.
				var leave := -1
				for i in host.speech._options.size():
					var key: String = host.speech._options[i].key
					if key == "" or key in host.speech.flow.LEAVE:
						leave = i
						break
				if leave < 0: return _fail("no option to decline optional talk")
				await _click(host.speech._choice_rect(leave).get_center())
		if not host.speech.visible and host.canvas.trip < 0 and host.waves.rays.is_empty():
			return true
		await process_frame
	return _fail("timeout waiting for speech, crossing or volley")


func _travel(to: String) -> bool:
	for door in host.model.room().routes:
		if door.to != to:
			continue
		if to == host.detail_return():
			if not await _navigation(host.ui.get_node("LeaveDetail")):
				return false
		elif not await _field(to, door.pin, door.hit):
			return false
		if not await _settled():
			return false
		if host.active_id != to or host.model.s.room != to:
			return _fail("did not reach " + to)
		return true
	return _fail("no route to " + to)


func _trial() -> bool:
	var room: String = host.active_id
	if not is_instance_valid(host.trial) or host.trial.room != host.active_id or not host.trial._active:
		return _fail("trial did not start")
	starts += 1
	if full:
		var driver := TrialInput.Driver.new(host.trial)
		var won := await driver.play()
		driver.release()
		if not won:
			return _fail("trial did not finish through input")
		victories += 1
	else:
		host.trial.completed.emit()
	await process_frame
	await process_frame
	if is_instance_valid(host.trial) or room not in host.model.s.cleared or (room=="sea" and host.active_id!="vout"):
		return _fail("completion did not return to the room")
	return await _settled()


func _fire(x: Dictionary, pair: bool) -> bool:

	var q := Vector2(x.target[0], x.target[1])
	# Точки на окружности в один такт. После подбора Синий появляется
	# в третьей вершине, поэтому для смешанной и синей пар ставим всю тройку.
	var count := 1
	if pair:
		count = 3 if "С" in x.pair else 2
	var offsets := [Vector2.RIGHT, Vector2.LEFT, Vector2.UP]
	for i in count:
		await _click(host.art_space.to_global(q + offsets[i] * 72).round(), MOUSE_BUTTON_RIGHT)
		if host.waves.balls.size() != i + 1:
			return _fail("resonator placement %d" % (i + 1))
	await _key(KEY_SPACE)
	if host.waves.rays.is_empty():
		return _fail("no travelling wave")
	if not await _settled():
		return false
	if x.id not in host.model.s.get("lit_points", []):
		return _fail("wave did not reach " + x.id)
	volleys += 1
	return true


func _choice(number: String) -> bool:
	if host.overlay == "point":
		var id: String = host.model.data.goals[number].target
		if number in ["08","09","11","12","17","18","19","28","29"]:
			if not await _press(host.pages,"discuss",[id]): return false
		elif number in ["05","14","15"]:
			if not await _press(host.pages,"act",[id,"do",""]): return false
		else:
			return await _press(host.pages, "choose", [number])
	# У складских запасов разговор с купцом открывается сразу после осмотра.
	var speech = host.speech
	for _i in 80:
		if not speech.visible or not speech._options.is_empty():
			break
		if full:
			await _read_line()
		else:
			speech.advance()
	for i in speech._options.size():
		if speech._options[i].get("number","")==number:
			await _click(speech._choice_rect(i).get_center())
			return true
	return _fail("no decision in menu or speech: " + number)


func _key(code: Key) -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		root.push_input(key,true)
	await process_frame


func _arm(item: String) -> bool:
	if not await _navigation(host.settings._navigation_hud.bag_button): return false
	var pickables: Array = host.model.s.bag.duplicate()
	pickables.erase("Журнал")
	for i in range(0,pickables.find(item)/16):
		if not await _press(host.pages,"change_page",[1]): return false
	if not await _press(host.pages,"pick",[item]): return false
	return await _press(host.pages,"arm_item",[item])


func _interaction(step: String) -> bool:
	var idx := int(step[0] if step[0].is_valid_int() else step[1]) - 1
	var x: Dictionary = host.model.room().items[idx]
	if step[0] in ["z","w"]: return await _fire(x, step[0]=="z")
	var value := step.substr(2).replace("_", " ")
	var pry := step[0]=="p" or (step[1]=="#" and value=="13")
	var item: String = value if step[1]==":" else {"07":"Серебро","16":"Запечатанное письмо"}.get(value,"") if step[1]=="#" else ""
	if pry and host.mode!="pry": await _key(KEY_E)
	if item!="" and not await _arm(item): return false
	if not await _field(x.id, x.target, x.hit): return false
	if step[1] == "#":
		if item=="" and not pry and not await _choice(value): return false
		if value not in host.model.s.results.values():
			return _fail("decision rejected: " + value)
	elif host.overlay == "point":
		if not await _press(host.pages, "act", [x.id, Routes.VERBS[step[0]], value]): return false
	elif step[0]!="l" and not pry and item=="" and x.group!="2.3":
		return _fail("point menu missing: " + x.id)
	if not await _settled():
		return false
	if pry and host.mode=="pry": await _key(KEY_E)
	if not host.model.error.is_empty() or x.id not in host.model.s.saw:
		return _fail("action rejected: " + x.id + " " + host.model.error)
	if step[0] == "t" and not host.model.has(x.name):
		return _fail("item missing: " + x.name)
	return true


func _play(route: String) -> bool:
	var steps := route.split(" ", false)
	for i in steps.size():
		token = steps[i]
		if token == "boss":
			if not await _trial():
				return false
		elif host.model.data.rooms.has(token):
			if not await _travel(token):
				return false
			var next: String = steps[i + 1] if i + 1 < steps.size() else ""
			var withdrawing := token == "battle" and next == "line"
			if host.model.room().kind == "arena" and not withdrawing and token not in host.model.s.cleared:
				if not await _trial():
					return false
		elif not await _interaction(token):
			return false
		if host.overlay != "" or host.model.s.room != host.active_id:
			return _fail("unclosed overlay or stale room")
		if progress.snapshot(host.SNAPSHOT).get("results") != host.model.s.results:
			return _fail("progress did not retain the choice")
	var s: Dictionary = host.model.s
	if s.room != "exit" or s.results.values() != Routes.EXPECTED[route_index] or s.witnessed != Routes.EXPECTED[route_index]:
		return _fail("different outcome or missing consequence")
	if s.seen.size() != Routes.ROOM_COUNTS[route_index]:
		return _fail("different number of visited rooms")
	if not await _press(host.ui, "ending"):
		return false
	if host.overlay != "ending" or not progress.story_flag(&"chapter1.completed"):
		return _fail("ending unavailable")
	print("Gameplay route %d: %s, %d rooms" % [route_index + 1, s.results.values(), s.seen.size()])
	return await _revisit()


func _revisit() -> bool:
	var initial: Dictionary = host.model.s.duplicate(true)
	var trip := {"violet":"vh","indigo":"camp","blue":"hub","exit":"exit"}
	for disc in trip:
		if host.overlay=="ending":
			if not await _press(host.pages,"document",["map"]): return false
		elif not await _navigation(host.settings._map_button): return false
		var sheet = host.settings._chapter_map
		if not is_instance_valid(sheet) or disc not in sheet._tabs:
			return _fail("map stop missing: "+disc)
		await _click(sheet._center(disc))
		if not await _settled(): return false
		if host.active_id!=trip[disc] or host.overlay!="":
			return _fail("wrong destination: "+disc)
		if not await _navigation(host.settings._navigation_hud.journal_button): return false
		var book = host.pages.find_child("ChapterJournal",true,false)
		if not is_instance_valid(book): return _fail("no journal")
		await _click(book._tab_rect(book.CHANGES).get_center())
		if book.section!=book.CHANGES or book.sections[book.CHANGES].size()!=initial.witnessed.size():
			return _fail("journal missing witnessed consequences on "+disc)
		await _click(book.CLOSE.get_center())
		if host.overlay!="": return _fail("journal did not close")
		var saved: Dictionary = progress.snapshot(host.SNAPSHOT)
		for key in ["bag","amp","tri","cleared","results","witnessed"]:
			if saved[key]!=initial[key]: return _fail("changed on map trip: "+key)
		if saved.room!=trip[disc] or progress.completion_percent()!=100:
			return _fail("wrong destination or completion on disk")
	print("Map return loop %d: 3 discs, 4 journal checks, back at lantern" % (route_index+1))
	return true
