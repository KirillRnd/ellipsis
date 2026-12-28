extends "res://tests/azure_journey.gd"
## --fixed-fps 30. От входа через каталог до отзыва в Adventure. Положение
## приборов и залп меняются только мышью и клавиатурой игрока.

func _try_wave(room: String, positions: Array, target: String, partial := false) -> void:
	await launch(room)
	if stopped: return
	var journal: Array = h.world.journal_entries()
	var before: Dictionary = h.world.save_state()
	for pos: Vector2 in positions: await place(pos.x,pos.y)
	if not check(h.waves.balls.size()==positions.size(),"приборы на поле"): return
	await key(KEY_SPACE)
	var seen := false
	for tick in 114:
		if h.waves.feedback.has(target) and h.waves.partial.has(target)==partial:
			seen = true
			break
		await process_frame
	if not check(seen,"нет отклика "+target+" "+str(h.waves.feedback)): return
	match target:
		"o120": check(h.world.recall("o120").has("open"),"навес пустой ложи")
		"o123": check(h.world.recall("o123").has("sails"),"паруса модели")
		"o150": check(h.view.approach.spark>0,"временный след на стекле")
		"o106f","o108s": check(h.view.bows.is_empty(),"один цвет без поклона")
		"traffic": check(not h.world.recall("o167").has("map"),"один цвет не открывает трассу")
		"loop": check(not h.canvas.exits.has("z04"),"петля за тканью")
		"o089": check(not h.world.has_fact("flag:signal"),"движение отражателя без сигнала")
		"race_run": check(not h.step("S1.3/O1") and h.canvas.exits.has("line"),"створы без старта и преград")
	await wait(5 if partial else 11)
	await capture("micro-"+room+"-"+target)
	await read_comment()
	await wait(136)
	check(h.active_id==room and h.world.journal_entries()==journal,"свободная проба без новых записей")
	check(h.waves.feedback.is_empty(),"вспышки погасли")
	check(h.world.save_state().facts==before.facts,"проба не выполняет действие")
	if room=="z06": check(h.view.approach.spark==0,"без С/С берег исчез")
	if room=="market":
		await click(232,380,"o109")
		await wait(20)
		await door("z04")
		await back()

func _early_model() -> void:
	await launch("hub")
	if stopped: return
	await door("z06")
	await drag(Vector2(1203,338),Vector2(1000,212))
	await wait(46)
	check(is_equal_approx(h.view.approach.angle,-TAU),"обратное вращение до подписи")
	await click(1203,338,"o149")
	await wait(46)
	check(is_zero_approx(h.view.approach.angle),"прямое вращение до подписи")
	check(not h.step("S2.2/M1") and not h.step("S2.2/P1"),"осмотр не заменяет подпись")
	await back()
	check(not h.step("S2.2/J0") and "o271" in h.world.visible_objects(),"Крон ждёт, дороги ещё не отмечены")
	await door("z25")
	await click(332,478,"o148")
	await speak()
	await back()
	check(h.step("S2.2/P1") and not h.step("S2.2/M1"),"сверить модель после подписи")
	await door("z06")
	await click(1203,338,"o149")
	await wait(46)
	await speak()
	check(h.step("S2.2/M1"),"Сближение найдено")
	await back()
	check(h.step("S2.2/J0") and h.world.journal_tasks().size()==3,"три дороги в Журнале")

func _pry_casket() -> void:
	await launch("z05")
	if stopped: return
	await click(239,538,"o126")
	await speak()
	await back()
	await click(490,431,"o121")
	await speak()
	await door("z05")
	await key(KEY_E)
	await click(724,320,"o128")
	await speak()
	check(h.world.has_fact("bypass:L3/S1") and h.world.has_fact("item:Походные печати"),"крышка сорвана, печати целы")
	check(not h.step("L3/S2") and not h.world.has_fact("result:L3"),"выбор ещё впереди")
	await back()
	await door("z05")
	check(h.canvas.target_at(Vector2(676,537))=="o130.0","после ухода ларец остаётся открыт")

