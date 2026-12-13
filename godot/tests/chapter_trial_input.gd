extends SceneTree

## tools/godot.cmd --headless --fixed-fps 30 --path godot --script res://tests/chapter_trial_input.gd
## События клавиш и мыши проходят через Input. Маршрут не устанавливает
## позицию, здоровье, состояние приёмников или результат вручную.
const Trial := preload("res://scripts/chapter/ChapterTrial.gd")
const DEFAULT := {"done": [], "tri": ["Ф", "Ф", "Ф"], "amp": ["", "", "", ""]}
var trial: Trial
var failures: Array[String] = []
var held := {}
var won := 0
var left := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)


func _key(k: Key, down: bool) -> void:
	if held.get(k, false) == down:
		return
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	held[k] = down


func _mouse(p: Vector2, button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = root.get_screen_transform() * p
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


func _click(p: Vector2, button: MouseButton) -> void:
	_mouse(p, button, true)
	_mouse(p, button, false)


func _move(point: Vector2) -> void:
	var d := point - trial.player.position
	_key(KEY_W, d.y < -8)
	_key(KEY_S, d.y > 8)
	_key(KEY_D, d.x > 8)
	_key(KEY_A, d.x < -8)


func _open(room: String, data: Dictionary) -> void:
	won = 0
	left = 0
	trial = Trial.new()
	root.add_child(trial)
	trial.completed.connect(func(): won += 1)
	trial.withdrawn.connect(func(): left += 1)
	trial.begin(room, data)
	# При ускоренном --fixed-fps звуковые дорожки не успевают доиграть.
	trial.field._audio = null
	await process_frame


func _close() -> void:
	for code in held:
		_key(code, false)
	_mouse(Vector2(500, 300), MOUSE_BUTTON_LEFT, false)
	trial.queue_free()
	await process_frame
	await process_frame


func _run() -> void:
	root.get_node("Progress").persistence_enabled = false
	root.get_node("Settings").set_process_input(false)
	var rooms: Array = OS.get_cmdline_user_args()
	if rooms.is_empty():
		rooms = Trial.TITLES.keys()
		if await _retry() != true:
			check(false, "Сбой проверки повторного входа")
		if await _blue_route() != true:
			check(false, "Сбой проверки маршрута через маяки")
		if _amplifiers() != true:
			check(false, "Сбой проверки Чертежа")
	for room in rooms:
		if await _solve(room.trim_prefix("equipped-"), room.begins_with("equipped-")) != true:
			check(false, "Сбой маршрута " + room)
	print("Chapter trials: %d checks, %d failures." % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)


func _retry() -> bool:
	await _open("sea", DEFAULT.duplicate(true))
	for i in 900:
		if not trial._active:
			break
		_key(KEY_A, true)
		await process_frame
	_key(KEY_A, false)
	check(won == 0 and left == 0 and not trial.hud.defeat.is_empty(), "Столкновения не засчитывают высадку")
	_key(KEY_R, true)
	await process_frame
	_key(KEY_R, false)
	await process_frame
	check(trial._active and trial.player.hit_points == 30 and trial.board.index == 0, "R сбрасывает испытание")
	_key(KEY_ESCAPE, true)
	await process_frame
	_key(KEY_ESCAPE, false)
	await process_frame
	check(won == 0 and left == 1, "Отступление без победы")
	await _close()
	return true


func _blue_route() -> bool:
	var s := {"tri": ["С", "С", "Ф"], "done": ["seal"], "amp": ["Вставка Крона", "", "", ""]}
	await _open("sluice", s)
	var b = trial.board
	var fired := false
	var count := 0
	var last_stage := -1
	for tick in 1500:
		if not trial._active:
			break
		var i := int(b.index)
		if i >= 3:
			_move(b.FINISH)
		elif b.released:
			_move(b.GATES[i] + Vector2(130, 0))
		else:
			if i != last_stage:
				count = 0
				last_stage = i
			if trial._placement <= 0 and count < 3:
				var offset: Vector2 = [Vector2(-72, 0), Vector2(72, 0), Vector2(0, 96)][count]
				_click(b.GATES[i] + offset, MOUSE_BUTTON_RIGHT)
				count += 1
			if not fired and count >= 2:
				_mouse(Vector2(500, 300), MOUSE_BUTTON_LEFT, true)
				fired = true
		await process_frame
	check(won == 1 and left == 0, "Все затворы открыты парой Синих без E")
	await _close()
	return true


func _amplifiers() -> bool:
	var field := Trial.Field.new()
	root.add_child(field)
	field.set_process(false)
	field._audio = null
	var tri := ["Ф", "Ф", "Ф"]
	var empty := ["", "", "", ""]
	field.setup(tri, ["Вставка из ниши", "", "", ""])
	field.put(Vector2(152, 348))
	field.fire_volley()
	var waves: Array = field.runtime_snapshot().waves
	check(waves.size() == 2 and waves[1].origin == Vector2(8, 348), "Один отражённый фронт от левой границы")
	field.setup(tri, ["Вставка из галереи", "", "", ""])
	for p in [Vector2(320, 348), Vector2(488, 348), Vector2(728, 348), Vector2(920, 396)]:
		field.put(p)
	field.fire_volley()
	check(field.runtime_snapshot().waves.size() == 4, "Прежняя позиция работает при перестановке")
	field.clear_waves()
	field.fire_volley()
	check(field.runtime_snapshot().waves.size() == 3, "Прежняя позиция работает только один залп")
	field.setup(tri, ["", "", "", "Вставка Варна"])
	field.put(Vector2(320, 348))
	field.fire_volley()
	var marks := {}
	var target := Vector2(392, 348)
	field._process(GameplayMetronome.T)
	check(field.impact(target, 5, marks) == 1 and field.impact(target, 5, marks) == 0, "Один прямой контакт")
	field._process(GameplayMetronome.T * 4.5)
	check(field.impact(target, 5, marks) == 1, "Отдельный обратный контакт")
	for kron in [false, true]:
		field.setup(tri, ["Вставка Крона", "", "", ""] if kron else empty)
		field.put(Vector2(320, 348))
		field.put(Vector2(464, 348))
		field.fire_volley()
		field._process(GameplayMetronome.T)
		var impact := field.impact(Vector2(392, 380), 1, {})
		check(impact == (7 if kron else 0), "Ширина касания ребра с Кроном=%s" % kron)
	field.free()
	return true


func _solve(room: String, equipped: bool) -> bool:
	var data: Dictionary = DEFAULT.duplicate(true)
	if equipped:
		data.tri = ["С", "Ф", "С"]
		data.amp = ["Вставка Крона", "Вставка из ниши", "Вставка из галереи", "Вставка Варна"]
		data.done = ["mirror", "light", "reflector", "seal", "track"]
	var snapshot := data.duplicate(true)
	await _open(room, data)
	var b = trial.board
	var last_stage := -1
	var devices := 0
	var fired := false
	var next_pry := 0.0
	var route := [0, 4]
	var mark := false
	for tick in 2400:
		if not trial._active:
			break
		var point := trial.player.position
		var pry := false
		var place := Vector2.ZERO
		var i := int(b.index)
		match room:
			"treasure": point = b.DECK[i]
			"sea": point.x = b.CHANNEL[i]
			"siege":
				point = Vector2(b.PASSAGES[i] + 68, b._gap(i)) if i < 3 else b.FINISH
			"sluice":
				if i == 3:
					point = b.FINISH
				else:
					point = b.GATES[i] + (Vector2(120,0) if b.released else Vector2.ZERO)
					pry = not b.released
			"traces":
				point = b.RUINS[route[i]]
				if i != last_stage:
					last_stage = i
					place = point + Vector2(63, 0)
			"vault":
				point = b.LIFTS[i]
				pry = i < 2
			"race":
				point = b.LAP[i]
				pry = b._is_signal()
			"fight":
				point = Vector2(269, b.cover.y)
			"varn":
				if b.leg != last_stage:
					last_stage = b.leg
					devices = 0
				if devices < 2 and trial._placement <= 0:
					place = b.boss + Vector2(72 if devices else -72, 0)
				if b.warning:
					point.y = 510 if b.aim.y < 330 else 200
			"battle":
				if devices < 3 and trial._placement <= 0:
					if equipped:
						place = [Vector2(492, 334), Vector2(601, 222), Vector2(575, 490)][devices]
					else:
						place = [Vector2(492, 306), Vector2(492, 408), Vector2(624, 351)][devices]
		_move(point)
		if not place.is_zero_approx():
			_click(place, MOUSE_BUTTON_RIGHT)
			devices += 1
		if not fired and trial.field.placed_count() > 0:
			_mouse(Vector2(551, 338), MOUSE_BUTTON_LEFT, true)
			fired = true
		if mark:
			_key(KEY_E, false)
			mark = false
		elif pry and point.distance_to(trial.player.position) < 24 and b.beat > next_pry:
			next_pry = b.beat + 1.0
			_key(KEY_E, true)
			mark = true
		await process_frame
	print("%s / %.1fs / HP %d / %s / %s" % [room, trial.clock.elapsed_seconds, trial.player.hit_points, trial.hud.objective, trial.hud.defeat])
	check(won == 1 and left == 0, room + " пройден вводом")
	check(data == snapshot, room + " не изменяет историю")
	await _close()
	return true
