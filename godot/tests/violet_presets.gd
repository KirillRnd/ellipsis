extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/violet_presets.gd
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
	if _presets() != true:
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
	for id in w.data.screens:
		if w.data.screens[id].disc == 0:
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


func _inspect(id: String) -> void:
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
		"song":[[121,404,"o067"],[330,356,"o068"],[537,372,"o069"],[876,407,"o070"],[728,164,"o071"],[573,533,"o075"]],
		"breakwater":[[126,520,"votive"],[179,285,"offering"],[347,229,"o043.blue"],[566,223,"o043.violet"]],
		"d01/hold":[[182,349,"d01/entry"],[1110,574,"o060"]],
		"d01/gap":[[382,416,"d01/hold"],[226,316,"o059"]],
		"z03":[[429,326,"o063.0"],[830,326,"o063.1"]],
		"beacon":[[937,302,"o088"],[833,302,"o089"]],
	}
	if id=="shore":
		_check(c.target_at(Vector2(545,288))!="vh" and c.target_at(Vector2(871,249))=="vh","один проход справа под парус")
	for p in samples.get(id,[]):
		await _hover(h.art_space.to_global(Vector2(p[0],p[1])))
		_check(c.look_at==p[2],id+" hover "+str(p)+" got "+c.look_at)
		if p[2] not in c.exits: _check(c.focus.covers(p[2]),id+" outline "+str(p))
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
			_check(cursor._needle.visible and cursor._side==StringName(route.side),id+" bearing to "+route.to)
			if id=="vh" and route.to=="port":
				_check(cursor._side==&"TR","подъём вправо в порт")
			await _capture("go-"+id+"-"+route.to)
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

func _catalogue() -> bool:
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
	await _key(KEY_ENTER)
	if not _check(current_scene.scene_file_path == Presets.SCENE and current_scene.active_id == "bank", "r26 via catalogue"): return false
	for id in Presets.IDS:
		var selection := {"id": "r26:" + id, "mode": "action", "group": "r26"}
		if not _check(preview.launch(selection), "launch " + id): return false
		for i in 9: await process_frame
		if not _check(current_scene.active_id == Presets.screen(id), "open " + id): return false
		var title: String = current_scene.world.data.screens[Presets.screen(id)].title
		_check(current_scene.ui.location(Presets.screen(id)) == title, "подпись в игре " + id)
		await _capture(id)
		if current_scene.world.battle != "" or id == "vout":
			_check(is_instance_valid(current_scene.trial), "actual trial " + id)
		else:
			_check(current_scene.view.base != null and current_scene.view.sight != null, "painted view " + id)
			await _inspect(id)
	for variant in [1,2,3]:
		for id in ["port","stores","lev","d01/entry","breakwater","song"]:
			var options := {"id":"r26:"+id,"mode":"after","variant":variant,"group":"r26"}
			if not _check(preview.launch(options),"preview "+id): return false
			for i in 9: await process_frame
			var h = current_scene
			var event := "L2/"+str(10+variant) if id=="song" else "L1/0"+str(6+variant)
			if not _check(h.active_id==id and h.step(event), event+" completed "+id): return false
			if h.speech.visible: await _key(KEY_ESCAPE)
			for i in 5: await process_frame
			if id == "port":
				_check(h.canvas.target_at(Vector2(589,362))=="o026","grain in preview")
			elif id=="breakwater":
				_check(h.canvas.base.resource_path.ends_with("/breakwater.png"),"same towers after "+event)
				_check(h.canvas.target_at(Vector2(566,223))=="o043.violet","tower remains after "+event)
			elif id=="song":
				_check(h.canvas.target_at(Vector2(688,374))=="d02/entry","board after "+event)
				_check(h.canvas.target_at(Vector2(573,533))=="mooring","next mooring after "+event)
				_check(h.canvas.target_at(Vector2(330,356))=="o068","pilot back on land "+event)
				_check(h.canvas.base.resource_path.ends_with(["","/chorus.png","/sights.png","/fleet.png"][variant]),"pier "+event)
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
	# Keep the catalogue's original final entry for the F5 retry test.
	if not _check(preview.launch({"id":"r26:z12-return","mode":"action","group":"r26"}),"return to plate"): return false
	for i in 9: await process_frame
	var previous := current_scene.get_instance_id()
	await _key(KEY_F5)
	_check(current_scene.get_instance_id() != previous and current_scene.active_id == "z12", "retry")
	_check(current_scene.world.has_fact("item:Первый Синий"), "return with Blue")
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
