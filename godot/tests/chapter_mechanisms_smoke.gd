extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/chapter_mechanisms_smoke.gd
const CHAPTER := preload("res://scenes/Chapter.tscn")
const Mechanics := preload("res://scripts/chapter/ChapterMechanisms.gd")
var host
var state
var rig: Mechanics
var checks := 0
var failures := 0
var frames := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _on_draw() -> void:
	frames += 1


func _room(id: String) -> void:
	state.s.room = id
	host.show_room("",false)
	await process_frame
	await process_frame
	_check(host.active_id == id, id + " entered")
	_check(rig._events.is_empty() and rig._motion.is_empty(), id + " no stale motion")


func _act(id: String, verb: String, item := "", flag := "", blocked := false) -> void:
	if not item.is_empty(): state._give(item)
	var before: Array = state.s.done.duplicate()
	state.act(id,verb,item)
	if blocked:
		_check(not state.error.is_empty(),id + " blocked")
		_check(before == state.s.done,id + " unchanged on refusal")
		return
	_check(state.error.is_empty(),id + " " + verb + " " + state.error)
	rig.react(id,verb,item)
	if verb in ["again","look"]: return
	_check(id in rig._events,id + " local motion")
	if not flag.is_empty():
		_check(state.did(flag), id + " " + flag)
		_check(rig._travel(flag) == 0.0,flag + " starts at rest")
	var start := frames
	var travel := 0.0
	for delta in [.13,.12,.17,.23,.27,.54]:
		rig.tick(delta)
		host.canvas.queue_redraw()
		await process_frame
		if not flag.is_empty():
			var next := rig._travel(flag)
			_check(next >= travel and next <= 1,flag + " forward motion")
			travel = next
	_check(frames > start, id + " actual canvas drew")
	_check(not rig.tick(.01),id + " stops refreshing after settling")
	if not flag.is_empty():
		_check(travel == 1,flag + " reached rest")
		var snapshot: Dictionary = state.s.duplicate(true)
		state.restore(snapshot)
		rig.reset()
		_check(rig._travel(flag) == 1 and not rig.tick(.1),flag + " resumed without replay")


func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	host = CHAPTER.instantiate()
	host.qa_room = "gates"
	host.qa_interactive = true
	root.add_child(host)
	await process_frame
	state = host.model
	rig = host.canvas.mechanisms
	host.canvas.draw.connect(_on_draw)
	state._give(state.BLUE_ONE)
	await _room("gates")
	await _act("gates.03","pair","","watch_fire")
	await _act("gates.06","pry","","tray_out")
	await _act("gates.06","use",state.LETTER,"tray")
	await _room("camp")
	await _room("town")
	await _act("town.01","do")
	_check(not state.did("latch"),"pulling a closed latch does not unlock it")
	await _act("town.01","pry","","latch")
	await _act("town.05","pair","","",true)
	await _act("town.02","pair")
	_check(state.did("cascade"),"live volley upper receiver")
	await _act("town.05","pair","","cascade_complete")
	_check(not state.did("cascade"),"cascade spent")
	await _act("town.06","use",state.ORDER,"postern")
	await _room("zoom-04")
	await _act("zoom-04.04","pry","","",true)
	await _act("zoom-04.03","do")
	_check(not state.did("drum"),"slack returns after trying the wheel")
	await _act("zoom-04.03","pry","","drum")
	_check(not state.did("drum_pin"),"prying does not conjure a pin")
	await _act("zoom-04.03","use","Железный палец","drum_pin")
	await _act("zoom-04.04","use","Петля от щита","bridge")
	_check(state.did("bridge_loop"),"actual hinge attached")
	await _act("zoom-04.05","wave")
	await _room("zoom-05")
	await _act("zoom-05.03","use","Дело")
	await _act("zoom-05.03","use","Печать","proof_stamp")
	await _room("zoom-06")
	await _act("zoom-06.04","wave","","",true)
	await _act("zoom-06.04","use","Латунный язычок","tongue")
	await _act("zoom-06.04","wave","","calibrated")
	await _act("zoom-06.05","use","Зубчатый сектор","straight")
	await _room("zoom-07")
	await _act("zoom-07.03","use","Пучок льна","gland_packing")
	_check(not state.has("Пучок льна") and not state.did("gland_sector"),"packed shaft without the gear")
	await _act("zoom-07.03","use","Зубчатый сектор","gland_sector")
	await _room("district")
	await _act("district.01","wave","","meter")
	await _room("river")
	await _act("river.06","use","Латунный язычок","gauge")
	await _act("river.06","use","Свинцовая пломба")
	for outcome in ["24","25","26"]:
		state.s.results.river = outcome
		await _room("district")
		await _act("district.04","use","Обломок синей шкалы")
	await _room("zoom-08")
	await _act("zoom-08.04","use","Восковая лепёшка","",true)
	await _act("zoom-08.04","do","","zoom-08.04")
	await _act("zoom-08.04","use","Восковая лепёшка","wax")
	await _act("zoom-08.05","pry","","cleared_groove")
	await _room("zoom-09")
	await _act("zoom-09.01","use","Мерка","arch")
	await _act("zoom-09.04","use","Деревянная пята","heel_sample")
	await _act("zoom-09.04","use","Короткая цепочка","hanging_chain")
	await _act("zoom-09.04","use","Отвес без шнура","plumb")
	await _act("zoom-09.05","use","Каменный клин","wedge")
	await _room("zoom-10")
	await _act("zoom-10.05","use","Треснувший отражатель","",true)
	await _act("zoom-10.03","pry","","panel")
	await _act("zoom-10.04","wave","","light")
	await _act("zoom-10.05","use","Треснувший отражатель","mirror")
	state.s.cleared.append("varn")
	await _room("zoom-10")
	await _room("bank")
	_check(rig._size == Vector2.ZERO,"no detail overlay on another plate")
	host.queue_free()
	await process_frame
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for n in 30:
		OS.delay_msec(10)
		await process_frame
	print("chapter_mechanisms_smoke: %d checks, %d draws, %d failures" % [checks,frames,failures])
	quit(1 if failures else 0)
