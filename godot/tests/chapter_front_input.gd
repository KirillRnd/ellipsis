extends SceneTree

## Проверка самих арен, без переходов Adventure. Готовим точку входа из данных,
## дальше работаем только клавишами и мышью, без записи позиций или здоровья.
## tools/godot.cmd --headless --path godot --fixed-fps 30 --script res://tests/chapter_front_input.gd
const Game := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Fight := preload("res://scripts/chapter/r26/combat/FrontTrial.gd")
const InputTest := preload("res://tests/chapter_trial_input.gd")
var world := Game.new()
var snd := preload("res://scripts/chapter/ChapterSound.gd").new()
var trial: Fight
var driver: InputTest.Driver
var failures := 0
var checks := 0
var captures := {}


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress:
		progress.persistence_enabled = false
	_run.call_deferred()


func _check(test: bool, label: String) -> bool:
	checks += 1
	if not test:
		failures += 1
		push_error("%s  %s" % [world.screen, label])
	return test


func _enter(id: String) -> void:
	if trial:
		driver.release()
		trial.free()
	world._enter(id)
	trial = Fight.new()
	root.add_child(trial)
	trial.won.connect(func(): _check(world.win_arena(trial.remaining), "Регистрация победы"))
	trial.withdrew.connect(func(): _check(world.retreat(), "Отступление"))
	trial.fallen.connect(func(): _check(world.defeat(), "Поражение"))
	trial.retried.connect(func(): _check(world.retry(), "Повтор"))
	trial.setup(self, world)
	driver = InputTest.Driver.new(trial)


func _walk(point: Vector2, frames := 240) -> bool:
	for i in frames:
		if driver.won or trial.player.position.distance_to(point) < 14:
			break
		driver.move(point)
		await process_frame
	driver.release()
	await process_frame
	return _check(driver.won or trial.player.position.distance_to(point) < 18,
			"Путь %s → %s" % [trial.player.position, point])


func _exit() -> bool:
	if not driver.won:
		await _walk(trial.board.passage)
	for i in 45:
		if world.battle == "clear":
			break
		await process_frame
	return _check(driver.won and world.battle == "clear", "Выход через проход")


func _siege() -> bool:
	for id in ["d03/A1", "d03/A2", "d03/A3"]:
		_enter(id)
		_check(trial.waiting_for_input, "Неподвижный первый кадр")
		_check(trial.player.hit_points == world.player_maximum(), "Полное здоровье")
		if id == "d03/A2":
			driver.click(Vector2(471, 231), MOUSE_BUTTON_RIGHT)
			await process_frame
			_check(trial.field.placed_count() == 0, "Резонатор не ставится в стену")
			await _walk(Vector2(340, 358))
		if id == "d03/A3":
			await _walk(Vector2(938, 400))
		await _exit()
		_check(trial.board.soldiers.all(func(u): return u.hp == u.max_hp), "Письмо можно пронести без убийств")
	return true


func _attack(p: Vector2, ready: Callable, frames := 360) -> bool:
	var mouse := Vector2(575, 369)
	for shift in [Vector2(-106, 0), Vector2(-60, 0), Vector2(-70, 50)]:
		driver.click(p + shift, MOUSE_BUTTON_RIGHT)
		await process_frame
		driver.mouse(mouse, MOUSE_BUTTON_LEFT, true)
		for i in 18:
			await process_frame
	for tick in frames:
		if ready.call() or not trial._active:
			break
		await process_frame
	driver.release()
	await process_frame
	return _check(ready.call(), "Попадание в " + str(p))


func _sluice() -> bool:
	for n in range(1, 8):
		_enter("d04/A" + str(n))
		var b = trial.board
		if n == 1:
			await _walk(Vector2(293, 366))
			for i in 114:
				await process_frame
			_check(b.posts[0].shots > b.posts[1].shots and b.posts[1].shots > b.posts[2].shots,
					"Источники вступают по очереди")
		if not b.opened:
			for post in b.posts:
				if not post.locked:
					await _attack(post.p, func(): return post.hp == 0)
			_check(b.opened, "Поднятие ворот")
		if n == 5:
			await _walk(Vector2(704, 372))
		if n == 6:
			await _walk(Vector2(767, 416))
		await _exit()
	return true


