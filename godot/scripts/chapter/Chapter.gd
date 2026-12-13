extends Control

const State := preload("res://scripts/chapter/ChapterState.gd")
const Canvas := preload("res://scripts/chapter/ChapterCanvas.gd")
const Interface := preload("res://scripts/chapter/ChapterInterface.gd")
const WaveBoard := preload("res://scripts/chapter/ChapterWaves.gd")
const Trial := preload("res://scripts/chapter/ChapterTrial.gd")
const Speech := preload("res://scripts/chapter/ChapterSpeech.gd")
const Sound := preload("res://scripts/chapter/ChapterSound.gd")
const Book := preload("res://scripts/chapter/ChapterJournal.gd")
const WorldMap := preload("res://scripts/chapter/ChapterMap.gd")
const History := preload("res://scripts/content/ChapterOneJournal.gd")
const SNAPSHOT := &"chapter1.adventure"
const STORIES := {
	"ferry":"rahn_crossing", "lev":"leviathan", "song":"last_song",
	"camp":"rahn_white_flag", "court":"dead_ruler", "river":"river_city",
	"war":"war_histories", "cat":"cathedral", "line":"rahn_last_line"
}
const PATHS := {"gold":"golden","grey":"gray","other":"other"}
const MILESTONES := ["shore","vh","camp","town","hub","line","after","exit"]
const HINT := "Осмотритесь. Выберите предмет или дорогу."
var model: State
var art: Dictionary
var icons := {
	"pry":preload("res://assets/items/kovyryalka_driven.png"),
	"Ф":preload("res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png"),
	"map":preload("res://assets/prologue/items/rolled_map_scroll_alpha.png"),
	"plan":preload("res://assets/prologue/items/rolled_blueprint_scroll_alpha.png"),
	"bag":preload("res://chapter/people/fixtures.png"),
	"fire":preload("res://assets/ui/input_prompts/mouse_left.png")
}
var qa_room := ""
var qa_interactive := false
var trial: Control
var speech := Speech.new()
var snd := Sound.new()
var canvas := Canvas.new()
var waves := WaveBoard.new()
var ui := Interface.new()
var pages := Control.new()
var note := HINT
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
	get_node("/root/SceneUI").hide()
	art = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/art.json"))
	model = State.new(JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json")))
	if qa_room!="" and model.data.rooms.has(qa_room):
		model.s.room = qa_room
		model.s.seen = [qa_room]
		if qa_room!="bank":
			model.s.bag.append("Журнал")
			model.s.collected.append("Журнал")
			model.s.done.append("ferry.04")
	else:
		model.restore(progress.snapshot(SNAPSHOT))
	icons.book = good("Журнал")
	icons["С"] = good("Первый Синий Резонатор")
	icons.bag = sprite("chest")
	var back := ColorRect.new()
	back.color = Color("101520")
	back.size = Vector2(1280,720)
	back.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(back)
	add_child(snd)
	canvas.bind(self)
	add_child(canvas)
	ui.setup(self)
	add_child(ui)
	pages.size = Vector2(1280,720)
	pages.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(pages)
	ui.layer = pages
	add_child(speech)
	speech.setup(model.data,model)
	speech.changed.connect(_story_changed)
	speech.finished.connect(_speech_end)
	speech.journal_requested.connect(document.bind("book"))
	speech.travel_requested.connect(move)
	speech.boss_requested.connect(begin_trial)
	speech.ending_requested.connect(ending)
	show_room("",not qa_interactive)

func good(name_: String) -> Texture2D:
	if name_==State.ORDER: return sprite("letter")
	return load(art.items[name_])

func sprite(key: String) -> Texture2D:
	var selected := AtlasTexture.new()
	selected.atlas = load(art.actors[key].path)
	selected.region = Canvas.box(art.actors[key].rect)
	return selected

func _exit_tree() -> void:
	if is_instance_valid(snd):
		snd.stop_all()
	if is_instance_valid(settings):
		settings.set_menu_button_visible(true)

func show_room(message: String, talk:=true) -> void:
	close_page()
	var room := model.room()
	active_id = room.id
	mode = ""
	armed = ""
	arrival_pending = false
	waves.restore(room,model.s)
	canvas.show_room(room)
	snd.enter(active_id,room.disc,room.kind)
	if message=="":
		message = "Осмотритесь. Испытание можно начать, когда будете готовы." if room.kind=="arena" and room.id not in model.s.cleared else HINT
	tell(message)
	ui.redraw_hud()
	if talk:
		speech.start_room(active_id)
	sync()

func sync() -> void:
	if active_id==model.s.room:
		waves.update_gear(model.s)
		canvas.refresh()
		ui.redraw_hud()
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
	sync()

func _speech_end() -> void:
	if arrival_pending or active_id!=model.s.room:
		show_room(note)
	else:
		sync()

func tell(value: String) -> void:
	last_action_pointer = pointer
	note = value if not value.is_empty() else HINT
	ui.message(note)

func close_page() -> void:
	overlay = ""
	for child in pages.get_children():
		pages.remove_child(child)
		child.queue_free()
	canvas.hint = false
	canvas.look_at = ""
	canvas.queue_redraw()
	ui.message(note)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func document(key: String) -> void:
	if speech.visible or is_instance_valid(trial) or canvas.trip>=0: return
	if overlay==key:
		close_page()
		return
	close_page()
	if key=="book" and not model.has("Журнал"):
		tell("У меня пока только карта Астарима и Чертёж.")
		return
	overlay = key
	mode = ""
	armed = ""
	snd.cue("book" if key in ["map","book","plan"] else "button")
	ui.selection = ""
	ui.info = ""
	ui.page = 0
	match key:
		"bag": ui.bag()
		"book":
			var book := Book.new()
			pages.add_child(book)
			book.closed.connect(close_page)
			book.sound.connect(snd.cue)
			book.open_book(model)
		"map":
			var world := WorldMap.new()
			pages.add_child(world)
			world.closed.connect(close_page)
			world.travel.connect(travel)
			world.sound.connect(snd.cue)
			world.open_map(model)
		"plan": ui.plan()
		"menu","ending": ui.menu(key=="ending")

func ending() -> void:
	save_game()
	document("ending")

func settings_menu() -> void:
	close_page()
	settings.open_settings()

func return_to_menu() -> void:
	save_game()
	if save_problem!="":
		close_page()
		tell(save_problem)
		return
	snd.stop_all()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func swap_color(index: int) -> void:
	var tri: Array = model.s.tri
	if tri[index]=="Ф" and tri.count("С")>=model.blue():
		ui.info = "Сначала освободите Синий на другой вершине." if model.blue()>0 else "Пока есть только три Фиолетовых."
	else:
		tri[index] = "С" if tri[index]=="Ф" else "Ф"
		ui.info = "Следующий залп пройдёт с новой раскладкой."
		waves.restore(model.room(),model.s)
		snd.cue("place")
		sync()
	ui.plan()

func socket_amp(i: int) -> void:
	var amp: Array = model.s.amp
	var id := ui.selection
	if id=="" or amp[i]==id:
		amp[i]=""
		ui.info = "Гнездо свободно."
	elif not model.has(id) or (i==3)!=(id==Interface.INSERTS[3]):
		ui.info = "Вставка Варна занимает центр. Остальные ставятся на рёбра."
		ui.plan()
		return
	else:
		if id in amp: amp[amp.find(id)]=""
		amp[i]=id
		ui.info = Interface.EFFECTS[Interface.INSERTS.find(id)]
	ui.selection = ""
	snd.cue("place")
	sync()
	ui.plan()

func mix(i: int) -> void:
	close_page()
	tell(model.mix(i))
	if model.error.is_empty(): waves.restore(model.room(),model.s)
	snd.cue("use")
	sync()

func arm_item(item: String) -> void:
	close_page()
	armed = item
	mode = "use"
	tell(item+"   ·   Выберите, где применить предмет.")
	ui.redraw_hud()

func tool(key: String) -> void:
	close_page()
	if not waves.rays.is_empty():
		tell("Дождитесь конца залпа.")
		return
	armed = ""
	mode = key if mode!=key else ""
	if key=="fire":
		mode = ""
		if waves.fire(model):
			snd.cue("fire")
			tell("Залп    ·    "+"    ".join(model.s.tri.slice(0,waves.balls.size())))
			canvas.queue_redraw()
		else:
			tell("Поставьте прибор правой кнопкой мыши.")
	elif mode=="pry":
		tell("Ковырялка    ·    Укажите предмет, шов или механизм.")
	elif mode=="place":
		tell("Поставьте прибор на поле. Один щелчок правой кнопкой также ставит прибор.")
	else:
		tell(HINT)
	ui.redraw_hud()

func reset_devices() -> void:
	waves.clear()
	waves.remember(model.s)
	mode=""
	armed=""
	tell("Приборы сняты.")
	sync()

func place(p: Vector2) -> void:
	if not waves.rays.is_empty(): return
	var problem := waves.place(p,model.s)
	if problem!="":
		tell(problem)
		return
	snd.cue("place")
	mode = ""
	armed = ""
	tell("Установлен Резонатор. Нажмите на свободное место для залпа.")
	sync()

func choose(number: String) -> void:
	close_page()
	var x: Dictionary = model.data.goals[number]
	var msg := model.choose(number)
	tell(msg)
	if model.error.is_empty():
		snd.cue("goal")
		speech.start(x.target,number,"do")
	sync()

func act(id: String, verb: String, item: String="") -> void:
	close_page()
	mode = ""
	armed = ""
	var old: Array = model.s.results.values()
	var msg := model.act(id,verb,item)
	tell(msg)
	if model.error.is_empty():
		var num := ""
		for n in model.s.results.values():
			if n not in old: num=n
		if verb in ["pair","wave"]:
			if not model.s.has("lit_points"): model.s.lit_points=[]
			if id not in model.s.lit_points: model.s.lit_points.append(id)
		snd.cue("goal" if not num.is_empty() else verb if verb!="do" else "use")
		if num in ["03","04"]: canvas.arrival=0
		if model.s.room!=active_id: arrival_pending=true
		var opened := speech.start(id,num,verb,item)
		if not opened:
			if arrival_pending:
				show_room(msg)
				return
			if id=="ferry.04" and verb=="do": document("book")
	sync()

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
		tell("Паром отходит от причала.")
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
	if is_instance_valid(trial) or speech.visible or model.room().kind!="arena": return
	close_page()
	save_game()
	waves.cancel()
	ui.hide()
	trial = Trial.new()
	trial.completed.connect(_settle.bind(true),CONNECT_DEFERRED)
	trial.withdrawn.connect(_settle.bind(false),CONNECT_DEFERRED)
	trial.sound.connect(snd.cue)
	add_child(trial)
	canvas.position=Vector2.ZERO
	canvas.size=Vector2(1280,720)
	canvas.queue_redraw()
	trial.begin(active_id,model.s)

func _settle(won: bool) -> void:
	if not is_instance_valid(trial): return
	var seconds: float = trial.clock.elapsed_seconds
	remove_child(trial)
	trial.queue_free()
	trial = null
	ui.show()
	if won and active_id not in model.s.cleared:
		model.s.cleared.append(active_id)
		if active_id=="race":
			model.s.race_time=seconds
		tell("Путь свободен. Теперь можно осмотреться и закончить дело.")
	else:
		tell("Вы отступили. Можно попробовать ещё раз.")
	canvas.show_room(model.room())
	if won: speech.start_room(active_id)
	sync()

func _process(delta: float) -> void:
	if is_instance_valid(trial): return
	if speech.visible:
		if last_speech!=model.s.get("speech",{}): save_game()
		return
	if overlay!="" or canvas.trip>=0: return
	var active := not waves.rays.is_empty()
	var fading := not waves.feedback.is_empty()
	var due := waves.advance(delta)
	for hit in due:
		act(hit.id,hit.verb)
		if active_id!=model.s.room: break
	if active or fading:
		canvas.queue_redraw()
		if active and waves.rays.is_empty() and waves.contacts==0:
			tell("Одно окно вспыхнуло и погасло. Нужно зажечь оба сразу." if waves.partial.has("ferry.02") else "Ни один приёмник не сработал.")
	var hover := canvas.target_at(pointer)
	var show_note := pointer.distance_to(last_action_pointer)<6
	if not show_note and last_action_pointer!=Vector2(-1,-1):
		last_action_pointer = Vector2(-1,-1)
		canvas.look_at = ""
	if hover!=canvas.look_at:
		canvas.look_at=hover
		canvas.queue_redraw()
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hover!="" else Input.CURSOR_ARROW)
		var desc := ""
		if hover in canvas.exits:
			desc = model.data.rooms[hover].name
		elif hover!="":
			desc = model._point(hover).name
		if mode=="pry": desc="Ковырялка    ·    "+desc
		if mode=="use": desc=armed+"    ·    "+desc
		ui.message(desc if hover!="" and not show_note else note)

