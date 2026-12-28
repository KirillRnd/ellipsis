extends "res://tests/cathedral_journey.gd"

func walk_to(driver:Pilot,p:Vector2) -> void:
	for i in 245:
		if driver.won or not is_instance_valid(driver.trial) or driver.trial.player.position.distance_to(p)<14: break
		driver.move(p)
		await process_frame
	driver.release()
	await process_frame

func next_board(driver:Pilot) -> void:
	if not driver.won and is_instance_valid(driver.trial): await walk_to(driver,driver.trial.board.passage)
	for i in 54:
		if not is_instance_valid(driver.trial): break
		await process_frame
	if not check(driver.won and not is_instance_valid(driver.trial),"выход с поля"): return
	await speak()

func passage(n:int) -> void:
	if stopped or not check(h.active_id=="d04/A"+str(n) and is_instance_valid(h.trial),"камера "+str(n)): return
	var driver:=Pilot.new(h.trial)
	var b=h.trial.board
	await capture("mill-a"+str(n))
	if not b.opened:
		for post in b.posts:
			if post.locked or post.hp<=0: continue
			for shift in [Vector2(-106,0),Vector2(-60,0),Vector2(-70,50)]:
				driver.click(post.p+shift,MOUSE_BUTTON_RIGHT)
				await process_frame
				driver.mouse(Vector2(575,369),MOUSE_BUTTON_LEFT,true)
				await wait(18)
			for tick in 240:
				if post.hp<=0 or not driver.trial._active: break
				await process_frame
			driver.release()
			await process_frame
		if not check(b.opened,"заслонка "+str(n)): return
	if n==5: await walk_to(driver,Vector2(704,372))
	if n==6: await walk_to(driver,Vector2(767,416))
	await next_board(driver)

func dredge(wet:bool) -> void:
	if stopped or not check(h.active_id=="d04/B8" and is_instance_valid(h.trial),"землечерпалка"): return
	var fight = h.trial
	var driver := Pilot.new(fight)
	if not check(fight.board.barge==wet,"уровень воды у машины"): return
	for p in [Vector2(519,337),Vector2(704,347),Vector2(585,403)]:
		driver.click(p,MOUSE_BUTTON_RIGHT)
		await wait(19)
	driver.mouse(Vector2(650,337),MOUSE_BUTTON_LEFT,true)
	await capture("mill-barge" if wet else "mill-ground")
	for i in 1350:
		if not is_instance_valid(fight) or not fight._active: break
		if fight.board.bucket.distance_to(fight.player.position)<112:
			driver.move(Vector2(304,425 if fight.board.bucket.y<366 else 296))
		await process_frame
	driver.release()
	if not check(driver.won,"остановить ковш"): return
	await next_board(driver)

func below() -> void:
	await door("d04/A6")
	await passage(6)
	await capture("mill-wall")
	await click(371,303,"o214")
	await speak()
	await door("d04/A7")
	await passage(7)
	await dredge(false)
	await capture("mill-plate")
	await click(436,469,"o215")
	await speak()
	check(h.step("L4/S2") and not h.step("L4/S3"),"до стопора")

func stop_machine() -> void:
	await key(KEY_E)
	await click(612,622,"o216")
	await read_comment()
	await capture("mill-down")
	await door("river")
	await capture("mill-stone")
	check(h.world.has_fact("result:L4:s"),"набережная")

func barge() -> void:
	await door("red")
	await capture("mill-camp")
	await click(933,319,"o209")
	await speak()
	await door("z33")
	await click(316,183,"o210")
	await read_comment()
	await click(518,471,"o211")
	await drag(Vector2(571,179),Vector2(439,465))
	await read_comment()
	await back()
	await door("d04/barge")
	await capture("mill-lake")
	check(h.world.has_fact("flag:water"),"вода над площадью")
	if h.world.cleared("d04/B8"): await door("d04/machine")
	else:
		await door("d04/B8")
		await dredge(true)
	await capture("mill-machine")
	if not check(not h.step("pickup/o217"),"маяк не поднимается сам"): return
	await click(249,441,"o217")
	await read_comment()
	await capture("mill-bow")
	check(h.model.has("Синий маяк"),"маяк на руках")

func gardens() -> void:
	await door("d04/mill")
	await capture("mill-empty")
	await use_item("Синий маяк")
	await click(642,557,"o219")
	if not check(not h.model.has("Синий маяк") and not h.step("L4/G4"),"установлен и не продублирован"): return
	await place(803,438)
	await place(560,311)
	await place(566,541)
	await shoot(65)
	if not check(not h.step("L4/G4") and h.view.mill.lit>=0,"свет обрывается у завала"): return
	await capture("mill-rubble")
	await door("d04/machine")
	await door("d04/mill")
	if not check(not h.model.has("Синий маяк") and h.world.recall("o219").has("heading"),"к стеклу можно вернуться"): return
	await click(997,327,"gardens")
	await wait(15)
	await shoot(65)
	await capture("mill-gardens")
	if not check(h.step("L4/G4") and not h.step("L4/G5"),"горят огни, двигатель стоит"): return
	await door("d04/machine")
	await click(1086,513,"o220")
	await read_comment()
	await capture("mill-running")
	await door("river")
	await capture("mill-new")
	check(h.world.has_fact("result:L4:g"),"каналы")
	await door("d04/entry")
	await door("d04/deck")
	await capture("mill-lookup")
	await door("red")
	await capture("mill-after")

