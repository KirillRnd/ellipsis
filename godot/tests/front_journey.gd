extends "res://tests/mill_journey.gd"
## Play from the walk with the two commanders, including real strokes.
const River := preload("res://scripts/chapter/r26/combat/RiverCourse.gd")
const Row := preload("res://tests/chapter_trial_input.gd").Driver

func to_the_stone() -> void:
	await capture("blue-road")
	await door("start")
	await wait(60)
	await capture("blue-start")
	await door("z29")
	await capture("blue-list")
	await click(308,417,"o191")
	await speak()
	if not check(h.step("0.4.4/I1"),"необязательная остановка"): return
	await back()
	await door("line")
	await capture("blue-stone")
	await door("z30")
	await capture("blue-wind")
	await click(1136,586,"o193")
	await speak()
	await capture("blue-hold")
	if not check(h.step("S1.3/P1") and h.world.map_destinations().is_empty(),"последний рубеж"): return
	await back()
	await capture("blue-prince")

func board() -> void:
	await door("start")
	await capture("blue-row")
	await click(996,551,"o276")
	await speak()
	check(h.step("S1.3/O1") and not h.world.has_fact("fight:o"),"ещё у берега")
	await door("line")
	if not check(not h.world.has_fact("fight:o"),"можно передумать"): return
	await door("start")
	await door("d08/A9")
	if not check(h.world.at_starting_jetty(),"сидим в лодке, решение открыто"): return
	await tap(h.settings._navigation_hud.menu_button.get_global_rect().get_center())
	var back_to_pier := h.pages.find_child("TrialAction",true,false) as Button
	if not check(back_to_pier!=null and back_to_pier.text=="Выйти на причал","до первого гребка"): return
	await tap(back_to_pier.get_global_rect().get_center())
	await wait(5)
	await speak()
	if not check(h.active_id=="start" and not h.world.has_fact("fight:o"),"лодка у причала"): return
	await door("d08/A9")

func race() -> void:
	for section in 3:
		if stopped or not check(h.world.screen=="d08/A%d"%(section+9) and (section==0 or h.world.has_fact("fight:o")),"гонка "+str(section)): return
		var field = h.trial
		var driver := Row.new(field)
		var time: int = h.world.race_time_cs()
		for i in 2000:
			if not is_instance_valid(field) or not field._active: break
			var b = field.board
			var d: float = River.abscissa(section,b.index,0)-field.player.position.x-float(b.sideways)*.129
			driver.key(KEY_A,d < -9)
			driver.key(KEY_D,d > 9)
			driver.key(KEY_W,true)
			if i==2 and not check(h.world.has_fact("fight:o") and field.menu_action().is_empty(),"первый гребок"): return
			if i==89: await capture("blue-course"+str(section))
			await process_frame
		driver.release()
		for tick in 65:
			if not is_instance_valid(field): break
			await process_frame
		print("Boat "+str(section)," ",time," → ",h.world.race_time_cs())
		if not check(h.world.race_time_cs()>time and not is_instance_valid(field),"пройти семь створов"): return
	await capture("blue-judge")
	await speak()
	if not check(h.model.has("Лента победителя") and h.world.has_fact("result:S1.3:o"),"честная лента"): return
	check(not h.canvas.exits.has("z29"),"финиш на другом берегу")
	await capture("blue-wounded")
	await click(730,336,"o283")
	await speak()
	await capture("blue-lights")
	if "revisit" in OS.get_cmdline_user_args():
		await click(730,336,"o283")
		if not check(h.speech.visible and h.speech._current.get("mark")=="oars/grip",
				"до требования Рыцаря Крон продолжает о весле"): return
		await speak()
		if not check(not h.step("S2.3/O2"),"Крон не запускает разговор Рыцаря"): return
	await click(1098,196,"o284")
	await speak()
	await capture("blue-turn")
	check(h.step("S2.3/O2"),"поперечина на воде")
	if "revisit" in OS.get_cmdline_user_args():
		await click(730,336,"o283")
		if not check(h.speech.visible and h.speech._current.get("mark")=="oars/stairs",
				"после требования Рыцаря Крон указывает на лестницу"): return
		await speak()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "orders" in args:
		await three("EWN")
		await door("road")
	elif "finish" in args:
		await launch("line",1,"after")
	else: await launch("road")
	if "finish" not in args: await to_the_stone()
	await board()
	if "short" not in args: await race()
	await finish()
