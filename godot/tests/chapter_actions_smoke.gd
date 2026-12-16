extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/chapter_actions_smoke.gd
const Chapter := preload("res://scenes/Chapter.tscn")
var host
var checks := 0
var failures := 0

func _initialize() -> void:
	root.get_node("Progress").persistence_enabled = false
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func room(id: String) -> void:
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
	host = Chapter.instantiate()
	host.qa_room = id
	host.qa_interactive = true
	root.add_child(host)
	await process_frame

func run() -> void:
	await room("zoom-01")
	var c = host.canvas
	var block: Dictionary = host.model._point("zoom-01.03")
	var start: Vector2 = c.marker(block)
	host.act("zoom-01.01","take")
	host.act("zoom-01.03","use","Шплинт из мягкой меди")
	check(not host.model.did("fixed") and c.refusals.has("zoom-01.03"),"closed saddle resists")
	host.place(Vector2(247,230))
	host.tool("fire")
	var in_motion := false
	for i in 45:
		await process_frame
		var point: Vector2 = c.marker(block)
		if c.slide > 0 and c.slide < 1:
			in_motion = true
			check(c.target_at(point+Vector2(50,0)) == block.id,"moving edge is live")
			check(c.target_at(point-Vector2(61,0)) != block.id,"no stale left edge")
	check(in_motion and c.marker(block).distance_to(start)>50, "actual signal moves the saddle")
	for i in 16:
		if not host.speech.visible: break
		host.speech.advance()
		await process_frame
	check(not host.speech.visible,"bench conversation closes")
	host.act(block.id,"use","Шплинт из мягкой меди")
	check(host.model.did("stand_pin") and host.model.did("fixed"),"fitted pin")
	host.model._give("Шкальная полоска")
	host.model.act("zoom-01.04","use","Шкальная полоска")
	check(host.model.did("rule_marked"),"graduated rule")
	var s: Dictionary = host.model.s.duplicate(true)
	host.model.restore(s)
	c.show_room(host.model.room())
	check(c.slide==1 and c.bench.pin_pos==1, "settled on return")
	await room("zoom-02")
	c = host.canvas
	var rider: Vector2 = c.bench.weight_center()
	host.act("zoom-02.01","take")
	host.act("zoom-02.03","use","Шкальная полоска")
	check(host.model.did("scale_zero") and not host.model.did("weigh"),"zero distinct from weighing")
	for i in 56:
		await process_frame
		check(c.target_at(c.bench.weight_center()) == "zoom-02.03","cursor follows rider")
	var moved: Vector2 = c.bench.weight_center()
	check(rider.distance_to(moved)>130, "large measurable travel")
	c.show_room(host.model.room())
	check(c.bench.weight_center().is_equal_approx(moved),"marker persists")
	await room("zoom-03")
	c = host.canvas
	var silver: Dictionary = host.model._point("zoom-03.01")
	var rest: Vector2 = c.marker(silver)
	host.act("zoom-03.04","pry")
	for i in 21: await process_frame
	check(c.marker(silver).y < rest.y - 33 and c.target_at(c.marker(silver)) == silver.id,"lift carries item and hit")
	host.act("zoom-03.05","pry")
	host.act("zoom-03.06","wave")
	check(host.model.did("shutter") and host.model.did("hold"),"slide and latch are separate")
	c.show_room(host.model.room())
	check(c.bench.gate_pos == 1 and c.bench.load_pos == 1,"settled gate")
	host.queue_free()
	var audio = root.get_node("Audio")
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for i in 30:
		OS.delay_msec(10)
		await process_frame
	print("chapter_actions_smoke: %s checks, %s failures" % [checks,failures])
	quit(1 if failures else 0)
