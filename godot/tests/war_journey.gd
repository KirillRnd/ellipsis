extends "res://tests/azure_journey.gd"

## tools/godot.cmd --headless --path godot --fixed-fps 30 --script res://tests/war_journey.gd
## Фильтры после -- : o, g, s, reconsider. После запуска лабораторного
## сохранения все переходы, бой, награды и Чертёж проверяются через ввод.


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var paths := ["o","s","g","reconsider"]
	for path in paths:
		if paths.any(func(x):return x in args) and path not in args: continue
		match path:
			"o": await _break_evidence()
			"s": await _two_helms()
			"g": await _peace()
			"reconsider": await _late_change()
		if stopped: break
		await reset_session()
	await finish()


func _resume() -> void:
	if stopped or continuous_profile: return
	var memo: Dictionary = h.world.save_state().local
	var id: String = h.active_id
	var count: Dictionary = h.world.save_state().survivors
	change_scene_to_file(Checkpoint.SCENE)
	await scene_changed
	h = current_scene
	await wait(5)
	check(h.active_id==id and not h._load_failed and h.world.save_state().survivors==count and h.world.save_state().local==memo,"загрузка "+id)


func _talk(p:Vector2,who:String,topic:="") -> void:
	await click(p.x,p.y,who)
	if not stopped: check(h.speech.visible,"начало разговора "+who)
	await speak(topic)


func _family() -> void:
	await capture("war-yard")
	await _talk(Vector2(327,405),"o221")
	check(h.step("L5/P1"),"две версии")
	await _talk(Vector2(334,453),"o221","war/arc")
	await _talk(Vector2(951,453),"o221","war/relief")


func _gift(path:String) -> void:
	if stopped: return
	var score: int = h.world.score(path)
	check(h.world.has_fact("result:L5:"+path) and not h.world.received("L5"),"решение отдельно от подарка")
	await door("district")
	await door("war")
	await _resume()
	var p := Vector2(951,453) if path=="g" else Vector2(225,390)
	await _talk(p,"o221")
	check(h.world.received("L5") and h.voice.routes.heard("keepsake/L5"),"получить два ключа")
	await _resume()
	await _talk(p,"o221")
	check(h.world.received("L5") and h.world.score(path)==score,"не получить второе очко")


func _smash() -> void:
	await door("z34")
	await capture("war-accounts")
	await key(KEY_E)
	await click(153,456,"o223")
	check(h.step("L5/O1"),"оба удара одним действием")
	await wait(4)
	await capture("war-half")
	await wait(17)
	await capture("war-broken")
	await wait(19)
	check(h.active_id=="war" and h.speech.visible,"после двух ударов")
	await speak()
	check(h.step("L5/30") and not h.canvas.exits.has("d05/entry"),"спор закончен")
	await wait(43)
	await capture("war-neighbours")
	await wait(78)
	await door("z34")
	check("o225" not in h.world.visible_objects(),"осколки на обоих столах")
	await back()


func _break_evidence() -> void:
	if not continuous_profile: await launch("war",4)
	if stopped: return
	await _family()
	await place(642,496)
	await key(KEY_SPACE)
	await wait(43)
	await capture("war-signs")
	await wait(32)
	check(h.view.war.marks.size()==2 and not h.step("L5/O1"),"оба герба, обе реликвии целы")
	await door("z34")
	await click(366,234,"o223")
	await read_comment()
	await click(923,474,"o224")
	await read_comment()
	await back()
	await _smash()
	check(not h.world.has_fact("visited:d05/A1"),"обошлись без спуска")
	await _gift("o")


func _to(driver:Pilot,point:Vector2) -> void:
	for i in 235:
		if driver.won or not is_instance_valid(driver.trial) or driver.trial.player.position.distance_to(point)<13: break
		driver.move(point)
		await process_frame
	driver.release()
	await process_frame


