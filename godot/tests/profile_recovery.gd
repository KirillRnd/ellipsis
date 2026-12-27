extends "res://tests/violet_checkpoint.gd"
## tools/godot.cmd --headless --path godot --fixed-fps 30 --script res://tests/profile_recovery.gd
## Слот 1 хранит маяк в формате 9.3, второй проверяет отказ чтения,
## третий — бой без выхода через меню, четвёртый — старый пролог.

const MENU := "res://scenes/MainMenu.tscn"


func _run() -> void:
	progress = root.get_node("Progress") as ProgressState
	progress.save_directory = "user://qa/profiles/%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_recursive_absolute(progress.save_directory) != OK:
		quit(2)
		return
	create_timer(120).timeout.connect(func():
		push_error("profile_recovery: не дождались перехода")
		quit(1))
	for test in [_old_profile, _rejected_profiles, _beacon, _wardens, _bridges]:
		_check(await test.call() == true, str(test))
		if is_instance_valid(current_scene): unload_current_scene()
		await _frames()
		progress.deactivate_slot(false)
		if failures: break
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	for i in 20:
		OS.delay_msec(10)
		await process_frame
	print("profile recovery: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)


func _old_profile() -> bool:
	var config := ConfigFile.new()
	config.set_value("save", "progress_values", {&"prologue.room": 4})
	if config.save(progress.slot_save_path(4)) != OK: return false
	if not _check(progress.activate_slot(4) == OK and progress.progress_value(&"prologue.room") == 4,
			"ранний пролог без метаданных"): return false
	progress.set_story_flag(&"prologue.completed")
	progress.set_session_location(&"chapter_one", &"bank", &"bank")
	if progress.commit_scene() != OK or progress.activate_slot(4) != OK: return false
	progress.set_snapshot(&"chapter1.adventure", {"room":"hub", "seen":["bank","hub"]})
	progress.set_session_location(&"chapter_one", &"hub", &"hub")
	if progress.commit_scene() != OK or progress.activate_slot(4) != OK: return false
	return _check(progress.snapshot(&"chapter1.adventure").room == "hub", "отдельная прежняя глава")


func _rejected_profiles() -> bool:
	if progress.create_slot(1) != OK: return false
	var state := Start.snapshot("beacon", 1, "after")
	if state.is_empty(): return false
	# В 9.3 не было реестра подарков и предыдущего экрана.
	state.world.erase("previous")
	state.world.erase("gifts")
	state.world.facts.push_front("visited:crash")
	Start.prepare(progress, state)
	progress.set_story_flag(&"voyage.crash")
	if progress.commit_scene() != OK: return false
	progress.deactivate_slot(false)
	var source := progress.slot_save_path(1)
	var original := FileAccess.get_file_as_bytes(source)
	var other := FileAccess.get_file_as_bytes(progress.slot_save_path(4))
	var path := progress.slot_save_path(2)
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(source), ProjectSettings.globalize_path(path + ".bak")) != OK: return false
	if change_scene_to_file(MENU) != OK: return false
	await scene_changed
	var menu = current_scene
	menu._show_profiles()
	for problem in ["backup", "empty", "wrong_type", "version", "missing", "schema", "location"]:
		var config := ConfigFile.new()
		if config.load(source) != OK: return false
		var snapshots: Dictionary = config.get_value("save", "snapshots")
		match problem:
			"backup": pass
			"empty": config.clear()
			"wrong_type": config.set_value("save", "story_flags", [])
			"version": config.set_value("save", "version", ProgressState.SAVE_VERSION + 1)
			"missing": snapshots[Start.KEY].erase("world")
			"schema": snapshots[Start.KEY].world.schema = 999
			"location": snapshots[Start.KEY].world.screen = "unknown"
		if problem != "backup" and config.save(path) != OK: return false
		var before := FileAccess.get_file_as_bytes(path) if problem != "backup" else PackedByteArray()
		menu._refresh_slots()
		if not _check(progress.slot_metadata(2).exists, "занятый слот " + problem): return false
		menu._select_slot(2)
		await _frames(2)
		if not _check(current_scene == menu and progress.active_slot == 0, "слот не открыт " + problem): return false
		var key := "save_version" if problem in ["version","schema"] else "save_unreadable"
		_check(menu._slot_details[1].text == menu.TEXT[key][menu._language()], "причина отказа " + problem)
		_check(progress.activate_slot(2) != OK and progress.create_slot(2) != OK, "защита профиля " + problem)
		progress.commit_for_exit()
		_check(not FileAccess.file_exists(path) if problem == "backup" else FileAccess.get_file_as_bytes(path) == before,
				"файл сохранён без изменений " + problem)
		_check(FileAccess.get_file_as_bytes(path + ".bak") == original, "копия сохранена " + problem)
	if progress.activate_slot(4) != OK: return false
	var kept := progress.serialize()
	_check(progress.activate_slot(2) != OK and progress.active_slot == 4 and progress.serialize() == kept,
			"ошибка загрузки не меняет активный профиль")
	return _check(FileAccess.get_file_as_bytes(source) == original and FileAccess.get_file_as_bytes(progress.slot_save_path(4)) == other,
			"соседние слоты не изменены")