func reach_boat() -> void:
	if not continuous_profile: await launch("district")
	await door("z31")
	await capture("mill-blind")
	await place(745,437)
	await place(318,594)
	await place(835,513)
	await shoot()
	if not check(h.world.recall("o159").has("open"),"водомер за щитком"): return
	await capture("mill-level")
	await back()
	await door("river")
	await capture("mill-dry")
	await click(241,342,"o195")
	await speak()
	if not check(h.step("L4/P1"),"уговор у мельницы"): return
	await door("d04/entry")
	await capture("mill-entry")
	await click(554,246,"o296")
	await speak()
	await door("river")
	await door("z32")
	await capture("mill-boat")
	await click(183,459,"o203")
	await read_comment()
	await drag(Vector2(868,320),Vector2(605,165))
	if not check(h.world.recall("o204").has("over"),"через блок"): return
	await capture("mill-thread")
	await back()
	await door("z32")
	await drag(Vector2(531,473),Vector2(230,216))
	await read_comment()
	await capture("mill-tied")
	if not check(h.step("L4/O3") and not h.world.has_fact("result:L4"),"до гака нет решения"): return

func high_water() -> void:
	await click(1191,439,"o205")
	await wait(6)
	await capture("mill-drop")
	await wait(64)
	await speak()
	if not check(h.active_id=="river" and h.world.has_fact("result:L4:o"),"снова у верхней двери"): return
	await capture("mill-flood")
	await door("z32")
	await capture("mill-launch")
	await back()
	await door("district")
	await door("z31")
	await capture("mill-rise")
	await back()
	await door("river")
	await click(209,170,"o195")
	await speak()
	check(h.world.received("L4"),"стекло с мельницы пришлось забрать у хозяина")
	await door("d04/entry")
	await capture("mill-exit-water")
	check(not h.canvas.exits.has("d04/A1"),"нет прежнего входа")
	await door("river")

func seal(pried:bool) -> void:
	await launch("river")
	if not pried:
		await click(167,407,"o198")
		await read_comment()
	await door("d04/entry")
	await door("z07")
	await capture("mill-leak")
	if pried:
		await key(KEY_E)
		await click(470,230,"o201")
	else:
		await click(699,316,"o200")
		await capture("mill-collar")
		await use_item("Лён")
		await click(699,316,"o200")
	await read_comment()
	await capture("mill-hit" if pried else "mill-weave")
	if not check(h.step("L4/K07") and h.world.has_fact("bypass:L4/K07")==pried and not h.world.has_fact("item:Лён"),"шток"): return
	await back()
	await capture("mill-sealed")
	await door("z07")
	await back()
	await door("river")
	check(not h.world.has_fact("result:L4"),"ремонт не закрыл истории")

func chain(pried:bool) -> void:
	await launch("z33")
	await capture("mill-hook")
	if pried: await key(KEY_E)
	else:
		await click(262,201,"o210")
		await read_comment()
		await capture("mill-rolled")
	await click(468,475,"o211")
	await capture("mill-bent" if pried else "mill-lid")
	await drag(Vector2(569,135),Vector2(444,447))
	await read_comment()
	if not check(h.step("L4/G2") and h.world.has_fact("bypass:L4/G2")==pried and not h.world.has_fact("flag:water"),"цепь"): return
	await capture("mill-chain-hit" if pried else "mill-chain")
	await back()
	await capture("mill-nohorses")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "deep" in args:
		await launch("d04/entry")
		await door("d04/A1")
		for i in range(1,6): await passage(i)
		await capture("mill-deck")
		if not check(h.step("L4/P3"),"выход с настила"): await finish();return
		await door("d04/entry")
		await capture("mill-short")
		await door("d04/deck")
		await below()
		await stop_machine()
		await finish()
		return
	if "plate" in args or "low" in args or "high" in args or "switch" in args or "signal" in args:
		if "signal" in args:
			await launch("d04/machine")
			await click(248,438,"o217")
			await read_comment()
			await gardens()
			await finish()
			return
		if "plate" in args:
			await launch("d04/plate")
			await click(436,469,"o215")
			await speak()
		else:
			await launch("d04/deck")
			await capture("mill-deck")
			if "high" not in args: await below()
		if "switch" in args: await door("d04/deck")
		if "high" in args or "switch" in args:
			await barge()
			await gardens()
		else: await stop_machine()
		await finish()
		return
	if "seal" in args or "chain" in args:
		for pried in [true,false]:
			if not pried: await reset_session()
			if "seal" in args: await seal(pried)
			else: await chain(pried)
		await finish()
		return
	await reach_boat()
	await high_water()
	await finish()
