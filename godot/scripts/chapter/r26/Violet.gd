extends "res://scripts/chapter/Chapter.gd"
## Playable r26 uses exactly the Chapter mount, menu, input and Adventure.
## The earlier chapter remains loadable for snapshots already in circulation.

const CURRENT := &"chapter1.r26"
const Places := preload("res://scripts/chapter/r26/VioletLocations.gd")
const VioletState := preload("res://scripts/chapter/r26/VioletModel.gd")
const Theatre := preload("res://scripts/chapter/r26/VioletSpeech.gd")
const Score := preload("res://scripts/chapter/r26/VioletSound.gd")
const Deck := preload("res://scripts/chapter/r26/VioletCanvas.gd")
const Actions := preload("res://scripts/chapter/r26/VioletActions.gd")
const Sea := preload("res://scripts/chapter/r26/SeaPassage.gd")
const Whale := preload("res://scripts/chapter/r26/Leviathan.gd")
const Front := preload("res://scripts/chapter/r26/combat/FrontTrial.gd")
const Race := preload("res://scripts/chapter/r26/combat/RaceTrial.gd")
var world := preload("res://scripts/chapter/r26/ChapterR26.gd").new()
var actions := Actions.new()
var view: Deck
var voice: Theatre
var score: Score
var state: VioletState
var _load_failed := false
var _reaction_time := 0.0
var _reaction := ""
var _single_glass := false
var _drag_started_in_field := false
var journal_gift := preload("res://scripts/chapter/r26/JournalGift.gd").new()
var hall_clock := 0.0
var sitting := 0.0

func good(name_: String) -> Texture2D:
	if name_ in ["Рулевое весло","Второй Синий Резонатор"]:
		var sheet := preload("res://scripts/chapter/r26/OldWharf.gd")
		var stamp := AtlasTexture.new()
		stamp.atlas = load(Places.ROOT+sheet.PARTS+".png")
		stamp.region = sheet.OAR if name_=="Рулевое весло" else sheet.BLUE
		return stamp
	var quest = world.Gifts.LABEL.find_key(name_)
	if quest != null:
		return preload("res://scripts/chapter/r26/KeepsakePage.gd").texture(quest)
	return super.good(name_)

func _prepare_model(catalog: Dictionary) -> void:
	canvas = Deck.new()
	view = canvas
	speech = Theatre.new()
	voice = speech
	waves = preload("res://scripts/chapter/r26/VioletWaves.gd").new()
	var saved := progress.snapshot(CURRENT)
	if not world.load_data(world.DATA, progress.story_flag(&"voyage.crash")):
		push_error("Не удалось прочитать r26")
	if not saved.is_empty() and (not saved.get("world") is Dictionary or not world.restore_state(saved.world)):
		_load_failed = true
		push_error("Повреждено сохранение r26. Перезапись отключена.")
	model = VioletState.new(catalog, art.items)
	state = model
	state.prepare(world,art,saved if not _load_failed else {})
	score = Score.new(state.s)
	snd = score
	voice.score = score
	world.path_point_awarded.connect(_announce_path)
	if not saved.has("world"):
		var ids := settings.blueprint_vertex_ids()
		if ids.size()==3: world.set_blueprint(ids.map(func(id):return str(id)),["","",""],"")
		state.refresh_world()
	voice.bind_world(world)
	voice.cut_changed.connect(canvas.refresh)
	voice.leave_to.connect(move)
	voice.afterthought.connect(tell)
	actions.host = self
	add_child(journal_gift)

func step(ref: String) -> bool:
	return world.has_fact("step:"+ref)

