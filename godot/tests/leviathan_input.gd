extends SceneTree

## tools/godot.cmd --headless --path godot --fixed-fps 30 --script res://tests/leviathan_input.gd
## Драйвер проходит бой только вводом. Состояние adventure между боями
## подготавливается событиями из r26. Для JPEG с экрана добавить -- --frames.
const Game := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Fight := preload("res://scripts/chapter/r26/Leviathan.gd")
const InputTest := preload("res://tests/chapter_trial_input.gd")
var world := Game.new()
var snd := preload("res://scripts/chapter/ChapterSound.gd").new()
var trial: Fight
var driver: InputTest.Driver
var failed := 0
var checks := 0
var history := []
var shots := {}


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress:
		progress.persistence_enabled = false
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failed += 1
		push_error("%s  %s" % [world.screen, label])
	return ok


func _walk(seq: String) -> bool:
	for command in seq.split(" ", false):
		var ok := false
		if command.begins_with(">"):
			ok = world.go(command.substr(1))
		elif command.begins_with("+"):
			ok = world.mark(command.substr(1))
		else:
			ok = world.has_fact("step:" + command) or world.resolve(command)
		if not _check(ok, command):
			return false
	return true


func _setup() -> void:
	if trial:
		trial.free()
	trial = Fight.new()
	root.add_child(trial)
	trial.won.connect(func(): _check(world.win_arena(), "реальная победа"))
	trial.withdrew.connect(func(): _check(world.retreat(), "отход"))
	trial.fallen.connect(func(): _check(world.defeat(), "поражение"))
	trial.retried.connect(func(): _check(world.retry(), "повтор"))
	trial.sound.connect(func(key): history.append(key))
	trial.setup(self, world)
	driver = InputTest.Driver.new(trial)


func _capture(label: String) -> void:
	if not "--frames" in OS.get_cmdline_user_args() or shots.has(label):
		return
	shots[label] = true
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("user://qa/leviathan")
	DirAccess.make_dir_recursive_absolute(folder)
	var image := root.get_texture().get_image()
	var file := folder.path_join(label + ".jpg")
	if image.save_jpg(file, 0.79) != OK:
		_check(false, "снимок " + label)
	else:
		print(file)


func _tap(key: Key) -> void:
	driver.key(key, true)
	await process_frame
	driver.key(key, false)
	await process_frame


func _walls() -> bool:
	# Попытка проскочить под первой парой мышц вдоль нижней стены.
	driver.key(KEY_S, true)
	for i in 150:
		await process_frame
		if trial.player.position.y > 535: break
	driver.key(KEY_S, false)
	driver.key(KEY_D, true)
	await _tap(KEY_SPACE)
	var stopped := false
	for i in 90:
		await process_frame
		if trial.player.get_slide_collision_count() > 0:
			stopped = trial.player.get_slide_collision(0).get_collider() is StaticBody2D
			break
	driver.release()
	await process_frame
	return _check(stopped and trial.player.position.x < 290.0, "физическое препятствие под кольцом")


