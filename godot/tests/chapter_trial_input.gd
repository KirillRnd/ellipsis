extends SceneTree

## tools/godot.cmd --headless --fixed-fps 30 --path godot --script res://tests/chapter_trial_input.gd
## События клавиш и мыши проходят через Input. Маршрут не устанавливает
## позицию, здоровье, состояние приёмников или результат вручную.
const Trial := preload("res://scripts/chapter/ChapterTrial.gd")
const DEFAULT := {"done": [], "tri": ["Ф", "Ф", "Ф"], "amp": ["", "", "", ""]}
var trial: Trial
var failures: Array[String] = []
var driver: Driver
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


## Ведёт уже запущенное испытание как в отдельном тесте, так и внутри Chapter.
## Родительская сцена освобождает арену сразу после настоящей победы.
class Driver:
	var trial: Trial
	var tree: SceneTree
	var held := {}
	var won := false

	func _init(current: Trial) -> void:
		trial = current
		tree = trial.get_tree()
		trial.completed.connect(_finish)


	func _finish() -> void:
		won = true
		_report()


	func _report() -> void:
		print("%s / %.1fs / HP %d / %s" % [
			trial.room, trial.clock.elapsed_seconds, trial.player.hit_points,
			"победа" if won else trial.hud.objective + " / " + trial.hud.defeat,
		])


	func key(k: Key, down: bool) -> void:
		if held.get(k, false) == down:
			return
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		held[k] = down


	func mouse(p: Vector2, button: MouseButton, down: bool) -> void:
		var e := InputEventMouseButton.new()
		e.position = tree.root.get_screen_transform() * p
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)


	func click(p: Vector2, button: MouseButton) -> void:
		mouse(p, button, true)
		mouse(p, button, false)


	func move(point: Vector2) -> void:
		var d := point - trial.player.position
		key(KEY_W, d.y < -8)
		key(KEY_S, d.y > 8)
		key(KEY_D, d.x > 8)
		key(KEY_A, d.x < -8)


	func release() -> void:
		for code in held:
			key(code, false)
		mouse(Vector2(500, 300), MOUSE_BUTTON_LEFT, false)


	func play() -> bool:
		var room := trial.room
		var equipped: bool = trial._amp[3] == "Вставка Варна"
		var b = trial.board
		var last_stage := -1
		var devices := 0
		var fired := false
		var next_pry := 0.0
		var route := [0, 4]
		var mark := false
		for tick in 2400:
			if won or not is_instance_valid(trial) or not trial._active:
				break
			var point := trial.player.position
			var pry := false
			var place := Vector2.ZERO
			var i := int(b.index)
			match room:
				"treasure": point = b.DECK[i]
				"sea":
					point.x = b.channel[i]
					if not b.reflector and b._until(i) < 1.8 and b.next_wave <= b.beat:
						click(trial.player.position, MOUSE_BUTTON_LEFT)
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
			move(point)
			if not place.is_zero_approx():
				click(place, MOUSE_BUTTON_RIGHT)
				devices += 1
			if not fired and trial.field.placed_count() > 0:
				mouse(Vector2(551, 338), MOUSE_BUTTON_LEFT, true)
				fired = true
			if mark:
				key(KEY_E, false)
				mark = false
			elif pry and point.distance_to(trial.player.position) < 24 and b.beat > next_pry:
				next_pry = b.beat + 1.0
				key(KEY_E, true)
				mark = true
			await tree.process_frame
		if not won and is_instance_valid(trial):
			_report()
		return won


func _open(room: String, data: Dictionary) -> void:
	won = 0
	left = 0
	trial = Trial.new()
	root.add_child(trial)
	trial.completed.connect(func(): won += 1)
	trial.withdrawn.connect(func(): left += 1)
	trial.begin(room, data)
	driver = Driver.new(trial)
	# При ускоренном --fixed-fps звуковые дорожки не успевают доиграть.
	trial.field._audio = null
	for tick in 5:
		await process_frame
	check(trial.waiting_for_input and trial.hud.waiting and trial.clock.elapsed_seconds == 0
		and trial.board.beat == 0 and trial.player.position == trial.board.origin
		and trial.player.hit_points == 30
		and (trial.hud.reefs == 7 if room == "sea" else not trial.hud.objective.is_empty())
		and not trial.hud.instruction.is_empty(), room + " доступна для осмотра до первого действия")
	driver.click(Vector2(553, 340), MOUSE_BUTTON_LEFT)
	await process_frame
	check(trial.waiting_for_input and trial.clock.elapsed_seconds == 0, room + " случайный щелчок не начинает отсчёт")


func _close() -> void:
	driver.release()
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
		if await _voyages() != true:
			check(false, "Сбой проверки переправ")
		if await _steering_key() != true:
			check(false, "Сбой переназначения румпеля")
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
		driver.key(KEY_A, true)
		await process_frame
	driver.key(KEY_A, false)
	check(won == 0 and left == 0 and not trial.hud.defeat.is_empty(), "Столкновения не засчитывают высадку")
	driver.key(KEY_R, true)
	await process_frame
	driver.key(KEY_R, false)
	await process_frame
	check(trial._active and trial.player.hit_points == 30 and trial.board.index == 0
		and trial.waiting_for_input and trial.clock.elapsed_seconds == 0, "R сбрасывает испытание и отсчёт")
	check(trial.menu_action() == "Отступить", "Отступление доступно в меню")
	trial.take_menu_action()
	await process_frame
	check(won == 0 and left == 1, "Отступление без победы")
	await _close()
	return true