func _cross(n:int,force:bool) -> void:
	if not check(h.active_id=="d05/A%d"%n and is_instance_valid(h.trial),"мост "+str(n)): return
	var field = h.trial
	var driver := Pilot.new(field)
	if force:
		var line := [Vector2(268,347),Vector2(428,362),Vector2(368,425)]
		if n==3: line = [Vector2(436,337),Vector2(659,399),Vector2(554,346)]
		if n==4: line = [Vector2(296,357),Vector2(517,369),Vector2(431,428)]
		for p in line:
			driver.click(p,MOUSE_BUTTON_RIGHT)
			await wait(15)
		driver.mouse(Vector2(481,348),MOUSE_BUTTON_LEFT,true)
		for tick in 610:
			if not field._active or field.remaining.is_empty(): break
			if tick==(21 if n==3 else 55): await capture("war-fight"+str(n))
			await process_frame
		driver.release()
		if not check(field.remaining.is_empty(),"уцелели "+str(field.remaining)+" HP "+str(field.player.hit_points)): return
	elif n==1:
		await _to(driver,Vector2(155,366))
		await _to(driver,Vector2(155,184))
		await _to(driver,Vector2(1011,184))
	if not driver.won: await _to(driver,field.board.passage)
	if not check(driver.won,"мост пройден "+str(n)): return
	for i in 62:
		if not is_instance_valid(field): break
		await process_frame
	await wait(4)
	check(h.world.cleared("d05/A%d"%n)==force,"учёт уцелевших "+str(n))


func _retreat() -> void:
	if stopped: return
	var field = h.trial
	var driver := Pilot.new(field)
	driver.click(Vector2(268,347),MOUSE_BUTTON_RIGHT)
	await wait(18)
	driver.click(Vector2(428,362),MOUSE_BUTTON_RIGHT)
	await wait(18)
	driver.click(Vector2(368,425),MOUSE_BUTTON_RIGHT)
	driver.mouse(Vector2(473,370),MOUSE_BUTTON_LEFT,true)
	for tick in 160:
		if field.remaining.size() < 5: break
		await process_frame
	driver.release()
	await key(KEY_ESCAPE)
	var button = h.find_child("TrialAction",true,false)
	if not check(is_instance_valid(button),"отступление в меню"): return
	var remaining: Array = field.remaining.duplicate()
	if not check(remaining.size()<5,"хотя бы один латник повержен, приборов %d, строй %s" % [field.field.placed_count(), str(field.board.units.map(func(u): return [u.p,u.hp]))]): return
	await tap(button.get_global_rect().get_center())
	await wait(4)
	if not check(h.active_id=="d05/entry","уход по ходу битвы"): return
	await _resume()
	await door("d05/A1")
	check(h.trial.remaining==remaining and not h.step("L5/A1"),"поверженные не вернулись, мост ещё не пройден")


func _two_helms() -> void:
	if not continuous_profile: await launch("war",4)
	if stopped: return
	await door("d05/entry")
	await capture("war-entry")
	await door("d05/A1")
	await _retreat()
	for i in range(1,5):
		if stopped: return
		await _cross(i,true)
	if not check(h.active_id=="d05/helm" and h.step("L5/B2"),"оба старших лежат"): return
	await _hand()
	await click(844,291,"o237")
	await wait(24)
	check(h.step("L5/S1"),"первое забрало")
	await capture("war-open")
	await back()
	check(not h.canvas.exits.has("d05/light") and not h.canvas.exits.has("d05/entry"),"рассвет закрыт")
	await _resume()
	await click(829,375,"o238")
	await wait(21)
	await capture("war-two")
	await door("d05/remains")
	await capture("war-on-board")
	await click(462,505,"o239.left")
	await wait(16)
	await capture("war-one-open")
	check(not h.canvas.exits.has("d05/entry"),"ещё один караул")
	await _resume()
	check(h.world.recall("o239").has("left") and not h.world.recall("o239").has("right"),"сохранили одно открытое забрало")
	await click(808,503,"o239.right")
	await wait(41)
	await capture("war-shrouds")
	await door("d05/entry")
	await door("war")
	await capture("war-family")
	check(h.step("L5/S2") and h.step("L5/29") and not h.canvas.exits.has("d05/entry"),"погребение")
	await door("z34")
	await capture("war-identified")
	await click(914,353,"o239.bundle1")
	await read_comment()
	await back()
	await _gift("s")


