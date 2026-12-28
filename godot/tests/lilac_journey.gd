extends "res://tests/violet_journey.gd"
## Begin on a saved, lit signal. Every subsequent action uses the game UI.
const Checkpoint := preload("res://scripts/developer/VioletPresets.gd")

func launch(id: String, route:=1, mode:="entry") -> void:
	stopped = false
	var state := Checkpoint.snapshot(id,route,mode)
	if state.is_empty():
		push_error("Missing entry "+id)
		failures+=1
		stopped = true
		return
	Checkpoint.prepare(root.get_node("Progress"),state)
	change_scene_to_file(Checkpoint.SCENE)
	await scene_changed
	h = current_scene
	await wait(5)
	await speak()

func entrance() -> void:
	if not continuous_profile: await launch("beacon",1,"after")
	await door("z19")
	await click(458,504,"o094.1")
	await back()
	await door("camp")
	if h.step("P2/M1") and not h.step("P2/B1"):
		check(h.step("P2/X1"),"поход к шатру без напоминания о нише")
	await capture("camp-offer")
	await click(968,467,"telescope")
	if stopped: return
	var label: Label = h.aside._dialogue
	var box: Rect2 = h.aside._panel.get_global_rect()
	await wait(114)
	check(h.inspecting() and not h.aside.is_typing() and label.text.ends_with("полмили!"), "конец реплики у трубы")
	check(label.get_line_count() >= 2 and label.get_line_count() <= label.get_visible_line_count()
		and h.aside._panel.get_global_rect()==box, "все строки видимы без изменения рамки")
	await capture("camp-telescope")
	await read_comment()
	await door("d03/entry")
	check(not h.canvas.exits.has("d03/A1"),"не идти без письма")
	await door("camp")
	await click(810,574,"o096")
	check(h.world.has_fact("item:Письмо"),"поднять со стола")
	await door("beacon")
	check(not h.canvas.focus.hint_bounds.has("o084"),"Рахн уже под флагом")
	await door("camp")
	await key(KEY_J)
	await capture("camp-journal")
	await key(KEY_ESCAPE)

func through_fire() -> void:
	await door("d03/entry")
	await door("d03/A1")
	for i in range(1,4):
		if stopped or not check(h.active_id=="d03/A%d"%i and is_instance_valid(h.trial),"третье подземелье "+str(i)): return
		var field = h.trial
		var driver := Pilot.new(field)
		var path := [field.board.passage]
		if i==2: path.push_front(Vector2(340,358))
		if i==3: path.push_front(Vector2(938,400))
		for p in path:
			for tick in 240:
				if not is_instance_valid(field) or driver.won: break
				if field.player.position.distance_to(p)<14: break
				driver.move(p)
				await process_frame
				if tick==20: await capture("siege-%d"%i)
			driver.release()
		for tick in 60:
			if not is_instance_valid(field): break
			await process_frame
		if not check(not is_instance_valid(field),"пройти участок "+str(i)): return
	await wait(4)
	await capture("guards-ask")
	await speak()
	check(h.active_id=="gates" and h.world.has_fact("flag:field"),"за стеной")
	await door("z20")
	await click(330,120,"o103")
	await click(470,382,"o104")
	await back()

func field_visit() -> void:
	await entrance()
	await through_fire()
	await door("camp")
	await click(400,378,"o095")
	await speak("S1.2/O1")
	check(h.step("S1.2/O1") and not h.world.has_fact("item:Письмо"),"вернуть после дозора")
	await capture("prince-under-flag")
	await click(826,372,"rider")
	await speak()
	check(h.step("S1.2/O2"),"посмотреть, как он едет")

