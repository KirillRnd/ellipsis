extends "res://tests/prologue_voyage_route.gd"
## --fixed-fps 30. Real mouse/keyboard through the shared UI; no story setters.
## chapter_handoff covers the real opening map and reloading during speech.
const Pilot := preload("res://tests/chapter_trial_input.gd").Driver
var h
var dialog_lines := 0
var monologues: Array[String] = []
var visited := {}
var covered := {}
var music: MusicDirector

func _track() -> void:
	if is_instance_valid(h) and not h.active_id.is_empty() and h.is_inside_tree():
		visited[h.active_id] = true
		covered[h.active_id] = true
var stopped := false

func _initialize() -> void:
	progress = root.get_node("Progress")
	progress.persistence_enabled = false
	music = root.get_node("Audio/MusicDirector")
	process_frame.connect(_track)
	_run.call_deferred()

func check(ok: bool, label: String) -> bool:
	if stopped: return false
	checks+=1
	if not ok:
		push_error("%s / %s / %s / %s" % [h.active_id,label,h.note,h.world.available_events()])
		stopped = true
		failures+=1
	return ok

func wait(n:=3) -> void:
	if stopped: return
	for i in n: await process_frame

func capture(label: String) -> void:
	if stopped or "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.resize(992,558,Image.INTERPOLATE_BILINEAR)
	var folder := "user://qa/violet"
	DirAccess.make_dir_recursive_absolute(folder)
	check(frame.save_jpg(folder.path_join(label+".jpg"),.74)==OK,label)