func complete(ref: String, message: String, bypass:=false) -> bool:
	if not world.resolve(ref,bypass): return false
	if ref=="0.2/R1":
		score.accent(&"violet.first_blue")
	if ref in ["S1.1/G1","S1.1/S1"]:
		canvas.arrival = 0.0
	if ref=="L1/G1":
		view.opening_at = view.clock
		snd.cue("release")
	if ref=="L2/G4":
		# Recall the instruments in the same save as №11, but let the eyes fade.
		var flashes := waves.feedback.duplicate()
		waves.clear()
		waves.feedback = flashes
		waves.remember(model.s)
		deferred_hits.clear()
	snd.cue("goal" if ref in ["L1/08","L1/09","P1/R1","P2/B1","0.2/R1","L2/G4","L2/S2","L1/G1"] else "use")
	state.refresh_world()
	tell(message)
	if ref in ["S1.1/G1","L2/G4"] or (ref=="0.2/K2" and bypass):
		# Only the presentation waits. Travel or a reload must keep the result.
		_reaction = ref
		_reaction_time = 1.3 if bypass else ResonatorGameplayRules.METRONOME_PERIOD
	else:
		voice.after_event(ref)
	sync()
	return true

func _process(delta: float) -> void:
	super._process(delta)
	if _paused_field or inspecting() or is_instance_valid(trial): return
	if active_id=="d09/entry" and not world.cleared("d09/B1"):
		hall_clock+=delta
		if hall_clock>=2.1: move("d09/B1")
		return
	if active_id=="return" and step("S2.4/W1"):
		sitting+=delta
		if not voice.routes.heard("S2.4/K1"):
			if sitting>=2.1: voice.start_room(active_id)
		elif sitting>=4.8: _chapter_break()
		else: canvas.queue_redraw()
		return
	if _reaction_time<=0.0 or _paused_field: return
	_reaction_time = maxf(0,_reaction_time-delta)
	if _reaction_time==0.0: _finish_response()

func _finish_response() -> void:
	var event := _reaction
	_reaction = ""
	_reaction_time = 0.0
	voice.after_event(event)
	sync()

func _chapter_break() -> void:
	if overlay!="": return
	overlay="credits"
	_update_modal()
	save_game()
	var shade:=ColorRect.new()
	shade.color=Color("050913")
	shade.size=Vector2(1280,720)
	pages.add_child(shade)
	var letters:=AtlasTexture.new()
	letters.atlas=preload("res://assets/prologue/flight/wordmarks.png")
	letters.region=Rect2(0,512 if TranslationServer.get_locale().begins_with("en") else 0,1536,512)
	ui.image(shade,Rect2(185,88,910,303),letters)
	var note_label: Label=ui.text(shade,Rect2(160,396,960,49),"Конец первой главы",32,Color("f7dfb4"),true)
	var sea_label: Label=ui.text(shade,Rect2(160,455,960,46),"Караванный пролив",21,Color("b1cada"),true)
	var home:Button=ui.button(shade,Rect2(478,608,324,49),"В главное меню",return_to_menu)
	home.name="ChapterComplete"
	home.focus_mode=Control.FOCUS_ALL
	home.disabled=true
	shade.modulate.a=0
	for node in [note_label,sea_label,home]: node.modulate.a=0
	var t:=shade.create_tween()
	t.tween_property(shade,"modulate:a",1.0,1.8)
	t.tween_property(note_label,"modulate:a",1.0,.8)
	t.tween_property(sea_label,"modulate:a",1.0,.8)
	t.tween_property(home,"modulate:a",1.0,.7)
	t.tween_callback(home.set_disabled.bind(false))
	t.tween_callback(home.grab_focus)

func eyes_flashing() -> bool:
	return _reaction=="L2/G4"

func waiting_for_reaction() -> bool:
	return _reaction_time>0.0 or receiving_document

func document(key: String) -> void:
	if receiving_document:
		if key=="menu": settings.open_settings()
		return
	super.document(key)

func _first_thought(key: String) -> bool:
	if not model.s.has("thoughts"): model.s.thoughts = {}
	if model.s.thoughts.has(key): return false
	model.s.thoughts[key] = true
	return true

func _volley_missed() -> void:
	if not _single_glass: return
	_single_glass = false
	if not speech.visible and not model.s.results.has("ferry") and _first_thought("arc"):
		tell("Одной волной я зажгу только одно стекло. А если пустить между ними дугу?")
		save_game()

