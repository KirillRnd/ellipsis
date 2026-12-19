extends "res://scripts/chapter/Chapter.gd"
## Playable r26 uses exactly the Chapter mount, menu, input and Adventure.
## The earlier chapter remains loadable for snapshots already in circulation.

const CURRENT := &"chapter1.r26"
const Places := preload("res://scripts/chapter/r26/VioletLocations.gd")
const VioletState := preload("res://scripts/chapter/r26/VioletModel.gd")
const Theatre := preload("res://scripts/chapter/r26/VioletSpeech.gd")
const Deck := preload("res://scripts/chapter/r26/VioletCanvas.gd")
const Actions := preload("res://scripts/chapter/r26/VioletActions.gd")
const Sea := preload("res://scripts/chapter/r26/SeaPassage.gd")
const Whale := preload("res://scripts/chapter/r26/Leviathan.gd")
var world := preload("res://scripts/chapter/r26/ChapterR26.gd").new()
var actions := Actions.new()
var view: Deck
var voice: Theatre
var state: VioletState
var _load_failed := false
var _drive_response := 0.0

func _prepare_model(catalog: Dictionary) -> void:
	canvas = Deck.new()
	view = canvas
	speech = Theatre.new()
	voice = speech
	waves = preload("res://scripts/chapter/r26/VioletWaves.gd").new()
	var saved := progress.snapshot(CURRENT)
	if not world.load_data(): push_error("Не удалось прочитать r26")
	if saved.has("world") and not world.restore_state(saved.world):
		_load_failed = true
		push_error("Повреждено сохранение r26. Перезапись отключена.")
	model = VioletState.new(catalog, art.items)
	state = model
	state.prepare(world,art,saved if not _load_failed else {})
	if not saved.has("world"):
		var ids := settings.blueprint_vertex_ids()
		if ids.size()==3: world.set_blueprint(ids.map(func(id):return str(id)),["","",""],"")
		state.refresh_world()
	voice.bind_world(world)
	voice.leave_to.connect(move)
	actions.host = self

func step(ref: String) -> bool:
	return world.has_fact("step:"+ref)

func complete(ref: String, message: String, bypass:=false) -> bool:
	if not world.resolve(ref,bypass): return false
	if ref=="0.2/R1":
		var bp := world.blueprint()
		bp.vertices[2] = "player-blue-first"
		world.set_blueprint(bp.vertices,bp.edges,bp.center)
	if ref in ["S1.1/G1","S1.1/S1"]:
		canvas.arrival = 0.0
	if ref=="L1/G1":
		view.opening_at = view.clock
		snd.cue("release")
	if ref=="L2/G4":
		# The viewpoint cuts to the crew. Do not project the apparatus
		# from the mooring stone onto the new figures in the boat.
		waves.clear()
		waves.remember(model.s)
		deferred_hits.clear()
	snd.cue("goal" if ref in ["L1/08","L1/09","P1/R1","P2/B1","0.2/R1","L2/G4","L2/S2","L1/G1"] else "use")
	state.refresh_world()
	tell(message)
	if ref=="S1.1/G1":
		# Give the two windows and the moving ferry a beat on screen before
		# the dialogue covers the lower half of the winch.
		_drive_response = ResonatorGameplayRules.METRONOME_PERIOD
	else:
		voice.after_event(ref)
	sync()
	return true

func _process(delta: float) -> void:
	super._process(delta)
	if _drive_response<=0.0 or _paused_field: return
	_drive_response = maxf(0,_drive_response-delta)
	if _drive_response==0.0 and active_id=="ferry":
		voice.after_event("S1.1/G1")
		sync()

func show_room(message: String, talk:=true) -> void:
	_drive_response = 0.0
	while world.battle=="clear" and world.screen!="d01/A5":
		var choices := world.available_exits()
		if choices.is_empty() or not world.go(choices.front().to): break
	if world.screen=="song" and "L1/X1" in world.available_events(): world.resolve("L1/X1")
	state.refresh_world()
	actions.reset()
	if world.screen=="d01/entry" and step("L1/07"):
		message = "К вечеру все краны порта разгрузили только нос судна."
	if world.screen=="d01/gap" and step("L1/K03"): message = "Строп тянется до самой пристани."
	if world.screen=="beacon" and step("0.2/M1"): message = "За стеной ответили из гавани. До неё придётся пересечь город."
	if _load_failed: message = "Повреждено сохранение. Запись отключена."
	super.show_room(message,talk)
	if world.screen=="vout" or world.battle=="clear": begin_trial()

