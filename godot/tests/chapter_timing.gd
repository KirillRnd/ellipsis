extends "res://tests/chapter_front_input.gd"

## tools/godot.cmd --path godot --windowed --resolution 1280x720 --disable-vsync --fixed-fps 60 --script res://tests/chapter_timing.gd -- --label=before b8-g b8-s b8-gear
## --reference включает прежнее отсечение на CPU. По умолчанию 360 кадров,
## --frames=2400 для целого боя с Рахном. Игровая частота для сравнений 60.
## --capture пишет JPEG на тех же кадрах отдельным прогоном. Результаты в
## user://qa/timing/<label>. --headless проверяет симуляцию, без рендера.
## --compare=before проверяет покадровое совпадение с сохранённой серией.
## Через каждые 30 кадров отдельно записываем память и счётчик отрисовки.
## Игровой шаг фиксирован. Время настоящего кадра идёт по монотонным часам,
## а не по delta, время между frame_pre_draw и frame_post_draw не равно GPU.
const CASES := ["training","astarim","d01","d04","varn","attack","race","knight",
	"b8-g","b8-s","b8-stone","b8-gear","click","hold"]
const Preset := preload("res://scripts/developer/VoyagePresets.gd")
const Voyage := preload("res://scenes/PrologueVoyage.tscn")
const Race := preload("res://scripts/chapter/r26/combat/RaceTrial.gd")
const River := preload("res://scripts/chapter/r26/combat/RiverCourse.gd")
const Whale := preload("res://scripts/chapter/r26/Leviathan.gd")
var folder := "user://qa/timing/"
var config := {}
var photos := false
var limit := 360
var reference := false


## Для другого эпизода создать Probe, вызвать attach после подгрузки,
## снимать frame() после каждого await process_frame, закончить detach().
## field необязателен. Детали контакта и распорядок ввода пишет сам эпизод.
class Probe:
	const Front := preload("res://scripts/chapter/r26/combat/FrontField.gd")
	var rows: Array[Dictionary] = []
	var first := {}
	var gameplay := []
	var started := 0
	var predraw := 0
	var submitted := 0
	var field: ArenaResonanceField
	var _previous := false
	var _last_shot := -1

	func _pre() -> void: predraw = Time.get_ticks_usec()
	func _post() -> void: submitted = Time.get_ticks_usec()

	func attach(source: ArenaResonanceField = null) -> void:
		field = source
		if field:
			_previous = field.collect_timings
			field.collect_timings = true
		RenderingServer.frame_pre_draw.connect(_pre)
		RenderingServer.frame_post_draw.connect(_post)
		started = Time.get_ticks_usec()

	func frame() -> Dictionary:
		var now := Time.get_ticks_usec()
		var row := {"index":rows.size(), "frame":now-started}
		if rows.size()%30==0:
			row.static_bytes = OS.get_static_memory_usage()
			row.video_bytes = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
			row.draw_calls = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		if predraw>started and submitted>=predraw:
			row.cpu = predraw-started
			row.render = submitted-predraw
			row.other = now-submitted
		started = now
		if is_instance_valid(field):
			var snap: Dictionary = field._snapshot
			row.merge(field.last_timings_usec)
			row.geometry = snap.get("geometry_usec",0)
			row.zones = snap.get("safe_zone_usec",0)
			row.fronts = DeveloperResonanceGeometry.last_profile.get("wave_usec",0)
			row.contacts = snap.get("resonance_count",0)
			row.holes = snap.safe_zones.size()
			row.waves = field._runtime.waves.size()
			row.commands = field._render_commands.size()
			if field is Front and not field.cutouts._boundaries.is_empty():
				row.commands += 1
				row.rims = field.cutouts._boundaries.size()
			if field is Front and field.streaks.visible:
				row.commands += 1
			row.effects = {}
			for kind in snap.groups_by_type:
				row.effects[kind] = snap.groups_by_type[kind].size()
				if not first.has(kind): first[kind] = row.index
			for wave in field._runtime.waves:
				if wave.owner!=&"player" or wave.volley_index<=_last_shot: continue
				_last_shot = wave.volley_index
				gameplay.append([row.index,"shot",_last_shot])
		rows.append(row)
		return row

	func detach() -> void:
		RenderingServer.frame_pre_draw.disconnect(_pre)
		RenderingServer.frame_post_draw.disconnect(_post)
		if is_instance_valid(field): field.collect_timings = _previous

	func summary() -> Dictionary:
		var totals := {}
		for key in ["frame","cpu","render","other","simulate","geometry","zones","snapshot","render_model","fronts","damage","waves","contacts","commands","tiles","rims","static_bytes","video_bytes","draw_calls"]:
			var values: Array[int] = []
			var peak := 0
			var index := 0
			var sum := 0
			for row in rows:
				if not row.has(key): continue
				var n := int(row[key])
				values.append(n)
				sum += n
				if n>peak:
					peak = n
					index = row.index
			if values.is_empty(): continue
			values.sort()
			var count := values.size()
			totals[key] = {"avg":roundi(float(sum)/count),"p50":values[ceili(.5*count)-1],
				"p95":values[ceili(.95*count)-1],"p99":values[ceili(.99*count)-1],"max":peak,"peak":index}
		totals.over_60hz = rows.filter(func(r): return r.frame>16667).size()
		return totals

	func write(path:String, conditions:Dictionary, progress:Dictionary) -> Error:
		var report := {"conditions":conditions,"progress":progress,"first":first,"usec":summary(),
				"events":gameplay,"frames":rows}
		var file := FileAccess.open(path,FileAccess.WRITE)
		if not file: return FileAccess.get_open_error()
		file.store_string(JSON.stringify(report))
		file.close()
		print(path.get_file()," / ",rows.size()," frames, ",report.usec.over_60hz," over 16.67 ms, time us ",report.usec.frame)
		return OK


