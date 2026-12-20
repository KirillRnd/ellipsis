extends Control

const State := preload("res://scripts/chapter/ChapterState.gd")
const Canvas := preload("res://scripts/chapter/ChapterCanvas.gd")
const Interface := preload("res://scripts/chapter/ChapterInterface.gd")
const WaveBoard := preload("res://scripts/chapter/ChapterWaves.gd")
const Trial := preload("res://scripts/chapter/ChapterTrial.gd")
const Speech := preload("res://scripts/chapter/ChapterSpeech.gd")
const Sound := preload("res://scripts/chapter/ChapterSound.gd")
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
var art: Dictionary
var icons := {
	"pry":preload("res://assets/items/kovyryalka_driven.png"),
	"fire":preload("res://assets/ui/input_prompts/mouse_left.png")
}
var qa_room := ""
var qa_interactive := false
var trial: Trial
var speech: Speech
var snd := Sound.new()
var surface := preload("res://scripts/ui/HudSurface.gd").new()
var art_space := Node2D.new()
var canvas: Canvas
var waves: WaveBoard
var adventure: Adventure = preload("res://scenes/Adventure.tscn").instantiate()
var scene_ui: SceneUiRuntime
var trial_pending := false
var deferred_hits := []
var _paused_field := false
var ui := Interface.new()
var pages := Control.new()
var note := ""
const NOTE_FADE := 0.38
var _note_left := 0.0
var _reading_note := false
var _navigation_hover := ""
var _inspect_key := false
var _inspect_button := false
var mode := ""
var overlay := ""
var focus_id := ""
var armed := ""
var progress: ProgressState
var settings: SettingsMenu
var last_speech := {}
var active_id := ""
var arrival_pending := false
var pointer := Vector2(-1,-1)
var last_action_pointer := Vector2(-1,-1)
var save_problem := ""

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
	settings.add_chapter_items(sprite("chest"), good("Журнал"))
	settings.chapter_inspect.connect(_magnifier)
	settings.chapter_navigation_requested.connect(document)
	icons["С"] = good("Первый Синий Резонатор")
	surface.size = SceneUiContract.VIEW_RECT.size
	add_child(surface)
	add_child(snd)
	canvas.bind(self)
	add_child(art_space)
	art_space.add_child(canvas)
	canvas.add_child(adventure)
	adventure.get_node("PlayableHud/AbilityHud").use_chapter_captions()
	waves.bind(adventure)
	waves.receiver_touched.connect(snd.contact)
	waves.receiver_touched.connect(canvas.impact)
	adventure.resonance_field().volley_fired.connect(_emitted)
	ui.setup(self)
	add_child(ui)
	pages.size = Vector2(1280,720)
	pages.z_index = 10
	pages.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(pages)
	ui.layer = pages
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
	if is_instance_valid(scene_ui):
		scene_ui.show()
	if is_instance_valid(snd):
		snd.stop_all()
	if is_instance_valid(settings):
		settings.set_chapter_navigation(false)
		settings.chapter_inspect.disconnect(_magnifier)
		settings.chapter_navigation_requested.disconnect(document)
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
	mode = ""
	armed = ""
	arrival_pending = false
	deferred_hits.clear()
	# All hand-placed layers, exits, wave receivers and saved instruments use
	# the original plate coordinates. Project the whole group exactly once.
	var old_pointer := art_space.to_global(pointer)
	canvas.show_room(room)
	art_space.transform = SceneUiContract.fit_art(canvas.frame_rect, SceneUiContract.STAGE_RECT)
	surface.window = SceneUiContract.STAGE_RECT
	surface.queue_redraw()
	pointer = art_space.to_local(old_pointer)
	adventure.position = -canvas.position
	waves.restore(room, model.s, canvas.frame_rect)
	_room_hud()
	snd.enter(room.get("music_location",active_id),room.disc,room.kind)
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
	var paused_field := modal or overlay=="point" or speech.visible or settings.is_open() or canvas.trip>=0 or trial_pending
	if paused_field != _paused_field:
		if paused_field:
			adventure.set_volley_down(false)
			_reset_inspection()
			canvas.look_at = ""
			canvas.contact = ""
		canvas.queue_redraw()
	_paused_field = paused_field
	adventure.resonance_field().set_process(not paused_field)
	adventure.visible = not paused_field
	speech.set_panel_open(modal or settings.is_open())
	var show_hud := not modal and canvas.trip < 0 and (not trial_pending or speech.visible)
	adventure.get_node("PlayableHud").visible = show_hud
	ui.visible = show_hud
	# Only documents and tools depend on the Adventure field. Menu remains
	# available in combat, on the ferry, during speech and in closeups.
	settings.set_chapter_navigation(overlay in ["","point"], model.has("Журнал"), not paused_field, show_hud)
	scene_ui.visible = show_hud or overlay in ["plan", "map"]

