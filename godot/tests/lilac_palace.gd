extends "res://tests/lilac_journey.gd"

func heirs(route:String) -> void:
	if not continuous_profile: await launch("town",{"g":1,"s":2,"o":3}[route])
	await door("races")
	await capture("races-heir")
	await click(820,445,"o119")
	await speak()
	await door("town")
	await door("garden")
	await capture("garden-quiet")
	await click(172,378,"o131")
	await speak()
	if route=="g":
		await place(557,526)
		await place(317,414)
		await place(317,578)
		await shoot()
		if not check(h.world.has_fact("flag:fan") and not h.world.has_fact("result:L3"),"рано раскрытый хвост"): return
		await capture("garden-fan")
	await door("court")
	await capture("court-quiet")
	await door("z05")
	await capture("court-casket")
	await click(239,538,"o126")
	await speak()
	await back()
	await capture("court-children")
	await click(490,431,"o121")
	await speak()
	check(h.step("L3/K2"),"оба наследника отказываются и без запроса Орума")

func decide(route:String) -> void:
	if route=="o":
		await key(KEY_E)
		await click(1029,384,"o124")
		await wait(59)
		await capture("court-bier")
		await click(787,281,"o125.curtain")
		await wait(33)
		await click(918,366,"o125")
		await speak()
		await capture("court-audience")
		await door("garden")
	else:
		var before_seals: int = h.world.score("s")
		await door("z05")
		await click(102,513,"o127")
		await read_comment()
		if route=="s":
			await click(724,320,"o128")
			await speak()
			await capture("court-pieces")
			for i in [0,3,3,2,1,1]:
				await click(676+125*i,537,"o130."+str(i))
			await read_comment()
			check(h.step("L3/S2") and h.world.score("s")==before_seals+1 and not h.world.received("L3"),
					"решение с печатями учтено до возвращения на площадь")
			await capture("court-seals")
		await back()
		if route=="s":
			await door("z05")
			check(h.canvas.target_at(Vector2(756,529))!="impressions","оттиски не дублируются в ларце")
			await back()
			await door("town")
			if not check(not h.step("L3/18") and "Оттиск якоря" in h.model.s.bag and "Оттиск звезды" in h.model.s.bag,"площадь не принимает оттиски сама"): return
			await capture("court-two")
			await use_item("Оттиск якоря")
			await click(968,345,"o118.right")
			await read_comment()
			await door("garden")
			await door("town")
			if not check(not h.step("L3/18") and "Оттиск якоря" not in h.model.s.bag and "Оттиск звезды" in h.model.s.bag,"каждое окно получает свой оттиск один раз"): return
			await capture("court-one")
			await click(849,343,"o118")
			await speak()
			check(h.world.score("s")==before_seals+1,"раздать оттиски без второго очка")
			await capture("court-halls")
			await door("garden")
		else:
			await door("garden")
			await click(184,353,"o131")
			await speak("L3/G2")
			await wait(38)
			await speak()
			await capture("garden-reflected")
	if not check(h.world.has_fact("result:L3:"+route),"венчание "+route): return
	await click(165,364,"o131")
	await speak()
	check(h.world.received("L3"),"павлин на память")
	await click(170+80*h.world.PATHS.find(route),521,"o134."+route)
	await speak("garden/"+route)
	check(h.world.reward(3)==route,"фактура "+route)
	if continuous_profile: return
	if h.settings.set_ui_material("garden-"+route):
		await wait()
		await capture("garden-material-"+route)
		check(h.settings.set_ui_material("auto"),"восстановить по диску")
	else: check(false,"пятая фактура")

func fruit() -> void:
	if not continuous_profile: await launch("garden")
	await place(905,441)
	await place(1163,439)
	await shoot()
	if not check(h.step("P4/W1"),"сошлись ветви"): return
	await capture("garden-branches")
	await click(1030,299,"o135")
	await read_comment()
	await door("town")
	await door("garden")
	await place(1030,249)
	await place(1236,528)
	await place(1030,416)
	await shoot()
	if not check(h.step("P4/W3"),"одновременные попадания в обе груди"): return
	await capture("garden-fruit")
	await door("z21")
	await capture("garden-gift")
	await click(623,386,"o142")
	await back()
	await insert("Вставка из галереи",Vector2(392,443))
	check(h.step("P4/R1") and h.world.blueprint().edges.has("garden"),"доступна вставка с повтором")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for route in ["g","s","o","fruit"]:
		if route not in args and args.size()>int("--capture" in args): continue
		if route=="fruit": await fruit()
		else:
			await heirs(route)
			if not stopped: await decide(route)
		await reset_session()
	await finish()