func mouse(p: Vector2, down: bool, button:=MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.global_position = p
	e.pressed = down
	e.button_index = button
	root.push_input(e,true)

func read_comment() -> void:
	if stopped or not h.inspecting(): return
	await finish_line(h.aside)
	if h.aside.is_typing(): await key(KEY_ENTER)
	await key(KEY_ENTER)
	check(not h.inspecting(),"read the observation before acting")

func key(k: Key) -> void:
	if stopped: return
	if k in [KEY_SPACE, KEY_E, KEY_ESCAPE]: await read_comment()
	for down in [true,false]:
		var e := InputEventKey.new()
		e.pressed = down
		e.keycode = k
		e.physical_keycode = k
		root.push_input(e,true)
	await wait(2)

func tap(pos: Vector2, button:=MOUSE_BUTTON_LEFT) -> void:
	if stopped: return
	await read_comment()
	await press_release(pos,button)

func press_release(pos: Vector2, button:=MOUSE_BUTTON_LEFT) -> void:
	mouse(pos,true,button)
	mouse(pos,false,button)
	await wait()

func click(x: float, y: float, target:="") -> void:
	if stopped: return
	var p := Vector2(x,y)
	if target!="": check(h.canvas.target_at(p)==target,"expected "+target+" at "+str(p)+" got "+h.canvas.target_at(p))
	await tap(h.art_space.to_global(p))

func drag(from: Vector2, to: Vector2, screen:=false) -> void:
	if stopped: return
	await read_comment()
	await drag_input(from,to,screen)

func drag_input(from: Vector2, to: Vector2, screen:=false) -> void:
	if not screen:
		from = h.art_space.to_global(from)
		to = h.art_space.to_global(to)
	mouse(from,true)
	for j in 4:
		var e := InputEventMouseMotion.new()
		e.position = from.lerp(to,(j+1)*.25)
		e.global_position = e.position
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(e,true)
		await wait(1)
	mouse(to,false)
	await wait()

func speak(topic:="") -> void:
	if stopped: return
	var t = h.speech
	var last_frame:=""
	for i in 140:
		if not t.visible: break
		if not t.intercut.is_empty() and t.intercut!=last_frame:
			last_frame=t.intercut
			await capture("watch-"+last_frame)
		if t._current.get("mark")=="S2.4/K1" and last_frame!="sitting":
			last_frame="sitting"
			await capture("hall-clasp")
		if t.cut_delay>0:
			await wait(2)
			continue
		if t._options.is_empty():
			await finish_line(t._overlay)
			if not t._overlay.is_typing():
				dialog_lines+=1
				var mark: String = t._current.mark
				if mark.begins_with("alone/"):
					var panel = t._overlay
					check(panel._left.is_visible_in_tree() and not panel._right.visible and t.participants.is_empty(), "один портрет " + mark)
					check(t._speaker=="Бесцветный" and panel._voice_event==&"dialogue.voice.colorless", "голос " + mark)
					if mark.begins_with("alone/L2/"):
						check(h.active_id=="beacon" and h.step("L2/P3") and not t.routes.heard("0.2/P1"), "второй корабль до разговора с Рахном")
						check(panel._left.position.x >= panel._surface.size.x * .5, "портрет не закрывает второй корабль")
					if t._index==0:
						if not check(mark not in monologues,"повтор монолога " + mark): return
						monologues.append(mark)
						await capture(mark.replace("/", "-"))
			await key(KEY_ENTER)
		else:
			var choice := -1
			for j in t._options.size():
				if t._options[j].key==topic: choice = j
			if not check(choice>=0,"no option "+topic+" "+str(t._options)): return
			topic = ""
			await tap(t._choice_rect(choice).get_center())
	check(not t.visible and topic=="","end conversation "+topic)
	await wait()

func door(to: String, point:=Vector2.ZERO, arrival:="") -> void:
	if stopped: return
	for r in h.model.room().routes:
		if r.to!=to: continue
		var p := point if point!=Vector2.ZERO else Vector2(r.pin[0],r.pin[1])
		# The same mouth can lead to battle or to the cleared hold. Likewise,
		# the sea is an Arena only on the solo crossing.
		if to in ["d01/A1","d01/A4","d02/A1","vout"]:
			var motion := InputEventMouseMotion.new()
			motion.position = h.art_space.to_global(p)
			motion.global_position = motion.position
			root.push_input(motion, true)
			await wait(10)
			var cursor: PhaseCursor = h.adventure.field_cursor()
			var side := &"T" if to=="vout" or arrival=="d01/hold" else &"arena"
			var degrees := float({"d01/A1":12, "d01/A4":36, "d02/A1":0, "vout":0}[to])
			check(cursor._needle.visible and cursor._side==side and cursor._fold==1.0,
					"transition to " + (arrival if arrival!="" else to))
			check(is_equal_approx(cursor._visual.rotation,deg_to_rad(degrees)), "arrow at "+to)
		await click(p.x,p.y,to)
		check(h.active_id==(to if arrival=="" else arrival),"move to "+to)
		await speak()
		return
	check(false,"no exit "+to)

func back() -> void:
	if stopped: return
	var parent: String = h.detail_return()
	await tap(SceneUiContract.DETAIL_BACK.get_center())
	check(h.active_id==parent,"return "+parent)
	await speak()

func place(x: float,y: float) -> void:
	if stopped: return
	await tap(h.art_space.to_global(Vector2(x,y)),MOUSE_BUTTON_RIGHT)
	await wait(16)

func shoot(frames:=92) -> void:
	await key(KEY_SPACE)
	await wait(frames)
	await speak()

func use_item(name_: String) -> void:
	if stopped: return
	await key(KEY_I)
	var items: Array = h.model.s.bag.duplicate()
	items.erase("Журнал")
	var i := items.find(name_)
	if not check(i>=0,"missing "+name_): return
	await tap(Vector2(245+(i%4)*121,195+floorf(i/4.0)*112))
	await tap(Vector2(844,605))
	check(h.armed==name_,"arm "+name_+" got "+h.armed)

func insert(item: String, pin: Vector2) -> void:
	if stopped: return
	await key(KEY_B)
	for card in h.settings._blueprint_modifier_card_entries:
		if str(card.entry.instance_id)==item:
			await drag(card.rect.get_center(),pin,true)
			break
	await key(KEY_ESCAPE)
	check(item in h.model.s.amp,"equipped "+item)

func start(route: String) -> void:
	stopped = false
	if continuous_profile:
		h=current_scene
		_track()
		if not check(h.active_id=="ferry","тот же берег после полёта"): return
	else:
		progress.reset_for_new_game(false)
		progress.unlock_map()
		progress.unlock_blueprint()
		progress.set_story_flag(&"prologue.completed")
		change_scene_to_file("res://scenes/Violet.tscn")
		await scene_changed
		h = current_scene
		await wait(5)
		check(h.note.is_empty(),"на берегу нет общей инструкции")
		await door("ferry")
	await click(881,485,"ferry.01")
	await speak()
	check(not h.model.has("Журнал"),"знакомство не даёт Журнал")
	var prior: String = h.note
	await key(KEY_J)
	check(h.overlay!="book" and h.note==prior,"клавиша Журнала до вручения ничего не меняет")
	match route:
		"g":
			await tap(h.art_space.to_global(Vector2(572,588)),MOUSE_BUTTON_RIGHT)
			await tap(h.art_space.to_global(Vector2(633,588)),MOUSE_BUTTON_RIGHT)
			check(h.waves.balls.size()==1,"cooldown between consecutive placements")
			await wait(16)
			await key(KEY_SPACE)
			await wait(40)
			check(h.waves.partial.has("ferry.02") and h.waves.feedback.has("ferry.02") and not h.step("S1.1/G1"),"одна волна освещает стекло, не запускает паром")
			check(not h.inspecting(),"видимый отклик стекла без дублирующей реплики")
			await capture("drive-one")
			await wait(48)
			check("дугу" in h.note,"после затухания первой волны Бесцветный предлагает дугу")
			await key(KEY_SPACE)
			await wait(88)
			check(not h.inspecting() and h.waves.partial.has("ferry.02"),"при повторе только отклик стекла")
			await place(787,566)
			await key(KEY_SPACE)
			for i in 90:
				if stopped or h.step("S1.1/G1"): break
				await process_frame
			await wait(10)
			check(h.step("S1.1/G1") and not h.speech.visible,"приёмник виден до ответа Рахна")
			await capture("drive-two")
			await wait(34)
			await speak()
		"s":
			await key(KEY_E)
			await click(729,484)
			await speak()
		"o":
			for i in 3:
				await click(881,485,"ferry.01")
				await speak()
	if not check(h.world.has_fact("result:S1.1:"+route),"ferry "+route): return
	if route!="o":
		check(not h.ui.has_node("PathPoint"), "до отплытия про очко не сообщаем")
		await click(881,485,"ferry.01")
		check(not h.speech.visible and "оба ждут меня" in h.note,"Рахн ждёт у парома")
		await key(KEY_E)
		await key(KEY_E)
		await click(881,485,"ferry.01")
		check(h.note.is_empty(),"мысль об ожидании не повторяется")
		await capture("boarding-"+route)
		await tap(h.art_space.to_global(h.canvas.ferry_rect().get_center()))
		await wait(24)
		await capture("crossing")
		if route=="g":
			var hud_menu: Button = h.settings._navigation_hud.menu_button
			check(hud_menu.is_visible_in_tree() and h.canvas.trip>0, "меню при переправе")
			await tap(hud_menu.get_global_rect().get_center())
			var trip: float = h.canvas.trip
			await wait(80)
			check(h.overlay=="menu" and h.canvas.trip==trip, "в меню переправа на паузе")
			await key(KEY_ESCAPE)
		await wait(58)
		check(h.speech.visible and not h.ui.has_node("PathPoint"), "пока говорит Рахн надписи нет")
		await speak()
	if not check(h.active_id=="shore" and h.model.s.bag.count("Журнал")==1,"Рахн вручил Журнал за помощь"): return
	for frame in 100:
		if h.journal_gift.is_active(): break
		await process_frame
	check(h.journal_gift.is_active() and not h.ui.has_node("PathPoint"), "сначала урок о Журнале")
	await capture("gift-"+route)
	await key(KEY_ENTER)
	await wait(3)
	var point := h.ui.get_node_or_null("PathPoint") as Label
	var path: String = {"g":"Золотой", "s":"Серый", "o":"Другой"}[route]
	check(point != null and point.is_visible_in_tree() and point.text == path + " путь  +1", "видно начисление " + path)
	await capture("shore-"+route)
	await key(KEY_J)
	if not check(h.overlay=="book" and h.pages.get_child(0).sections.size()==3,"три раздела Журнала"): return
	check(h.pages.get_child(0).sections[0].size()>0,"первое дело")
	await key(KEY_RIGHT)
	await key(KEY_RIGHT)
	await capture("journal-"+route)
	await key(KEY_ESCAPE)
	if route!="late":
		var detail: Array = {"g":[379,335,"shore.light"],"s":[437,562,"shore.loop"],"o":[68,403,"shore.boat"]}[route]
		await click(detail[0],detail[1],detail[2])
		check(not h.speech.visible,"осмотр последствий переправы")
	check(h.canvas.target_at(Vector2(557,276))!="vh","кладка вместо левого прохода")
	await door("vh",Vector2(873,214))
	if not check(h.step("S2.1/intro4"),"table"): return
	check(not h.Places.map_on_table(h.world),"сначала стол без Карты")
	check(h.canvas.target_at(Vector2(951,532))=="z11" and h.canvas.target_at(Vector2(848,578))=="","до просьбы Крона нажимается свиток, свободный край стола пуст")
	await capture("workshop")
	if route=="o":
		# No introductions beyond the four compulsory speeches, no workshop.
		await door("port")
		if continuous_profile and "solo" in OS.get_cmdline_user_args(): return
		await click(362,307,"o025")
		await speak()
		return
	if route=="g":
		await wait(90)
		check(not h.ui.has_node("PathPoint"), "уведомление исчезло")
		for person in [[300,321,"vh.02","Ирвель"],[969,354,"vh.03","Варн"]]:
			if full_read: break # Пробы отмены реплик относятся к отдельному прогону.
			await click(person[0],person[1],person[2])
			if not check(h.speech.visible and h.speech._partner==person[3],"разговор "+person[3]): return
			await capture("talk-"+person[2])
			await key(KEY_ESCAPE)
			await wait(6)
			check(h.canvas.target_at(Vector2(person[0],person[1]))==person[2],"возвращение "+person[3])
		await click(580,301,"vh.01")
		await speak("S2.1/K1")
		check(h.Places.map_on_table(h.world),"Крон попросил показать Карту")
		check(h.canvas.target_at(Vector2(848,578))=="z11","развёрнутый лист занимает край стола")
		await capture("unfolded")
	await click(580,301,"vh.01")
	await speak("S2.1/K3")
	if route=="g": await capture("bench-wide")
	await door("z01")
	await capture("bench-offer")
	await click(135,557,"o015")
	if route=="g":
		await capture("stand")
		check(h.inspecting() and not h.step("P1/K1"),"the pickup comment is on screen at the bench")
		await drag_input(Vector2(624,550),Vector2(640,310))
		check(not h.aside.is_typing() and not h.step("P1/K1"),"the comment takes the drag over the bench")
		await read_comment()
		await drag(Vector2(624,550),Vector2(640,310))
		await click(348,550)
		await drag(Vector2(348,550),Vector2(493,310))
		await click(906,550)
		await drag(Vector2(906,550),Vector2(787,310))
		await drag(Vector2(1110,550),Vector2(640,310))
		if not check(h.step("P1/K2"),"assembled"): return
		await place(546,310)
		await place(734,310)
		await shoot()
		if not check(h.step("P1/F1"),"first calibration"): return
		await capture("stand-measure")
		await drag(Vector2(597,310),Vector2(667,310))
		await capture("stand-aligned")
		await shoot()
		await capture("bench-ready")
		await back()
		check(h.canvas.target_at(Vector2(581,616))=="z01","вставка у ближнего края на общем плане")
		check(h.canvas.target_at(Vector2(754,470))=="z01","поднятый штырь на общем плане")
		await capture("bench-ready-wide")
		await click(581,616,"z01")
		await wait(6)
		await click(624,550,"o019")
		await speak()
		await insert("Вставка Крона",Vector2(307,289))
	await back()
	await door("z12")
	await capture("plate-closed")
	await place(461,217)
	await key(KEY_SPACE)
	await wait(18)
	await capture("plate-left")
	await wait(74)
	check(h.step("P2/F1") and not h.step("P2/K1"),"one edge only")
	await back()
	await door("z11")
	check(h.canvas.target_at(Vector2(816,213)) == "o021", "на том же поле листа видна вторая гавань")
	await capture("old_arch")
	await click(490,148,"o020")
	await speak()
	check("0.1/M1" in h.world.map_notes() and "0.2/M1" not in h.world.map_notes(), "обведена только гавань")
	await capture("harbour_ink")
	await back()
	check(not h.Places.map_on_table(h.world),"после сверки лист убран")
	check(h.step("0.1/M1") and h.canvas.target_at(Vector2(951,532))=="z11" and h.canvas.target_at(Vector2(848,578))=="","после сверки снова доступен только свиток")
	await door("port")
	await click(362,307,"o025")
	check(h.speech.visible and h.canvas.target_at(Vector2(362,307))!="o025","the speaker leaves the street")
	check(h.canvas.target_at(Vector2(597,495))=="o026","the cart stays on screen")
	await capture("porter-speaking")
	await speak()
	check(h.canvas.target_at(Vector2(362,307))=="o025","porter back at the handles")
	check(h.canvas.target_at(Vector2(653,384))=="","сквозь пустую тележку нельзя уйти в лавку")
	await click(597,495,"o026")
	check(not h.speech.visible,"cart inspection")

func _room(expected: String) -> bool:
	return check(h.active_id==expected,"expected "+expected)

func _fight() -> void:
	if stopped: return
	var trial = h.trial
	if not check(is_instance_valid(trial),"trial mounted"): return
	var id: String = h.active_id
	var pilot := Pilot.new(trial)
	var route: Array = {
		"d01/A1":[Vector2(1003,365)],
		"d01/A2":[Vector2(256,298),Vector2(457,298),Vector2(457,446),Vector2(686,446),Vector2(686,295),Vector2(1003,276)],
		"d01/A3":[Vector2(256,468),Vector2(489,468),Vector2(489,237),Vector2(722,237),Vector2(722,467),Vector2(1003,467)],
		"d01/A4":[Vector2(388,310),Vector2(723,303),Vector2(1003,458)]
	}.get(id,[])
	var target := 0
	var sites := [Vector2(350,370),Vector2(510,366),Vector2(680,374),Vector2(810,375)]
	var placed := 0
	var exposed := false
	for i in 2400:
		if not is_instance_valid(trial) or not trial._active or h.trial!=trial: break
		if i==38 and id in ["d01/A1","d01/A4"]: await capture(id.replace("/","-")+"-water")
		if id.begins_with("d02"):
			var b = trial.board
			if i==176: await capture(id.replace("/","-")+"-wind")
			if b.index < b.channel.size(): pilot.move(Vector2(b.channel[b.index],b.WATERLINE))
			if i==6: pilot.mouse(trial.player.position,MOUSE_BUTTON_LEFT,true)
		elif not route.is_empty():
			if trial.player.position.distance_to(route[target]) < 14: target=mini(route.size()-1,target+1)
			pilot.move(route[target])
		else:
			if trial.board.opening>=0 and not exposed:
				sites = [Vector2(456,367),Vector2(600,272),Vector2(708,367)]
				exposed = true
				placed = 0
			if placed<sites.size() and trial._placement<=0:
				pilot.click(sites[placed],MOUSE_BUTTON_RIGHT)
				placed+=1
				if i==0: pilot.mouse(Vector2(650,310),MOUSE_BUTTON_LEFT,true)
			if i==107: pilot.key(KEY_E,true)
			if i==109: pilot.key(KEY_E,false)
		await process_frame
	pilot.release()
	await wait(43)
	check(h.world.has_fact("clear:"+id),"won "+id)
	await speak()

func treasure(route: String, by_hand:=false) -> void:
	await door("stores")
	check(not h.canvas.exits.has("d01/hold") and h.canvas.target_at(Vector2(905,248))!="o038","no shortcut or loose weight on first visit")
	await capture("quay")
	await door("d01/entry")
	check(music.get_current_cue_id() == &"violet.shoal", "на отмели до боя")
	await door("d01/A1")
	var battle_music := music._active_player
	for i in 3:
		check(music.get_current_cue_id() == &"violet.maw" and battle_music == music._active_player, "три арены без перезапуска")
		await _fight()
	if not _room("d01/hold"): return
	check(music.get_current_cue_id() == &"violet.hold", "трюм")
	await place(573,410)
	await shoot()
	check(not h.canvas.exits.has("d01/gap") and h.world.has_fact("mark:boat"),"partial seals")
	check(not h.canvas.exits.has("z03") and h.canvas.target_at(Vector2(1100,565))=="o060","петля видна, бирка ещё не читается")
	if route=="s" and not by_hand:
		await door("d01/entry",Vector2(181,347))
		await door("d01/A1",Vector2(795,224),"d01/hold")
		check(h.world.has_fact("mark:boat"),"клеймо горит и по возвращении")
	await place(988,430)
	await shoot()
	var tag := InputEventMouseMotion.new()
	tag.position = h.art_space.to_global(Vector2(1114,569))
	tag.global_position = tag.position
	root.push_input(tag,true)
	await wait(4)
	check(h.canvas.look_at=="z03" and h.adventure.field_cursor()._opened and not h.canvas.focus.covers("z03"),"указатель раскрывается над стропом и биркой")
	await capture("hold-lit")
	if route=="g" or by_hand:
		await door("d01/gap",Vector2(1127,185))
		check(music.get_current_cue_id() == &"violet.breach", "пульс у пролома")
		await capture("gap-back")
		check(not h.canvas.exits.has("z03") and not h.canvas.exits.has("stores"),"у мембраны нет стропа")
		# The first comment about the heartbeat is printed over the way back.
		var line := Vector2(384,409)
		check(h.aside.is_typing() and h.aside._dialogue.get_global_rect().has_point(h.art_space.to_global(line)),
				"the heartbeat line overlaps the exit")
		check(h.canvas.target_at(line)=="d01/hold","the way back lies beneath the line")
		await press_release(h.art_space.to_global(line))
		check(h.active_id=="d01/gap" and h.inspecting() and h.aside._dialogue.visible_characters==-1,
				"one press reveals the whole comment before leaving")
		await press_release(h.art_space.to_global(line))
		check(h.active_id=="d01/gap" and not h.inspecting(),"closing the comment does not enter the hold")
		await door("d01/hold",Vector2(384,409))
	if route=="g":
		await door("d01/gap",Vector2(1127,185))
		await place(476,203)
		var device = h.adventure.resonance_field()._sources[0]
		var scale_x: float = device._sprite.global_scale.x / ResonatorVisualCatalog.world_scale(device._sprite.texture).x
		check(is_equal_approx(scale_x,SceneUiContract.STAGE_RECT.size.x / SceneUiContract.VIEW_RECT.size.x),"масштаб прибора как в трюме")
		await place(194,407)
		await shoot(80)
		await capture("one-knot")
		check(not h.step("L1/G1"),"one knot")
		check(h.waves.knot_seconds.has("o061") and not h.waves.knot_seconds.has("o062"),"светится только левый узел")
		check(not h.waves.traces.is_empty(),"у плёнки видно, где прошёл первый разряд")
		await place(743,390)
		await shoot(82)
		await capture("two-knots")
		check(h.step("L1/G1"),"both discharges")
		await wait(26)
		check(h.waves.traces.is_empty(),"след разряда исчезает")
		await capture("open")
		await door("d01/hold",Vector2(385,399))
		await door("d01/gap",Vector2(1127,185))
		check(h.step("L1/G1"),"проход к сердцу остаётся открытым")
		await door("d01/A4")
		battle_music = music._active_player
		await _fight()
		check(music.get_current_cue_id() == &"violet.vessels" and battle_music == music._active_player, "до сердца без перезапуска")
		await _fight()
		if not _room("d01/B6"): return
		check(music.get_current_cue_id() == &"violet.heart", "сердце")
		await capture("direct-heart")
		await _fight()
		check(music._motif_id == &"violet.victory" and music.get_current_cue_id() == &"violet.harbour", "победа на отмели")
		await capture("return")
		await door("stores")
		check(not h.canvas.exits.has("d01/hold"),"no sling after hunt")
		await capture("after-hunt")
		await door("breakwater")
		await capture("mole-clear")
		await door("stores")
		await door("port")
	else:
		check(not h.step("L1/G1") and (by_hand or not visited.has("d01/gap")),"к стропу без мембраны")
		await door("z03",Vector2(1114,569))
		await click(429,326,"o063.0")
		await click(830,326,"o063.1")
		await click(550,582,"o064")
		if by_hand:
			await click(342,620,"o065")
			await click(218,624,"o065.loop")
		else:
			await key(KEY_E)
			await click(141,523,"o066")
		if not check(h.step("L1/K03"),"cargo sling"): return
		check(h.world.has_fact("bypass:L1/K03")!=by_hand,"broken or untied")
		await back()
		if not _room("d01/hold"): return
		await door("stores",Vector2(1114,569))
		await capture("sling")
		check(h.canvas.target_at(Vector2(445,263))=="d01/hold","строп на крюке")
		check(h.canvas.target_at(Vector2(229,300))=="lev","видимый край лавки")
		if route=="o":
			check(not h.step("L1/P7") and not visited.has("z13"),"запись из трюма вместо сверки на берегу")
			await shares()
			return
		if not by_hand:
			await door("d01/hold",Vector2(445,263))
			await door("stores",Vector2(1114,569))
		check(h.canvas.target_at(Vector2(905,248))=="o038","weight held by the merchant")
		if by_hand: await click(905,248,"o038")
		else: await click(1131,237,"o034")
		await speak()
		check(h.step("L1/P10") and h.canvas.target_at(Vector2(905,248))!="o038","no second weight at the counter")
		await capture("hand-over")
		if by_hand:
			await door("port")
			await door("vh")
			await door("z01")
			await click(135,557,"o015")
			await back()
			await door("port")
			await door("stores")
		await door("z02")
		await click(983,562,"o049")
		await capture("balance-unloaded")
		await drag(Vector2(917,179),Vector2(718,142))
		await use_item("Мерная полоска")
		await click(810,228)
		check("Мерная полоска" not in h.model.s.bag,"полоска осталась в пазу")
		await drag(Vector2(810,228),Vector2(723,229))
		await capture("zero-balanced")
		await use_item("Гирька Ладьи")
		await click(113,489)
		check("Гирька Ладьи" not in h.model.s.bag,"гирька осталась на чаше")
		await drag(Vector2(708,133),Vector2(813,141))
		if not check(h.step("L1/K02"),"weighing"): return
		await back()
		await capture("level-balance")
		await door("z15")
		if by_hand:
			await key(KEY_E)
			await click(995,476,"o055")
			await speak()
			check(h.world.has_fact("bypass:L1/P11"),"break binding")
		else:
			await drag(Vector2(840,458),Vector2(1160,407))
			await click(150,224)
			await click(240,492)
			await click(625,368)
		check(h.step("L1/P11"),"thread")
		await back()
		await door("z02")
		check("Мерная полоска" not in h.model.s.bag and "Гирька Ладьи" not in h.model.s.bag,"после возврата обе вещи на весах")
		await click(113,489)
		check(h.model.s.bag.count("Гирька Ладьи")==1 and "Мерная полоска" not in h.model.s.bag,"с чаши снята одна гирька")
		await click(800,626,"o052")
		check(music._motif_id == &"violet.trade", "обмен у весов")
		await speak()
		await back()
		await door("port")
	check(h.world.has_fact("result:L1:"+route),"treasure "+route)

func ledger() -> void:
	await capture("street")
	await door("lev")
	await capture("shell-counter")
	await click(190,498,"o032")
	await speak()
	await door("stores")
	await click(1183,595,"o037")
	await door("z13")
	await click(291,257)
	for y in [331,266,398,456]: await click(753,y)
	if not check(h.step("L1/K11"),"cargo manifest"): return
	await back()
	await door("lev")
	await click(190,498,"o032")
	await speak()
	await door("stores")
	await door("breakwater")
	await place(879,381)
	await click(190,357,"offering")
	check(h.waves.balls.is_empty(),"на крупном плане своё поле")
	check(h.is_detail(),"с кораблика к парным видам")
	check(h.scene_ui.current_scene_id=="Фиолетовый диск","подпись диска на гравюрах")
	await click(630,118,"figurine")
	await capture("harbour-views")
	await place(757,223)
	await key(KEY_SPACE)
	for j in 55:
		if h.waves.feedback.has("o044"): break
		await process_frame
	check(h.waves.feedback.has("o044"),"эмаль на гравюре "+str(h.waves.targets))
	await wait(9)
	await capture("signal-eye")
	await back()
	check(h.scene_ui.current_scene_id=="Фиолетовый диск","подпись диска при возврате на волнолом")
	check(h.waves.balls.size()==1 and absf(h.waves.balls[0].p.x-879)<3,"приборы на волноломе остались на месте")
	await click(146,518,"votive")
	check(h.is_detail(),"с гравюры к парным видам")
	check(h.waves.balls.size()==1 and absf(h.waves.balls[0].p.x-757)<3,"прибор у гравюр остался на месте")
	await click(454,424,"o044.0")
	await click(454,424,"o044.0")
	check(not h.step("L1/P7"),"compare two different views")
	await click(1032,424,"o044.1")
	await speak()
	check(h.step("L1/P7"),"same island")
	await back()
	await door("stores")
	await shares()

func shares() -> void:
	await door("lev")
	await door("z14")
	check("L1/P8" in h.world.available_events(),"есть сведения для общей книги")
	for p in [Vector2(1204,201),Vector2(300,272),Vector2(300,398),Vector2(1232,344),Vector2(300,205),Vector2(300,334),
			Vector2(759,224),Vector2(956,356),Vector2(836,520),Vector2(830,497)]:
		await click(p.x,p.y)
	await speak()
	if not check(h.step("L1/P9"),"receipt"): return
	await back()
	await door("stores")
	await use_item("Расписка")
	await click(1131,237,"o034")
	check(music._motif_id == &"violet.discovery", "расчёты расписками")
	await speak()
	check(h.step("L1/09"),"payment")
	await door("port")

func tab_exits(label: String) -> void:
	if stopped: return
	for down in [true,false]:
		var e := InputEventKey.new()
		e.pressed = down
		e.keycode = KEY_TAB
		e.physical_keycode = KEY_TAB
		root.push_input(e,true)
		await wait(3)
		check(h.canvas.hint==down,"Tab "+label)
		if down: await capture(label+"-tab")

func sea(route: String) -> void:
	if h.world.has_fact("result:L1"):
		await click(653,384,"o026")
		check(not h.speech.visible and "целый мешок" in h.note,"inspect grain "+route)
		check(h.canvas.target_at(Vector2(362,307))=="o025","Разносчик вернулся к гружёной тележке")
	await capture("paid-"+route)
	if route=="g": await tab_exits("street")
	await door("song")
	if stopped: return
	await capture("harbour")
	await tab_exits("pier")
	# Walk on board before solving L2. The mooring prevents sailing, not boarding.
	await door("d02/entry",Vector2(688,374))
	if stopped: return
	check(h.canvas.target_at(Vector2(853,306))=="sea","sea not yet open")
	check(h.canvas.target_at(Vector2(732,205))=="o293.blue","синяя башня слева")
	check(h.canvas.target_at(Vector2(1068,205))=="o293.violet","фиолетовая башня справа")
	check(h.canvas.target_at(Vector2(852,370))=="sea","чистая вода между отражениями")
	await click(853,306,"sea")
	check("швартов" in h.note.to_lower(),"explain the physical obstacle")
	await capture("still-tied")
	await door("song",Vector2(51,258))
	match route:
		"g":
			await click(121,404,"o067")
			await speak()
			await click(330,356,"o068")
			await speak()
			await door("port")
			await click(981,313,"o027")
			await speak()
			await door("song")
			await click(330,356,"o068")
			await speak("L2/G3")
			await place(709,334)
			await key(KEY_SPACE)
			for tick in 78:
				if h.waves.feedback.has("o069") and h.waves.feedback.has("o070") and h.waves.feedback.has("o071"): break
				await process_frame
			await wait(4)
			check(h.view.outcome=="" and not h.speech.visible and h.waves.feedback.has("o069"),"вспышка до смены рисунка")
			check(h.step("L2/11") and not h.canvas.exits.has("z16") and not h.canvas.exits.has("z17"),"исход закреплён уже во время вспышки")
			await capture("eyes")
			check(music._motif_id == &"violet.answer", "песня начинается у глаз")
			await wait(45)
			check(h.speech.visible,"песня после вспышки")
			await speak()
			check(h.step("L2/11"),"three eyes")
			check(h.waves.balls.is_empty() and h.waves.rays.is_empty(),"apparatus stays at the old viewpoint")
		"s":
			if h.world.has_fact("result:L1"):
				await click(825,630,"o073")
				await wait(34)
				check("снесло" not in h.note,"поплавок ещё на месте")
				await capture("cork")
				await wait(42)
				check("снесло" in h.note,"мысль появляется на третьей волне")
			await door("z16",Vector2(757,461))
			await capture("pier-notches")
			await drag(Vector2(442,586),Vector2(640,586))
			check(h.step("L2/K1"),"на причале зарубки совмещены")
			await capture("pier-lined")
			await back()
			await door("z17",Vector2(1080,536))
			await capture("boat-notches")
			for i in 180:
				if stopped or h.view.clock>=1.98: break
				await process_frame
			await capture("boat-lined")
			await click(640,595 if h.world.has_fact("result:L1") else 326,"o077")
			await speak()
			await back()
			check(h.step("L2/12"),"headlands")
			check(music._motif_id == &"violet.discovery", "найден створ")
		"o":
			await click(573,533,"o075")
			await speak()
			check(h.step("L2/O1"),"cast off")
	if stopped: return
	if route=="o":
		await click(573,533,"mooring")
		var away := InputEventMouseMotion.new()
		away.position = h.art_space.to_global(Vector2(801,374))
		away.global_position = away.position
		root.push_input(away,true)
		await wait(5)
		check(not h.canvas.focus.covers("mooring"),"bollard highlight cleared over water")
	await capture("song-"+route)
	check(h.canvas.target_at(Vector2(573,533))=="mooring","empty bollard "+route)
	check(h.canvas.base.resource_path.ends_with("/cast_off.png"),"untied on land "+route)
	await door("d02/entry",Vector2(688,374))
	if stopped: return
	check(h.canvas.base.resource_path.ends_with("/ready.png"),"untied on ship "+route)
	check(h.canvas.target_at(Vector2(829,494))=="o294","tiller is not an exit")
	await capture("stern-"+route)
	await tab_exits("stern-"+route)
	if route!="o":
		await click(351,454,"o068")
		await speak()
	if route=="o":
		await door("d02/A1",Vector2(853,306))
		var offshore := music._active_player
		for i in 3:
			check(music._active_player == offshore and music.get_current_cue_id() == h.snd.OPEN_SEA, "единая тема моря")
			await _fight()
	else:
		await door("vout",Vector2(853,306))
		if route=="g":
			await tap(h.settings._navigation_hud.menu_button.get_global_rect().get_center())
			var skip := h.pages.find_child("TrialAction",true,false) as Button
			check(h.overlay=="menu" and skip!=null and skip.text=="Пропустить","меню открывается без пропуска перехода")
			await key(KEY_ESCAPE)
			check(h.overlay=="" and h.active_id=="vout", "вернулись к песне")
		await wait(610)
		await speak()
	check(h.active_id=="beacon" and h.world.has_fact("result:L2:"+route),"reach beacon "+route)

func light(late:=false) -> void:
	await capture("light")
	var hatch := Vector2(425,431)
	check(not h.canvas.exits.has("z18") and h.canvas.target_at(hatch)!="z18","балласт ещё далеко")
	if late:
		await click(212,636,"o085")
		check(h.actions.pulling and h.inspecting(),"picking up the chain starts a comment")
		await press_release(h.art_space.to_global(Vector2(736,604)))
		check(h.actions.pulling and not h.step("0.2/K1"),"releasing over the post while reading cannot secure the chain")
		await click(736,604,"o085.post")
	else:
		await drag(Vector2(212,636),Vector2(736,604))
	await speak()
	check(h.step("0.2/K1") and h.canvas.exits.has("z18") and h.canvas.target_at(hatch)=="z18","цепь на тумбе, балласт доступен")
	await door("z18")
	if late:
		await key(KEY_E)
		await click(924,518,"o093")
		await wait(20)
		check(not h.speech.visible and h.world.has_fact("bypass:0.2/K2"),"пробоина видна до реплики")
		await capture("breach")
		await read_comment()
		await wait(42)
		await speak()
		check(h.world.has_fact("bypass:0.2/K2"),"breach ballast")
	else:
		await click(455,185,"o092")
		await wait(18)
		await capture("ballast-turn")
		await back()
		await capture("ballast-far")
		await door("z18")
		await click(455,185,"o092")
		await click(824,185,"o091")
		await wait(18)
		await capture("ballast-low")
	await back()
	await click(631,458,"o086")
	await capture("take-blue")
	var original: Dictionary = h.world.blueprint()
	var before: Array = h.waves.prepared_ids.duplicate()
	await click(631,458,"o087")
	check(music._motif_id == &"violet.first_blue", "голос при извлечении Синего")
	await speak()
	if not check(h.world.has_fact("item:Первый Синий"), "Синий извлечён из фонаря"): return
	if not check(h.world.blueprint()==original, "подбор не меняет Чертёж"): return
	if not check(h.waves.prepared_ids==before, "подбор не меняет очередь на поле"): return
	await key(KEY_B)
	var spare: Array = h.settings._blueprint_card_entries
	if not check(spare.size()==1 and spare[0].entry.instance_id==&"player-blue-first", "Синий лежит рядом с Чертежом"): return
	if late:
		await key(KEY_ESCAPE)
		if not check(h.world.blueprint()==original, "можно пока оставить Синий в запасе"): return
		await key(KEY_B)
		spare = h.settings._blueprint_card_entries
	await drag(spare[0].rect.get_center(),Vector2(564,442),true)
	await key(KEY_ESCAPE)
	if not check(h.model.s.tri==["Ф","Ф","С"] and h.world.has_fact("equipped:player-blue-first"),
			"Синий на выбранной игроком вершине"): return
	if not check(h.waves.prepared_ids[2]==&"player-blue-first", "Синий в очереди на поле"): return
	if late: await place(325,155)
	else: await place(747,333)
	await place(343,366)
	await place(967,333)
	await shoot()
	if late:
		check(h.world.has_fact("flag:glass") and not h.step("0.2/P2"),"blue alone lights glass, not reflector")
		await place(747,333)
		await shoot()
	if not check(h.step("0.2/P2"),"signal"): return
	await capture("answer")
	await door("z19")
	check(h.canvas.target_at(Vector2(706,505))=="o094.2","третья башня видна на правом краю ряда")
	await click(203,478,"o094.0")
	check(not h.step("0.2/M1"),"wrong tower")
	await click(458,504,"o094.1")
	check(h.step("0.2/M1"),"identified tower")
	check("0.2/M1" in h.world.map_notes(), "отметка башни на личной Карте")
	await capture("signal_ink")
	await back()
	await read_comment()
	await click(1160,455,"o084")
	check(h.speech.visible and h.speech._current.get("mark")=="letter", "просьба Рахна после опознания башни")
	check(music._motif_id == &"violet.rahn", "тема Рахна во время просьбы, звучит "+str(music._motif_id))
	await speak()
	check(h.voice.routes.heard("letter"), "предложение прозвучало")
	if "solo" in OS.get_cmdline_user_args(): return
	await key(KEY_M)
	if stopped: return
	var chart = h.settings._chapter_map
	check(h.settings._document_sheet.texture == chart.Notes.sheet(), "в личной Карте сохранились рисунки с обоих крупных планов")
	await capture("chart_ink")
	await tap(chart._center("violet"))
	await speak()
	if not _room("vh"): return
	if late:
		check(not h.world.has_fact("result:L1") and h.step("L1/X1"),"open local quest after voyage")
		await key(KEY_B)
		var cards = h.settings._blueprint_card_entries
		if not check(cards.size()==1,"spare violet"): return
		await drag(cards[0].rect.get_center(),Vector2(564,442),true)
		await key(KEY_ESCAPE)
		if not check(h.model.s.tri==["Ф","Ф","Ф"],"restore violet loadout"): return
		await door("port")
		await treasure("s",true)
		await door("vh")
		await key(KEY_B)
		await drag(h.settings._blueprint_card_entries[0].rect.get_center(),Vector2(564,442),true)
		await key(KEY_ESCAPE)
		check(h.model.s.tri==["Ф","Ф","С"],"restore first blue")
	await door("z12")
	if h.waves.balls.is_empty(): await place(461,217)
	await place(635,142)
	await place(831,213)
	await shoot()
	if not check(h.step("P2/K1"),"both receivers"): return
	await wait(38)
	await capture("open-plate")
	await click(640,461,"o024")
	check(h.step("P2/B1"),"second amplifier")
	check(h.canvas.target_at(Vector2(640,461))=="","пустая полка")
	await capture("plate-empty")
	await insert("Вставка из ниши",Vector2(392,443))
	await back()
	await capture("workshop-return")
	await key(KEY_J)
	await key(KEY_RIGHT)
	await key(KEY_RIGHT)
	var journal = h.pages.get_child(0)
	var recorded := 0
	for i in 3:
		var record: Dictionary = journal.sections[2][i]
		check(record.score==h.world.score(["g","s","o"][i]),"journal score "+str(i))
		recorded+=record.score
	check(recorded==3,"all decisions recorded")
	await capture("decisions-"+h.model.s.results.song)
	await key(KEY_ESCAPE)
	await door("port")
	await door("song")
	if stopped: return
	var outcome: String = h.model.s.results.song
	await capture("return-"+outcome)
	check(music._motif == null and music.get_current_cue_id() == &"violet.pier", "при возвращении развязка не повторяется")
	await click(330,356,"o068")
	await speak()
	check(h.world.received("L2") and h.world.pin_position("L2")==-1, "преемница вернулась и отдала застёжку")
	await click(330,356,"o068")
	await speak()
	check(h.inventory().items.count("Застёжка кормчей")==1, "застёжка в единственном экземпляре")
	await tab_exits("return-"+outcome)
	var evidence: Array = {"11":[465,278,"chorus"],"12":[856,663,"copies"],"13":[799,332,"fleet"]}[outcome]
	await click(evidence[0],evidence[1],evidence[2])
	await door("d02/entry",Vector2(688,374))
	check(not h.canvas.exits.has("vout") and not h.canvas.exits.has("d02/A1"),"no repeat voyage")
	await door("song")
	await door("breakwater")
	await tab_exits("mole-"+outcome)
	await door("stores")
	await capture("store-"+h.model.s.results.lev)
	if h.step("L1/08"): await click(355,560,"cargo.trade")
	if h.step("L1/09"): await click(910,600,"cargo.notes")
	await door("d01/entry")
	await capture("shoal-"+h.model.s.results.lev)
	if h.step("L1/09"): await click(1065,475,"shoal.guard")
	await door("stores")
	await door("lev")
	await capture("shop-"+h.model.s.results.lev)
	await click(677,287,"o030")
	await speak()
	check(h.world.received("L1") and h.world.lens_count()==1, "стекло при возвращении к купцу")
	await keepsakes()
	if h.step("L1/09"): await click(971,482,"cargo.notes")
	await door("port")
	await door("vh")
	check(h.canvas.target_at(Vector2(969,354))!="vh.03","Варн ушёл без невидимой области")
	await key(KEY_M)
	await tap(chart._center("indigo"))
	await speak()
	check(h.active_id=="beacon","map home again")

func keepsakes() -> void:
	if stopped: return
	await key(KEY_I)
	var i: int = h.inventory().items.find("Застёжка кормчей")
	if not check(i>=0,"застёжка в сумке"): return
	await tap(Vector2(245+(i%4)*121,195+floorf(i/4.0)*112))
	await tap(Vector2(844,605))
	await capture("keepsakes-choose")
	var hole := Vector2(165,60) + preload("res://scripts/chapter/r26/KeepsakePage.gd").socket_center(0)
	await tap(hole)
	check(h.world.pin_position("L2")==0, "застегнуть на наруче")
	await capture("keepsakes")
	await tap(hole)
	check(h.world.pin_position("L2")==-1, "снять с наруча")
	await tap(hole)
	check(h.world.pin_position("L2")==0, "снова надеть")
	await key(KEY_ESCAPE)

func _run() -> void:
	for route in ["g","s","o","cargo","late"]:
		var subset := OS.get_cmdline_user_args()
		if subset.has("--capture"): subset.remove_at(subset.find("--capture"))
		if not subset.is_empty() and route not in subset: continue
		print("Journey ",route)
		visited.clear()
		monologues.clear()
		if route=="cargo":
			await start("o")
			await treasure("o")
			await sea("o")
			await light()
		elif route=="late":
			await start("o")
			await sea("s")
			await light(true)
		else:
			await start(route)
			if route=="o": await ledger()
			else: await treasure(route)
			await sea(route)
			await light()
		print("Journey ",route," ",h.active_id," ",h.model.s.results," ",h.model.s.amp)
		var path: String = "o" if route=="cargo" else route
		var expected := ["alone/L1/"+path, "alone/L2/"+path] if route!="late" else ["alone/L2/s", "alone/L1/s"]
		if not stopped: check(monologues==expected,"монологи за прохождение " + str(monologues))
		if route=="late":
			check(h.step("P2/B1") and h.world.score("s")==2 and h.world.score("o")==1,"late and mixed")
		elif not stopped: check(h.step("P2/B1") and h.world.score("o" if route=="cargo" else route)==3,"finish "+route)
		print("Screens ",route," ",visited.size()," ",visited.keys())
		if route=="s" and not stopped: check(not visited.has("d01/gap") and not visited.has("d01/A4"),"Серый путь без пролома и сердца")
		if route=="o" and subset.is_empty() and not stopped:
			var segment: Array = h.model.data.rooms.keys().filter(func(id):return h.world.data.screens[id].disc==0 or id in ["beacon","z18","z19"])
			var missing: Array = segment.filter(func(id):return not covered.has(id))
			print("Reachability ",covered.size(),"/",segment.size()," missed ",missing)
			check(missing.is_empty(),"unreached screens "+str(missing))
		unload_current_scene()
		await process_frame
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	for i in 14:
		OS.delay_msec(10)
		await process_frame
	print("violet_journey: %d checks, %d lines, %d failures" % [checks,dialog_lines,failures])
	quit(1 if failures>0 else 0)
