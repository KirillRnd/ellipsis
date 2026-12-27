extends "res://scripts/adventure/AdventureStage.gd"

const State := preload("res://scripts/chapter/ChapterState.gd")
const Speech := preload("res://scripts/chapter/ChapterSpeech.gd")
const Book := preload("res://scripts/chapter/ChapterJournal.gd")
const History := preload("res://scripts/content/ChapterOneJournal.gd")
const SNAPSHOT := &"chapter1.adventure"
const STORIES := {
	"ferry":"rahn_crossing", "lev":"leviathan", "song":"last_song",
	"camp":"rahn_white_flag", "court":"dead_ruler", "river":"river_city",
	"war":"war_histories", "cat":"cathedral", "line":"rahn_last_line"
}
const PATHS := {"gold":"golden","grey":"gray","other":"other"}
const MILESTONES := ["shore","vh","camp","town","hub","line","after","exit"]
var model: State
var icons := {
	"pry":preload("res://assets/items/kovyryalka_driven.png"),
	"fire":preload("res://assets/ui/input_prompts/mouse_left.png")
}
var qa_room := ""
var qa_interactive := false
var speech: Speech
var surface := preload("res://scripts/ui/HudSurface.gd").new()
var trial_pending := false
var deferred_hits := []
var focus_id := ""
var last_speech := {}
var arrival_pending := false
var receiving_document := false