func _story_changed() -> void:
	sync()

func sync() -> void:
	state.refresh_world()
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
	progress.set_snapshot(CURRENT,state.presentation())
	progress.set_session_location(&"chapter_one",StringName(world.screen),StringName(world.screen))
	var units := ProgressState.PROLOGUE_COMPLETION_UNITS
	for stop in ["shore","vh","beacon"]:
		if state.visited(stop): units+=1
	progress.set_completion_units(units)
	last_speech = model.s.get("speech",{}).duplicate(true)
	var err := progress.commit_scene()
	save_problem = "" if err==OK else "Не удалось записать профиль. "+error_string(err)
	if err!=OK:
		push_error(save_problem)
		ui.message(save_problem)

func move(to: String) -> void:
	if canvas.trip>=0 or is_instance_valid(trial): return
	if active_id=="ferry" and to=="shore" and model.s.results.get("ferry","") in ["03","04"]:
		super.move(to)
		return
	if world.go(to):
		snd.cue("move")
		show_room("")
	else:
		tell("Сюда сейчас не пройти.")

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
	var leviathan := world.screen.begins_with("d01/")
	trial = Whale.new() if leviathan else Sea.new()
	for key in ["won","fallen","retried","withdrew"]:
		trial.connect(key,_trial_event.bind(key),CONNECT_DEFERRED)
	if leviathan: trial.connect("proceed",_proceed,CONNECT_DEFERRED)
	add_child(trial)
	art_space.hide()
	_update_modal()
	trial.call("setup",self,world)
	save_game()

func _trial_event(key: String) -> void:
	if not is_instance_valid(trial): return
	match key:
		"fallen": world.defeat()
		"retried": world.retry()
		"won":
			if world.screen=="vout":
				_proceed("beacon")
				return
			if not world.win_arena(): return
			_proceed("")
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
	if is_node_ready() and not _paused_field and actions.pulling and e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		actions.pulling = false
		tell("Выпустил цепь.")
		get_viewport().set_input_as_handled()
		return
	if is_node_ready() and not _paused_field and e is InputEventMouse:
		pointer = art_space.to_local(e.position)
		var up: bool = e is InputEventMouseButton and not e.pressed and e.button_index==MOUSE_BUTTON_LEFT
		if up or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			if active_id in ["z01","z12"]: view.violet_bench.drag(self,pointer,up)
			else: actions.drag(pointer,up)
	super._input(e)

func _field_click(e: InputEventMouseButton, p: Vector2) -> void:
	if _drive_response>0.0:
		get_viewport().set_input_as_handled()
		return
	var id := canvas.target_at(p)
	if e.button_index!=MOUSE_BUTTON_LEFT or id=="" or id in canvas.exits or e.is_action_pressed("place_resonator") or e.is_action_pressed("crossbar"):
		super._field_click(e,p)
		return
	get_viewport().set_input_as_handled()
	if mode=="pry": adventure.resonance_field().deploy_prying_tool(p)
	var person := canvas.contact_name(p,id)
	var key := Places.object_key(id)
	if person=="Разносчик" and active_id=="port": key="o025"
	if person=="Красильщик": key="o029"
	if mode=="" and world.data.objects.get(key,{}).get("kind")=="npc":
		if not speech.start(key): tell("Сейчас он занят.")
		sync()
		return
	if id=="ferry.05" and model.s.results.has("ferry") and mode=="":
		move("shore")
		return
	var before := active_id
	actions.click(key,id,mode,armed)
	if active_id!=before: return
	armed = ""
	mode = ""
	adventure.deselect_prying_tool()
	sync()

func _contact(hit: Dictionary) -> void:
	waves.last_volley = int(hit.get("volley",-1))
	actions.wave(hit.id,hit.verb)