## Cleared rooms keep their shortcuts. Never bounce back to a cleared
## neighbour just because its reverse edge precedes the forward one.
func _onward(id: String, choices: Array, selected: String = "", previous := "") -> String:
	var order := [selected]
	match id:
		"d04/A7": order.append("d04/B8")
		"d05/A2": order.append("d05/A1" if previous=="d05/A3" else "d05/A3")
		"d05/A3": order.append("d05/A2" if previous=="d05/A4" else "d05/A4")
		"d05/A4":
			if previous=="d05/dawn": order.append("d05/A3")
			order.append_array(["d05/helm","d05/light"])
		"d06/A4": order.append_array(["d06/mould","d06/A5"])
		"d06/A5": order.append_array(["d06/nest","d06/rose"])
	for to in order:
		if choices.any(func(e): return e.to == to): return to
	return "" if choices.is_empty() else choices.front().to

func show_room(message: String, talk:=true) -> void:
	hall_clock = 0.0
	sitting = 0.0
	_single_glass = false
	_reaction_time = 0.0
	_reaction = ""
	var traversed := {}
	while world.battle=="clear" and not traversed.has(world.screen) and world.screen not in ["d06/A4","d06/A5"]:
		traversed[world.screen] = true
		var to := _onward(world.screen,world.available_exits(),"",world.previous_screen)
		if to.is_empty() or not world.go(to): break
	if world.screen=="song" and "L1/X1" in world.available_events(): world.resolve("L1/X1")
	if world.screen=="garden" and "S1.2/U2" in world.available_events(): world.resolve("S1.2/U2")
	if world.screen=="z10" and "P3/P4" in world.available_events(): world.resolve("P3/P4")
	state.refresh_world()
	actions.reset()
	if world.screen=="d01/hold":
		if step("L1/K03"): message = "Хорошо, что я освободил этот строп. Обратно через зубы мне уже не хочется."
		elif not step("L1/P2"): message = "Вон там слева, за серебром, дневной свет. До отмели рукой подать."
	if world.screen=="d01/gap" and _first_thought("heartbeat"): message = "Так это его сердце стучит! Аж в пятки отдаёт."
	if world.screen=="z16":
		message = "Отсюда я вижу оба огня. Теперь бы взглянуть с лодки." if step("L2/K1") else "На обоих перилах вырезали по уголку. Прицел, что ли?"
	if world.screen=="z17" and not step("L2/S2"):
		message = "Огни то сходятся, то расходятся. А ведь с берега оба всё время были видны." if step("L2/K1") else "Через эту зарубку я уже полгавани успел разглядеть. Качает-то как!"
	if world.screen=="beacon" and step("0.2/M1") and _first_thought("city"): message = "За стеной ответили из гавани. До неё придётся пересечь город."
	if _load_failed: message = "Повреждено сохранение. Запись отключена."
	waves.engravings = false
	super.show_room(message,talk)
	if world.screen=="vout": begin_trial()
	if world.screen=="return" and voice.routes.heard("S2.4/K1") and world.has_fact("flag:credits"):
		_chapter_break()

func _story_changed() -> void:
	if not state.has("Журнал") and state.s.get("violet_heard",{}).has("S1.1/P3") and world.has_fact("item:Журнал"):
		journal_gift.start()
	sync()
	if world.screen=="garden" and world.reward(3)!="":
		save_game()
		settings.set_ui_material_context("indigo",model.s.seen,model.data.rooms)

func _announce_path(path: String) -> void:
	if state.has("Журнал"):
		ui.announce_path(world.PATH_NAMES[path])

func sync() -> void:
	state.refresh_world()
	score.results_changed()
	super.sync()

func _gear_changed() -> void:
	if settings.owns_documents(model):
		state.store_gear()
		super._gear_changed()