func sync() -> void:
	if active_id==model.s.room:
		if waves.prepared!=model.s.tri or waves.prepared_ids!=model.gear.vertices():
			waves.restore(model.room(), model.s, canvas.frame_rect)
			_room_hud()
			ui.message(note)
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
		ui.message(save_problem)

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

func tell(value: String) -> void:
	last_action_pointer = pointer
	note = value
	_note_left = clampf(1.3 + value.length() / 15.0, 3.0, 9.0) + NOTE_FADE if not value.is_empty() else 0.0
	_reading_note = not value.is_empty()
	ui.message(note)

func _tick_note(delta: float) -> void:
	if _note_left<=0.0: return
	_note_left = maxf(0.0, _note_left-delta)
	if _reading_note and _note_left<NOTE_FADE:
		scene_ui.set_context_opacity(smoothstep(0.0,NOTE_FADE,_note_left))
	if _note_left<=0.0:
		note = ""
		if _reading_note: ui.message("")
		_reading_note = false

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
	if overlay=="menu":
		art_space.process_mode = Node.PROCESS_MODE_INHERIT
		if is_instance_valid(trial): trial.set_menu_open(false)
	overlay = ""
	for child in pages.get_children():
		pages.remove_child(child)
		child.queue_free()
	_reset_inspection()
	canvas.look_at = ""
	canvas.queue_redraw()
	ui.message(note)
	_reading_note = not note.is_empty()
	_navigation_hover = ""
	_update_modal()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func document(key: String) -> void:
	if key!="menu" and (is_instance_valid(trial) or canvas.trip>=0): return
	if key=="book" and not model.has("Журнал"): return
	if overlay==key:
		close_page()
		return
	close_page()
	overlay = key
	if key=="menu":
		art_space.process_mode = Node.PROCESS_MODE_DISABLED
		if is_instance_valid(trial):
			trial.set_menu_open(true)
			# The trial is mounted after the pages and intercepts mouse input.
			move_child(pages,-1)
	adventure.deselect_prying_tool()
	_update_modal()
	mode = ""
	armed = ""
	snd.cue("book" if key in ["map","book","plan"] else "button")
	ui.selection = ""
	ui.combining = ""
	ui.page = 0
	match key:
		"bag": ui.bag()
		"book":
			var book := Book.new()
			pages.add_child(book)
			book.closed.connect(close_page)
			book.sound.connect(snd.cue)
			book.open_book(model)
		"map","plan":
			var id := &"map" if key=="map" else &"blueprint"
			settings.open_chapter_document(id, model, speech.visible)
		"menu","ending": ui.menu(key=="ending")

func ending() -> void:
	save_game()
	document("ending")

func settings_menu() -> void:
	pages.hide()
	settings.open_settings()
	await settings.settings_closed
	pages.show()

func trial_action() -> void:
	if not is_instance_valid(trial) or overlay!="menu": return
	close_page()
	trial.take_menu_action()