func _ready() -> void:
	progress = get_node("/root/Progress")
	settings = get_node("/root/Settings")
	settings.set_menu_button_visible(false)
	settings.document_closed.connect(_document_closed)
	settings.chapter_travel_requested.connect(travel)
	settings.chapter_gear_changed.connect(_gear_changed)
	scene_ui = get_node("/root/SceneUI")
	scene_ui.show()
	art = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/art.json"))
	_prepare_model(JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json")))
	_mount()

func _prepare_model(catalog: Dictionary) -> void:
	snd = Sound.new()
	canvas = Canvas.new()
	speech = Speech.new()
	waves = WaveBoard.new()
	model = State.new(catalog, art.items)
	if qa_room!="" and model.data.rooms.has(qa_room):
		model.s.room = qa_room
		model.s.seen = [qa_room]
		if qa_interactive and model.room().kind=="arena":
			model.s.cleared.append(qa_room)
		if qa_room!="bank":
			model.s.bag.append("Журнал")
			model.s.collected.append("Журнал")
			model.s.done.append("journal_received")
	else:
		model.restore(progress.snapshot(SNAPSHOT))
		model.inherit_blueprint(settings.blueprint_vertex_ids())

func _mount() -> void:
	icons["С"] = good("Первый Синий Резонатор")
	surface.size = SceneUiContract.VIEW_RECT.size
	add_child(surface)
	_mount_field(preload("res://scenes/Adventure.tscn").instantiate(), sprite("chest"), good("Журнал"))
	waves.receiver_touched.connect(snd.contact)
	waves.receiver_touched.connect(canvas.impact)
	adventure.resonance_field().volley_fired.connect(_emitted)
	add_child(speech)
	# Godot dispatches input in reverse tree order. The cursor must see the
	# pointer before speech consumes an answer or a turn of the page.
	add_child(PhaseCursor.new())
	speech.setup(model.data,model,adventure)
	speech.changed.connect(_story_changed)
	speech.cast_changed.connect(canvas.queue_redraw)
	speech.finished.connect(_speech_end)
	speech.ending_requested.connect(ending)
	show_room("",not qa_interactive and not get_node("/root/ScenePreview").skip_opening(model.s.room))

func good(name_: String) -> Texture2D:
	if name_==State.ORDER: return sprite("letter")
	return load(art.items[name_])

func sprite(key: String) -> Texture2D:
	var selected := AtlasTexture.new()
	selected.atlas = load(art.actors[key].path)
	selected.region = Canvas.box(art.actors[key].rect)
	return selected

func _exit_tree() -> void:
	super._exit_tree()
	if is_instance_valid(scene_ui):
		scene_ui.show()
	if is_instance_valid(snd):
		snd.stop_all()
	if is_instance_valid(settings):
		settings.document_closed.disconnect(_document_closed)
		settings.chapter_travel_requested.disconnect(travel)
		settings.chapter_gear_changed.disconnect(_gear_changed)
		if settings.owns_documents(model):
			settings.close_document()
		settings.set_ui_material_context()
		settings.set_menu_button_visible(true)

func show_room(message: String, talk:=true) -> void:
	close_page()
	var room := model.room()
	settings.set_ui_material_context(room.disc, model.s.seen, model.data.rooms)
	active_id = room.id
	_carry_hand(room.kind!="arena" and room.id!="vout")
	arrival_pending = false
	deferred_hits.clear()
	# All hand-placed layers, exits, wave receivers and saved instruments use
	# the original plate coordinates. Project the whole group exactly once.
	canvas.show_room(room)
	_fit_field()
	surface.window = SceneUiContract.STAGE_RECT
	surface.queue_redraw()
	waves.restore(room, model.s, canvas.frame_rect)
	_room_hud()
	snd.enter(active_id,room.disc,room.kind)
	tell(message)
	ui.redraw_hud()
	trial_pending = room.kind=="arena" and room.id not in model.s.cleared and not (qa_interactive and room.id==qa_room and not talk)
	if talk: speech.start_room(active_id)
	sync()
	if trial_pending and not speech.visible: begin_trial()

func _room_hud() -> void:
	var room := model.room()
	scene_ui.configure(SceneUiContract.SceneType.ADVENTURE,Interface.DISCS[room.disc]+" диск",ui.location(room.id))
	scene_ui.set_player_health(int(model.s.get("hp",30)))
	_update_modal()

func _update_modal() -> void:
	var in_trial := is_instance_valid(trial)
	var modal := (overlay!="" and overlay!="point") or in_trial
	var paused_field := modal or overlay=="point" or speech.visible or settings.is_open() or canvas.trip>=0 or trial_pending or receiving_document
	_pause_field(paused_field)
	adventure.resonance_field().set_process(not paused_field)
	adventure.visible = not paused_field
	speech.set_panel_open(modal or settings.is_open())
	var show_hud := not modal and canvas.trip < 0 and (not trial_pending or speech.visible)
	_show_controls(show_hud, model.has("Журнал"))

func sync() -> void:
	ui.reading.sync(self, model)
	if active_id==model.s.room:
		if waves.prepared!=model.s.tri or waves.prepared_ids!=model.gear.vertices():
			waves.restore(model.room(), model.s, canvas.frame_rect)
			_room_hud()
		waves.update_gear(model.s)
		canvas.refresh()
		ui.redraw_hud()
	_update_modal()
	save_game()

func save_game() -> void:
	if model==null or progress==null: return
	var s := model.s
	for start in s.results:
		var g: Dictionary = model.data.goals[s.results[start]]
		History.resolve(progress,STORIES[start],PATHS[g.path])
	progress.set_snapshot(SNAPSHOT,s)
	progress.set_session_location(&"chapter_one",StringName(s.room),StringName(s.room))
	var units := ProgressState.PROLOGUE_COMPLETION_UNITS
	for k in MILESTONES:
		if k in s.seen: units+=1
	if "exit" in s.seen:
		progress.set_story_flag(&"chapter1.completed")
		units = ProgressState.TOTAL_COMPLETION_UNITS
	progress.set_completion_units(units)
	last_speech = s.get("speech",{}).duplicate(true)
	var err := progress.commit_scene()
	save_problem = "" if err==OK else "Не удалось записать профиль. "+error_string(err)
	if err!=OK:
		push_error(save_problem)
		tell(save_problem)

func _story_changed() -> void:
	if model.s.room!=active_id: arrival_pending=true
	if model.s.results.has(active_id): tell(Book.RESOLVED[model.s.results[active_id]])
	sync()

func _speech_end() -> void:
	if trial_pending and active_id==model.s.room:
		begin_trial()
		return
	if arrival_pending or active_id!=model.s.room:
		show_room(note)
	else:
		sync()

func _gear_changed() -> void:
	if settings.owns_documents(model):
		snd.cue("place")
		save_game()

func _document_closed(id: StringName) -> void:
	if (id==&"map" and overlay=="map") or (id==&"blueprint" and overlay=="plan"):
		close_page()
		if id==&"blueprint": sync()

func close_page() -> void:
	if settings.owns_documents(model):
		settings.close_document()
		return
	super.close_page()

func in_dialogue() -> bool:
	return speech.visible

func hud_active() -> bool:
	return super.hud_active() and active_id == model.s.room

func inventory() -> Dictionary:
	var items: Array = model.s.bag.duplicate()
	items.erase("Журнал")
	return {"items":items, "entries":model.data.inventory, "combine":not model.data.pairs.is_empty()}

func is_blueprint_part(id: String) -> bool:
	return model.has_method("is_blueprint_part") and model.is_blueprint_part(id)

func document(key: String) -> void:
	if key=="book" and not model.has("Журнал"): return
	super.document(key)

func _open_document(key: String) -> void:
	match key:
		"book":
			var book := Book.new()
			book.reading = ui.reading
			pages.add_child(book)
			book.closed.connect(close_page)
			book.sound.connect(snd.cue)
			book.open_book(model)
		"map","plan":
			var id := &"map" if key=="map" else &"blueprint"
			settings.open_chapter_document(id, model, speech.visible)

func ending() -> void:
	save_game()
	document("ending")

func mix(i: int) -> void:
	close_page()
	tell(model.mix(i))
	snd.cue(Sound.ITEMS.get(model.data.pairs[i].a, "use") if model.error.is_empty() else "blocked")
	sync()

func _emitted(fronts: Array[Dictionary]) -> void:
	if inspecting(): tell("")
	waves.emitted(fronts,model)
	canvas.queue_redraw()

func reset_devices() -> void:
	waves.clear()
	waves.remember(model.s)
	mode=""
	armed=""
	tell("")
	sync()

func _device_state() -> Dictionary:
	return model.s

func discuss(id: String) -> void:
	close_page()
	speech.start(id)
	sync()

func choose(number: String) -> void:
	close_page()
	var x: Dictionary = model.data.goals[number]
	var msg := model.choose(number)
	tell(msg)
	if model.error.is_empty():
		snd.cue("goal")
		tell(Book.RESOLVED[number])
		speech.start(x.target,number,"do")
	sync()

func act(id: String, verb: String, item: String="") -> void:
	close_page()
	if verb=="pry":
		adventure.resonance_field().deploy_prying_tool(pointer)
	if mode!="use":
		mode = "pry" if adventure.is_prying_tool_selected() else ""
	var old: Array = model.s.results.values()
	var point := model._point(id)
	var msg := model.act(id,verb,item)
	snd.action(point, verb, item, model.error.is_empty())
	if verb in ["do","use","pry","take"] and point.get("group","") != "2.3":
		canvas.impact(id, verb if model.error.is_empty() else "blocked")
	tell(msg)
	if model.error.is_empty():
		canvas.bench.react(id,verb)
		canvas.mechanisms.react(id,verb,item)
		var num := ""
		for n in model.s.results.values():
			if n not in old: num=n
		if verb in ["pair","wave"]:
			if not model.s.has("lit_points"): model.s.lit_points=[]
			if id not in model.s.lit_points: model.s.lit_points.append(id)
		if not num.is_empty(): snd.cue("goal")
		if num in ["03","04"]:
			canvas.arrival=0
			adventure.deselect_prying_tool()
			mode = ""
		if not num.is_empty(): tell(Book.RESOLVED[num])
		if model.s.room!=active_id: arrival_pending=true
		var opened := speech.start(id,num,verb,item)
		if id=="vh.05" and verb=="do" and not opened:
			move("zoom-01")
			return
		if not opened:
			if arrival_pending:
				show_room(msg)
				return
	sync()

func is_detail() -> bool:
	return model.room().kind == "zoom" or active_id == "secret"

func detail_return() -> String:
	if not is_detail(): return ""
	# The niche is a passage. Keep the opposite end available on the painting.
	if active_id == "secret" and model.s.get("detail_from","") == "iout":
		return "iout"
	return model.room().routes[0].to

func leave_detail() -> void:
	if not is_detail(): return
	var source := active_id
	if speech.visible: speech.skip()
	if active_id != source: return
	move(detail_return())

func move(to: String) -> void:
	if canvas.trip>=0: return
	close_page()
	var reason := model.blocked(to)
	if reason!="":
		tell(reason)
		return
	if active_id=="ferry" and to=="shore" and model.s.results.get("ferry","") in ["03","04"]:
		_carry_hand(false)
		waves.cancel()
		canvas.arrival = 1.0
		canvas.trip = 0.0
		snd.cue("release")
		tell("")
		return
	var msg := model.move(to)
	if model.error.is_empty():
		snd.cue("move")
		show_room(msg)
	else: tell(msg)

func finish_trip() -> void:
	if active_id=="ferry":
		show_room(model.move("shore"))

func travel(disc: String) -> void:
	var msg := model.fast_travel(disc)
	if not model.error.is_empty():
		tell(msg)
		return
	snd.cue("travel")
	show_room(msg)

func begin_trial() -> void:
	if is_instance_valid(trial) or speech.visible or model.room().kind!="arena" or active_id in model.s.cleared: return
	trial_pending = false
	close_page()
	save_game()
	waves.cancel()
	ui.hide()
	trial = Trial.new()
	trial.completed.connect(_settle.bind(true),CONNECT_DEFERRED)
	trial.withdrawn.connect(_settle.bind(false),CONNECT_DEFERRED)
	trial.sound.connect(snd.cue)
	add_child(trial)
	art_space.transform = Transform2D.IDENTITY
	canvas.position=Vector2.ZERO
	canvas.size=Vector2(1280,720)
	canvas.queue_redraw()
	_update_modal()
	trial.begin(active_id,model.s)

func _settle(won: bool) -> void:
	if not is_instance_valid(trial): return
	var seconds: float = trial.clock.elapsed_seconds
	trial.release_field(self)
	remove_child(trial)
	trial.queue_free()
	trial = null
	var msg := model.complete_trial(active_id,seconds) if won else model.withdraw_trial(active_id)
	show_room(msg,won or model.room().kind=="arena")

func arena_exit(id: String) -> bool:
	return model.data.rooms.get(id,{}).get("kind","")=="arena" and id not in model.s.cleared

func _cursor_target(id: String) -> String:
	return "shore" if id=="ferry.05" and model.s.results.has("ferry") else id

func _process(delta: float) -> void:
	_update_modal()
	var cursor := adventure.field_cursor()
	if _paused_field: _update_cursor(cursor)
	if is_instance_valid(trial): return
	if speech.visible:
		if last_speech!=model.s.get("speech",{}): save_game()
		return
	_tick_note(delta)
	if _paused_field: return
	var active := not waves.rays.is_empty()
	var fading := not waves.feedback.is_empty()
	deferred_hits.append_array(waves.advance(delta))
	while not deferred_hits.is_empty() and not speech.visible:
		var hit: Dictionary = deferred_hits.pop_front()
		if hit.id in model.s.get("lit_points",[]) and hit.id not in ["town.02","town.05"]: continue
		var previous := active_id
		_contact(hit)
		if previous!=active_id: return
	if active or fading:
		canvas.queue_redraw()
		if active and waves.rays.is_empty() and waves.contacts==0:
			_volley_missed()
	_track_pointer(cursor)

func _volley_missed() -> void:
	tell("")

func _contact(hit: Dictionary) -> void:
	act(hit.id,hit.verb)

func _use_item(id: String, item: String) -> bool:
	act(id,"use",item)
	return model.error.is_empty()

func _activate(id: String, p: Vector2) -> void:
	if id=="ferry.05" and model.s.results.has("ferry"):
		adventure.deselect_prying_tool()
		mode = ""
		move("shore")
	elif mode=="pry":
		act(id,mode,armed)
	else:
		var x := model._point(id)
		var person := canvas.contact_name(p, id)
		if not person.is_empty() and id != "port.03":
			# Address the person under the cursor. Never fall through to
			# the adjacent prop's menu when their dialogue is exhausted.
			if speech.address(id, person): sync()
			else: tell(person + " больше ничего не говорит.")
		elif x.group=="2.3" and x.has("do") and id!="stores.05":
			act(id,"do")
		elif id=="stores.05" and not speech.proposals(id).is_empty():
			discuss(id)
		elif not ui.has_action(x):
			act(id,"look")
		else:
			overlay="point"
			focus_id=id
			ui.point_menu(x)
			_update_modal()