func save_game() -> void:
	if _load_failed or state==null: return
	for start in model.s.results:
		var goal: Dictionary = model.data.goals[model.s.results[start]]
		History.resolve(progress,STORIES[start],PATHS[goal.path])
	for plot in ["S1.2","L3","L4","L5","L6","S1.3"]:
		var place: String = {"S1.2":"camp","L3":"court","L4":"river","L5":"war","L6":"cat","S1.3":"line"}[plot]
		for p in world.PATHS:
			if world.has_fact("result:"+plot+":"+p):
				History.resolve(progress,STORIES[place],{"g":"golden","s":"gray","o":"other"}[p])
	if is_instance_valid(trial) and world.screen.begins_with("d05/A"):
		world.record_wardens(trial.remaining)
	progress.set_snapshot(CURRENT,state.presentation())
	progress.set_session_location(&"chapter_one",StringName(world.screen),StringName(world.screen))
	var units := ProgressState.PROLOGUE_COMPLETION_UNITS
	for stop in ["shore","vh","beacon","town","hub"]:
		if state.visited(stop): units+=1
	if world.has_fact("step:S2.2/J1"): units+=1
	if world.has_fact("flag:ready"): units+=1
	if world.has_fact("flag:credits") and voice.routes.heard("S2.4/K1"):
		units=ProgressState.TOTAL_COMPLETION_UNITS
		progress.set_story_flag(&"chapter1.completed")
	progress.set_completion_units(units)
	last_speech = model.s.get("speech",{}).duplicate(true)
	var err := progress.commit_scene()
	save_problem = "" if err==OK else "Не удалось записать профиль. "+error_string(err)
	if err!=OK:
		push_error(save_problem)
		tell(save_problem)

func is_detail() -> bool:
	return (is_instance_valid(view) and view.engravings) or super.is_detail()

func detail_return() -> String:
	if is_instance_valid(view) and view.engravings: return "breakwater"
	return super.detail_return()

func leave_detail() -> void:
	if _reaction=="0.2/K2":
		_finish_response()
		return
	if not view.engravings:
		super.leave_detail()
		return
	if speech.visible: speech.skip()
	show_views(false)

func show_views(open: bool) -> void:
	if active_id!="breakwater": return
	view.engravings = open
	waves.engravings = open
	waves.restore(model.room(),model.s,view.frame_rect)
	_room_hud()
	deferred_hits.clear()
	view.look_at = ""
	snd.cue("move")
	tell("")
	sync()

func arena_exit(id: String) -> bool:
	# show_room skips cleared arenas. Preview the first screen the player
	# will actually see, even after retreating halfway through a series.
	var skipped := 0
	var previous := world.screen
	while id in model.s.cleared and world._s.survivors.get(id,[]).is_empty():
		if skipped >= model.s.cleared.size(): return false
		var choices: Array = world.data.exits.get(id, []).filter(func(edge): return world.matches(edge.when))
		if choices.is_empty(): return false
		var next := _onward(id,choices,"",previous)
		previous = id
		id = next
		skipped += 1
	return super.arena_exit(id)

func move(to: String) -> void:
	if canvas.trip>=0 or is_instance_valid(trial): return
	if active_id=="river" and to=="z32" and "L4/O1" in world.available_events():
		world.resolve("L4/O1")
	if active_id=="ferry" and to=="shore" and model.s.results.get("ferry","") in ["03","04"]:
		super.move(to)
		return
	var side:String=world.recall("o272").get("side","") if to=="d08/A4" else ""
	if active_id=="line" and to=="z30" and step("S2.3/G1") and not step("S2.3/G2"):
		complete("S2.3/G2","")
		return
	if world.go(to,side):
		snd.cue("move")
		show_room("")
	else:
		snd.cue("blocked")

func finish_trip() -> void:
	if active_id=="ferry" and world.go("shore"): show_room("")

func travel(disc: String) -> void:
	if speech.visible or not world.travel(model.destinations().get(disc,"")): return
	snd.cue("travel")
	show_room("")

func begin_trial() -> void:
	if is_instance_valid(trial) or speech.visible: return
	trial_pending = false
	close_page()
	waves.cancel()
	if world.screen.begins_with("d01/"): trial = Whale.new()
	elif world.screen.begins_with("d02/") or world.screen=="vout": trial = Sea.new()
	elif world.current_arena().get("timed",false):
		trial = Race.new()
		trial.pushed_off.connect(save_game)
	else: trial = Front.new()
	for key in ["won","fallen","retried","withdrew"]:
		trial.connect(key,_trial_event.bind(key),CONNECT_DEFERRED)
	if world.screen.begins_with("d05/A"):
		trial.connect("wardens_changed",save_game)
	add_child(trial)
	art_space.hide()
	_update_modal()
	trial.call("setup",self,world)
	save_game()

