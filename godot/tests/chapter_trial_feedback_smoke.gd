extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/chapter_trial_feedback_smoke.gd
## Isolate edge contacts that the successful routes intentionally avoid.
## Then play the whole deck by input and follow its transition in Chapter.
const Trial := preload("res://scripts/chapter/ChapterTrial.gd")
const TrialInput := preload("res://tests/chapter_trial_input.gd")
const Chapter := preload("res://scenes/Chapter.tscn")
const STEP := 1.0/30.0
var checks := 0
var failed := 0
var sounds: Array[String] = []
var trial: Trial


func _initialize() -> void:
	root.get_node("Progress").persistence_enabled = false
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func stage(id: String):
	if is_instance_valid(trial):
		trial.free()
	sounds.clear()
	trial = Trial.new()
	root.add_child(trial)
	trial.begin(id, {"tri":["С","С","Ф"], "done":["seal"],"amp":["Вставка Крона","","",""]})
	trial.field._audio = null
	trial.sound.connect(func(key): sounds.append(key))
	return trial.board


func _gates() -> void:
	var b = stage("siege")
	var wall: float = b.PASSAGES[0]
	for i in 12:
		trial.player.position = Vector2(wall if i%2 == 0 else wall-34, 194)
		b.step(0,STEP)
		check(trial.player.position.x == wall-34, "Recoil never moves the contact boundary")
	check(sounds.count("blocked")==1, "Holding against the shield does not rattle every frame")
	b.pry(trial.player.position)
	var gap: float = b._gap(0)
	b.step(1,STEP)
	check(b._gap(0)==gap and sounds.has("latch"), "Bolt holds the gap at the accepted height")
	b = stage("sluice")
	var p: Vector2 = b.GATES[0]
	trial.field.put(p-Vector2(72,0))
	trial.field.fire_volley()
	for i in 33:
		trial.field._process(STEP)
		b.step(i*STEP/GameplayMetronome.T,STEP)
	check(not b.released and b.index==0 and b.hits.is_empty(), "A single window cannot release the shutter")
	check(sounds.count("partial")==1, "One contact per front")
	trial.field.clear_waves()
	trial.field.put(p+Vector2(72,0))
	trial.field.fire_volley()
	for i in 60:
		trial.field._process(STEP)
		b.step(2 + i*STEP/GameplayMetronome.T,STEP)
		if b.released: break
	check(b.released and b.feedback.left(0)>0 and sounds.count("latch")==1, "Pair still engages the same receiver")
	b.fade_effects(.5)
	check(b.feedback.left(0)==0 and b.released, "The shutter stays open without an animation timer")


func _route() -> void:
	var b = stage("traces")
	b.reveal[1] = 8.0
	trial.player.position = b.RUINS[1]
	for i in 8:
		b.step(0,STEP)
	check(b.visited.is_empty() and sounds.count("blocked")==1, "Wrong carving refuses once without recording it")
	trial.player.position = b.RUINS[0]
	b.reveal[0] = 8.0
	b.step(0,STEP)
	check(b.index==1 and b.visited==[0], "Right carving remains marked")
	b = stage("race")
	b.index = 2
	trial.player.position = b.LAP[2]
	b.step(0,STEP)
	check(b.index==2 and b.feedback.left(&"vane")>0, "Closed vane resists")
	b.pry(trial.player.position)
	b.step(0,STEP)
	check(b.index==3 and b.feedback.left(2)>0 and sounds.count("receiver")==1, "Vane turns even when crossed immediately")
	b = stage("vault")
	var at := Vector2(452,430)
	trial.player.position = at
	b.step(0,STEP)
	check(trial.player.position==b.origin and b.flashes[0].p==at, "Failure stays visible at the missed footing")
	b.pry(b.LIFTS[0])
	check(b.index==1 and b.feedback.left(0)>0, "Rungs light on ascent")
	b = stage("sea")
	var column: float = b.channel[0]
	trial.player.position = Vector2(column+128, b.WATERLINE)
	b.step(b.FIRST,STEP)
	check(b.scrape_side==1 and b.misses==1 and trial.player.hit_points==20, "Reef hits the actual side")
	check(b.feedback.tint(&"player")==CombatTargetFeedback.tint(CombatTargetFeedback.HIT_DURATION,false,0), "Hull responds like a target")
	b.fade_effects(.4)
	check(b.feedback.tint(&"player")==Color.WHITE, "The damaged hull recovers its paint")
	b = stage("fight")
	b.pry(b.cover)
	check(b.locked_until>0 and sounds.has("latch"), "Shield can be locked")
	trial.player.position = b.cover - Vector2(80,0)
	b.step(b.next_attack-.7,STEP)
	b.step(b.next_attack,STEP)
	b.step(b.last_attack+.71,STEP)
	check(b.feedback.left(&"shield")>0 and trial.player.hit_points==30,"Shield absorbs the actual lunge")


