extends "res://tests/front_journey.gd"

const Front := preload("res://tests/chapter_front_input.gd")

func patrol() -> void:
	await door("d08/entry")
	await capture("watch-broken")
	await door("d08/A1")
	for n in range(1,4):
		if stopped or not check(h.active_id=="d08/A"+str(n),"дозор "+str(n)): return
		var driver:=Pilot.new(h.trial)
		await Front.drive_patrol(driver,n)
		if not check(driver.won,"спасти дозорных"): return
		await next_board(driver)
	await capture("watch-gone")
	await door("line")
	if not check(not h.canvas.exits.has("start"),"после дозора остаются два построения"): return
	await door("z30")
	await capture("watch-choice")

func formation(gold:bool) -> void:
	if stopped: return
	await click(590,320,"o272")
	await speak()
	if not gold:
		await click(325,292,"near")
		await speak()
	if not check(h.step("S1.3/D1") and not h.world.has_fact("fight:g") and not h.world.has_fact("fight:s"),"ещё не ушли на мост"): return
	await capture("watch-plan-"+str(gold))
	await back()
	await door("d08/entry")
	await capture("watch-return-"+str(gold))
	await door("d08/A4")
	for n in range(4,9):
		if stopped or not check(h.active_id==("d08/B8" if n==8 else "d08/A"+str(n)),"вылазка "+str(n)): return
		var driver:=Pilot.new(h.trial)
		if not check(h.trial.board.golden==gold,"кто сражается рядом"): return
		var paired:=false
		if gold and n==6:
			# Два солдата, по фонарю у каждого. Выходим к ним, даём
			# сделать первый залп до своего выстрела, который мог его погасить.
			await walk_to(driver,Vector2(282,383))
			for tick in 82:
				if h.trial.field._snapshot.groups_by_type.has("gold_gold"):
					paired=true
					break
				await process_frame
		var seen := await Front.drive_counter(driver,n,gold)
		if not check((paired or seen[0])==gold,"свет фонарей, залпов %d, такт %.1f, бой %s, враги %s, состав %s" % [h.trial.board.knight.get("shots",0), h.trial.clock.beat(),h.world.battle,h.trial.board.troops.map(func(u):return u.hp),h.trial.rules.participants]): return
		if n==5:
			await walk_to(driver,Vector2(404,352))
			await walk_to(driver,Vector2(430,469))
		if n==8: await capture("watch-rahn-"+str(gold))
		await next_board(driver)
		if n==6:
			await capture("watch-breath-"+str(gold))
			await door("d08/A7")
	if stopped: return
	await capture("watch-finish-"+str(gold))
	if gold:
		await door("z30")
		await key(KEY_E)
		await click(1136,586,"o280")
		await speak()
		if not check(h.step("S2.3/G1"),"угол карты"): return
		await capture("watch-tool")
		await back()
		await click(557,569,"steel")
		await speak()
		if not check(h.step("S2.3/G2"),"увидел Ковырялку"): return
	else:
		if not check(h.step("S2.3/S2"),"проводить сдавшихся"): return

func observatory(mode:int) -> void:
	if stopped: return
	if not check(h.active_id=="d09/entry","сначала зал"): return
	await capture("hall-closed")
	await wait(67)
	if not check(h.active_id=="d09/B1" and is_instance_valid(h.trial),"дуэль"): return
	var fight = h.trial
	var driver := Row.new(fight)
	var branch: String = ["","g","s","o","g"][mode]
	if not check(fight.board.approach==branch,"кто прибыл первым"): return
	var recall:=false
	var covered:=false
	for i in 1100:
		if not is_instance_valid(fight) or not fight._active: break
		var beat: float = fight.clock.beat()
		var angle := beat * .68 + .11
		driver.move(Vector2(585 + sin(angle) * 292,354 + cos(angle) * 171))
		if i==127: await capture("hall-duel-"+branch)
		if not is_instance_valid(fight): break
		recall=recall or fight.board.recalled
		if not covered and fight.board.halted and fight.board.opening>=.95:
			covered=true
			await capture("hall-shield")
		await process_frame
	driver.release()
	for tick in 59:
		if not is_instance_valid(fight): break
		await process_frame
	if not check(covered and recall==(branch=="s") and h.active_id=="d09/entry" and h.speech.visible,"возврат в обсерваторию"): return
	await capture("hall-kron-"+branch)
	await speak()
	if not check(h.voice.routes.heard("S2.3/P1"),"разговор об ожидании"): return
	await capture("hall-open")
	if not check(h.canvas.exits.has("turn") and not h.canvas.exits.has("d09/B1"),"дверь за спиной"): return

func homeward() -> void:
	if stopped: return
	if h.active_id=="d09/entry": await door("turn")
	await capture("hall-road")
	await click(511,312,"o287")
	await read_comment()
	await door("return")
	await capture("hall-bench")
	await click(367,519,"o288")
	await wait(68)
	if not check(h.speech.visible and h.speech._current.get("mark")=="S2.4/P1","Крон догнал"): return
	var last: Array=h.voice.routes._table_lines("S2.4/K1")
	if not check(last.size()==(6 if h.step("P3/T1") else 4),"две реплики о второй строке только после разговора с Тиу"): return
	await capture("hall-with-kron")
	await speak()
	if not check(h.voice.routes.heard("S2.4/K1") and h.world.has_fact("flag:credits"),"разговор о плаще"): return
	await wait(34)
	await capture("hall-leaving")
	await wait(224)
	var home=h.pages.find_child("ChapterComplete",true,false)
	if not check(h.overlay=="credits" and is_instance_valid(home) and progress.story_flag(&"chapter1.completed"),"промежуточные титры"): return
	await capture("hall-credits")
	if progress.active_slot==0: return
	var no:=progress.active_slot
	await _click(home.get_global_rect().get_center())
	await wait(7)
	if not _check(current_scene.scene_file_path=="res://scenes/MainMenu.tscn","в главное меню"): return
	if not _check(progress.slot_metadata(no).completion_percent==100,"на профиле 100%"): return
	await _click(current_scene._play.get_global_rect().get_center())
	await wait(3)
	await _click(current_scene._slot_buttons[no-1].get_global_rect().get_center())
	await wait(8)
	h=current_scene
	if not check(h.overlay=="credits" and h.active_id=="return" and not h.speech.visible,"завершённый слот не переигрывает финал"): return
	await wait(132)
	await capture("hall-reloaded")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := 2 if "grey" in args else (3 if "race" in args else 1)
	if "road" in args:
		await launch("turn",mode)
		await homeward()
		await finish()
		return
	elif "bridge" in args:
		await launch("bridge",2)
		await capture("watch-retreat")
		if not stopped: await door("d09/entry")
		await finish()
		return
	elif "all" in args:
		await launch("line",mode,"after")
		await board()
		await race()
		await door("d09/entry")
		mode=3
	elif "defense" in args:
		await launch("line",mode,"after")
		await patrol()
		await formation(mode==1)
		if not stopped: await door("d09/entry")
	else: await launch("d09/entry",mode)
	await observatory(mode)
	if "credits" in args: await homeward()
	await finish()