func parade() -> void:
	await click(885,365,"o099")
	await speak("S1.2/G1")
	check(h.step("S1.2/G1"),"свиту пропустят")
	await door("camp")
	await click(405,353,"o095")
	await speak("silk/invite")
	check(h.world.has_fact("flag:invited") and not h.step("S1.2/G2"),"можно ещё передумать")
	await door("gates")
	await use_item("Письмо")
	await click(884,412,"o099")
	await speak()
	check(h.step("S1.2/G2") and not h.world.has_fact("item:Письмо"),"передать письмо церемониймейстеру")
	await door("parade")
	await inspect_passage("town",Vector2(1080,470))
	await capture("procession-before")
	await click(260,185,"o105")
	await click(587,224,"o105.right")
	check(h.step("S1.2/G3"),"вывесить оба герба")
	await place(450,348)
	await place(956,463)
	await place(470,528)
	await shoot(126)
	check(h.step("S1.2/14"),"поклон трёх птиц за один залп")
	check(h.canvas.target_at(Vector2(1080,470))=="town" and h.canvas.observations.is_empty(),"осмотр арки сменился проходом")
	await capture("procession-after")

func inspect_passage(to:String, at:Vector2) -> void:
	if stopped: return
	await read_comment()
	var before: Dictionary = h.world.save_state()
	var point := "look/"+to
	check(not h.canvas.exits.has(to) and h.canvas.target_at(at)==point,"осмотр до перехода "+to)
	if stopped: return
	var motion := InputEventMouseMotion.new()
	motion.position = h.art_space.to_global(at)
	motion.global_position = motion.position
	root.push_input(motion,true)
	await wait(9)
	var cursor: PhaseCursor = h.adventure.field_cursor()
	check(cursor._opened and not cursor._needle.visible,"курсор осмотра "+to)
	await click(at.x,at.y,point)
	await key(KEY_ENTER)
	check(h.inspecting() and not h.aside.is_typing() and h.note!="","первый щелчок раскрывает реплику "+to)
	check(h.world.save_state()==before,"осмотр не меняет мир "+to)
	await capture("look-"+h.active_id)
	await read_comment()

func bridge() -> void:
	await door("market")
	check(not h.canvas.exits.has("z04"),"ворот за тканью")
	check(h.canvas.target_at(Vector2(640,431))=="lower_street","до открытия под мостом")
	await capture("market-before")
	await click(232,380,"o109")
	await wait(25)
	await door("z04")
	await capture("drum-before")
	await drag(Vector2(935,405),Vector2(1072,434))
	check(h.step("S1.2/K04"),"петля на скобе")
	await wait(23)
	await click(797,292,"o112")
	await click(339,442,"o113")
	await wait(25)
	await capture("drum-aligned")
	await click(486,515,"o113.hole")
	check(h.step("S1.2/S2"),"застопорить барабан")
	await capture("drum-complete")
	await back()
	await click(83,309,"o110")
	check(h.world.has_fact("flag:span_down") and not h.world.has_fact("result:S1.2"),"пролёт опущен, решение ещё не принято")
	await wait(52)
	await capture("span-down")
	await door("gates")
	await click(380,403,"o098")
	await speak("S1.2/S4")
	check(h.step("S1.2/S4") and not h.world.has_fact("item:Письмо"),"доставить письмо дозору")
	await door("market")
	check(h.step("S1.2/15"),"войско над рынком")
	await capture("market-after")

func reset_session() -> void:
	unload_current_scene()
	h = null
	await process_frame

func _run() -> void:
	for route in ["o","g","s"]:
		var args := OS.get_cmdline_user_args()
		if args.has("g") or args.has("o") or args.has("s"):
			if route not in args: continue
		if route=="o": await field_visit()
		else:
			await launch("gates")
			if route=="g": await parade()
			else: await bridge()
		if stopped: break
		await door("town")
		await capture("town-"+route)
		check(h.step("S1.2/P3") and h.world.has_fact("result:S1.2:"+route), "другая сторона города "+route)
		await door("iout")
		await click(241,329,"o143")
		await speak()
		check(h.step("S1.2/P5") and not h.step("L3/P1"),"корабль не зависит от наследников")
		await door("town")
		await click(457,365,"o114")
		await speak()
		check(h.step("L3/P1"),"Орум просит о помощи")
		await reset_session()
	await finish()

func finish() -> void:
	if is_instance_valid(current_scene): unload_current_scene()
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	print("Journey: %d screens, %d checks, %d lines, %d failures" % [visited.size(),checks,dialog_lines,failures])
	quit(1 if failures>0 else 0)
