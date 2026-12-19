extends SceneTree
## tools/godot.cmd --headless --path godot --fixed-fps 30 --script res://tests/violet_sight_smoke.gd
## Обе точки наблюдения, ввод и автоматический итог на самой сцене Фиолетового.

const Presets := preload("res://scripts/developer/VioletPresets.gd")
const DECK := Vector2(787,499)
const BOAT := Vector2(1080,536)
const LINE := Vector2(640,326)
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


func _frames(n:=3) -> void:
	for i in n: await process_frame


func _key(k: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.pressed = down
		e.keycode = k
		e.physical_keycode = k
		root.push_input(e,true)
	await _frames()


func _mouse(p: Vector2, dest := Vector2.ZERO) -> void:
	var start: Vector2 = current_scene.art_space.to_global(p)
	var end: Vector2 = current_scene.art_space.to_global(dest) if dest != Vector2.ZERO else start
	for down in [true,false]:
		var button := InputEventMouseButton.new()
		button.position = start if down else end
		button.global_position = button.position
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = down
		root.push_input(button,true)
		if down and end != start:
			var move := InputEventMouseMotion.new()
			move.position = end
			move.global_position = end
			move.relative = end - start
			move.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(move,true)
			await _frames()
	await _frames()


func _passage() -> bool:
	var play := current_scene
	_check(play.view.target_at(Vector2(577,481))=="o076","можно взяться за дальнюю зарубку")
	await _mouse(Vector2(577,481),Vector2(657,481))
	_check(not play.step("L2/K1"),"неполное перемещение не открывает створ")
	await _key(KEY_ESCAPE)
	if not _check(play.active_id == "song","вернуться на причал"): return false
	await _mouse(BOAT)
	if not _check(play.active_id == "z17","перейти с пристани в лодку"): return false
	await _wait_for_line(play)
	await _mouse(LINE)
	_check(not play.step("L2/S2"),"без зарубок ориентиры ещё неизвестны")
	await _key(KEY_ESCAPE)
	await _mouse(DECK)
	if not _check(play.active_id == "z16","перейти к настилу"): return false
	_check(play.view.target_at(Vector2(522,590)) == "o076","запомнить положение зарубки")
	await _mouse(Vector2(522,590),Vector2(640,590))
	_check(play.step("L2/K1"),"совместить обе зарубки")
	await _key(KEY_ESCAPE)
	await _mouse(BOAT)
	if not _check(play.active_id == "z17","второй выход на воду"): return false
	_check(play.view.target_at(Vector2(640,589))=="o077","зарубка на борту доступна для указания")
	await _mouse(Vector2(640,589))
	_check(not play.step("L2/S2"),"два разных огня, повернуть рано")
	await _wait_for_line(play)
	_check(play.view.target_at(LINE) == "o077","огни одновременно в створе")
	await _mouse(LINE)
	if not _check(play.step("L2/S2"),"повернуть в момент совмещения"): return false
	for i in 12:
		if not play.speech.visible: break
		await _key(KEY_ENTER)
	await _key(KEY_ESCAPE)
	_check(play.active_id == "song" and play.world.has_fact("result:L2:s"),"серый итог на пристани")
	_check(not play.view.exits.has("z16") and not play.view.exits.has("z17"),"готовый створ не требуется ловить снова")
	return true


func _wait_for_line(play) -> void:
	for i in 360:
		if play.view.clock >= 1.98: break
		await process_frame


func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	Presets.prepare(progress, Presets.snapshot("z16"))
	if not _check(change_scene_to_file(Presets.SCENE) == OK,"сцена Фиолетового"):
		quit(1)
		return
	await scene_changed
	await _frames()
	if await _passage() != true: _check(false,"проверка прервана")
	unload_current_scene()
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	for i in 14:
		OS.delay_msec(10)
		await process_frame
	print("violet_sight_smoke: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