func _dredge() -> bool:
	for high in [false, true]:
		world.new_game()
		if high:
			world._s.facts["flag:water"] = true
		_enter("d04/B8")
		_check(trial.board.barge == high, "Правильная сторона машины")
		_check(trial.menu_action().is_empty(), "До поражения отступления нет")
		for p in [Vector2(519, 337), Vector2(704, 347), Vector2(585, 403)]:
			driver.click(p, MOUSE_BUTTON_RIGHT)
			for i in 19: await process_frame
		driver.mouse(Vector2(650, 337), MOUSE_BUTTON_LEFT, true)
		for i in 1350:
			if not trial._active: break
			if trial.board.bucket.distance_to(trial.player.position) < 112:
				driver.move(Vector2(304, 425 if trial.board.bucket.y < 366 else 296))
			await process_frame
		driver.release()
		_check(driver.won, "Остановка привода, осталось %d" % trial.board.drive.hp)
		if not high:
			_check(trial.board.jammed >= 0, "Одна опора заклинила")
		if driver.won: await _exit()
	return true


func _bridges() -> bool:
	world.new_game()
	for n in range(1, 5):
		_enter("d05/A%d" % n)
		var b = trial.board
		if n == 1:
			await _walk(Vector2(155, 366))
			await _walk(Vector2(155, 184))
			await _walk(Vector2(1011, 184))
			await _walk(Vector2(1011, 370))
		await _exit()
		_check(world.survivors().size() == b.units.size(), "Пропущенные латники остаются на мосту")
		_check(trial.next_room == ("d05/A%d" % (n+1) if n < 4 else "d05/light"), "К заслонкам")
	_enter("d05/A3")
	_check(trial.board.reverse and trial.player.position.x > 900, "Возврат с четвёртого моста")
	await _walk(trial.board.ends[0])
	await _exit()
	_check(trial.next_room == "d05/A2", "Проход к предыдущему караулу")
	world.new_game()
	_enter("d05/A1")
	var count := trial.remaining.size()
	driver.click(Vector2(310, 361), MOUSE_BUTTON_RIGHT)
	await process_frame
	driver.mouse(Vector2(473, 370), MOUSE_BUTTON_LEFT, true)
	for i in 46: await process_frame
	_check(trial.board.units.all(func(u): return u.hp == u.max_hp), "Одиночная волна не пробивает латы")
	driver.click(Vector2(470, 362), MOUSE_BUTTON_RIGHT)
	for i in 110: await process_frame
	_check(trial.remaining.size() < count, "Дуга поражает латника")
	driver.release()
	await _exit()
	var remembered := trial.remaining.duplicate()
	_enter("d05/A2")
	_enter("d05/A1")
	_check(trial.remaining == remembered, "Павшие не вернулись")
	return true


func _vault() -> bool:
	world.new_game()
	_enter("d06/A1")
	driver.click(Vector2(577, 402), MOUSE_BUTTON_RIGHT)
	await process_frame
	_check(trial.field.placed_count() == 0, "Прибор над пустотой")
	driver.key(KEY_D, true)
	for i in 52: await process_frame
	driver.release()
	_check(trial.player.position.x < 480, "У края балки")
	await _walk(Vector2(432, 277))
	await _walk(Vector2(752, 277))
	await _walk(Vector2(752, 370))
	await _exit()
	_enter("d06/A2")
	await _walk(Vector2(481, 368))
	for i in 49: await process_frame
	_check(trial.player.position.x > 610, "Подъёмник перемещает Бесцветного")
	await _exit()
	_enter("d06/A3")
	await _walk(Vector2(586, 468))
	await _walk(Vector2(586, 244))
	await _exit()
	_enter("d06/A4")
	await _walk(Vector2(209, 281))
	await _walk(Vector2(856, 281))
	await _walk(Vector2(856, 368))
	await _exit()
	_enter("d06/A5")
	for p in [Vector2(812, 276), Vector2(905, 280), Vector2(854, 372)]:
		driver.click(p, MOUSE_BUTTON_RIGHT)
		for i in 19: await process_frame
	driver.mouse(Vector2(875, 364), MOUSE_BUTTON_LEFT, true)
	for i in 1020:
		if not trial._active: break
		await process_frame
	driver.release()
	_check(driver.won and trial.board.displaced > 0, "Хозяйка вернулась к гнезду")
	if driver.won: await _exit()
	return true


