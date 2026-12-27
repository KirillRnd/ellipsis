extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/violet_checkpoint.gd
## Три закрытых слота. После подготовки только мышь и клавиатура. Возобновление
## через главное меню каждый раз читает файл без дополнительной записи при выходе.
const Start := preload("res://scripts/developer/VioletPresets.gd")
const Driver := preload("res://tests/chapter_trial_input.gd").Driver
var progress: ProgressState
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	return ok


func _frames(n := 6) -> void:
	for i in n: await process_frame


func _seed(slot: int, id: String) -> bool:
	if progress.create_slot(slot) != OK: return false
	var state := Start.snapshot(id)
	if state.is_empty(): return false
	Start.prepare(progress, state)
	return progress.commit_scene() == OK and await _load(state.world.screen, state.world.battle)


func _at(id: String, phase := "") -> bool:
	if not _check(is_instance_valid(current_scene) and current_scene.scene_file_path == Start.SCENE, "глава " + id): return false
	if not _check(current_scene.active_id == id and current_scene.world.battle == phase, "%s %s вместо %s %s" % [current_scene.active_id, current_scene.world.battle, id, phase]): return false
	if not _check(is_instance_valid(current_scene.trial) == (phase != ""), "режим " + id): return false
	if phase == "defeat":
		_check(not current_scene.trial.hud.defeat.is_empty() and not current_scene.trial._active, "экран поражения " + id)
	return _check(current_scene.save_problem.is_empty() and not current_scene._load_failed, "сохранение " + id)


func _load(id: String, phase := "") -> bool:
	var slot := progress.active_slot
	var expected := progress.snapshot(Start.KEY)
	if not _check(slot > 0 and expected.world.screen == id and expected.world.battle == phase, "автосохранение " + id + " " + phase): return false
	if is_instance_valid(current_scene):
		unload_current_scene()
		await _frames(3)
	progress.deactivate_slot(false)
	_check(progress.snapshot(Start.KEY).is_empty(), "оперативная память очищена")
	if change_scene_to_file("res://scenes/MainMenu.tscn") != OK: return false
	await scene_changed
	current_scene._select_slot(slot)
	await scene_changed
	await _frames()
	if not _at(id, phase): return false
	_check(current_scene.world.save_state() == expected.world, "факты и чертёж " + id)
	_check(current_scene.model.s.violet_heard == expected.violet_heard, "прослушанные беседы " + id)
	if phase == "active":
		var trial = current_scene.trial
		_check(trial.waiting_for_input and trial.clock.beat() == 0 and trial.field.placed_count() == 0, "новая попытка " + id)
	return true


