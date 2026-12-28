extends "res://tests/lilac_palace.gd"

## tools/godot.cmd --headless --path godot --fixed-fps 30 --script res://tests/well_journey.gd
## Точки входа взяты из лаборатории. После загрузки — только действия игрока.
const CENTER := "Центр · возврат волн"
const OATH := [
	["Варн", "Всего лишь ты... Я хотел, чтобы это был Крон."],
	["Варн", "Пока я жив, лицо моё открыто Потоку…"]]
const STILL := [
	["Бесцветный", "Я здесь, Варн."],
	["Бесцветный", "Можешь больше не отвечать."]]


func _run() -> void:
	await _agreement()
	if not stopped:
		await reset_session()
		await _approach()
	if not stopped: await _encounter()
	if not stopped: await _combat()
	if not stopped: await _silence()
	await finish()


func _agreement() -> void:
	await launch("z10",2)
	if stopped: return
	check(h.world.has_fact("flag:knock"),"за столом договорились")
	check(h.step("P3/P4") and h.world.has_fact("flag:pane"),"Варн замечен")
	await click(287,629,"o266")
	check(h.view.well.tap >= 0,"стук по стеклу")
	await wait(23)
	await capture("well-answer")
	await wait(39)
	check(h.view.well.tap < 0 and h.active_id=="z10" and not h.step("P3/I1"),"ответ без входа")
	await back()
	check(h.active_id=="d07/pane","по эту сторону стекла")
	await door("hub")
	check(h.step("P3/P8") and not h.step("P3/B6"),"можно отложить встречу")


func _approach() -> void:
	if not continuous_profile: await launch("d07/entry",4)
	if stopped: return
	check(not h.world.has_fact("flag:knock"),"нет уговора")
	await capture("well-lamp")
	await click(596,213,"o300")
	await read_comment()
	await door("d07/A1")
	for i in range(1,4):
		if not check(h.active_id=="d07/A%d"%i and is_instance_valid(h.trial),"переход в зал "+str(i)): return
		var field = h.trial
		var driver := Pilot.new(field)
		check(h.score._score==&"blue.well","музыка до стекла")
		var attacked := false
		for tick in 240:
			if not is_instance_valid(field) or driver.won: break
			attacked = attacked or field.player.hit_points<h.world.player_maximum() or not field.field._runtime.waves.is_empty()
			driver.move(field.board.passage)
			if tick==20: await capture("well-%d"%i)
			await process_frame
		driver.release()
		if not check(driver.won and not attacked,"зал "+str(i)+" без действий и атак"): return
		for tick in 60:
			if not is_instance_valid(field): break
			await process_frame
	await wait(3)
	check(h.active_id=="d07/pane" and h.step("P3/P2"),"у стекла")
	await capture("well-pane")
	await door("z10")
	check(h.step("P3/P4") and h.world.has_fact("flag:pane"),"увидеть без уговора")
	check("o266" not in h.world.visible_objects() and h.canvas.target_at(Vector2(287,629)).is_empty(),"без уговора камень не активен")
	await capture("well-seen")
	await click(622,400,"o265")
	await read_comment()
	await wait(100)
	check(h.active_id=="z10" and not h.step("P3/I1"),"наблюдение без таймера")
	await back()
	await door("hub")
	check(h.step("P3/P8") and not h.step("P3/I1"),"уход до встречи")
	check(not h.voice.routes.options("o146").any(func(row): return row.key=="blue/well"),"увидев Варна, не спрашиваем, где он")
	await door("d07/pane")
	check(h.step("P3/J1") and not is_instance_valid(h.trial),"прямой спуск")


func _encounter() -> void:
	await click(936,313,"o267")
	await wait(10)
	check(h.active_id=="d07/pane" and h.view.well.door>0,"открывается дверь")
	await capture("well-slide")
	await wait(13)
	if not check(h.active_id=="d07/talk" and h.speech.visible,"первый разговор"): return
	check(h.speech._current.lines==OATH and h.speech._overlay._voice_event==&"dialogue.voice.varn","полклятвы, обычный голос")
	await capture("well-talk")
	var before := dialog_lines
	await speak()
	check(dialog_lines==before+2 and h.voice.routes.heard("P3/I1"),"без реплики Бесцветного")
	await wait(9)
	await capture("well-lift")
	await wait(20)
	if not check(is_instance_valid(h.trial) and h.active_id=="d07/B6","дуэль"): return
	var gun := Pilot.new(h.trial)
	gun.click(Vector2(433,251),MOUSE_BUTTON_RIGHT)
	for tick in 1800:
		if h.world.battle=="defeat": break
		await process_frame
	gun.release()
	if not check(h.world.battle=="defeat" and h.trial.hud.can_retreat,"поражение и возможность уйти"): return
	if not check(h.trial.hud.health==0,"линза погасла от последнего попадания"): return
	await capture("well-defeat")
	gun.click(h.trial.Hud.BACK.get_center(),MOUSE_BUTTON_LEFT)
	await wait(8)
	await speak()
	check(h.active_id=="hub" and not h.step("P3/B6"),"отступление к Тиу")
	await door("d07/pane")
	await click(936,313,"o267")
	for i in 58:
		if h.speech.visible: break
		await process_frame
	check(not h.speech.visible and h.active_id=="d07/B6" and is_instance_valid(h.trial),"без повторной клятвы")


func _combat() -> void:
	var field = h.trial
	var driver := Pilot.new(field)
	for p in [Vector2(458,276),Vector2(458,465),Vector2(685,369)]:
		driver.click(p,MOUSE_BUTTON_RIGHT)
		await wait(18)
	driver.mouse(Vector2(561,327),MOUSE_BUTTON_LEFT,true)
	for tick in 2240:
		if not field._active: break
		var beat: float = field.clock.beat()
		var orbit := Vector2(363+118*cos(beat*1.21),365+105*sin(beat*1.21))
		# В долгом бою меняем сторону на обратном ходе жёлтого конуса.
		if beat>25.0: orbit=Vector2(314,183)
		driver.move(orbit)
		if tick==156: await capture("well-combat")
		await process_frame
	driver.release()
	if not check(driver.won,"победа над Варном, осталось %d, у героя %d, такт %.1f" % [field.board.guard.hp,field.player.hit_points,field.clock.beat()]): return
	for tick in 60:
		if not is_instance_valid(field): break
		await process_frame
	check(h.active_id=="d07/still" and h.step("P3/B6") and h.step("P3/R1"),"победа зарегистрирована")


func _silence() -> void:
	await wait(20)
	check(not h.speech.visible and h.score._score==&"","тишина после победы")
	await capture("well-still")
	await wait(45)
	if not check(h.speech.visible and h.speech._current.lines==STILL,"только слова Бесцветного"): return
	await speak()
	await door("z40")
	await capture("well-center")
	check("o270" in h.world.visible_objects(),"вставка в винтовке")
	await back()
	await door("hub")
	check(h.step("P3/X1") and not h.world.has_fact("item:"+CENTER),"оставить вставку")
	await door("d07/still")
	await wait(68)
	check(not h.speech.visible and not is_instance_valid(h.trial),"возвращение без боя и монолога")
	await door("z40")
	await click(718,325,"o270")
	check(h.world.has_fact("item:"+CENTER) and h.step("P3/P5") and not h.step("P3/T1"),"снять до разговора с Тиу")
	await wait(21)
	await capture("well-stripped")
	await back()
	await door("z40")
	check("o270" not in h.world.visible_objects() and h.canvas.target_at(Vector2(718,325))!="o270","повторно не брать")
	await back()
	await door("hub")