func _targets() -> void:
	for id in ["varn","battle"]:
		var b = stage(id)
		if id=="battle": b.step(.6,STEP)
		var p: Vector2 = b.boss if id=="varn" else b.enemies[0].p
		trial.field.put(p - Vector2(67,0))
		trial.field.fire_volley()
		const FIRST := 0
		for i in 45:
			trial.field._process(STEP)
			b.step(.6 + i*STEP/GameplayMetronome.T, STEP)
			if b.feedback.left(FIRST) > 0: break
		check(b.feedback.left(FIRST)>0 and b.feedback.tint(FIRST).g<1, id + " responds to the actual emitted front")
		var hp: int = b.health if id=="varn" else b.enemies[0].hp
		check(hp == (71 if id=="varn" else 3), id + " receives exactly one point")
		b.fade_effects(.02)
		check(b.feedback.kick(FIRST).length()>0, id + " recoil is transient")


func _transition() -> void:
	var host = Chapter.instantiate()
	host.qa_room = "treasure"
	host.qa_interactive = true
	root.add_child(host)
	await process_frame
	host.model.s.cleared.erase("treasure")
	host.begin_trial()
	var current: Trial = host.trial
	var window := current._window
	var driver := TrialInput.Driver.new(current)
	check(await driver.play(), "Complete the deck with normal controls")
	driver.release()
	await process_frame
	check(host.trial == null and "treasure" in host.model.s.cleared, "Adventure resumes at victory")
	if is_instance_valid(window):
		check(window.get_parent()==host and window.get_global_rect()==Trial.AREA, "Final frame stays registered")
		check(window.mouse_filter==Control.MOUSE_FILTER_IGNORE and not window.board.can_process(), "No hidden simulation or input")
		await process_frame
		check(window.modulate.a<1 and window.modulate.a>0, "Figure fades")
		host.model.s.room = "zoom-03"
		host.show_room("",false)
		await process_frame
		await process_frame
		check(not is_instance_valid(window), "A new scene immediately loses the previous projection")
	else:
		check(false, "Final contact survives the trial node")
	# A retreat must never fade a stale overlay into the preceding scene.
	host.model.s.room = "treasure"
	host.show_room("",false)
	host.model.s.cleared.erase("treasure")
	host.begin_trial()
	var withdrawn: Trial = host.trial
	var abandoned := withdrawn._window
	var escape := TrialInput.Driver.new(withdrawn)
	escape.key(KEY_ESCAPE,true)
	await process_frame
	escape.release()
	await process_frame
	await process_frame
	var back := host.pages.find_child("TrialAction", true, false) as Button
	check(host.overlay=="menu" and is_instance_valid(back) and not withdrawn.can_process(), "Esc pauses before retreat")
	if is_instance_valid(back):
		escape.click(back.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
		for i in 4: await process_frame
	check(not is_instance_valid(abandoned) and not host.trial, "retreat leaves no trace")
	host.queue_free()
	await process_frame


func _run() -> void:
	_gates()
	_route()
	_targets()
	trial.free()
	await _transition()
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for i in 25:
		OS.delay_msec(10)
		await process_frame
	print("chapter_trial_feedback_smoke: %d checks, %d failures" % [checks, failed])
	quit(0 if failed==0 else 1)
