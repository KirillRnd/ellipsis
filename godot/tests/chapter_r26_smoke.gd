extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/chapter_r26_smoke.gd
## Проходим только по открытым переходам. Действия обозначают сигналы сцен,
## включая победу на арене. Геометрию волны и урон здесь не имитируем.

const Chapter := preload("res://scripts/chapter/r26/ChapterR26.gd")
var game := Chapter.new()
var checks := 0
var failures := 0
var checkpoints := {}
var cleared := {}
var awards: Array[String] = []


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress:
		progress.persistence_enabled = false
	call_deferred("_run")


func _run() -> void:
	if not _check(game.load_data(), "данные r26"):
		quit(1)
		return
	game.path_point_awarded.connect(func(path: String): awards.append(path))
	for test in ["_journal", "_arrival", "_save", "_journey", "_siege", "_varn", "_knights", "_sluice",
			"_crossings", "_cathedral", "_finale"]:
		if call(test) != true:
			_check(false, "прервано " + test)
			break
		_collect()
	_check(cleared.size() == game.data.combat.arenas.size(), "завершены все арены")
	print("Chapter r26: %d arenas, %d checks, %d failures" % [cleared.size(), checks, failures])
	quit(0 if failures == 0 else 1)


func _collect() -> void:
	for id in game.data.combat.arenas:
		if game.has_fact("clear:" + id):
			cleared[id] = true


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL [%s] %s" % [game.screen, label])
	return ok


func _walk(input: String) -> bool:
	for cmd in input.split(" ", false):
		var ok := false
		if cmd == "!":
			ok = game.win_arena()
		elif cmd.begins_with(">"):
			ok = game.go(cmd.substr(1))
		elif cmd.begins_with("+"):
			ok = game.mark(cmd.substr(1))
		else:
			ok = game.has_fact("step:" + cmd) or game.resolve(cmd)
		if not _check(ok, cmd):
			printerr("available: %s %s" % [game.available_events(), game.available_exits()])
			return false
	return true


func _journal() -> bool:
	for path in Chapter.PATHS:
		awards.clear()
		game.new_game()
		if not _walk(">ferry S1.1/J1"): return false
		var before := game.save_state()
		var early := before.duplicate(true)
		early.facts.append_array(["flag:journal","item:Журнал"])
		_check(not game.restore_state(early), "ранняя выдача запрещена в новом слоте")
		early.schema = 1
		_check(game.restore_state(early) and game.save_state()==before, "старый слот у ворота")
		if not _walk({"g":"S1.1/G1","s":"S1.1/S1","o":"S1.1/O1 S1.1/O2 S1.1/O3"}[path]):
			return false
		_check(awards == [path], "одно уведомление до получения Журнала " + path)
		_check(not game.has_fact("item:Журнал") and game.journal_entries().is_empty(), "до высадки "+path)
		early = game.save_state()
		early.schema = 1
		early.facts.append_array(["flag:journal","item:Журнал"])
		_check(game.restore_state(early) and game.score(path)==1 and not game.has_fact("flag:journal"), "решение сохранено "+path)
		if not _walk(">shore"): return false
		var shore := game.save_state()
		shore.schema = 1
		_check(game.restore_state(shore) and game.score(path)==1 and game.has_fact("item:Журнал"), "старый слот после переправы "+path)
		_check(awards == [path], "загрузка и высадка не повторяют уведомление " + path)
		_check(game.journal_entries().size()==2 and game.save_state().facts.count("item:Журнал")==1, "выдача и одно решение "+path)
	game.new_game()
	return true


