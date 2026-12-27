extends SceneTree

## Проверка движения и отсечек без телепортации лодки, установки
## пропущенных створов и записи результата напрямую в мир.
const Race := preload("res://scripts/chapter/r26/combat/RaceTrial.gd")
const River := preload("res://scripts/chapter/r26/combat/RiverCourse.gd")
const Game := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Driver := preload("res://tests/chapter_trial_input.gd").Driver
var world := Game.new()
var snd := preload("res://scripts/chapter/ChapterSound.gd").new()
var trial: Race
var driver: Driver
var checks := 0
var failures := 0


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress: progress.persistence_enabled = false
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("%s  %s" % [world.screen, label])


func _enter(section: int) -> void:
	if trial:
		driver.release()
		trial.free()
	# Этот стенд начинает с уже выбранной гонки. Отказ у причала проверяет front_journey.
	world._s.facts["fight:o"] = true
	world._enter("d08/A%d" % (9 + section))
	trial = Race.new()
	root.add_child(trial)
	trial.won.connect(func(): _check(world.win_arena([], trial.elapsed_cs), "Секундомер принят"))
	trial.fallen.connect(func(): _check(world.defeat(), "Остановка"))
	trial.retried.connect(func(): _check(world.retry(), "Повтор"))
	trial.setup(self, world)
	driver = Driver.new(trial)


func _mistake() -> void:
	var start := world.race_time_cs()
	driver.click(Vector2(507, 411), MOUSE_BUTTON_LEFT)
	driver.click(Vector2(442, 338), MOUSE_BUTTON_RIGHT)
	await process_frame
	await process_frame
	_check(trial.waiting_for_input and trial.hud.race_time_cs == start, "Часы ждут гребка")
	_check(trial.field._runtime.waves.is_empty() and not trial.hud.slots[1].visible, "Залпа нет")
	driver.key(KEY_D, true)
	for i in 12: await process_frame
	trial.set_menu_open(true)
	var stop := trial.clock.elapsed_seconds
	for i in 12: await process_frame
	_check(trial.clock.elapsed_seconds == stop and stop > 0, "Пауза останавливает отсчёт")
	trial.set_menu_open(false)
	for i in 600:
		if not trial._active: break
		await process_frame
	driver.release()
	_check(world.battle == "defeat" and trial.elapsed_cs == 0, "Пропуск створа")
	_check(not trial.hud.can_retreat and trial.menu_action().is_empty(), "На берег нельзя")
	_check(world.race_time_cs() == start, "Потерянные секунды не в зачёте")
	driver.key(KEY_R, true)
	await process_frame
	driver.release()
	await process_frame
	_check(trial.waiting_for_input and trial.board.index == 0 and trial.hud.race_time_cs == start, "Возврат к отсечке")


func _course(section: int, branch: int, fast: bool) -> int:
	_enter(section)
	var checkpoint := world.race_time_cs()
	if section == 1: await _mistake()
	var b = trial.board
	var branch_seen := 0
	var last := 0
	var armed := false
	var raised := false
	for i in 4700:
		if not trial._active: break
		var goal := River.abscissa(section, b.index, branch)
		var d := goal - trial.player.position.x - float(b.sideways) * .129
		driver.key(KEY_A, d < -9)
		driver.key(KEY_D, d > 9)
		driver.key(KEY_W, fast)
		if i == 0 and not fast: driver.key(KEY_S, true)
		if i == 3 and not fast: driver.key(KEY_S, false)
		await process_frame
		if b.branch: branch_seen = b.branch
		if section == 2:
			if not trial.field._runtime.waves.is_empty(): armed = true
			if b.receiver and b.opening > .7: raised = true
		if last != b.index:
			last = b.index
			if "verbose" in OS.get_cmdline_user_args(): print("Gate ", last, " x ", trial.player.position.x, " dt ", trial.clock.elapsed_seconds)
	driver.release()
	for i in 70:
		if world.battle in ["defeat", "clear"]: break
		await process_frame
	if world.battle != "clear":
		print("Stuck ", world.screen, " gate ", b.index + 1, " arm ", branch_seen, " at ", trial.player.position, " row ", b.row, " t ", trial.clock.elapsed_seconds)
	_check(world.battle == "clear" and b.index == 7, "Семь створов")
	_check(trial.elapsed_cs > 0 and world.race_time_cs() == checkpoint + trial.elapsed_cs, "Одна отсечка")
	_check(trial.hud.race_time_cs == world.race_time_cs(), "Показано время с точностью до сотой")
	_check(trial.elapsed_cs <= roundi(trial.clock.elapsed_seconds * 100.0), "Отсечка внутри кадра")
	if section == 1:
		_check(b.shore.followed and branch_seen == branch, "Поворот фонарей и выбранный рукав")
	if section == 2:
		_check(armed and raised, "Волна гребка подняла лопасть")
	print("Oars #", section, " arm ", branch_seen, " time ", trial.elapsed_cs, " total ", trial.hud.race_time_cs)
	return trial.elapsed_cs


func _run() -> void:
	root.get_node("SceneUI").hide()
	root.add_child(snd)
	_check(world.load_data(), "Загрузка данных")
	world.new_game()
	var fast := "fast" in OS.get_cmdline_user_args()
	var a := await _course(0, 0, fast)
	var b := await _course(1, 1, fast)
	var c := await _course(2, 0, fast)
	_check(world.race_time_cs() == a + b + c, "Зачёт одного круга")
	world.new_game()
	var slow := await _course(1, -1, fast)
	_check(b < slow, "Разные скорости рукавов")
	trial.free()
	snd.stop_all()
	root.get_node("Audio").stop_all_sfx()
	for i in 16:
		OS.delay_msec(10)
		await process_frame
	snd.free()
	await process_frame
	print("Front race: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)