func _hand() -> void:
	await door("z36")
	await capture("war-latch")
	await click(844,291,"o237")
	await wait(12)
	await capture("war-promise")
	await speak()
	check(h.step("L5/K1") and not h.step("L5/S1"),"можно отвести руку")


func _dawn(pry:bool,down:bool) -> void:
	await door("z35")
	await capture("war-shutters")
	await click(320,477,"o226.0")
	await wait(31)
	check(not h.step("L5/T1"),"первый луч мимо")
	await capture("war-miss")
	await back()
	await wait(26)
	await capture("war-gallery")
	await door("z35")
	if pry:
		await key(KEY_E)
		await click(640,523,"o227")
	else:
		await click(958,475,"o226.2")
	await wait(30)
	check(h.step("L5/T1") and h.world.has_fact("bypass:L5/T1")==pry,"поднять ставни")
	await capture("war-shine")
	await back()
	await door("d05/dawn")
	await wait(46)
	await speak()
	await capture("war-dawn"+("-on-stone" if down else ""))
	await _talk(Vector2(416,558) if down else Vector2(225,362),"o229")
	await _talk(Vector2(847,557) if down else Vector2(1045,347),"o230")
	check(h.step("L5/G1"),"явились оба старших")
	if not down:
		check(not h.canvas.exits.has("d05/workers"),"караулы на постах")
		await click(1120,157,"o231")
		await speak()
	await door("d05/workers")
	await capture("war-pier")
	check(not h.canvas.exits.has("z08"),"летопись за завалом")
	await click(642,609,"o232")
	await wait(54)
	await capture("war-annals")
	await door("z08")
	await capture("war-glass")
	await place(223,302)
	await shoot(65)
	check(not h.step("L5/G2"),"одним лучом не проявить запись")
	await place(490,347)
	await place(790,347)
	await shoot(126)
	if not check(h.step("L5/G2"),"на стекле встретились два герба"): return
	await capture("war-banks")
	await back()
	await door("d05/entry")
	await door("war")
	await _talk(Vector2(327,405),"o221")
	check(h.step("L5/G3") and not h.world.has_fact("result:L5"),"потомки согласны, мира ещё нет")


func _peace() -> void:
	await launch("strait",2)
	if stopped: return
	await door("wharf")
	await door("z28")
	await click(1006,431,"o173")
	await speak()
	await back()
	await door("quay")
	await door("district")
	await door("war")
	await _family()
	await door("d05/entry")
	await door("d05/A1")
	for i in range(1,5):
		if stopped: return
		await _cross(i,false)
	await speak()
	await door("d05/entry")
	await door("d05/light")
	await _dawn(false,false)
	if stopped: return
	await _resume()
	await door("d05/entry")
	await door("d05/workers")
	await door("d05/dawn")
	await capture("war-witness")
	await _talk(Vector2(426,301),"o235")
	await _talk(Vector2(426,301),"o235")
	check(not h.voice.routes.heard("war/trust"),"потомки не решают за старшего")
	await _talk(Vector2(1045,347),"o230","war/trust")
	check(not h.world.has_fact("result:L5"),"ещё можно уйти")
	await _talk(Vector2(225,362),"o229","L5/28")
	check(h.world.has_fact("flag:peace") and not h.canvas.exits.has("d05/A4"),"мир в шлемах")
	await door("d05/workers")
	await capture("war-visitors")
	await door("z08")
	check(not h.world.recall("o233").has("peace"),"летопись хранит пустую половину")
	await take_second()
	await place(187,342)
	await place(490,525)
	await place(790,525)
	await shoot(136)
	check(h.world.recall("o233").has("peace"),"новая запись после мира")
	await capture("war-today")
	await _resume()
	check(h.world.recall("o233").has("peace"),"новая запись после загрузки")
	await back()
	await door("d05/entry")
	await door("war")
	await _gift("g")


func _late_change() -> void:
	await launch("d05/helm",2)
	if stopped: return
	await _hand()
	await back()
	await door("d05/light")
	await _dawn(true,true)
	if stopped: return
	await _smash()
	check(h.step("L5/K1") and h.step("L5/G3") and h.step("L5/30") and not h.step("L5/28"),"смена решения на последнем шаге")