func _well() -> bool:
	world.new_game()
	for n in range(1, 4):
		_enter("d07/A%d" % n)
		await _exit()
		_check(trial.player.hit_points == world.player_maximum(), "Тихий проход")
		_check(trial.field._runtime.waves.is_empty(), "Сбоящий прибор не стреляет")
	_enter("d07/B6")
	var aim := Vector2(561, 327)
	var nodes := [Vector2(458, 276), Vector2(458, 465), Vector2(685, 369)]
	for p in nodes:
		driver.click(p, MOUSE_BUTTON_RIGHT)
		for i in 18: await process_frame
	var fan_seen := false
	var returned := false
	var distinct := true
	driver.mouse(aim, MOUSE_BUTTON_LEFT, true)
	for i in 2240:
		if not trial._active: break
		var beat := trial.clock.beat()
		var mark := Vector2(363 + 118 * cos(beat * 1.21), 365 + 105 * sin(beat * 1.21))
		driver.move(mark)
		for wave in trial.field._runtime.waves:
			if wave.color_index == 4 and wave.age > ResonanceRuntime.DIRECTIONAL_WAVE_LIFETIME:
				returned = returned or wave.extent < wave.previous_extent
		for fan in trial.field._snapshot.groups_by_type.get("yy", []):
			fan_seen = true
			distinct = distinct and fan.first.source_id != fan.second.source_id and fan.rays.size() == 26
		await process_frame
	driver.release()
	_check(returned, "Возвратный конус идёт к точке выстрела")
	_check(fan_seen and distinct, "Два разных выстрела дают веер из 13 сквозных лучей")
	_check(driver.won, "Победа над Варном, осталось %d" % trial.board.guard.hp)
	if driver.won: await _exit()
	return true


func _pressure() -> bool:
	world.new_game()
	_enter("d07/B6")
	var total := 0
	var danger := 0
	var old := trial.player.hit_points
	var spread := 0
	driver.click(Vector2(433, 251), MOUSE_BUTTON_RIGHT)
	await process_frame
	for i in 1680:
		if not trial._active:
			break
		await process_frame
		if trial.field._snapshot.groups_by_type.has("yy"):
			spread += 1
		var damage := old - trial.player.hit_points
		if damage > 0:
			danger += 1
			total += damage
			old -= damage
		if i % 300 == 299:
			print("Standing target after ", (i + 1) / 30.0, " s: ", old, ", hits ", danger, ", fans ", spread)
	print("Standing target: ", total, " HP in ", danger, " impacts / ", trial.clock.elapsed_seconds)
	_check(not trial._active and not driver.won, "Неподвижный герой проиграл")
	if world.battle == "defeat":
		_check(trial.hud.can_retreat and not trial.menu_action().is_empty(), "В хаб после поражения")
		driver.key(KEY_R, true)
		await process_frame
		driver.release()
		await process_frame
		_check(trial._active and trial.player.hit_points == world.player_maximum() and trial.field._runtime.waves.is_empty(), "Чистая повторная попытка")
	return true


func _run() -> void:
	root.get_node("SceneUI").hide()
	root.add_child(snd)
	if _check(world.load_data(), "Загрузка данных"):
		for test in ["_siege", "_sluice", "_dredge", "_bridges", "_vault", "_well", "_pressure"]:
			if not OS.get_cmdline_user_args().is_empty() and not test in OS.get_cmdline_user_args():
				continue
			_check(await call(test) == true, "Завершение " + test)
	if trial:
		trial.free()
	snd.stop_all()
	root.get_node("Audio").stop_all_sfx()
	for i in 16:
		OS.delay_msec(10)
		await process_frame
	snd.free()
	await process_frame
	print("Front input: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