func _compare(key:String, previous:String) -> bool:
	var filename := key+".json"
	var first := "user://qa/timing/".path_join(previous).path_join(filename)
	var second := folder.path_join(filename)
	if not _check(FileAccess.file_exists(first) and FileAccess.file_exists(second),key+" обе серии"): return false
	var a: Variant = JSON.parse_string(FileAccess.get_file_as_string(first))
	var b: Variant = JSON.parse_string(FileAccess.get_file_as_string(second))
	if not _check(a is Dictionary and b is Dictionary and a.has("frames") and b.has("frames"),key+" формат"): return false
	if not _check(a.frames.size()==b.frames.size(),key+" число кадров"): return false
	for tick in a.frames.size():
		var before:Dictionary = a.frames[tick]
		var after:Dictionary = b.frames[tick]
		for label in ["hero","enemy","troops","contacts","effects","beat","waves","gate","placed","holes"]:
			if before.get(label) != after.get(label):
				return _check(false,"%s кадр %d: %s %s → %s" % [key,tick,label,before.get(label),after.get(label)])
	if not _check(a.events==b.events,key+" порядок попаданий и ввода"): return false
	print(key," matched ",a.frames.size()," frames. p95 us ",a.usec.frame.p95," -> ",b.usec.frame.p95)
	return true


func _photo(label:String) -> void:
	if not photos: return
	var image := root.get_texture().get_image()
	image.resize(992,558,Image.INTERPOLATE_BILINEAR)
	_check(image.save_jpg(folder.path_join(label+".jpg"),.74)==OK,label)


func _rahn(key:String) -> void:
	print("Episode ",key)
	world.new_game()
	world._s.facts["fight:s" if key=="b8-s" else "fight:g"] = true
	var ids: Array = world.blueprint().vertices
	var gear := key=="b8-gear"
	ids[2] = "player-blue-first"
	var edges := ["cron","niche","garden"] if gear else ["","",""]
	if key=="b8-stone":
		ids[1] = "player-blue-second"
		edges = ["cron","niche",""]
	for fact in ["item:Первый Синий","item:Второй Синий","item:Ребро · полоса","item:Ребро · отражение","item:Ребро · повтор","item:Центр · возврат волн"]:
		world._s.facts[fact] = true
	if not _check(world.set_blueprint(ids,edges,"varn" if gear else ""),"раскладка"): return
	var t0 := Time.get_ticks_usec()
	_enter("d08/B8")
	trial.field.pixel_mask = not reference
	trial.field.cache_fronts = not reference
	trial.field.inlay.glass_mesh = not reference
	var entered := Time.get_ticks_usec()
	await process_frame
	await process_frame
	var progress := {"enter_us":entered-t0,"ready_us":Time.get_ticks_usec()-t0,"kit":world.blueprint()}
	var probe := Probe.new()
	probe.attach(trial.field)
	var b = trial.board
	var hp := Vector2i(trial.player.hit_points,b.chief.hp)
	var cursor := trial.field.cursor
	var points := [Vector2(558,287),Vector2(759,326),Vector2(603,425)]
	var turn := 0
	for tick in limit:
		if tick%56==0:
			driver.click(points[turn%3],MOUSE_BUTTON_RIGHT)
			turn += 1
		if tick==2: driver.mouse(Vector2(681,350),MOUSE_BUTTON_LEFT,true)
		var beat := trial.clock.beat()
		driver.move(Vector2(336+cos(beat)*109,355+sin(beat)*79))
		await process_frame
		var row := probe.frame()
		row.tiles = trial.field.inlay._gold.size()
		row.shapes = trial.field.inlay._shapes.size()
		row.hero = trial.player.hit_points
		row.enemy = b.chief.hp
		row.beat = trial.clock.beat()
		if tick%240==0: print(key," frame ",tick," beat ",row.beat," boss ",row.enemy," step ",row.frame," model ",row.get("render_model",0))
		var after := Vector2i(row.hero,row.enemy)
		if after!=hp:
			probe.gameplay.append([tick,"damage",after.x,after.y])
			hp = after
		if trial.field.cursor!=cursor:
			cursor = trial.field.cursor
			probe.gameplay.append([tick,"put",cursor])
		if photos and tick in [98,173,229,343,569]:
			_photo(key+"-"+str(tick))
		if not trial._active: break
	probe.detach()
	driver.release()
	progress.seconds = trial.clock.elapsed_seconds
	progress.hp = [hp.x,hp.y]
	progress.won = driver.won
	progress.volley = b.chief.shots
	progress.break_at = b.break_at
	progress.marks = b.chief.marks.keys()
	_check(not probe.rows.is_empty() and (not trial._active or probe.rows.size()==limit),"длительность")
	if b.break_at>=0.0 and b.golden and limit>=roundi(b.break_at*50.)+350:
		_check(driver.won and b.shielding and b.chief.hp==0,"Рыцарь перехватил Рахна")
	_check(probe.write(folder.path_join(key+".json"),config,progress)==OK,"метрики")