func _run() -> void:
	root.get_node("SceneUI").hide()
	root.get_node("Settings").set_menu_button_visible(false)
	root.add_child(snd)
	if await _test() != true:
		_check(false, "проход прерван")
	if trial:
		trial.free()
	snd.stop_all()
	# Звуки приборов играют через общий AudioRuntime. При --fixed-fps
	# микшер освобождает последние WAV за несколько тактов реального времени.
	root.get_node("Audio").stop_all_sfx()
	for i in 16:
		OS.delay_msec(10)
		await process_frame
	snd.free()
	await process_frame
	print("Leviathan: %d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)


func _test() -> bool:
	if not _check(world.load_data(), "r26"):
		return false
	if not _walk(">ferry S1.1/J1 S1.1/H1 S1.1/O1 S1.1/O2 S1.1/O3 >shore S1.1/05 S1.1/P3 >vh >port 0.1/P1 L1/P4 >stores >d01/entry >d01/A1"):
		return false
	_setup()
	_check(trial.menu_action()=="Отступить", "отступление из пасти доступно в меню")
	trial.take_menu_action()
	await process_frame
	_check(world.screen == "d01/entry", "отмель")
	if not _walk(">d01/A1"):
		return false
	for next in ["d01/A2", "d01/A3", "d01/hold"]:
		if world.screen == "d01/A2":
			_setup()
			if not await _walls(): return false
		if not await _play() or not _walk(">" + next):
			return false
	if not _walk("+mark:boat +mark:old2 +mark:old1 +mark:shell L1/P2 >d01/gap L1/G1 >d01/A4"):
		return false
	if not await _play() or not _walk(">d01/A5") or not await _play():
		return false
	if not _check(world.available_exits().size()==1 and not world.go("d01/gap"), "после сосудов только сердце"): return false
	if not _walk(">d01/B6"): return false
	_setup()
	_check(trial.menu_action().is_empty(), "до поражения в меню нет отступления")
	trial.take_menu_action()
	_check(world.battle == "active" and not trial._closed, "нельзя уйти из боя до поражения")
	await _tap(KEY_D)
	for frame in 3400:
		if world.battle == "defeat":
			break
		await process_frame
	if not _check(world.battle == "defeat", "атаки смертельны"):
		return false
	_capture("defeat")
	if not _check(world.restore_state(world.save_state()), "восстановление"):
		return false
	_setup()
	await _tap(KEY_R)
	_check(world.battle == "active" and trial.field.placed_count() == 0, "чистый повтор")
	_check(world.health_limit() == Game.Gifts.START_HP and world.health == world.health_limit()
			and trial.player.hit_points == world.health and trial.hud.health_limit == world.health,
			"после повтора здоровье совпадает с наплечником без собранной линзы")
	if not await _play(false):
		return false
	_check(world.go("d01/entry"), "вынесло на отмель")
	_check(world.has_fact("clear:d01/B6") and not world.go("d01/A1"), "повтор закрыт")
	for sound in ["place", "fire", "hit", "pair", "win", "lose"]:
		_check(sound in history, "отклик " + sound)
	return true


func _play(fresh := true) -> bool:
	if fresh:
		_setup()
	var id := world.screen.right(2)
	for i in 3:
		await process_frame
	_check(trial.waiting_for_input and trial.clock.beat() == 0.0, "до нового ввода время стоит")
	_check(trial.hud.objective.is_empty() and trial.hud.instruction.is_empty() == (id in ["A3","A4","B6"]),
			"краткое вступление только в пасти, кольцах и у сосудов")
	_check(trial.hud.briefing_left == trial.hud.BRIEFING_SECONDS and trial.hud.feedback_left == 0.0,
			"вступление не теряется в ожидании первого действия, старого отклика нет")
	driver.click(trial.hud.queue.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await process_frame
	_check(trial.waiting_for_input and trial.hud.feedback_left == 0.0, "щёлчок по очереди не начинает бой")
	_capture(id + "_entry")
	var route: Array = {
		"A1": [Vector2(1003, 365)],
		"A2": [Vector2(256, 298), Vector2(457, 298), Vector2(457, 446),
			Vector2(686, 446), Vector2(686, 295), Vector2(1003, 276)],
		"A3": [Vector2(256, 468), Vector2(489, 468), Vector2(489, 237),
			Vector2(722, 237), Vector2(722, 467), Vector2(1003, 467)],
		"A4": [Vector2(388, 310), Vector2(723, 303), Vector2(1003, 458)]
	}.get(id, [])
	var target := 0
	var sites := [Vector2(350, 370), Vector2(510, 366), Vector2(680, 374), Vector2(810, 375)]
	var placed := 0
	var exposed := false
	var fired := false
	var audit := preload("res://tests/arena_shared_resonance_smoke.gd").FrontAudit.new()
	for frame in 2100:
		if world.battle != "active":
			break
		if route.size() > 0:
			if id in ["A3", "A4"] and placed < 2 and trial._placement <= 0.0:
				driver.click(sites[placed], MOUSE_BUTTON_RIGHT)
				placed += 1
			if trial.player.position.distance_to(route[target]) < 14:
				target = mini(route.size()-1, target + 1)
			driver.move(route[target])
		else:
			audit.observe(trial.field, world.screen + "/")
			if trial.board.opening >= 0.0 and not exposed:
				sites = [Vector2(456, 367), Vector2(600, 272), Vector2(708, 367)]
				exposed = true
				placed = 0
			if placed < sites.size() and trial._placement <= 0.0:
				driver.click(sites[placed], MOUSE_BUTTON_RIGHT)
				placed += 1
			if frame == 52:
				_capture(id + "_pulse")
			if frame == 107:
				await _tap(KEY_E)
			if exposed and trial.board.beat - trial.board.opening > 1.1:
				_capture("heart")
		if not fired and trial.field.placed_count() > 0:
			driver.mouse(Vector2(650, 310), MOUSE_BUTTON_LEFT, true)
			fired = true
		if frame == 41:
			_capture(id + "_motion")
		if frame == 230:
			_capture(id + "_action")
		await process_frame
	driver.release()
	await process_frame
	if id in ["A5", "B6"]:
		print(audit.report(id))
		_check(audit.invalid == 0 and audit.player_pairs > 0 and audit.enemy_pairs > 0 and audit.cuts > 0,
				"у сосудов свои дуги, у игрока свои, на встречных волнах пробоины")
	if world.battle != "clear":
		print(id, " HP ", trial.player.hit_points, " pos ", trial.player.position, " target ", target,
				" objective ", trial.hud.objective, " time ", trial.clock.elapsed_seconds)
	return _check(world.battle == "clear", "пройден бой " + id)
