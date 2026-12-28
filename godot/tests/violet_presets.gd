extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/violet_presets.gd
## -- --rooms=stores,breakwater [--capture] opens only these lab entries.
## No quest walkthrough is needed to check art, pointing or local navigation.
const Presets := preload("res://scripts/developer/VioletPresets.gd")
const World := preload("res://scripts/chapter/r26/ChapterR26.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, label: String) -> bool:
	checks += 1
	if not cond:
		failures += 1
		push_error(label)
	return cond


func _run() -> void:
	var selected: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--rooms="): continue
		for place in arg.trim_prefix("--rooms=").split(","):
			if _check(place in Presets.IDS, "unknown preset "+place) and place not in selected:
				selected.append(place)
	if failures:
		quit(1)
		return
	if not selected.is_empty():
		if await _catalogue(selected) != true: _check(false, "scene check aborted")
	elif _presets() != true:
		_check(false, "presets aborted")
	elif not "--presets" in OS.get_cmdline_user_args() and await _catalogue() != true:
		_check(false, "catalogue aborted")
	print("r26 catalogue: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)


func _presets() -> bool:
	var w := World.new()
	if not _check(w.load_data(), "r26"): return false
	var art: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/art.json"))
	var titles := {}
	var quests: Array = w.data.quests.values().map(func(q):return q.title)
	for id in Presets.IDS:
		var place: String = Presets.screen(id)
		if titles.has(place): continue
		var title: String = w.data.screens[place].title
		_check(not title.is_empty() and title not in quests, "название места и задания совпали " + place)
		_check(title not in titles.values(), "повтор названия " + title)
		titles[place] = title
	var catalogue := Presets.catalogue()
	_check(catalogue.size() == Presets.IDS.size(), "all preview entries")
	_check(Presets.thumbnail("r26:ferry", art.backgrounds).resource_path == "res://chapter/changes/empty.png", "preview uses the wide ferry pier")
	for id in w.data.screens:
		_check(id in Presets.IDS, "missing " + id)
	for row in catalogue:
		if not _check(Presets.thumbnail(row.id, art.backgrounds) != null, "thumbnail " + row.id): return false
		for variant in 5:
			for mode in ["entry", "after"]:
				if mode == "after" and row.id.trim_prefix("r26:") not in Presets.AFTER: continue
				var preset := Presets.snapshot(row.id, variant, mode)
				var label := "%s %s %d" % [row.id, mode, variant]
				if not _check(not preset.is_empty() and w.restore_state(preset.world), "load " + label):
					return false
				_check(w.screen == Presets.screen(row.id), "screen " + label)
				_check(w.has_fact("item:Журнал")==w.has_fact("visited:shore"),"Журнал на берегу "+label)
				if mode == "after" and row.id == "r26:song":
					_check(w.has_fact("step:L2/P3") and w.has_fact("result:L2:"+["g","g","s","o","s"][variant]),"arrival before return "+label)
				if mode == "after" and row.id in ["r26:lev","r26:port","r26:stores","r26:breakwater","r26:d01/entry"]:
					var path: String = ["g","g","s","o","o"][variant]
					_check(w.has_fact("result:L1:"+path),"port outcome "+label)
				if row.id == "r26:z12-return":
					_check(w.has_fact("item:Первый Синий") and w.has_fact("equipped:player-blue-first"), "blue " + label)
				if row.id == "r26:z02":
					_check("L1/K02" in w.available_events(), "scale " + label)
				if row.id == "r26:z14":
					_check("L1/P8" in w.available_events(), "book " + label)
	return true


func _key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.pressed = down
		e.keycode = k
		e.physical_keycode = k
		root.push_input(e, true)
		await process_frame
	for i in 7: await process_frame


# Keep pointing at the same spot throughout the hover sample. Native mouse
# motion can otherwise replace the synthetic event before the next draw.
func _hover(at: Vector2) -> void:
	for i in 4:
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		root.push_input(motion,true)
		await process_frame


func _inspect_tab(id: String) -> void:
	var c = current_scene.canvas
	await _hover(Vector2(24,60))
	for down in [true,false]:
		var tab := InputEventKey.new()
		tab.keycode = KEY_TAB
		tab.physical_keycode = KEY_TAB
		tab.pressed = down
		root.push_input(tab,true)
		for i in 3: await process_frame
		if not down:
			_check(not c.hint and c.hint_points.is_empty(), id+" clears markers")
			continue
		_check(c.hint and (not c.hint_points.is_empty() or not c.exits.is_empty() or c.host.is_detail()), id+" Tab marks objects")
		for point in c.hint_points:
			_check(c.target_at(c.hint_points[point]) == point, id+" clickable marker "+point)
			_check(not c.focus.covers(point), id+" Tab alone must not outline "+point)
		for point in c.observations:
			_check(c.hint_points.has(point), id+" missing inspection on Tab "+point)
			_check(not c.exits.has(point.trim_prefix("look/")), id+" open and closed at once "+point)
		for route in c.rm.routes:
			if route.to in c.exits:
				_check(c.hint_points.has(route.to) == (route.side == "Z"), id+" circle or arrow "+route.to)
		if id in ["z12","z12-return"]:
			_check(not c.hint_points.has("o024"), "closed plate hides reward")
		if id == "z15":
			_check(not c.hint_points.has("o053.good") and not c.hint_points.has("o053.bad"), "no cloth answer before comparison")
		await _capture(id+"-exits")


func _inspect(id: String) -> void:
	if id in ["bridge","d07/talk"]:
		var line: String = "P3/I1" if id=="d07/talk" else "S1.3/22"
		_check(current_scene.speech.visible and current_scene.speech._current.get("mark")==line, id+" вход в сцену с первой реплики")
		return
	await _inspect_tab(id)
	var h = current_scene
	var c = h.canvas
	# Check the actual cursor plus the underlying silhouette in the finished
	# drawing. In particular the cart and its owner share no click or glow.
	var samples := {
		"ferry":[[881,485,"ferry.01"],[667,588,"ferry.02"]],
		"vh":[[580,301,"vh.01"],[300,321,"vh.02"],[969,354,"vh.03"],[474,52,"vh.06"],[222,206,"vh.tower"],[133,532,"vh.cups"],[412,616,"z01"]],
		"shore":[[244,412,"shore.01"],[952,396,"shore.02"]],
		"z01":[[249,291,"o018.glass"],[998,285,"o018.pin"]],
		"z12":[[461,326,"o022"],[822,326,"o023"]],
		"port":[[362,307,"o025"],[597,495,"o026"],[981,313,"o027"],[227,244,"o029"],[201,415,"o028"]],
		"stores":[[1131,237,"o034"],[1183,595,"o037"],[748,632,"o040"],[227,596,"o035"],[60,613,"o036"],[82,229,"z15"],[1018,608,"z13"],[783,378,"z02"],[1041,434,"z02"]],
		"lev":[[700,270,"o030"],[190,498,"o032"],[1183,381,"o031"]],
		"song":[[121,404,"o067"],[330,356,"o068"],[535,373,"o069"],[879,391,"o070"],[739,158,"o071"],[573,533,"o075"]],
		"breakwater":[[126,520,"votive"],[190,357,"offering"],[166,401,"offering"],[520,226,"o043.blue"],[982,223,"o043.violet"]],
		"d02/entry":[[1154,311,"lighter"]],
		"d01/hold":[[182,349,"d01/entry"],[1110,574,"o060"]],
		"d01/gap":[[382,416,"d01/hold"],[226,316,"o059"]],
		"z03":[[429,326,"o063.0"],[830,326,"o063.1"],[550,582,"o064"]],
		"beacon":[[946,333,"o088"],[857,333,"o089"]],
	}
	if id=="shore":
		_check(c.target_at(Vector2(545,288))!="vh" and c.target_at(Vector2(871,249))=="vh","один проход справа под парус")
	if id=="vh":
		var portrait := h.speech._face("Ирвель") as AtlasTexture
		var irvel: Array = c.Workshop.COMPANY.filter(func(actor): return actor[1]=="irvel").front()
		_check(portrait != null and portrait.atlas == irvel[2] and portrait.region == irvel[3], "один Ирвель на сцене и в беседе")
		_check(c.target_at(Vector2(343,154))=="vh.02" and c.target_at(Vector2(343,469))!="vh.02", "шлем и край стола")
		# A stale smaller mip can reveal the boots despite correct hit testing.
		var mask: Image = c.focus._regions["actor/irvel"].get_image()
		if mask.get_mipmap_count() >= 3:
			var data := mask.get_data().slice(mask.get_mipmap_offset(2), mask.get_mipmap_offset(3))
			var mip := Image.create_from_data(mask.get_width() >> 2, mask.get_height() >> 2, false, mask.get_format(), data)
			_check(mip.get_used_rect().end.y < mip.get_height() * .9, "на столе нет контура ног Ирвеля")
	for p in samples.get(id,[]):
		await _hover(h.art_space.to_global(Vector2(p[0],p[1])))
		_check(c.look_at==p[2],id+" hover "+str(p)+" got "+c.look_at)
		if p[2] in ["o030","o034","o068"]:
			_check(not c.contact.is_empty() and not h.inspecting(),"наведение узнаёт НПС без подписи "+id)
		if p[2] not in c.exits:
			var person: bool = c.is_person(p[2])
			_check(c.focus.covers(p[2])==person,id+" NPC outline "+str(p))
			_check(h.adventure.field_cursor()._opened!=person,id+" cursor "+str(p))
		if id=="port": _check((c.contact=="Разносчик")==(p[2]=="o025"),"actor vs cart")
	for door in c.rm.routes:
		if not door.to in c.exits: continue
		var pin := Vector2(door.pin[0],door.pin[1])
		var hit: String = c.target_at(pin)
		_check(hit==door.to,id+" centre to "+door.to+" got "+hit)
	if id in ["shore","vh","port","stores","lev","breakwater","song","d01/entry","d01/hold","d01/gap","d02/entry"]:
		for route in c.rm.routes:
			if route.side=="Z" or not route.to in c.exits: continue
			await _hover(h.art_space.to_global(Vector2(route.pin[0],route.pin[1])))
			var cursor = h.adventure.field_cursor()
			var arena: bool = route.to in ["d01/A1","d01/A4","d02/A1"] and route.to not in h.model.s.cleared
			var side := &"arena" if arena else StringName(route.side)
			_check(cursor._needle.visible and cursor._side==side,id+" transition type to "+route.to)
			if cursor._fold < 1.0:
				await create_timer(PhaseCursor.FOLD_TIME).timeout
			_check(cursor._fold == 1.0 and is_equal_approx(cursor._visual.rotation,PhaseCursor.route_bearing(route)),id+" bearing to "+route.to)
			if id=="vh" and route.to=="port":
				_check(cursor._side==&"TR","подъём вправо в порт")
			await _capture("go-"+id+"-"+route.to)
	if id in ["port","song","stores","breakwater","d02/entry"]:
		await _harbour(id)
	if id not in ["vh","port","lev","stores","breakwater"]: return
	var targets: Dictionary = h.waves.targets
	for receiver in targets:
		var data: Array = targets[receiver]
		var point: Vector2 = h.art_space.to_global(Vector2(data[0]+102,data[1]+32))
		for down in [true,false]:
			var mouse := InputEventMouseButton.new()
			mouse.position = point
			mouse.global_position = point
			mouse.button_index = MOUSE_BUTTON_RIGHT
			mouse.pressed = down
			root.push_input(mouse,true)
		await _key(KEY_SPACE)
		var flashed := false
		for j in 55:
			if receiver in h.waves.feedback:
				flashed = true
				break
			await process_frame
		_check(flashed,"micro "+receiver)
		_check(not h.speech.visible and h.active_id==id,"no forced scene "+receiver)
		for j in 17: await process_frame
		await _capture("micro-"+receiver)
		for j in 18: await process_frame
		await _read_observation()

func _read_observation() -> void:
	if not current_scene.inspecting(): return
	if current_scene.aside.is_typing(): await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	_check(not current_scene.inspecting(),"прочитать комментарий перед следующим действием")

func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var p: Vector2 = current_scene.art_space.to_global(at)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.pressed = down
		e.button_index = button
		root.push_input(e,true)
	for j in 10: await process_frame


func _pier_walk(c) -> void:
	for p in [Vector2(811,529),Vector2(879,448),Vector2(1055,372),Vector2(1100,346)]:
		_check(c.target_at(p)=="breakwater","настил и обход справа "+str(p))
	for p in [Vector2(829,391),Vector2(932,416),Vector2(979,365),Vector2(943,316),Vector2(780,402)]:
		_check(c.target_at(p)!="breakwater","нет прохода сквозь камень или по воде "+str(p))
	_check(c.target_at(Vector2(879,391))=="o070","глаз на стенке малого причала")


func _harbour(id: String) -> void:
	var h = current_scene
	var c = h.canvas
	if id=="stores":
		_check(c.target_at(Vector2(472,362))=="d01/entry","отдельная лодка к отмели")
		_check(c.target_at(Vector2(705,355))=="breakwater","ящики у склада")
		_check(c.target_at(Vector2(573,435))=="breakwater","канат грузовой лодки")
	elif id=="breakwater":
		_check(c.target_at(Vector2(179,285))=="","камень над нишей")
		_check(c.target_at(Vector2(260,494))=="votive","правая гравюра малого причала")
		_check(c.target_at(Vector2(457,414))=="stores","за дальнее кольцо к складу")
		_check(c.target_at(Vector2(360,518))=="stores","за ближнее кольцо к складу")
		_check(c.target_at(Vector2(692,517))=="stores","тупой нос грузовой лодки")
	elif id=="port":
		_check(c.target_at(Vector2(653,384))=="","просвет между прутьями не ведёт в лавку")
		_check(c.target_at(Vector2(731,406))=="","просвет в задней стенке не ведёт на склад")
		_check(c.target_at(Vector2(1255,445))=="song","правая кромка улицы")
		_check(c.target_at(Vector2(1152,321))=="song","под навесы у пристани")
	elif id=="song":
		var seated := h.speech._face("Преемница") as AtlasTexture
		_check(seated != null and seated.atlas == c.Harbour.SUCCESSOR, "на пристани в разговоре та же Преемница с чашкой")
		_check(c.target_at(Vector2(904,472))=="z16" and c.target_at(Vector2(757,461))=="z16","обе зарубки")
		_pier_walk(c)
		await _click(Vector2(709,334),MOUSE_BUTTON_RIGHT)
		await _key(KEY_SPACE)
		for j in 65:
			if h.waves.feedback.has_all(["o069","o070","o071"]): break
			await process_frame
		_check(h.waves.feedback.has_all(["o069","o070","o071"]),"одна волна проходит через три глаза")
		_check("Все три разом!" in h.note,"глаза отозвались одновременно без песни")
		await _capture("pier-eyes")
	elif id=="d02/entry":
		_check(h.speech._face("Преемница") == c.Harbour.HELM, "портрет Преемницы на корабле у руля")
		await _click(Vector2(1154,311))
		_check(h.active_id==id and "за ящиками" in h.note,"осмотр с корабля без отплытия")
		await _read_observation()
		_check(not h.inspecting() and h.active_id==id,"закрытие монолога оставляет на корабле")
		await _click(Vector2(51,258))
		if not _check(h.active_id=="song" and c.base.resource_path.ends_with("/cast_off.png"),"пристань со снятым швартовом"): return
		_pier_walk(c)
		await _hover(Vector2(24,60))
		await _capture("pier-loose")
		await _click(Vector2(688,374))
		_check(h.active_id==id and c.base.resource_path.ends_with("/ready.png"),"вернуться на отвязанный корабль")


func _cargo_trip() -> bool:
	var h = current_scene
	for stop in [[704,351,"breakwater"],[705,504,"stores"]]:
		await _click(Vector2(stop[0],stop[1]))
		if not _check(h.active_id==stop[2] and not is_instance_valid(h.trial) and not h.speech.visible,
				"грузовая лодка → "+stop[2]): return false
	return true


func _catalogue(selected: Array[String] = []) -> bool:
	var progress := root.get_node("Progress") as ProgressState
	var preview := root.get_node("ScenePreview")
	progress.persistence_enabled = false
	var saved := progress.serialize()
	if change_scene_to_file(preview.LAB) != OK: return false
	await scene_changed
	await _key(KEY_F6)
	await _key(KEY_RIGHT)
	var catalogue = current_scene.find_child("SceneCatalog", true, false)
	if not _check(catalogue != null and catalogue._group == "r26", "r26 section"): return false
	await _capture("catalogue")
	if selected.is_empty():
		await _key(KEY_ENTER)
		if not _check(current_scene.scene_file_path == Presets.SCENE and current_scene.active_id == "bank", "r26 via catalogue"): return false
	for id in Presets.IDS:
		if not selected.is_empty() and id not in selected: continue
		var selection := {"id": "r26:" + id, "mode": "action", "group": "r26"}
		if not _check(preview.launch(selection), "launch " + id): return false
		for i in 9: await process_frame
		if not _check(current_scene.active_id == Presets.screen(id), "open " + id): return false
		var title: String = current_scene.world.data.screens[Presets.screen(id)].title
		_check(current_scene.ui.location(Presets.screen(id)) == title, "подпись в игре " + id)
		if "--capture" in OS.get_cmdline_user_args(): await _hover(Vector2(24,60))
		await _capture(id)
		if current_scene.world.battle != "" or id == "vout":
			_check(is_instance_valid(current_scene.trial), "actual trial " + id)
		else:
			_check(current_scene.view.base != null and current_scene.view.sight != null, "painted view " + id)
			var outside: bool = id in ["bank","ferry","shore","port","lev","stores","breakwater","song","d02/entry",
				"beacon","camp","d03/entry","gates","town","market","parade","garden","races","iout",
				"hub","district","quay","pilots","harbor","roads","wharf","strait","red","line","road","start",
				"river","d04/mill","d04/barge","d08/entry","d08/pause","cat","d06/rose","d06/nest","turn","return"]
			_check(current_scene.view._landscape.visible == outside, "просвет неба " + id)
			await _inspect(id)
			if id=="stores" and await _cargo_trip()!=true: return false
			if id=="breakwater":
				if not _check(preview.launch({"id":"r26:breakwater","mode":"action","variant":3,"group":"r26"}),"Разносчик у мола"): return false
				for j in 9: await process_frame
				var dock = current_scene.canvas
				_check(dock.target_at(Vector2(1032,454))=="o045","Разносчик на каменном молу")
				_check(dock.target_at(Vector2(704,458))=="stores","Разносчик не заслоняет лодку")
				await _hover(Vector2(24,60))
				await _capture("mole-porter")
				await _click(Vector2(190,357))
				_check(current_scene.is_detail() and dock.exits.is_empty(),"модель открывает гравюры, лодка скрыта")
				await _click(current_scene.art_space.to_local(SceneUiContract.DETAIL_BACK.get_center()))
				_check(not current_scene.is_detail() and dock.target_at(Vector2(704,458))=="stores","лодка доступна после осмотра")
	for variant in [1,2,3]:
		for id in ["port","stores","lev","d01/entry","breakwater","song"]:
			if not selected.is_empty() and id not in selected: continue
			var options := {"id":"r26:"+id,"mode":"after","variant":variant,"group":"r26"}
			if not _check(preview.launch(options),"preview "+id): return false
			for i in 9: await process_frame
			var h = current_scene
			var event := "L2/"+str(10+variant) if id=="song" else "L1/0"+str(6+variant)
			if not _check(h.active_id==id and h.step(event), event+" completed "+id): return false
			if id in ["lev","song"]:
				var sky = h.canvas._landscape
				_check(sky.visible and sky.texture == h.canvas.base, "небо на новой основе "+event)
			if h.speech.visible: await _key(KEY_ESCAPE)
			for i in 5: await process_frame
			if id == "port":
				_check(h.canvas.target_at(Vector2(653,384))=="o026","зерно за прутьями тележки")
				_check(h.canvas.target_at(Vector2(645,188))=="lev","мешки оставляют вход в лавку свободным")
			elif id=="breakwater":
				_check(h.canvas.base.resource_path.ends_with("/breakwater.png"),"same towers after "+event)
				_check(h.canvas.target_at(Vector2(982,223))=="o043.violet","tower remains after "+event)
			elif id=="song":
				_pier_walk(h.canvas)
				_check(h.canvas.target_at(Vector2(688,374))=="d02/entry","board after "+event)
				_check(h.canvas.target_at(Vector2(573,533))=="mooring","next mooring after "+event)
				_check(h.canvas.target_at(Vector2(330,356))=="o068","pilot back on land "+event)
				var marks: Array = [[],[465,278,"chorus"],[856,663,"copies"],[799,332,"fleet"]][variant]
				_check(h.canvas.target_at(Vector2(marks[0],marks[1]))==marks[2],"видимое последствие "+event)
				_check(h.canvas.base.resource_path.ends_with(["","/chorus.png","/sights.png","/fleet.png"][variant]),"pier "+event)
			elif id=="d01/entry":
				_check("d01/A1" not in h.canvas.exits, "пасть закрыта после "+event)
			elif id=="stores":
				_check("d01/hold" not in h.canvas.exits and h.canvas.target_at(Vector2(905,248))!="o038","no shortcut or new weight in preview")
			for route in h.canvas.rm.routes:
				if not route.to in h.canvas.exits: continue
				var pin := Vector2(route.pin[0],route.pin[1])
				_check(h.canvas.target_at(pin)==route.to,event+" "+id+" to "+route.to+" got "+h.canvas.target_at(pin))
			var park := InputEventMouseMotion.new()
			park.position = Vector2(26,35)
			park.global_position = park.position
			root.push_input(park,true)
			for i in 3: await process_frame
			await _capture(id+"-after-"+str(variant))
	if selected.is_empty():
		if not _check(preview.launch({"id":"r26:z12-return","mode":"action","group":"r26"}),"return to plate"): return false
		for i in 9: await process_frame
	var retry: String = current_scene.active_id
	var previous := current_scene.get_instance_id()
	await _key(KEY_F5)
	_check(current_scene.get_instance_id() != previous and current_scene.active_id == retry, "retry")
	if selected.is_empty(): _check(retry=="z12" and current_scene.world.has_fact("item:Первый Синий"), "return with Blue")
	await _key(KEY_F6)
	_check(not preview.active and current_scene.scene_file_path == preview.LAB, "return to lab")
	_check(progress.serialize() == saved and not progress.persistence_enabled, "original profile unchanged")
	unload_current_scene()
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	for i in 16:
		OS.delay_msec(10)
		await process_frame
	return true


func _capture(id: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.resize(992, 558, Image.INTERPOLATE_BILINEAR)
	var folder := "user://qa/violet"
	DirAccess.make_dir_recursive_absolute(folder)
	_check(frame.save_jpg(folder.path_join(id.replace("/", "-") + ".jpg"), 0.72) == OK, "capture " + id)