func _run() -> void:
	root.get_node("SceneUI").hide()
	root.add_child(snd)
	var args := OS.get_cmdline_user_args()
	var label := "last"
	var previous := ""
	for arg in args:
		if arg.begins_with("--label="): label = arg.trim_prefix("--label=").validate_filename()
		if arg.begins_with("--compare="): previous = arg.trim_prefix("--compare=").validate_filename()
		if arg.begins_with("--frames="): limit = clampi(int(arg.trim_prefix("--frames=")),1,4800)
	if label in ["",".",".."]: label = "last"
	if previous in [".","..",label]:
		push_error("Для сравнения нужна другая серия")
		quit(1)
		return
	folder = folder.path_join(label)
	photos = "--capture" in args and DisplayServer.get_name()!="headless"
	reference = "--reference" in args
	config = {"engine":Engine.get_version_info().string,"cpu":OS.get_processor_name(),
			"adapter":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),
			"resolution":str(root.size),"step":1./60.,"captures":photos,"args":OS.get_cmdline_args(),
			"bpm":60./GameplayMetronome.T,"reference":reference,"limit":limit}
	print("TIMING ",config)
	if _check(world.load_data(),"данные") and _check(DirAccess.make_dir_recursive_absolute(folder)==OK,"каталог"):
		for key in CASES:
			if CASES.any(func(k): return k in args) and key not in args: continue
			if key.begins_with("b8-"): await _rahn(key)
			elif key in ["training","astarim"]: await _voyage(key)
			else: await _arena(key)
			if not previous.is_empty():
				_compare(key, previous)
			if trial:
				trial.free()
				trial = null
			await process_frame
	snd.stop_all()
	root.get_node("Audio").stop_music(0.)
	root.get_node("Audio").stop_all_sfx()
	for i in 16:
		OS.delay_msec(10)
		await process_frame
	snd.free()
	print("Chapter timing: ",checks," checks, ",failures," failures.")
	quit(1 if failures>0 else 0)


func _push(at:Vector2,button:MouseButton) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = button
		event.pressed = down
		root.push_input(event,true)


func _voyage(key:String) -> void:
	var duel := key=="astarim"
	var saved := Preset.snapshot("voyage:duel" if duel else "voyage:a2")
	Preset.prepare(root.get_node("Progress"),saved)
	var t0 := Time.get_ticks_usec()
	var scene = Voyage.instantiate()
	scene.perform_scene_transition = false
	root.add_child(scene)
	var mounted := Time.get_ticks_usec()
	await process_frame
	await process_frame
	if scene._tutorial_overlay.is_active():
		_push(Vector2(640,640),MOUSE_BUTTON_LEFT)
		await process_frame
		await process_frame
	var progress := {"enter_us":mounted-t0,"ready_us":Time.get_ticks_usec()-t0}
	var probe := Probe.new()
	probe.attach(scene.resonance_field)
	for tick in mini(510,limit):
		if not scene._arena_active or not scene.player.controls_enabled or paused: break
		if tick%47==0:
			var which := floori(tick/47.)
			var at := Vector2(480 + 160*(which%4),256)
			if duel and is_instance_valid(scene._astarim_boss):
				at = scene._astarim_boss.global_position+Vector2(74,0).rotated(which*TAU/3)
			_push(scene._arena_canvas.transform*at,MOUSE_BUTTON_RIGHT)
		if tick==4: Input.action_press("resonator_volley")
		if tick%72==0:
			Input.action_release("move_right")
			Input.action_release("move_left")
			Input.action_press("move_right" if tick%144==0 else "move_left")
		await process_frame
		var row := probe.frame()
		row.hero = scene.player.hit_points
		row.placed = scene._arena_placements
		if photos and tick in [130,220,419]: _photo(key+"-"+str(tick))
	probe.detach()
	for action in ["move_right","move_left","resonator_volley"]: Input.action_release(action)
	progress.hp = scene.player.hit_points
	progress.put = scene._arena_placements
	_check(probe.rows.size()>15 and progress.put>0,"ввод "+key)
	if not probe.rows.is_empty(): _check(probe.write(folder.path_join(key+".json"),config,progress)==OK,key)
	paused = false
	scene.queue_free()
	await process_frame
	await process_frame


