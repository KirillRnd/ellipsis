extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/violet_ledger_smoke.gd
## Проверяем именно точки обеих страниц, смену печати и незавершённые
## состояния. Подводим главу к книгам через доступные переходы r26.

const Ledger := preload("res://scripts/chapter/r26/VioletLedger.gd")
const Scales := preload("res://scripts/chapter/r26/VioletScales.gd")
const Story := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Focus := preload("res://scripts/chapter/ChapterFocus.gd")
const Sound := preload("res://scripts/chapter/ChapterSound.gd")
const Surface := preload("res://scripts/ui/HudSurface.gd")

class Page extends Control:
	var ledger := Ledger.new()
	var scales := Scales.new()
	var world := Story.new()
	var snd := Sound.new()
	var focus := Focus.new()
	var base: Texture2D = preload("res://assets/chapter/r26/ledger.png")
	var host: Page
	var canvas: Page
	var pointer := Vector2.ZERO
	var rm := {}
	var look_at := ""
	var contact := ""
	var note := ""
	var hint := false
	var _paused_field := false

	func _ready() -> void:
		host = self
		canvas = self
		size = Vector2(1280,720)
		add_child(focus)
		add_child(snd)

	func step(ref: String) -> bool:
		return world.has_fact("step:" + ref)

	func complete(ref: String, message: String, bypass := false) -> bool:
		var ok := world.resolve(ref, bypass)
		tell(message)
		sync()
		return ok

	func tell(value: String) -> void:
		note = value

	func sync() -> void:
		queue_redraw()

	func _draw() -> void:
		if world.screen not in ["z13", "z14", "z02", "z15"]: return
		rm.id = world.screen
		focus.begin_pass()
		draw_set_transform(-position)
		if rm.id != "z02": draw_texture_rect(base, Rect2(0,0,1280,720), false)
		if rm.id in ["z02","z15"]: scales.draw(self)
		else: ledger.draw(self)


var page := Page.new()
var checks := 0
var failures := 0


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress: progress.persistence_enabled = false
	call_deferred("_run")


func _run() -> void:
	var surface := Surface.new()
	surface.size = Vector2(1280,720)
	surface.window = SceneUiContract.STAGE_RECT
	root.add_child(surface)
	var holder := Node2D.new()
	root.add_child(holder)
	holder.transform = SceneUiContract.fit_art(Rect2(0,0,1280,720), SceneUiContract.STAGE_RECT)
	holder.add_child(page)
	if not page.world.load_data() or not await _test() or not await _test_balance():
		_check(false, "прервано")
	page.snd.stop_all()
	holder.free()
	surface.free()
	for i in 35:
		OS.delay_msec(10)
		await process_frame
	print("violet_ledger_smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [%s] %s" % [page.world.screen, label])
	return ok


func _walk(path: String) -> bool:
	for cmd in path.split(" ", false):
		var ok := false
		if cmd == "!": ok = page.world.win_arena()
		elif cmd.begins_with("+"): ok = page.world.mark(cmd.substr(1))
		elif cmd.begins_with(">"): ok = page.world.go(cmd.substr(1))
		else: ok = page.world.resolve(cmd)
		if not _check(ok, cmd): return false
	page.rm.id = page.world.screen
	page.scales.reset()
	var frame := Rect2(0,0,1280,720)
	if page.rm.id == "z02":
		frame = Rect2(-83.33,36,1274.66,717)
		page.base = preload("res://chapter/art/zoom-02.png")
	elif page.rm.id == "z15":
		page.base = Scales.SILK
	page.get_parent().transform = SceneUiContract.fit_art(frame, SceneUiContract.STAGE_RECT)
	page.position = frame.position
	page.sync()
	return true


func _press(x: int, y: int, id: String) -> void:
	var p := Vector2(x, y)
	var target := page.ledger.hit(page, p)
	if _check(target == id, "в точке %s ожидается %s, обнаружено %s" % [p, id, target]) and not target.is_empty():
		page.ledger.click(page, target)
		page.look_at = target