func return_to_menu() -> void:
	save_game()
	if save_problem!="":
		close_page()
		tell(save_problem)
		return
	snd.stop_all()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func mix(i: int) -> void:
	close_page()
	tell(model.mix(i))
	snd.cue(Sound.ITEMS.get(model.data.pairs[i].a, "use") if model.error.is_empty() else "blocked")
	sync()

func arm_item(item: String) -> void:
	close_page()
	armed = item
	mode = "use"
	tell(item)
	ui.redraw_hud()

func _emitted(fronts: Array[Dictionary]) -> void:
	waves.emitted(fronts,model)
	canvas.queue_redraw()

func tool(key: String) -> void:
	if speech.visible or is_instance_valid(trial) or canvas.trip>=0: return
	close_page()
	armed = ""
	if key=="fire":
		adventure.set_volley_down(true)
		adventure.set_volley_down(false)
	elif key=="pry":
		mode = "pry" if adventure.toggle_prying_tool() else ""
		tell("")
	ui.redraw_hud()

func reset_devices() -> void:
	waves.clear()
	waves.remember(model.s)
	mode=""
	armed=""
	tell("")
	sync()

func place(p: Vector2) -> void:
	if adventure.is_prying_tool_selected(): return
	var problem: Variant = waves.place(p,model.s)
	if problem == null: return
	if problem!="":
		tell(problem)
		return
	mode = ""
	armed = ""
	tell("")
	sync()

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
	mode = "pry" if adventure.is_prying_tool_selected() else ""
	armed = ""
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

func waiting_for_reaction() -> bool:
	return false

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

func _update_cursor(cursor: PhaseCursor, hover := "") -> void:
	if cursor == null: return
	if settings.over_blueprint_queue():
		cursor.set_field_focus(true, &"", true)
		return
	var leave := ui.get_node_or_null("LeaveDetail") as Button
	if leave != null and leave.is_visible_in_tree() and leave.get_global_rect().has_point(cursor.get_world_position()):
		cursor.set_field_focus(true, &"back")
		return
	if hover == "ferry.05" and model.s.results.has("ferry"):
		hover = "shore"
	if hover in canvas.exits and (mode != "use" or canvas.cursor_hints):
		for route in canvas.rm.routes:
			if route.to == hover and route.side != "Z":
				cursor.set_field_focus(true, StringName(route.side), false, PhaseCursor.route_bearing(route))
				return
	cursor.set_field_focus(not hover.is_empty(), &"", canvas.cursor_hints and not canvas.is_person(hover))

func _process(delta: float) -> void:
	_update_modal()
	var cursor := adventure.field_cursor()
	if _paused_field: _update_cursor(cursor)
	if is_instance_valid(trial): return
	if speech.visible:
		if last_speech!=model.s.get("speech",{}): save_game()
		return
	if _paused_field: return
	_tick_note(delta)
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
	if cursor != null:
		pointer = art_space.to_local(cursor.get_world_position())
	var over_return := is_detail() and SceneUiContract.DETAIL_BACK.has_point(art_space.to_global(pointer))
	var hover := "" if over_return else canvas.target_at(pointer)
	_update_cursor(cursor, hover)
	var contact := canvas.contact_name(pointer, hover)
	var show_note := pointer.distance_to(last_action_pointer)<6
	# Hiding a clicked object's outline also needs a redraw when the
	# pointer leaves it for empty water instead of another object.
	var left_action := not show_note and last_action_pointer!=Vector2(-1,-1)
	if left_action: last_action_pointer = Vector2(-1,-1)
	var nav := settings.navigation_caption()
	if left_action or hover!=canvas.look_at or contact!=canvas.contact or nav!=_navigation_hover:
		_navigation_hover = nav
		canvas.look_at=hover
		canvas.contact=contact
		canvas.queue_redraw()
		var desc := ui.hover_label(hover, contact)
		if hover!="" and hover not in canvas.exits:
			if mode=="pry": desc="Ковырялка    ·    "+desc
			if mode=="use": desc=armed+"    ·    "+desc
		_reading_note = nav.is_empty() and (hover.is_empty() or show_note)
		ui.message(nav if not nav.is_empty() else (note if _reading_note else desc))