func _beacon() -> bool:
	if change_scene_to_file(MENU) != OK: return false
	await scene_changed
	current_scene._select_slot(1)
	await scene_changed
	await _frames()
	if not _at("beacon"): return false
	if not _check(current_scene.world.has_fact("flag:signal") and current_scene.world.has_fact("item:Первый Синий"),
			"сигнал и Синий из раннего слота"): return false
	await _click(Vector2(1004,88))
	if not _at("z19"): return false
	await _click(Vector2(458,504))
	await _read_observation()
	current_scene.leave_detail()
	await _frames()
	if not _at("beacon") or not current_scene.step("0.2/M1"): return false
	await _click(Vector2(1046,430))
	if not _at("camp"): return false
	return await _load("camp")


func _wardens() -> bool:
	if not await _seed(3, "d05/A1"): return false
	var trial = current_scene.trial
	var driver := Driver.new(trial)
	var initial: int = trial.remaining.size()
	for point in [Vector2(268,347),Vector2(428,362)]:
		driver.click(point, MOUSE_BUTTON_RIGHT)
		await _frames(18)
	driver.click(Vector2(368,425), MOUSE_BUTTON_RIGHT)
	driver.mouse(Vector2(473,370), MOUSE_BUTTON_LEFT, true)
	for tick in 160:
		if trial.remaining.size() < initial: break
		await process_frame
	driver.release()
	var survivors: Array = trial.remaining.duplicate()
	if not _check(trial._active and survivors.size() < initial, "латник пал до выхода с моста"): return false
	# При закрытии окна Progress записывает последний снимок, не вызывая
	# save_game() сцены. Перед этим не открываем меню и не покидаем бой.
	if progress.commit_for_exit() != OK or not await _load("d05/A1", "active"): return false
	return _check(current_scene.trial.remaining == survivors and current_scene.trial.previous_room == "d05/entry"
			and not current_scene.step("L5/A1"), "караул, сторона и незавершённый переход")


func _left_bank() -> bool:
	var trial = current_scene.trial
	var driver := Driver.new(trial)
	for i in 240:
		if not is_instance_valid(trial) or not trial._active: break
		driver.move(trial.board.ends[0])
		await process_frame
	driver.release()
	await _frames(42)
	return _check(not is_instance_valid(trial), "вышли на левый берег")


func _bridges() -> bool:
	# Отойти с начатого четвёртого моста, когда первые три пусты.
	# Уход через вход не должен открыть короткий проход к ставням.
	if not await _seed(3, "d05/A4"): return false
	var going := Driver.new(current_scene.trial)
	for i in 55:
		if going.trial.player.position.x > 320: break
		going.move(Vector2(350,366))
		await process_frame
	going.release()
	if not await _left_bank() or not _at("d05/entry"): return false
	if not _check(not current_scene.step("L5/A4") and not current_scene.canvas.exits.has("d05/light"),
			"ставни закрыты до первого прохода"): return false
	# Обратный путь начинается в сумерках. На втором и четвёртом
	# мостах никто не остался. Оба прохода пропускаются без разворота.
	for first in [true, false]:
		var saved := Start.snapshot("d05/A1", 4)
		var world := Start.World.new()
		if not world.load_data() or not world.restore_state(saved.world): return false
		var guard := world.survivors().slice(0, 1) if first else []
		if not world.win_arena(guard) or not world.go("d05/A2") or not world.win_arena(): return false
		if not world.go("d05/A3") or not world.win_arena(world.survivors()): return false
		if not world.go("d05/A4") or not world.win_arena(): return false
		if not world.go("d05/light") or not world.go("z35") or not world.resolve("L5/T1"): return false
		if not world.go("d05/light") or not world.go("d05/dawn"): return false
		saved.world = world.save_state()
		saved.violet_heard["war/light"] = true
		if progress.create_slot(3) != OK: return false
		Start.prepare(progress,saved)
		if progress.commit_scene() != OK or not await _load("d05/dawn"): return false
		if not _check(current_scene.canvas.exits.has("d05/A4") and current_scene.arena_exit("d05/A4"),
				"из сумерек за оставшимися караулами"): return false
		await _click(Vector2(83,203))
		if not _at("d05/A3", "active"): return false
		if not _check(current_scene.trial.board.reverse, "с четвёртого на третий"): return false
		if not await _left_bank(): return false
		if first:
			if not _at("d05/A1", "active") or not await _load("d05/A1", "active"): return false
			var trial = current_scene.trial
			if not _check(trial.board.reverse and trial.player.position.x > 900 and trial.remaining == guard,
					"через пустой второй мост к первому справа после загрузки"): return false
			var approach := Driver.new(trial)
			# Первый латник держит верхнюю полосу. Выйти ему навстречу.
			for i in 45:
				if trial.player.position.y < 294: break
				approach.move(Vector2(944,285))
				await process_frame
			approach.release()
			for i in 300:
				if trial.player.hit_points < trial.hud.health_limit: break
				await process_frame
			if not _check(trial.board.units[0].drive.x > 0 and trial.player.hit_points < trial.hud.health_limit,
					"ответный удар справа, игрок %s, латник %s, ход %s, здоровье %d" %
					[trial.player.position,trial.board.units[0].p,trial.board.units[0].drive,trial.player.hit_points]): return false
			if not await _left_bank(): return false
		if not _at("d05/entry"): return false
	return true