func _key(k: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.pressed = pressed
		e.keycode = k
		e.physical_keycode = k
		root.push_input(e, true)
		await process_frame
	await _frames()


func _read_observation() -> void:
	if not current_scene.inspecting(): return
	if current_scene.aside.is_typing(): await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	_check(not current_scene.inspecting(), "прочитать реплику перед действием")


func _click(p: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	await _read_observation()
	await _screen_click(current_scene.art_space.to_global(p).round(),button)


func _screen_click(p: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = e.position
		e.button_index = button
		e.pressed = pressed
		root.push_input(e, true)
	await _frames()


func _menu_button(id: String) -> bool:
	var button := current_scene.pages.find_child(id,true,false) as Button
	if not _check(button!=null and button.is_visible_in_tree(),"кнопка "+id): return false
	await _screen_click(button.get_global_rect().get_center())
	return true


func _pause() -> bool:
	var h = current_scene
	var nav = h.settings._navigation_hud
	if not _check(nav.menu_button.is_visible_in_tree() and not nav.map_button.visible, "меню на арене доступно без документов"): return false
	await _screen_click(nav.menu_button.get_global_rect().get_center())
	if not _check(h.overlay=="menu" and not h.trial.can_process(), "пауза в "+h.active_id): return false
	var when: float = h.trial.clock.elapsed_seconds
	var pos: Vector2 = h.trial.player.position
	await _frames(24)
	return _check(when==h.trial.clock.elapsed_seconds and h.trial.player.position==pos, "замерли и такты, и движение")


func _hold() -> bool:
	if not await _seed(1, "d01/hold"): return false
	await _click(Vector2(684,350), MOUSE_BUTTON_RIGHT)
	await _click(Vector2(500,328))
	await create_timer(2.0).timeout
	if not await _load("d01/hold"): return false
	_check(current_scene.world.has_fact("mark:boat") and current_scene.world.has_fact("mark:shell"), "два клейма горят")
	_check(not current_scene.view.exits.has("d01/gap") and not current_scene.world.has_fact("mark:old2"), "ещё нет прохода")
	await _click(Vector2(1045,345), MOUSE_BUTTON_RIGHT)
	await _click(Vector2(500,328))
	await create_timer(2.0).timeout
	if not await _load("d01/hold"): return false
	_check(current_scene.world.has_fact("mark:old1") and current_scene.world.has_fact("mark:old2"), "весь ряд горит")
	await _click(Vector2(1072,188))
	if not _at("d01/gap"): return false
	if current_scene.speech.visible: await _key(KEY_ESCAPE)
	var h = current_scene
	# Два Ф ставим у правого узла. Одна дуга не продлевает заряд с каждым кадром.
	await _click(Vector2(632,202), MOUSE_BUTTON_RIGHT)
	await _frames(13)
	await _click(Vector2(750,202), MOUSE_BUTTON_RIGHT)
	await _frames(13)
	await _key(KEY_SPACE)
	await _frames(30)
	if not _check(h.waves.knot_seconds.has("o062") and not h.waves.knot_seconds.has("o061"), "горит только правый узел"): return false
	await _frames(75)
	if not _check(h.waves.knot_seconds.is_empty() and not h.step("L1/G1"), "через три такта узел отпустил"): return false
	# Ещё один залп, затем перестановка обычными щелчками до истечения заряда.
	await _key(KEY_SPACE)
	for i in 45:
		if h.waves.knot_seconds.has("o062"): break
		await process_frame
	await _click(Vector2(197,200), MOUSE_BUTTON_RIGHT)
	await _frames(13)
	await _click(Vector2(317,200), MOUSE_BUTTON_RIGHT)
	await _frames(13)
	if not _check(h.waves.knot_seconds.has("o062") and not h.step("L1/G1"), "перестановка сохранила первый заряд"): return false
	await _key(KEY_SPACE)
	await _frames(40)
	return _check(h.step("L1/G1") and h.view.exits.has("d01/A4"), "следующий залп на другом узле открыл проход")


func _back_through_mouth() -> bool:
	await _click(Vector2(181,347))
	if not await _load("d01/entry"): return false
	if not _check(current_scene.canvas.target_at(Vector2(795,224)) == "d01/A1", "пасть открыта до развязки L1"): return false
	_check(not current_scene.arena_exit("d01/A1"), "уже пройденная пасть показывает обычный переход в трюм")
	await _click(Vector2(795,224))
	if not _at("d01/hold"): return false
	_check(current_scene.canvas.exits.has("stores") == current_scene.step("L1/K03"), "строп и пасть независимы")
	await _click(Vector2(1127,185))
	return _at("d01/gap")


func _heart() -> bool:
	if not await _seed(2, "d01/A5"): return false
	var driver := Driver.new(current_scene.trial)
	driver.click(Vector2(350,370), MOUSE_BUTTON_RIGHT)
	await _frames()
	_check(current_scene.trial.field.placed_count() == 1, "прибор на арене")
	if not await _pause(): return false
	if not await _menu_button("Settings"): return false
	_check(current_scene.settings.is_open(),"настройки с арены")
	await _key(KEY_ESCAPE)
	if not _check(current_scene.overlay=="menu" and not current_scene.trial.can_process(),"из настроек обратно в паузу"): return false
	if not await _menu_button("Resume"): return false
	_check(current_scene.trial.can_process() and current_scene.trial.field.placed_count()==1,"после паузы прибор на месте")
	if not await _load("d01/A5", "active"): return false
	driver = Driver.new(current_scene.trial)
	var sites := [Vector2(350,370), Vector2(510,366), Vector2(680,374), Vector2(810,375)]
	for frame in 1600:
		if current_scene.active_id != "d01/A5": break
		if not sites.is_empty() and current_scene.trial._placement <= 0.0:
			driver.click(sites.pop_front(), MOUSE_BUTTON_RIGHT)
		if frame == 3: driver.mouse(Vector2(650,310), MOUSE_BUTTON_LEFT, true)
		await process_frame
	driver.release()
	await _frames()
	if not await _load("d01/B6", "active"): return false
	await _key(KEY_ESCAPE)
	_check(current_scene.overlay=="menu" and current_scene.pages.find_child("TrialAction",true,false)==null, "у сердца есть меню без отступления")
	await _key(KEY_ESCAPE)
	_check(current_scene.overlay=="" and current_scene.trial.waiting_for_input, "пауза не начинает бой")
	await _key(KEY_D)
	for frame in 3400:
		if current_scene.world.battle == "defeat": break
		await process_frame
	if not await _load("d01/B6", "defeat"): return false
	if not await _pause() or not await _menu_button("TrialAction"): return false
	if not await _load("d01/gap"): return false
	_check(current_scene.world.has_fact("clear:d01/A5") and not current_scene.world.has_fact("clear:d01/B6"), "сосуды пройдены, сердце живо")
	_check(current_scene.arena_exit("d01/A4"), "после отступления проход к сердцу отмечен А9")
	await _click(Vector2(385,399))
	if not _at("d01/hold") or not await _back_through_mouth(): return false
	await _click(Vector2(480,195))
	return _at("d01/B6", "active")


func _sea() -> bool:
	if not await _seed(3, "d02/A2"): return false
	for holes in [1,3]:
		var driver := Driver.new(current_scene.trial)
		driver.key(KEY_A, true)
		for frame in 1300:
			if current_scene.trial.board.misses >= holes: break
			await process_frame
		driver.release()
		await _frames()
		_check(current_scene.trial.board.misses == holes, "пробоины %d" % holes)
		if not await _load("d02/A2", "active" if holes == 1 else "defeat"): return false
		if holes == 1: _check(current_scene.trial.board.misses == 0, "пробоина сброшена")
	await _key(KEY_R)
	if not _at("d02/A2", "active"): return false
	_check(current_scene.trial.board.misses == 0 and current_scene.trial.board.index == 0, "чистый повтор сумерек")
	if not await _load("d02/A2", "active"): return false
	await _key(KEY_ESCAPE)
	_check(current_scene.overlay=="menu" and current_scene.active_id=="d02/A2","Esc открывает меню в море")
	if not await _menu_button("TrialAction"): return false
	if not await _load("d02/entry"): return false
	_check(current_scene.world.has_fact("clear:d02/A1") and not current_scene.world.has_fact("clear:d02/A2"), "пройден только день")
	_check(current_scene.arena_exit("d02/A1"), "после отступления в море впереди ещё две Арены")
	_check(current_scene.canvas.target_at(Vector2(881,525))!="d02/A1", "румпель не начинает переход")
	_check(current_scene.canvas.base.resource_path.ends_with("/ready.png"), "после отступления швартов снят")
	await _click(Vector2(853,306))
	return _at("d02/A2", "active")


func _journal() -> bool:
	if not await _seed(1, "shore"): return false
	await _key(KEY_ENTER)
	if not await _load("shore"): return false
	_check(current_scene.speech.visible and not current_scene.model.has("Журнал"), "возобновление вручения Журнала")
	_check(not current_scene.ui.has_node("PathPoint"), "до ухода Рахна уведомление скрыто")
	await _key(KEY_ESCAPE)
	await _frames(85)
	_check(current_scene.journal_gift.is_active() and not current_scene.ui.has_node("PathPoint"),"Журнал до очка и при пропуске прощания")
	await _key(KEY_ENTER)
	_check(current_scene.model.has("Журнал") and current_scene.ui.has_node("PathPoint"), "уведомление после обучения")
	if not await _load("shore"): return false
	return _check(not current_scene.ui.has_node("PathPoint"), "при загрузке после прощания нет повтора")


func _eyes() -> bool:
	# Stage the collected verses only. The last event must come from the wave.
	if progress.create_slot(3) != OK: return false
	var saved := Start.snapshot("song",0,"action")
	var world := Start.World.new()
	if not world.load_data() or not world.restore_state(saved.world): return false
	for step in Start.SONG_G.trim_suffix(" L2/G4").split(" "):
		var ok := world.go(step.substr(1)) if step.begins_with(">") else world.resolve(step)
		if not ok: return false
	saved.world = world.save_state()
	Start.prepare(progress,saved)
	if progress.commit_scene() != OK or not await _load("song"): return false
	var before := world.score("g")
	await _click(Vector2(709,334), MOUSE_BUTTON_RIGHT)
	await _frames(16)
	await _key(KEY_SPACE)
	for i in 80:
		if current_scene.eyes_flashing(): break
		await process_frame
	if not _check(current_scene.eyes_flashing() and current_scene.step("L2/11"), "№11 в момент вспышки"): return false
	_check(current_scene.ui.has_node("PathPoint"), "начисление при вспышке глаз гавани")
	if not await _load("song"): return false
	_check(not current_scene.ui.has_node("PathPoint"), "загрузка не повторяет надпись об очке")
	_check(current_scene.world.score("g")==before+1 and not current_scene.canvas.exits.has("z17"),"№11 восстановлен до начала песни")
	_check(current_scene.speech.visible and current_scene.waves.balls.is_empty(),"прерванная песня начинается без повторного залпа")
	await _key(KEY_ESCAPE)
	if not await _load("song"): return false
	return _check(not current_scene.speech.visible and current_scene.world.score("g")==before+1,"нет повтора песни или очка")


func _mooring() -> bool:
	if not await _seed(3, "song"): return false
	if not _check(current_scene.speech.visible, "первое знакомство у лодки"): return false
	for i in 28:
		if not current_scene.speech.visible: break
		await _key(KEY_ENTER)
	if not _check(not current_scene.speech.visible and current_scene.canvas.target_at(Vector2(573,533))=="o075","у тумбы после вступления"): return false
	await _click(Vector2(573,533))
	if not _check(current_scene.step("L2/O1"),"снять швартов"): return false
	await _key(KEY_ESCAPE)
	if not await _load("song"): return false
	_check(current_scene.canvas.base.resource_path.ends_with("/cast_off.png"),"пустая тумба после загрузки")
	_check(current_scene.canvas.target_at(Vector2(573,533))=="mooring","конец нельзя отдать дважды")
	await _click(Vector2(688,374))
	if not await _load("d02/entry"): return false
	_check(current_scene.canvas.target_at(Vector2(853,306))=="d02/A1","море доступно после загрузки")
	await _click(Vector2(51,258))
	if not _at("song"): return false
	return _check(current_scene.canvas.exits.has("z16") and not current_scene.world.has_fact("result:L2"),"до выхода можно сменить путь")


func _port() -> bool:
	if not await _seed(2, "z03"): return false
	for p in [Vector2(429,326), Vector2(830,326), Vector2(550,582), Vector2(342,620), Vector2(218,624)]:
		await _click(p)
	if not _check(current_scene.step("L1/K03"), "строп освобождён в трюме"): return false
	await _read_observation()
	await _key(KEY_ESCAPE)
	if not _at("d01/hold"): return false
	await _click(Vector2(1112,568))
	if not await _load("stores"): return false
	var hand := Vector2(905,248)
	var sling := Vector2(445,263)
	_check(current_scene.canvas.target_at(hand) == "o038", "гирька у купца")
	_check(current_scene.canvas.target_at(sling) == "d01/hold", "строп ведёт в трюм")
	await _click(hand)
	for i in 3:
		if current_scene.speech.visible: await _key(KEY_ESCAPE)
	if not await _load("stores"): return false
	_check(current_scene.step("L1/P10") and current_scene.canvas.target_at(hand) != "o038", "после загрузки гирька не дублируется")
	await _click(Vector2(440,630))
	if not await _load("port"): return false
	_check(current_scene.canvas.target_at(Vector2(597,495)) == "o026", "тележка осталась на улице")
	await _click(Vector2(890,308))
	if not _at("stores"): return false
	await _click(sling)
	if not _at("d01/hold"): return false
	return await _back_through_mouth()


func _workshop() -> bool:
	if not await _seed(1, "z12-return"): return false
	for at in [Vector2(461,217),Vector2(635,142),Vector2(831,213)]:
		await _click(at, MOUSE_BUTTON_RIGHT)
		await _frames(16)
	await _key(KEY_SPACE)
	await _frames(110)
	if not _check(current_scene.step("P2/K1"), "оба стекла сработали"): return false
	if not await _load("z12"): return false
	var center := Vector2(640,461)
	_check(current_scene.canvas.target_at(center) == "o024", "вставка осталась на полке")
	await _key(KEY_SPACE)
	await _frames(90)
	_check(current_scene.waves.contacts == 0 and current_scene.waves.balls.size() == 3, "в поднятой плите стёкла недоступны волнам")
	await _click(center)
	if not await _load("z12"): return false
	_check(current_scene.step("P2/B1") and current_scene.canvas.target_at(center) == "", "полка пуста, вставка получена")
	return true


func _run() -> void:
	progress = root.get_node("Progress") as ProgressState
	progress.save_directory = OS.get_cache_dir().path_join("violet-checkpoint-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(progress.save_directory) != OK:
		quit(2)
		return
	for test in [_hold, _heart, _sea, _port, _workshop, _mooring, _eyes, _journal]:
		_check(await test.call() == true, str(test))
		if is_instance_valid(current_scene): unload_current_scene()
		await _frames()
		progress.deactivate_slot(false)
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	for i in 25:
		OS.delay_msec(10)
		await process_frame
	print("violet checkpoint: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
