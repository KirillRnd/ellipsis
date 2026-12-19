extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/violet_bench_smoke.gd
## Постоянная часть верстака, жесты и состояния плиты. Волны приходят
## готовым сигналом от поля, как в сцене с обоими крупными планами.

const World := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Work := preload("res://scripts/chapter/r26/VioletBench.gd")
const Plate := preload("res://scripts/chapter/r26/VioletPlate.gd")
const Sound := preload("res://scripts/chapter/ChapterSound.gd")

class Worktop extends "res://scripts/chapter/ChapterCanvas.gd":
	var violet_bench := Work.new()
	var plate := Plate.new()

	func _process(delta: float) -> void:
		clock += delta

	func _draw() -> void:
		if base == null: return
		focus.begin_pass()
		draw_set_transform(-position)
		paint_plate(base)
		if rm.id=="z12": plate.draw(self)
		else: violet_bench.draw(self)


var world := World.new()
var snd := Sound.new()
var canvas := Worktop.new()
var pointer := Vector2.ZERO
var _paused_field := false
var checks := 0
var failures := 0


func _initialize() -> void:
	root.get_node("Progress").persistence_enabled = false
	_run.call_deferred()


func _run() -> void:
	root.add_child(snd)
	root.add_child(canvas)
	canvas.host = self
	canvas.add_child(canvas.focus)
	canvas.rect = Rect2(0,0,1280,720)
	canvas.size = Vector2(1280,720)
	if not world.load_data() or await _work() != true:
		_check(false,"прервано")
	snd.stop_all()
	root.get_node("Audio").stop_all_sfx()
	canvas.free()
	snd.free()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	print("violet_bench_smoke: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		printerr("FAIL %s: %s" % [world.screen,label])
		failures += 1
	return ok


func step(ref: String) -> bool:
	return world.has_fact("step:" + ref)


func sync() -> void:
	canvas.queue_redraw()


func tell(_message: String) -> void:
	pass


func complete(ref: String, _message: String) -> bool:
	sync()
	return _check(world.resolve(ref), ref)


func _walk(path: String) -> bool:
	for command in path.split(" ",false):
		var ok := world.go(command.substr(1)) if command.begins_with(">") else world.resolve(command)
		if not _check(ok, command):
			return false
	return true


func _open() -> void:
	canvas.rm = {"id":world.screen}
	canvas.base = Work.PAINT if world.screen == "z01" else Plate.DOOR
	canvas.plate.reset()
	canvas.violet_bench.reset()
	canvas.focus.reset()
	canvas.queue_redraw()
	await process_frame
	await process_frame


func _gesture(id: String, start: Vector2, dest := Vector2.ZERO) -> void:
	var work = canvas.plate if world.screen=="z12" else canvas.violet_bench
	var result: String = work.hit(canvas,start)
	if not _check(result == id, "%s — ожидалось %s, получено %s" % [start,id,result]):
		return
	pointer = start
	work.click(self,result)
	if world.screen=="z12":
		await process_frame
		await process_frame
		return
	if dest != Vector2.ZERO:
		work.drag(self,dest,false)
		await process_frame
	work.drag(self,dest if dest != Vector2.ZERO else start,true)
	await process_frame
	await process_frame


func _work() -> bool:
	if not _walk(">ferry S1.1/J1 S1.1/O1 S1.1/O2 S1.1/O3 >shore >vh >z01"):
		return false
	var work := canvas.violet_bench
	await _open()
	_check(work.hit(canvas,Work.WINDOW)=="o018.glass","стекло — часть стенда")
	_check(work.hit(canvas,Work.PIN)=="o018.pin","штырь — часть стенда")
	await _gesture("o015",Work.SCALE_MARK)
	_check(world.has_fact("item:Мерная полоска"),"взять до разговора")
	_check(work.hit(canvas,Work.START["o016.base"]) == "","Крон ещё не выложил детали")
	if not _walk(">vh S2.1/K1 S2.1/K3 >z01"):
		return false
	await _open()
	var left := Work.PLATE_POS[0]
	var right := Work.PLATE_POS[1]
	await _gesture("o016.base",Work.START["o016.base"],Work.CENTER)
	await _gesture("o016.left",Work.START["o016.left"],left)
	_check(not world.recall("o016").get("left",false),"выступ не совпал")
	await _gesture("o016.left",Work.START["o016.left"])
	await _gesture("o016.left",Work.START["o016.left"],left)
	_check(not step("P1/K1") and world.restore_state(world.save_state()),"сохранение с одним контактом")
	await _open()
	_check(work.hit(canvas,left) == "o018" and work.hit(canvas,Work.START["o016.left"]) == "","левый контакт остаётся в гнезде")
	await _gesture("o016.right",Work.START["o016.right"])
	await _gesture("o016.right",Work.START["o016.right"],right)
	_check(step("P1/K1"),"две пластины на местах")
	await _gesture("o017",Work.START.o017,Work.CENTER)
	_check(step("P1/K2"),"перемычка установлена")
	complete("P1/F1","")
	work.flash(self,"o018")
	_check(is_zero_approx(work._alignment(self)),"штырь внизу, риски врозь")
	await _gesture("o017",Work.CENTER + Vector2(Work.REST,0),Work.CENTER)
	_check(not step("P1/K3") and world.restore_state(world.save_state()),"неполная калибровка")
	await _open()
	_check(absf(world.recall("o017").x) < 2.0,"положение бегунка сохранено")
	await _gesture("o017",Work.CENTER,Work.CENTER + Vector2(Work.STOP,0))
	_check(step("P1/K3"),"риски совпали")
	_check(is_equal_approx(work._alignment(self),1.0),"штырь наверху, риски совпали")
	complete("P1/F2","")
	work.flash(self,"o018")
	await process_frame
	await process_frame
	canvas.clock += 1.3
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await _gesture("o019",Work.START["o016.base"])
	_check(world.has_fact("item:Ребро · полоса") and work.hit(canvas,Work.START["o016.base"]) == "","усилитель снят")
	if not _walk(">vh >z12"): return false
	await _open()
	for pose in [Vector3(1,0,0),Vector3(0,1,0),Vector3(.4,.1,.6),Vector3(0,0,1)]:
		var movement := canvas.plate._plate_motion(pose.x,pose.y,pose.z)
		var a: Vector2 = movement*Plate.SENSORS[0]
		var b: Vector2 = movement*Plate.SENSORS[1]
		_check(is_equal_approx(a.y,b.y) and is_zero_approx(movement.origin.x),"плита идёт по направляющим без перекоса")
		if pose.z==0.0: _check(movement.origin.y<0 and movement.origin.y>=-15,"при одном стекле видна только щель")
		_check(is_equal_approx(a.distance_to(b),Plate.SENSORS[0].distance_to(Plate.SENSORS[1])) and is_equal_approx(movement.determinant(),1.0),"плита сохраняет размеры")
	var count := world.journal_entries().size()
	await _gesture("o022",Plate.SENSORS[0])
	await _gesture("o023",Plate.SENSORS[1])
	canvas.plate.flash(self,"o022")
	complete("P2/F1","")
	await process_frame
	_check(world.journal_entries().size() == count and canvas.plate.hit(canvas,Plate.MIRROR_POS) == "",
			"при одном стекле нет награды и записи")
	if not _walk(">vh >port >song >z16 L2/K1 >song >z17 L2/S2 >song >d02/entry >vout >beacon 0.2/K1 >z18 0.2/K2 >beacon 0.2/B1 0.2/R1"):
		return false
	if not world.travel("vh") or not _walk(">z12"): return false
	await _open()
	canvas.plate.flash(self,"o022")
	canvas.plate.flash(self,"o023")
	complete("P2/K1","")
	await process_frame
	_check(world.restore_state(world.save_state()),"загрузка с открытой нишей")
	await _open()
	await _gesture("o024",Plate.MIRROR_POS)
	_check(world.has_fact("item:Ребро · отражение") and canvas.plate.hit(canvas,Plate.MIRROR_POS) == "",
			"вставка взята, плита открыта, ниша пуста")
	return true