func _voyages() -> bool:
	var courses: Array = []
	for song in ["11", "12", "13", ""]:
		var data := DEFAULT.duplicate(true)
		data.results = {"song": song}
		if song == "12":
			data.bag = ["Пробковый поплавок"]
		var snapshot := data.duplicate(true)
		await _open("sea", data)
		var b = trial.board
		check(song == b.song and b.channel not in courses, "Собственный маршрут " + song)
		courses.append(b.channel)
		check(("float" in b.flags) == (song == "12"), "Поплавок учитывается из сумки " + song)
		check(b._foam_y(0) > Trial.AREA.position.y and b._foam_y(0) < trial.player.position.y,
			"Первый проход уже виден " + song)
		driver.key(KEY_W, true)
		await process_frame
		driver.key(KEY_W, false)
		await process_frame
		check(trial.waiting_for_input, "В море требуется повернуть румпель " + song)
		var finished := await driver.play()
		check(finished and won == 1 and left == 0 and b.index == b.channel.size()
			and b.misses == 0, "Безопасная высадка " + song)
		check(b.reflector, "Отражатель поднят волной с судна " + song)
		check(snapshot == data, "Переправа сохраняет выбор и сумку " + song)
		await _close()
	return true


func _steering_key() -> bool:
	var original := InputMap.action_get_events("move_left")
	var custom := InputEventKey.new()
	custom.keycode = KEY_J
	InputMap.action_erase_events("move_left")
	InputMap.action_add_event("move_left", custom)
	await _open("sea", DEFAULT.duplicate(true))
	driver.key(KEY_A, true)
	await process_frame
	driver.key(KEY_A, false)
	check(trial.waiting_for_input, "Переназначение не начинает движение")
	driver.key(KEY_J, true)
	for tick in 5:
		await process_frame
	check(not trial.waiting_for_input and trial.player.position.x < trial.board.origin.x, "Работает назначенная клавиша")
	await _close()
	InputMap.action_erase_events("move_left")
	for event in original:
		InputMap.action_add_event("move_left", event)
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
			driver.move(b.FINISH)
		elif b.released:
			driver.move(b.GATES[i] + Vector2(130, 0))
		else:
			if i != last_stage:
				count = 0
				last_stage = i
			if trial._placement <= 0 and count < 3:
				var offset: Vector2 = [Vector2(-72, 0), Vector2(72, 0), Vector2(0, 96)][count]
				driver.click(b.GATES[i] + offset, MOUSE_BUTTON_RIGHT)
				count += 1
			if not fired and count >= 2:
				driver.mouse(Vector2(500, 300), MOUSE_BUTTON_LEFT, true)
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
	# Узлы размещения отсчитываются от игрового поля, а не от экрана.
	var wall := Trial.AREA.position + Vector2.DOWN * 11 * Trial.Field.STEP
	var wave_step := Vector2.RIGHT * ResonatorGameplayRules.D
	var source := wall + Vector2.RIGHT * 10 * Trial.Field.STEP
	field.setup(tri, ["Вставка из ниши", "", "", ""])
	field.put(wall + wave_step)
	field.fire_volley()
	var waves: Array = field.runtime_snapshot().waves
	check(waves.size() == 2 and waves[0].origin == wall + wave_step and waves[1].origin == wall - wave_step,
		"Один отражённый фронт от левой границы")
	field.setup(tri, ["Вставка из галереи", "", "", ""])
	for cell in [Vector2(10, 0), Vector2(17, 0), Vector2(27, 0), Vector2(35, 2)]:
		field.put(wall + cell * Trial.Field.STEP)
	field.fire_volley()
	check(field.runtime_snapshot().waves.size() == 4, "Прежняя позиция работает при перестановке")
	field.clear_waves()
	field.fire_volley()
	check(field.runtime_snapshot().waves.size() == 3, "Прежняя позиция работает только один залп")
	field.setup(tri, ["", "", "", "Вставка Варна"])
	field.put(source)
	field.fire_volley()
	var marks := {}
	var target := source + wave_step
	field._process(GameplayMetronome.T)
	check(field.impact(target, 5, marks) == 1 and field.impact(target, 5, marks) == 0, "Один прямой контакт")
	field._process(GameplayMetronome.T * 4.5)
	check(field.impact(target, 5, marks) == 1, "Отдельный обратный контакт")
	for kron in [false, true]:
		field.setup(tri, ["Вставка Крона", "", "", ""] if kron else empty)
		field.put(source)
		field.put(source + 2 * wave_step)
		field.fire_volley()
		field._process(GameplayMetronome.T)
		var impact := field.impact(target + Vector2.DOWN * 32, 1, {})
		check(impact == (7 if kron else 0), "Ширина касания ребра с Кроном=%s" % kron)
		check(field.impact(target + Vector2.DOWN * 38, 1, {}) == 0, "За границей усиленного узла")
		field.physical_pairs = true
		check(field.impact(target + Vector2.DOWN * 32, 1, {}) == 0, "В r26 нет старого радиуса узла")
		check((field.impact(target + Vector2.DOWN * 10, 1, {}) == 7) == kron, "В r26 вставка расширяет саму дугу")
		field.physical_pairs = false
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
	var finished := await driver.play()
	check(finished and won == 1 and left == 0, room + " пройден вводом")
	check(data == snapshot, room + " не изменяет историю")
	await _close()
	return true