func _input(e: InputEvent) -> void:
	if not is_node_ready() or settings.is_open() or is_instance_valid(trial) or speech.visible:
		return
	if canvas.trip>=0:
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouse:
		pointer = get_global_transform().affine_inverse()*e.position
		if overlay=="" and e is InputEventMouseButton and e.pressed and Rect2(canvas.position,canvas.size).has_point(pointer):
			_field_click(e,pointer)
		return
	if e is InputEventKey and not e.echo:
		if e.keycode==KEY_TAB and overlay=="":
			canvas.hint=e.pressed
			canvas.queue_redraw()
		elif not e.pressed:
			return
		elif e.keycode==KEY_ESCAPE:
			if overlay!="": close_page()
			elif mode!="":
				mode=""
				armed=""
				tell(HINT)
				ui.redraw_hud()
			else: document("menu")
		elif overlay in ["book","map"]:
			if overlay=="book" and e.keycode==KEY_J: close_page()
			else: return
		elif e.keycode in [KEY_I,KEY_J,KEY_M,KEY_B]:
			document({KEY_I:"bag",KEY_J:"book",KEY_M:"map",KEY_B:"plan"}[e.keycode])
		elif overlay!="": return
		elif e.keycode==KEY_E: tool("pry")
		elif e.keycode==KEY_SPACE: tool("fire")
		else: return
		get_viewport().set_input_as_handled()

func _field_click(e: InputEventMouseButton, p: Vector2) -> void:
	var id := canvas.target_at(p)
	if e.button_index==MOUSE_BUTTON_RIGHT or mode=="place":
		place(p)
	elif e.button_index==MOUSE_BUTTON_LEFT:
		if id in canvas.exits:
			if mode=="": move(id)
			else: tell("Сначала уберите инструмент клавишей Esc.")
		elif id!="":
			if mode in ["use","pry"]:
				act(id,mode,armed)
			elif id=="ferry.05" and model.s.results.has("ferry"):
				move("shore")
			else:
				var x := model._point(id)
				if x.group=="2.1" and not x.has("do") and not x.has("pry") and x.use.is_empty() and model.goals_for(id).is_empty():
					act(id,"look")
				else:
					overlay="point"
					focus_id=id
					ui.point_menu(x)
		elif mode!="":
			mode=""
			armed=""
			ui.redraw_hud()
			tell(HINT)
		elif not waves.balls.is_empty(): tool("fire")
	get_viewport().set_input_as_handled()