func _branches() -> void:
	await launch("garden")
	if stopped: return
	await key(KEY_E)
	await click(850,400,"o136")
	check(not h.step("P4/W1") and h.world.has_fact("flag:branch_left"),"Ковырялка сдвинула одну ветку")
	await door("town")
	await door("garden")
	await place(1163,439)
	await shoot()
	check(h.world.has_fact("bypass:P4/W1") and not h.step("P4/W3"),"вторая ветка от волны после возврата, плод закрыт")
	await door("town")
	await door("garden")
	await place(557,526)
	await place(317,414)
	await place(317,578)
	await shoot()
	check(h.world.has_fact("flag:fan") and not h.world.has_fact("result:L3"),"раскрытие хвоста без аудиенции")

func _two_blues() -> void:
	await launch("road")
	if stopped: return
	await door("district")
	await take_second()
	await door("z31")
	var journal: Array = h.world.journal_entries()
	await place(251,187)
	await place(490,590)
	await place(782,590)
	await shoot(120)
	check(h.world.recall("o160").has("past"),"прошлый уровень воды виден при С/С")
	await back()
	await door("quay")
	await door("wharf")
	await place(251,187)
	await place(1054,161)
	await place(1054,389)
	await shoot(120)
	check(h.world.recall("o167").has("map"),"прежняя трасса на старом стекле при С/С")
	check(h.world.journal_entries()==journal,"нет записей о водомере и гонке")

func _run() -> void:
	for scenario in [_early_model,_pry_casket,_branches,_two_blues]:
		await scenario.call()
		if stopped:
			await finish()
			return
		await reset_session()
	# В пресете Ф, Ф, С. Для отдельной пробы С оба Ф оставляем далеко от цели.
	var far := [Vector2(151,251),Vector2(151,510)]
	var trials := [
		["vh",[Vector2(505,539)],"o014"],
		["vh",[Vector2(695,152)],"o013"],
		["port",[Vector2(298,415)],"o028"],
		["lev",[Vector2(292,501)],"o032"],
		["stores",[Vector2(812,325)],"o040"],
		["stores",[Vector2(925,612)],"o041"],
		["breakwater",[Vector2(309,445)],"o044"],
		["song",[Vector2(432,373)],"o069"],
		["beacon",[Vector2(751,333)],"o089",true],
		["camp",far+[Vector2(819,463)],"telescope"],
		["gates",[Vector2(482,181)],"regalia"],
		["gates",far+[Vector2(634,364)],"upper_road"],
		["parade",[Vector2(184,458)],"o106f"],
		["parade",far+[Vector2(737,418)],"o108s"],
		["market",[Vector2(418,437)],"loop"],
		["market",[Vector2(974,211),Vector2(986,564),Vector2(418,437)],"loop"],
		["town",[Vector2(503,617),Vector2(934,301),Vector2(717,617)],"o116"],
		["races",[Vector2(915,302),Vector2(896,499),Vector2(324,228)],"o120"],
		["court",[Vector2(216,512)],"o123"],
		["court",[Vector2(459,171),Vector2(443,432),Vector2(918,383)],"o124"],
		["iout",far+[Vector2(827,195)],"o145"],
		["z06",far+[Vector2(567,395)],"o150",true],
		["quay",far+[Vector2(697,392)],"o161"],
		["z26",[Vector2(378,156)],"windrose"],
		["wharf",far+[Vector2(1034,275)],"traffic",true],
		["red",far+[Vector2(786,213)],"o208"],
		["war",[Vector2(486,472)],"o223"],
		["glass",far+[Vector2(881,526)],"o244"],
		["cat",far+[Vector2(541,283)],"o241"],
		["start",far+[Vector2(1002,397)],"race_run"]
	]
	for test in trials:
		await _try_wave(test[0],test[1],test[2],test.size()>3)
		if stopped: break
		await reset_session()
	await finish()