func _arrival() -> bool:
	_check(game.screen == "bank" and game.has_fact("step:S1.1/P1"), "вводный экран")
	_check(game.journal_entries().is_empty() and not game.resolve("S1.1/J1"), "журнал ещё у Рахна")
	_check(not game.go("shore") and not game.travel("vh"), "без прямого входа")
	if not _walk(">ferry S1.1/J1"):
		return false
	_check(not game.has_fact("flag:journal") and game.journal_entries().is_empty(), "при знакомстве Журнал остаётся у Рахна")
	_check(not game.resolve("S1.1/J1") and not game.go("shore"), "нет дубля и переправа ещё закрыта")
	if not _walk("S1.1/H1 S1.1/O1 S1.1/O2 S1.1/O3 >shore S1.1/05 S1.1/P3 >vh"):
		return false
	if not _walk("S2.1/intro1 S2.1/intro2 S2.1/intro3 S2.1/intro4"):
		return false
	_check("S2.1/V1" in game.topics("varn") and "S2.1/V1" not in game.topics("kron"), "темы выбранного собеседника")
	_check(game.dialogue_lines("S2.1/K2").any(func(line): return line.speaker == "varn"), "Варн может вставить реплику")
	_check(game.has_fact("threshold:1") and game.score("o") == 1 and not game.claim(1, "g"), "первая проверка Пути")
	_check(game.claim(1, "o") and not game.claim(1, "o"), "один разговор с Ирвелем")
	if not _walk("S2.1/V2 S2.1/K1 S2.1/K3 P1/W0 P1/T1 >z01 pickup/o015 P1/K1 P1/K2 P1/F1 P1/K3 P1/F2 P1/R1"):
		return false
	var vs: Array = game.blueprint().vertices
	_check(game.set_blueprint(vs, ["cron", "", ""], ""), "установить усилитель Крона")
	_check(not game.set_blueprint(vs, ["cron", "cron", ""], ""), "нет второй копии")
	_check(not game.set_blueprint(vs, ["", "", ""], "varn"), "Варн ещё не побеждён")
	_check(not game.set_blueprint([vs[0], vs[0], vs[1]], ["", "", ""], ""), "один прибор в одной вершине")
	_check(game.map_destinations().is_empty(), "крупный план закрывает карту")
	_check("o015" not in game.visible_objects() and not game.resolve("pickup/o015"), "полоска исчезает после подбора")
	return true