func _arena(key:String) -> void:
	world.new_game()
	world._s.facts["fight:o" if key=="race" else "fight:g"] = true
	var ids: Array = world.blueprint().vertices
	if key!="d01":
		world._s.facts["item:Первый Синий"] = true
		ids[2] = "player-blue-first"
		_check(world.set_blueprint(ids,["","",""],""),"установка синего")
	var rooms := {"d01":"d01/A1","d04":"d04/A3","varn":"d07/B6",
		"attack":"d08/A7","race":"d08/A11","knight":"d09/B1","click":"d08/B8","hold":"d08/B8"}
	world._enter(rooms[key])
	var t0 := Time.get_ticks_usec()
	var scene
	if key=="d01": scene = Whale.new()
	elif key=="race": scene = Race.new()
	else: scene = Fight.new()
	root.add_child(scene)
	scene.setup(self,world)
	scene.field.cache_fronts = not reference
	if scene is Fight:
		scene.field.pixel_mask = not reference
		scene.field.inlay.glass_mesh = not reference
	var pilot := InputTest.Driver.new(scene)
	var entered := Time.get_ticks_usec()
	await process_frame
	await process_frame
	var progress := {"enter_us":entered-t0,"ready_us":Time.get_ticks_usec()-t0,"kit":world.blueprint()}
	var points := [Vector2(446,327),Vector2(574,365),Vector2(687,351)]
	if key=="varn": points = [Vector2(458,276),Vector2(458,465),Vector2(685,369)]
	if key=="attack": points = [Vector2(642,281),Vector2(673,403),Vector2(741,340)]
	var probe := Probe.new()
	probe.attach(scene.field)
	var cursor: int = scene.field.cursor
	for tick in mini(720,limit):
		var beat: float = scene.clock.beat()
		if key in ["hold","click"]:
			if tick<115: pilot.click([Vector2(558,287),Vector2(759,326),Vector2(603,425)][cursor],MOUSE_BUTTON_RIGHT)
			if key=="click": pilot.click(Vector2(686,355),MOUSE_BUTTON_LEFT)
			elif tick==0: pilot.mouse(Vector2(686,355),MOUSE_BUTTON_LEFT,true)
			if tick>=249: break
		elif key=="race":
			var target := River.abscissa(2,scene.board.index,1)
			var dx: float = target-scene.player.position.x-float(scene.board.sideways)*.129
			pilot.key(KEY_A,dx<-9)
			pilot.key(KEY_D,dx>9)
			pilot.key(KEY_W,true)
		else:
			if tick%36==0 and tick<108: pilot.click(points[floori(tick/36.)],MOUSE_BUTTON_RIGHT)
			if tick==3: pilot.mouse(Vector2(581,356),MOUSE_BUTTON_LEFT,true)
			if key=="d01":
				pilot.move(Vector2(1003,365))
			elif key=="knight":
				pilot.move(Vector2(585+sin(beat*.68+.11)*292,354+cos(beat*.68+.11)*171))
			else:
				pilot.move(Vector2(363+118*cos(beat*1.21),365+105*sin(beat*1.21)))
		await process_frame
		var row := probe.frame()
		row.hero = scene.player.hit_points
		row.beat = scene.clock.beat()
		if scene.field.cursor!=cursor:
			cursor = scene.field.cursor
			probe.gameplay.append([tick,"put",cursor])
		if key=="race": row.gate = scene.board.index
		if key=="attack": row.troops = scene.board.troops.map(func(unit): return unit.hp)
		if photos and tick in [168,330,538]: _photo(key+"-"+str(tick))
		if not scene._active: break
	pilot.release()
	probe.detach()
	progress.hp = scene.player.hit_points
	progress.seconds = scene.clock.elapsed_seconds
	progress.won = pilot.won
	_check(not probe.rows.is_empty() and progress.seconds>0,"ввод "+key)
	_check(probe.write(folder.path_join(key+".json"),config,progress)==OK,"метрики")
	scene.free()