func _capture(label: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	page.sync()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var file := "res://../build/speech-ledger-" + label + ".jpg"
	_check(image.save_jpg(ProjectSettings.globalize_path(file), .8) == OK, "снимок " + label)


func _test() -> bool:
	if not _walk(">ferry S1.1/J1 S1.1/G1 >shore >vh >port >lev L1/P1 >stores >z13"): return false
	await _capture("manifest")
	_press(713, 334, "o042.18")
	_check(not page.world.recall("o042").has("rows"), "сначала бирка")
	_press(484, 259, "o041")
	_press(715, 401, "o042.19")
	_check(not page.world.recall("o042").has("rows"), "первая запись соответствует бирке")
	_press(713, 334, "o042.18")
	_press(715, 209, "o042.16")
	_check(page.world.recall("o042").rows == ["18"], "другой трюм")
	_press(715, 401, "o042.19")
	await _capture("tag")
	_check(page.world.restore_state(page.world.save_state()), "восстановить пометки")
	_press(708, 266, "o042.17")
	_press(721, 465, "o042.20")
	_check(page.step("L1/K11"), "сопоставлены четыре партии")
	if not _walk(">stores >lev L1/P6 >stores >breakwater L1/P7 >stores >lev >z14"): return false
	await _capture("book")
	_press(1207, 209, "o046.boat")
	_press(466, 203, "o046.17")
	_press(459, 265, "o046.18")
	_press(459, 395, "o046.20")
	_press(1232, 343, "o046.shell")
	_press(462, 332, "o046.19")
	_press(761, 220, "")
	_check(page.world.restore_state(page.world.save_state()), "остались три верные и одна неверная печать")
	_press(462, 203, "o046.17")
	await _capture("sums")
	_press(701, 220, "o046.shell.50")
	_press(956, 341, "o046.boat.120")
	_check(not page.step("L1/P8"), "неверно разделено")
	_press(761, 220, "o046.shell.80")
	_check(page.step("L1/P8") and not page.step("L1/P9"), "обе доли, ещё нет расписки")
	await _capture("owner")
	_press(790, 528, "o047")
	_check(page.world.restore_state(page.world.save_state()), "подпись сохраняется")
	await _capture("bill")
	_press(983, 557, "o048")
	_check(page.step("L1/P9") and page.world.has_fact("item:Расписка"), "расписка оказалась в сумке")
	_press(983, 557, "")
	return _check(not page.world.has_fact("result:L1"), "покупка ещё не совершена")


func _use(point: Vector2, id: String, item := "", release := Vector2.ZERO) -> void:
	var found := page.scales.hit(page, point)
	if not _check(found == id, "в точке %s ожидается %s, обнаружено %s" % [point,id,found]): return
	page.pointer = point
	var mode := "pry" if item == "Ковырялка" else ("use" if item != "" else "")
	if mode=="use": page.scales.use_item(page, found, item)
	else: page.scales.click(page, found, mode)
	if release != Vector2.ZERO:
		page.scales.drag(page, point.lerp(release,.5), false)
		page.scales.drag(page, release, true)
	page.look_at = ""


func _test_balance() -> bool:
	var level := {"unloaded":true, Scales.SLIDER:Scales.HOME}
	for state in [{}, level, {"weight":true,"unloaded":true, Scales.SLIDER:Scales.HOME}]:
		var left := page.scales._hanger(state,true)
		var right := page.scales._hanger(state,false)
		_check(is_equal_approx(left.distance_to(Scales.AXIS),right.distance_to(Scales.AXIS)), "равные плечи")
		_check(is_equal_approx(left.x,page.scales._plate(state,true).x) and
			is_equal_approx(right.x,page.scales._plate(state,false).x), "подвесы отвесны")
	_check(is_equal_approx(page.scales._plate(level,true).y,page.scales._plate(level,false).y),"чаши на нуле")
	page.world.new_game()
	if not _walk(">ferry S1.1/J1 S1.1/G1 >shore >vh >z01 pickup/o015 >vh >port >stores >d01/entry >d01/A1 ! >d01/A2 ! >d01/A3 ! >d01/hold"): return false
	if not _walk("+mark:boat +mark:old2 +mark:old1 +mark:shell >z03 L1/K03 >d01/hold >stores L1/P10 >z02"): return false
	await _capture("balance")
	_use(Vector2(983,562),"o049")
	_use(Vector2(917,179),"o049.slider","",Vector2(718,142))
	_use(Vector2(810,228),"o050","Мерная полоска")
	_use(Vector2(113,489),"o051","Гирька Ладьи")
	_use(Vector2(708,133),"o049.slider","",Vector2(813,141))
	_check(not page.step("L1/K02"),"шкала с неверным нулём")
	_use(Vector2(113,489),"o051")
	_use(Vector2(817,149),"o049.slider","",Vector2(712,142))
	_use(Vector2(810,228),"o050.rule","",Vector2(723,229))
	_use(Vector2(113,489),"o051","Гирька Ладьи")
	_use(Vector2(708,133),"o049.slider","",Vector2(813,141))
	_check(page.step("L1/K02"),"одна мера на одно деление")
	await _capture("weight")
	if not _walk(">stores >z15"): return false
	var save := page.world.save_state()
	_use(Vector2(840,458),"o054","",Vector2(1160,407))
	_use(Vector2(150,224),"o054.water")
	_use(Vector2(240,492),"o054.ends")
	await _capture("thread")
	_use(Vector2(1135,406),"o053.bad")
	_check(not page.step("L1/P11"),"бледная кромка")
	_use(Vector2(625,368),"o053.good")
	_check(page.step("L1/P11") and not page.world.has_fact("bypass:L1/P11"),"отобран пурпур")
	_check(page.world.restore_state(save),"до выбора тюка")
	_use(Vector2(1000,530),"o055","Ковырялка")
	_check(page.world.has_fact("bypass:L1/P11"),"разорвана обвязка")
	await _capture("pry")
	if not _walk(">stores >z02"): return false
	_use(Vector2(800,626),"o052")
	_check(not page.step("L1/08"),"пока не снята гирька, расчёта нет")
	_use(Vector2(113,489),"o051")
	_use(Vector2(800,626),"o052")
	return _check(page.world.has_fact("result:L1:s"), "обмен состоялся")