func _save() -> bool:
	var id: String = game.data.objects.keys().filter(func(k): return game.data.objects[k].screen == game.screen)[0]
	_check(game.remember(id, {"position": 2}) and not game.remember("unknown", {}), "положение детали")
	var saved := game.save_state()
	var entries := game.journal_entries()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://qa"))
	var file := "user://qa/r26-smoke-%d.json" % Time.get_ticks_usec()
	if not _check(game.save_file(file), "запись отдельного слота"):
		return false
	game.new_game()
	var ok := game.load_file(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	if not _check(ok, "чтение слота"):
		return false
	_check(game.recall(id).get("position") == 2 and game.blueprint().edges[0] == "cron", "механизм и чертёж")
	_check(game.reward(1) == "o" and game.journal_entries() == entries, "порядок записей и выбор Ирвеля")
	var missing: Array = saved.facts.duplicate()
	missing.erase("item:Журнал")
	for patch in [{"screen": "return"}, {"schema": 0}, {"battle": "defeat"}, {"local": []},
			{"facts": saved.facts + ["?"]}, {"facts": saved.facts + [saved.facts[0]]},
			{"facts": missing}, {"facts": saved.facts + ["item:Лодка"]},
			{"facts": saved.facts + ["result:S1.1:g"]}, {"times": {"d08/A9": -5}},
			{"survivors": {"d05/A1": ["?"]}}, {"blueprint": {}}]:
		var invalid := saved.duplicate(true)
		invalid.merge(patch, true)
		var before := game.save_state()
		_check(not game.restore_state(invalid) and game.save_state() == before, "отклонён испорченный слот " + str(patch.keys()))
	return true


func _journey() -> bool:
	if not _walk(">vh >z12 P2/T1 P2/F1 >vh >port 0.1/P1 L1/P4 >stores >d01/entry >d01/A1"):
		return false
	_check(not game.go("d01/A2") and game.map_destinations().is_empty(), "нельзя перескочить бой")
	_check(game.available_bypasses().is_empty() and not game.resolve("L4/K07", true), "на арене обходов нет")
	_check(game.health == 27 and game.damage(8) and game.health == 19, "урон до восстановления линзы")
	_check(game.restore_state(game.save_state()) and game.health == 27, "загрузка к началу попытки")
	if not _check(game.retreat() and game.screen == "d01/entry", "отступление к входу"):
		return false
	if not _walk(">d01/A1 ! >d01/A2 ! >d01/A3 ! >d01/hold +mark:boat +mark:old2 +mark:old1"):
		return false
	_check(not game.mark("mark:boat") and not game.go("d01/gap"), "трёх клейм недостаточно")
	if not _walk("+mark:shell L1/P2 >d01/gap >d01/hold >d01/gap L1/G1 >d01/hold >d01/gap >d01/A4 ! >d01/A5 ! >d01/B6"):
		return false
	_check("v041" in game.active_states() and not game.retreat() and game.damage(30), "босс Левиафана")
	_check(game.restore_state(game.save_state()) and game.retry() and game.health == 27, "повтор после загрузки")
	if not _walk("! >d01/entry >port L1/07 L1/P5 >song L2/P1 L2/O1 >d02/entry >d02/A1"):
		return false
	_check(game.health == 3 and game.damage(2) and game.health == 1, "две пробоины")
	_check(game.damage(1) and game.has_fact("battle:defeat") and game.retry() and game.health == 3, "третья пробоина и новый участок")
	if not _walk("! >d02/A2 ! >d02/A3 ! >beacon L2/13 L2/P3 0.2/P1"):
		return false
	_check(not game.go("z18"), "до цепи нельзя дотянуться до балласта")
	var unmoored := game.save_state()
	unmoored.screen = "z18"
	unmoored.facts.append("visited:z18")
	_check(game.restore_state(unmoored) and game.screen=="beacon" and not game.go("z18"),
		"старое сохранение у балласта возвращает к свободной цепи")
	if not _walk("0.2/K1 >z18 0.2/K2 >beacon"):
		return false
	_check(not game.mark("flag:glass"), "пост до получения Синего")
	if not _walk("0.2/B1 0.2/R1 +flag:glass 0.2/P2 >z19 0.2/M1 >beacon"):
		return false
	_check(not game.travel("hub") and game.travel("vh"), "возврат к знакомой остановке")
	_check(game.topics("varn").is_empty() and not game.resolve("S2.1/V1"), "Варн ушёл из хаба")
	_check(game.dialogue_lines("S2.1/K2").all(func(line): return line.speaker != "varn"), "Крон отвечает без Варна")
	if not _walk(">z12 P2/K1 P2/B1 >vh"):
		return false
	_check(game.travel("beacon"), "обратный путь к маяку")
	_check(not game.receive("L2") and not game.receive("L1"), "наград нет на маяке")
	if not game.travel("vh") or not _walk(">port >song"): return false
	_check(game.receive("L2") and not game.receive("L2"), "награда преемницы единожды")
	_check(not game.set_pin("L2",12) and game.set_pin("L2",11), "последнее отверстие наруча")
	if not _walk(">port >lev"): return false
	_check(game.receive("L1") and not game.set_pin("L1",0), "стекло идёт в наплечник")
	var with_gifts := game.save_state()
	_check(game.set_pin("L2",-1) and game.restore_state(with_gifts) and game.pin_position("L2")==11, "наруч сохраняется")
	_check(game.lens_count()==1 and game.player_maximum()==27, "для кольца нужны ещё два стекла")
	var invalid := with_gifts.duplicate(true)
	invalid.gifts.L5 = 11
	_check(not game.restore_state(invalid) and game.save_state()==with_gifts, "невыданную награду загрузить нельзя")
	if not _walk(">port >vh") or not game.travel("beacon"): return false
	if not _walk(">camp 0.2/P3 S1.2/P1"):
		return false
	checkpoints.camp = game.save_state()
	if not _walk("S1.2/O1 S1.2/O2 >town S1.2/16 S1.2/P3 >garden"):
		return false
	_check(game.claim(3, "o") and not game.claim(3, "o"), "одна фактура")
	if not _walk("P4/P1 P4/W1 P4/W3 >z21 P4/K3 >garden P4/R1"):
		return false
	var vs: Array = game.blueprint().vertices
	vs[2] = "player-blue-first"
	_check(game.set_blueprint(vs, ["cron", "niche", "garden"], ""), "три усилителя на рёбрах и первый Синий")
	if not _walk(">town >iout S1.2/P5 >hub >z25 S2.2/P1 >hub >z06 S2.2/M1 >hub S2.2/J0"):
		return false
	checkpoints.hub = game.save_state()
	return true


func _siege() -> bool:
	if not game.restore_state(checkpoints.camp):
		return false
	if not _walk(">d03/entry >d03/A1 ! >d03/A2 ! >d03/A3 ! >gates S1.2/D1"):
		return false
	var gates := game.save_state()
	if not _walk(">market S1.2/S1 >z04 S1.2/K04 S1.2/S2 >market +flag:span_down"):
		return false
	_check(not game.go("town") and game.has_fact("item:Письмо"), "опущенный пролёт ещё не означает, что письмо передано")
	if not _walk(">gates S1.2/S4 >market S1.2/15 >town"):
		return false
	_check(game.has_fact("result:S1.2:s") and game.restore_state(gates), "путь через рынок")
	if not _walk("S1.2/G1 >camp +flag:invited >gates S1.2/G2 >parade S1.2/G3 S1.2/G4 >town S1.2/14"):
		return false
	_check(game.has_fact("result:S1.2:g") and not game.has_fact("result:S1.2:s"), "путь с процессией")
	return true


func _varn() -> bool:
	if not game.restore_state(checkpoints.hub):
		return false
	if not _walk(">d07/entry >d07/A1"):
		return false
	_check(not game.damage(30) and not game.defeat(), "тихую комнату нельзя проиграть")
	if not _walk("! >d07/A2 ! >d07/A3 ! >d07/pane >z10 P3/P4 +flag:answered >d07/pane >d07/talk P3/I1"):
		return false
	_check(game.dialogue_lines("P3/I1").size() == 2, "обращение Варна и половина клятвы")
	if not _walk(">d07/B6"):
		return false
	_check(not game.retreat() and not game.go("hub"), "нет бегства до поражения")
	if not _check(game.defeat() and game.retreat() and game.screen == "hub", "отступить от Варна"):
		return false
	if not _walk(">d07/pane >d07/talk"):
		return false
	_check(not game.resolve("P3/I1"), "интерлюдия однократна")
	if not _walk(">d07/B6 ! >d07/still P3/R1 >z40 P3/P5"):
		return false
	var gear := game.blueprint()
	_check(game.set_blueprint(gear.vertices, gear.edges, "varn"), "получен центральный усилитель")
	_check(game.has_fact("equipped:varn") and "v165" in game.active_states(), "вставка на чертеже")
	_check(not game.resolve("P3/P5"), "нет второго центрального усилителя")
	_check(game.restore_state(game.save_state()) and game.blueprint().center == "varn", "три ребра и центр сохраняются")
	return true


func _knights() -> bool:
	if not _check(game.restore_state(checkpoints.hub), "возврат к развилке у Тиу"):
		return false
	if not _walk(">war L5/P1 >d05/entry >d05/A1"):
		return false
	var initial := game.survivors()
	if not _check(initial.size() >= 2, "отряд живых лат"):
		return false
	var remaining := initial.slice(1)
	_check(not game.win_arena([initial[0], initial[0]]), "защита от дубля в отряде")
	if not _check(game.win_arena(remaining) and game.go("d05/A2") and game.retreat(), "частичное прохождение"):
		return false
	if not _walk(">d05/A1"):
		return false
	_check(game.defeat() and game.restore_state(game.save_state()) and game.retry(), "откат к составу на входе")
	_check(game.survivors() == remaining and not game.win_arena(initial), "выбывшие не возвращаются")
	if not _walk("! >d05/A2 ! >d05/A1"):
		return false
	_check(game.battle == "clear" and not game.win_arena(), "свободный обратный проход")
	_check(not game.has_fact("flag:posts_clear"), "не все отряды пройдены")
	if not _walk(">d05/A2 >d05/A3 ! >d05/A4 !"):
		return false
	_check(game.has_fact("flag:posts_clear") and game.has_fact("step:L5/B2"), "четыре опустевшие арены")
	return true


func _sluice() -> bool:
	if not game.restore_state(checkpoints.hub):
		return false
	if not _walk(">district >river L4/P1"):
		return false
	var river := game.save_state()
	if not _walk(">d04/entry L4/P2 >z07"):
		return false
	_check(not game.resolve("L4/K07") and "L4/K07" in game.available_bypasses(), "нет льна для ремонта")
	_check(game.resolve("L4/K07", true) and not game.resolve("L4/K07", true), "обход Ковырялкой единожды")
	_check(game.restore_state(game.save_state()) and game.has_fact("bypass:L4/K07"), "память об обходе")
	if not game.restore_state(river) or not _walk("pickup/o198 >d04/entry >z07"):
		return false
	_check(game.resolve("L4/K07", true) and game.restore_state(game.save_state()) and game.has_fact("item:Лён"), "обход сохраняет лён")
	if not game.restore_state(river) or not _walk("pickup/o198 >d04/entry L4/P2 >z07 L4/K07 >d04/entry"):
		return false
	_check(not game.has_fact("bypass:L4/K07") and not game.has_fact("item:Лён"), "лён израсходован")
	if not _walk(">d04/A1 ! >d04/A2 ! >d04/A3 ! >d04/A4 ! >d04/A5 ! >d04/deck L4/P3"):
		return false
	var deck := game.save_state()
	if not _walk(">red L4/G1 >z33 L4/G2 >red >d04/barge >d04/B8"):
		return false
	_check(game.has_fact("flag:water") and game.current_arena().fallback == "d04/barge", "верхняя точка возврата")
	if not _walk("! >d04/machine pickup/o217 >d04/mill L4/G4 >d04/machine L4/G5 >river L4/24"):
		return false
	_check(not game.has_fact("item:Синий маяк") and game.has_fact("flag:mounted"), "маяк остался у мельницы")
	if not game.restore_state(deck) or not _walk(">d04/A6 ! >d04/wall L4/S1 >d04/A7 ! >d04/B8"):
		return false
	_check(not game.has_fact("flag:water") and game.current_arena().fallback == "d04/deck", "нижняя точка возврата")
	return _walk("! >d04/plate L4/S2 L4/S3 >river L4/25")


func _crossings() -> bool:
	const ROUTES := {
		"W": ">harbor S2.2/W2 >roads S2.2/W3 >harbor S2.2/W4 >quay",
		"N": ">wharf S2.2/N1 >z27 S2.2/N2 >wharf >z28 S2.2/N3 >wharf >strait >wharf >z28 S2.2/N4 >wharf >quay",
		"E": ">pilots >z26 S2.2/E2 >pilots >line S2.2/E3 S2.2/E4 >pilots >quay",
	}
	for order in ["WNE", "WEN", "EWN", "ENW", "NEW", "NWE"]:
		awards.clear()
		if not game.restore_state(checkpoints.hub) or not _walk(">district >quay"):
			return false
		var second := false
		var before := game.map_notes()
		_check(game.journal_tasks().size() == 3 and before.has("N"), "три задачи в Журнале и Сближения на Карте")
		for i in order.length():
			var id: String = order[i]
			if not _walk(ROUTES[id]):
				return false
			_check(awards.size() == i + 1 and awards[i] == {"W":"s", "N":"o", "E":"g"}[id], "одно очко за дорогу " + id)
			second = second or id == "N"
			_check(game.has_fact("cross:" + id) and game.has_fact("item:Второй Синий") == second, order + " / " + id)
			_check(game.has_fact("step:S2.2/P3") == (i == 2), "только после трёх крестиков")
			_check(game.map_notes() == before and game.journal_tasks().filter(func(row): return row.closed).size() == i+1, "крестики только в Журнале")
		_check(game.journal_entries().filter(func(row): return row.text.begins_with("×")).size() == 3, "все три записи")
		_check(game.restore_state(game.save_state()), "все три дороги сохраняются " + order)
	checkpoints.quay = game.save_state()
	if not _walk(">district >hub >war L5/P1 >z34 L5/O1 >war L5/30 >district >z41"):
		return false
	_check(game.claim(5, "o") and not game.claim(5, "s"), "один путевой усилитель")
	if not _walk(">district >z41"):
		return false
	var vs: Array = game.blueprint().vertices
	_check(not game.set_blueprint(vs, ["cron", "o", ""], ""), "прибор на столе")
	_check(game.take_amplifier() and not game.take_amplifier(), "подбор после возвращения")
	_check(game.set_blueprint(vs, ["cron", "o", ""], ""), "собранный прибор на ребре")
	if not _walk(">district >quay >red 0.4/P1 0.4/P2 >quay >district >hub >z06 +flag:imprint 0.4/K1 >hub"):
		return false
	if not _walk(">district >river >quay 0.4/P3"):
		return false
	_check(game.travel("vh") and game.topics("kron").is_empty() and not game.resolve("S2.1/K1"), "Крон ушёл к Тиу")
	_check(game.travel("hub"), "назад на Синий")
	if not _walk("0.4/P4 0.4.4/P1 0.4.4/V0"):
		return false
	if not _walk(">district >road 0.4.4/P2 >start 0.4.4/P3 >line 0.4.4/P4 >z30 0.4.4/K42 S1.3/P1 >line"):
		return false
	_check(game.map_destinations().is_empty() and not game.go("pilots"), "рубеж закрывает возврат")
	checkpoints.line = game.save_state()
	return true


func _cathedral() -> bool:
	if not game.restore_state(checkpoints.quay):
		return false
	if not _walk(">district >cat L6/P1 >glass >z37 L6/K1 >glass >cat >d06/entry >d06/A1 ! >d06/A2 ! >d06/A3 !"):
		return false
	if not _walk(">d06/lift L6/P2 >d06/A4 ! >d06/A5 ! >d06/nest >z09 L6/K09"):
		return false
	var nest := game.save_state()
	if not _walk(">d06/nest >d06/outside L6/O1 L6/O2 >d06/down L6/O3 >cat L6/O4 L6/33"):
		return false
	_check(not game.has_fact("item:Осколки"), "Другой путь без подбора осколков")
	if not game.restore_state(nest) or not _walk("pickup/o250 >d06/nest"):
		return false
	if not _walk(">d06/A5 >d06/A4 >d06/lift >glass >z37 L6/M1 >glass >z38"):
		return false
	var arch := game.save_state()
	var before_order := game.score("s")
	awards.clear()
	if not _walk("L6/S1 >glass >z39 L6/S2"):
		return false
	_check(game.score("s")==before_order+1 and awards==["s"] and not game.has_fact("result:L6"),
			"за образцы уже есть очко, но до окончания дела ещё нужна форма")
	_check(game.restore_state(game.save_state()) and game.score("s")==before_order+1,
			"очки до завершения сохраняются")
	if not _walk(">glass >d06/lift >d06/A4 >d06/mould L6/S3 >cat L6/32"):
		return false
	_check(game.score("s")==before_order+1 and awards==["s"], "достройка и загрузка не удваивают очко")
	if not game.restore_state(arch):
		return false
	return _walk("L6/G1 >glass >d06/lift >d06/A4 >d06/A5 >d06/rose L6/G2 L6/G3 >cat L6/31")


func _finale() -> bool:
	for side in ["g", "s", "o"]:
		if not _check(game.restore_state(checkpoints.line), "выбор №42"):
			return false
		if side == "o":
			if not _walk(">start S1.3/O1 >d08/A9"):
				return false
			var aboard := game.save_state()
			_check(not game.has_fact("fight:o") and game.restore_state(aboard) and game.retreat(),"отложить старт после загрузки в лодке")
			_check(game.screen=="start" and game.go("line") and game.go("start") and game.go("d08/A9"),"вернуться от камня")
			_check(game.first_stroke() and not game.retreat() and not game.first_stroke(),"второй раз оттолкнуться нельзя")
			_check(game.restore_state(game.save_state()) and not game.retreat(),"загрузка после первого гребка")
			_check(not game.win_arena() and game.win_arena([], 3501), "время участка обязательно")
			if not _walk(">d08/A10"):
				return false
			_check(game.defeat() and game.retry() and game.race_time_cs() == 3501, "повтор участка")
			_check(game.win_arena([], 3100) and game.go("d08/A11") and game.win_arena([], 2409), "заезд")
			_check(game.race_time_cs() == 9010, "три участка с точностью до сотой")
			if not _walk(">start S1.3/23 S2.3/O1 S2.3/O2"):
				return false
		else:
			if not _walk(">d08/entry >d08/A1 ! >d08/A2 ! >d08/A3 ! >d08/entry >line >z30 S1.3/D1 >line >d08/entry"):
				return false
			_check(not game.go("d08/A4"), "по ID арены нельзя угадать сторону")
			if not _check(game.go("d08/A4", "gold" if side == "g" else "grey"), "войти на выбранный фронт"):
				return false
			if not _walk("! >d08/A5 ! >d08/A6 ! >d08/pause >d08/A7 ! >d08/B8 !"):
				return false
			if side == "g":
				if not _walk(">line S1.3/21 >z30 S2.3/G1 >line S2.3/G2"):
					return false
			elif not _walk(">bridge S1.3/22 S2.3/S1 S2.3/S2"):
				return false
		_check(game.has_fact("fight:" + side), "выбранный вариант №08")
		if not _walk(">d09/entry >d09/B1"):
			return false
		_check(game.defeat() and not game.retreat() and game.retry(), "финальный бой без выхода")
		if not _walk("! >d09/entry S2.3/" + side.to_upper() + "4 S2.3/P1"):
			return false
		_check(game.dialogue_lines("S2.3/P1").size() == 4, "обещание Крона за общим столом")
		if not _walk(">turn S2.3/P3 S2.4/R1"):
			return false
		if not _walk(">return S2.4/W1 S2.4/P1 S2.4/K1 S2.4/P2 S2.4/P3"):
			return false
		_check(game.restore_state(game.save_state()) and game.has_fact("flag:credits"), "титры " + side)
		_check(game.dialogue_lines("S2.4/K1", true).size() == 4, "нет вопроса о второй строке без разговора с Тиу")
		_check(game.available_exits().is_empty() and game.map_destinations().is_empty(), "финал")
		_collect()
	return true