func _trial_event(key: String) -> void:
	if not is_instance_valid(trial): return
	if world.screen.begins_with("d05/A"):
		world.record_wardens(trial.remaining)
		if key in ["won","withdrew"] and world.backtrack_wardens(trial.next_room):
			_proceed("")
			return
	match key:
		"fallen": world.defeat()
		"retried": world.retry()
		"won":
			if world.screen=="vout":
				_proceed("beacon")
				return
			if not world.win_arena(trial.remaining if trial is Front else [],trial.elapsed_cs if trial is Race else 0): return
			_proceed(_onward(world.screen,world.available_exits(),trial.next_room) if trial is Front else "")
			return
		"withdrew":
			if world.retreat(): _proceed("")
			return
	save_game()

func _proceed(to: String) -> void:
	if not to.is_empty() and not world.go(to): return
	trial.release_field(self)
	remove_child(trial)
	trial.queue_free()
	trial = null
	art_space.show()
	show_room("")

func _input(e: InputEvent) -> void:
	if overlay=="credits":
		if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			return_to_menu()
		return
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		_drag_started_in_field = false
	if is_node_ready() and not _paused_field and not inspecting() and actions.pulling and e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		actions.pulling = false
		tell("Выпустил цепь.")
		get_viewport().set_input_as_handled()
		return
	if _drag_started_in_field and not _paused_field and e is InputEventMouse:
		pointer = art_space.to_local(e.position)
		var up: bool = e is InputEventMouseButton and not e.pressed and e.button_index==MOUSE_BUTTON_LEFT
		if up: _drag_started_in_field = false
		if up or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			if active_id=="z01": view.violet_bench.drag(self,pointer,up)
			elif active_id=="z41": view.paths.drag(self,pointer,up)
			else: actions.drag(pointer,up)
	super._input(e)

func _use_item(id: String, item: String) -> bool:
	if view.observations.has(id):
		tell("Сюда не подойдёт.")
		return false
	var before := active_id
	var key := Places.object_key(id)
	# Handing over the receipt is an interaction of its own. Otherwise the
	# conversation occupies the hand only for the duration of the dialogue.
	if world.data.objects.get(key,{}).get("kind")=="npc" and not (key=="o034" and item=="Расписка") and not Places.Lands.region(active_id):
		speech.start(key)
		sync()
		return false
	var applied := actions.use_item(key,id,item)
	if applied and active_id==before: sync()
	return applied

func _activate(id: String, p: Vector2) -> void:
	if view.observations.has(id):
		tell(view.observations[id].text)
		return
	# Picking up a chain can itself start a line. Only that original gesture
	# may finish the drag. A press used to read the line never starts one.
	_drag_started_in_field = true
	if mode=="pry": adventure.resonance_field().deploy_prying_tool(p)
	var person := canvas.contact_name(p,id)
	var key := Places.object_key(id)
	if person=="Разносчик" and active_id=="port": key="o025"
	if person=="Красильщик": key="o029"
	if mode=="" and world.data.objects.get(key,{}).get("kind")=="npc":
		if not speech.start(key) and key=="o001" and active_id=="ferry" and model.s.results.get("ferry","") in ["03","04"]:
			if _first_thought("waiting"): tell("Парома мы дождались. Теперь они оба ждут меня.")
		sync()
		return
	if id=="ferry.05" and model.s.results.has("ferry") and mode=="":
		move("shore")
		return
	var before := active_id
	actions.click(key,id,mode)
	if active_id!=before: return
	armed = ""
	mode = ""
	adventure.deselect_prying_tool()
	sync()

func _contact(hit: Dictionary) -> void:
	waves.last_volley = int(hit.get("volley",-1))
	if hit.id=="ferry.02": _single_glass = hit.verb=="partial"
	actions.wave(hit.id,hit.verb)