func _volley_missed() -> void:
	tell("")

func _contact(hit: Dictionary) -> void:
	act(hit.id,hit.verb)

func _magnifier(held: bool) -> void:
	_inspect_button = held and not _paused_field
	_refresh_inspection()

func _reset_inspection() -> void:
	_inspect_button = false
	_inspect_key = false
	_refresh_inspection()

func _refresh_inspection() -> void:
	canvas.hint = _inspect_button or _inspect_key
	canvas.queue_redraw()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_reset_inspection()

func _input(e: InputEvent) -> void:
	if is_node_ready() and (e.is_action_released("resonator_volley") or (e is InputEventKey and not e.pressed and e.keycode==KEY_SPACE)):
		adventure.set_volley_down(false)
	if not is_node_ready() or settings.is_open():
		return
	var escape: bool = e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE
	if is_instance_valid(trial) or canvas.trip>=0:
		if escape or e.is_action_pressed(&"toggle_pause_menu"):
			document("menu")
			get_viewport().set_input_as_handled()
		return
	var doc := GlobalNavigationHud.document_for(e)
	if not doc.is_empty() and (overlay!="book" or doc=="book"):
		document(doc)
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed(&"toggle_pause_menu") and not escape:
		document("menu")
		get_viewport().set_input_as_handled()
		return
	if speech.visible and overlay == "": return
	if not _paused_field and (e.is_action_pressed(&"show_hotspots",false,true) or e.is_action_released(&"show_hotspots")):
		_inspect_key = e.is_pressed()
		_refresh_inspection()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouse:
		pointer = art_space.to_local(e.position)
		if is_detail() and SceneUiContract.DETAIL_BACK.has_point(e.position):
			return # Let the visible button own the press, including when a tool is armed.
		if overlay=="" and e is InputEventMouseButton and e.pressed and Rect2(canvas.position,canvas.size).has_point(pointer):
			_field_click(e,pointer)
		return
	if e is InputEventKey and not e.echo:
		if not e.pressed:
			return
		elif e.keycode==KEY_ESCAPE:
			if overlay!="": close_page()
			elif mode!="":
				adventure.deselect_prying_tool()
				mode=""
				armed=""
				tell("")
				ui.redraw_hud()
			elif is_detail(): leave_detail()
			else: document("menu")
		elif overlay!="": return
		elif e.is_action_pressed("crossbar"): tool("pry")
		elif e.is_action_pressed("place_resonator"): place(pointer)
		elif e.is_action_pressed("resonator_volley") or e.keycode==KEY_SPACE: adventure.set_volley_down(true)
		else: return
		get_viewport().set_input_as_handled()

func _field_click(e: InputEventMouseButton, p: Vector2) -> void:
	var id := canvas.target_at(p)
	if e.is_action_pressed("place_resonator"):
		place(p)
	elif e.is_action_pressed("crossbar"):
		tool("pry")
	elif e.button_index==MOUSE_BUTTON_LEFT and id in canvas.exits:
		adventure.deselect_prying_tool()
		mode = ""
		armed = ""
		move(id)
	elif e.button_index==MOUSE_BUTTON_LEFT and id!="":
		if id=="ferry.05" and model.s.results.has("ferry"):
			adventure.deselect_prying_tool()
			mode = ""
			move("shore")
		elif mode in ["use","pry"]:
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
	elif mode!="" and e.button_index==MOUSE_BUTTON_LEFT:
		mode=""
		armed=""
		adventure.deselect_prying_tool()
		tell("")
		ui.redraw_hud()
	elif e.is_action_pressed("resonator_volley"):
		adventure.set_volley_down(true)
	get_viewport().set_input_as_handled()
