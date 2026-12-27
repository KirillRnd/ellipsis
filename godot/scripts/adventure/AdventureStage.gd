@abstract
extends Control
## One Adventure field for the voyage and the chapter. Only the episode knows
## what a particular hit does, what the player owns and how to checkpoint it.
const Canvas := preload("res://scripts/chapter/ChapterCanvas.gd")
const Interface := preload("res://scripts/chapter/ChapterInterface.gd")
const Trial := preload("res://scripts/chapter/ChapterTrial.gd")
const Sound := preload("res://scripts/chapter/ChapterSound.gd")
const WaveBoard := preload("res://scripts/chapter/ChapterWaves.gd")
var waves: WaveBoard
var art: Dictionary
var trial: Trial
var snd: Sound
var art_space := Node2D.new()
var canvas: Canvas
var scene_ui: SceneUiRuntime
var _paused_field := false
var ui := Interface.new()
var pages := Control.new()
var note := ""
const NOTE_FADE := 0.38
var _note_left := 0.0
var aside := InterludeOverlay.new()
var _inspect_key := false
var _inspect_button := false
var mode := ""
var overlay := ""
var armed := "":
	set(item):
		if armed == item: return
		armed = item
		_sync_hand_cursor()
var progress: ProgressState
var settings: SettingsMenu
var active_id := ""
var pointer := Vector2(-1,-1)
var save_problem := ""
var adventure: Adventure

@abstract func is_detail() -> bool
@abstract func leave_detail() -> void
@abstract func move(to: String) -> void
@abstract func in_dialogue() -> bool
@abstract func _update_modal() -> void
@abstract func save_game() -> void
@abstract func _device_state() -> Dictionary
@abstract func sync() -> void
@abstract func _activate(id: String, p: Vector2) -> void
@abstract func _use_item(id: String, item: String) -> bool
@abstract func inventory() -> Dictionary
@abstract func good(id: String) -> Texture2D
@abstract func _open_document(key: String) -> void

func hud_active() -> bool:
	return is_visible_in_tree() and not active_id.is_empty()

func is_blueprint_part(_id: String) -> bool:
	return false

func menu_title() -> String:
	return "Эллипс    /    Глава I"

func _mount_field(field: Adventure, chest: Texture2D, journal: Texture2D) -> void:
	adventure = field
	settings.add_chapter_items(chest, journal)
	settings.chapter_inspect.connect(_magnifier)
	settings.chapter_navigation_requested.connect(document)
	add_child(snd)
	canvas.bind(self)
	add_child(art_space)
	art_space.add_child(canvas)
	if adventure.get_parent() == null:
		canvas.add_child(adventure)
	else:
		adventure.reparent(canvas, false)
	waves.bind(adventure)
	adventure.get_node("PlayableHud/AbilityHud").use_chapter_captions()
	ui.setup(self)
	add_child(ui)
	pages.size = SceneUiContract.VIEW_RECT.size
	pages.z_index = 10
	pages.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(pages)
	ui.layer = pages
	aside.name = "Observation"
	add_child(aside)

func _fit_field() -> void:
	var previous := art_space.to_global(pointer)
	art_space.transform = SceneUiContract.fit_art(canvas.frame_rect, SceneUiContract.STAGE_RECT)
	pointer = art_space.to_local(previous)
	adventure.position = -canvas.position

func _pause_field(value: bool) -> void:
	if value != _paused_field:
		_paused_field = value
		if not armed.is_empty(): _sync_hand_cursor()
		if value:
			tell("")
			adventure.set_volley_down(false)
			_reset_inspection()
			canvas.look_at = ""
			canvas.contact = ""
		canvas.queue_redraw()

func _show_controls(show_hud: bool, journal: bool, tools := true) -> void:
	adventure._set_playable_hud_visible(show_hud and tools)
	ui.visible = show_hud
	settings.set_chapter_navigation(overlay in ["","point"], journal, not _paused_field, show_hud)
	scene_ui.visible = show_hud or overlay in ["plan","map"]

func _exit_tree() -> void:
	armed = ""
	if is_instance_valid(settings):
		settings.set_chapter_navigation(false)
		settings.chapter_inspect.disconnect(_magnifier)
		settings.chapter_navigation_requested.disconnect(document)

func inspecting() -> bool:
	return aside.is_active()

func tell(value: String) -> void:
	if value.is_empty():
		note = ""
		_note_left = 0.0
		aside.finish()
		return
	if in_dialogue() or (overlay!="" and overlay!="bag") or is_instance_valid(trial): return
	if value==note and inspecting():
		if aside.is_typing(): aside.advance()
		return
	note = value
	_note_left = clampf(2.4 + value.length() / 14.0, 3.2, 13.0) + NOTE_FADE
	var inset := SceneUiContract.DETAIL_BACK.size.y if is_detail() else 0.0
	if overlay=="bag": inset = 85.0
	aside.observe(value,settings.current_language,inset)

func inspect_good(text: String) -> void:
	if overlay=="bag" and not in_dialogue():
		ui.item_viewed(ui.selection)
		tell(text)

func _tick_note(delta: float) -> void:
	if not inspecting(): return
	if not hud_active() or in_dialogue() or settings.is_open():
		tell("")
		return
	_note_left = maxf(0.0, _note_left-delta)
	if _note_left<NOTE_FADE:
		aside._surface.modulate.a = smoothstep(0.0,NOTE_FADE,_note_left)
	if _note_left<=0.0: tell("")

func close_page() -> void:
	if overlay!="": tell("")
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
	_update_modal()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func document(key: String) -> void:
	if key!="menu" and (is_instance_valid(trial) or canvas.trip>=0): return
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
		"menu","ending": ui.menu(key=="ending")
		_: _open_document(key)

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

func arm_item(item: String) -> void:
	ui.item_viewed(item)
	close_page()
	armed = item
	mode = "use"
	tell("")
	ui.redraw_hud()

func _carry_hand(allowed: bool) -> void:
	# A room change can consume the held item, e.g. when installing it.
	if not allowed or armed.is_empty() or armed not in inventory().items:
		armed = ""
	mode = "" if armed.is_empty() else "use"
	_sync_hand_cursor()

func _sync_hand_cursor() -> void:
	if not is_inside_tree(): return
	var cursor := get_tree().get_first_node_in_group("phase_cursor") as PhaseCursor
	if cursor == null: return
	cursor.set_held_item(null if _paused_field or armed.is_empty() else good(armed))

func place(p: Vector2) -> void:
	if adventure.is_prying_tool_selected(): return
	var problem: Variant = waves.place(p,_device_state())
	if problem == null: return
	if problem!="":
		tell(problem)
		return
	mode = ""
	armed = ""
	tell("")
	sync()

func tool(key: String) -> void:
	if key=="pry" and not adventure._crossbar_available: return
	if inspecting() or in_dialogue() or is_instance_valid(trial) or canvas.trip>=0: return
	close_page()
	armed = ""
	if key=="fire":
		if mode=="use": mode = ""
		adventure.set_volley_down(true)
		adventure.set_volley_down(false)
	elif key=="pry":
		mode = "pry" if adventure.toggle_prying_tool() else ""
		tell("")
	ui.redraw_hud()

func waiting_for_reaction() -> bool:
	return false


func _cursor_target(id: String) -> String:
	return id

func arena_exit(id: String) -> bool:
	for route in canvas.rm.get("routes", []):
		if route.to == id: return route.get("arena", false)
	return false

func _update_cursor(cursor: PhaseCursor, hover := "") -> void:
	if cursor == null: return
	if settings.over_blueprint_queue():
		cursor.set_field_focus(true, &"", true)
		return
	var leave := ui.get_node_or_null("LeaveDetail") as Button
	if leave != null and leave.is_visible_in_tree() and leave.get_global_rect().has_point(cursor.get_world_position()):
		cursor.set_field_focus(true, &"back")
		return
	hover = _cursor_target(hover)
	if hover in canvas.exits:
		for route in canvas.rm.routes:
			if route.to == hover and route.side != "Z":
				var side := &"arena" if arena_exit(hover) else StringName(route.side)
				cursor.set_field_focus(true, side, false, PhaseCursor.route_bearing(route))
				return
	cursor.set_field_focus(not hover.is_empty(), &"", canvas.cursor_hints and not canvas.is_person(hover))

func _track_pointer(cursor: PhaseCursor) -> void:
	if cursor != null:
		pointer = art_space.to_local(cursor.get_world_position())
	var over_return := is_detail() and SceneUiContract.DETAIL_BACK.has_point(art_space.to_global(pointer))
	var hover := "" if over_return else canvas.target_at(pointer)
	_update_cursor(cursor, hover)
	var contact := canvas.contact_name(pointer, hover)
	if hover!=canvas.look_at or contact!=canvas.contact:
		canvas.look_at=hover
		canvas.contact=contact
		canvas.queue_redraw()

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
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and is_instance_valid(canvas):
		_reset_inspection()

func _input(e: InputEvent) -> void:
	if is_node_ready() and (e.is_action_released("resonator_volley") or (e is InputEventKey and not e.pressed and e.keycode==KEY_SPACE)):
		adventure.set_volley_down(false)
	if not is_node_ready() or settings.is_open():
		return
	if inspecting() and _note_input(e):
		get_viewport().set_input_as_handled()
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
	if (in_dialogue() or waiting_for_reaction()) and overlay == "": return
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

func _note_input(e: InputEvent) -> bool:
	# Resolve the press before hit testing, including the press that closes the line.
	var advance := false
	var skip := false
	if e is InputEventMouseButton and e.pressed:
		if not aside.contains_pointer(aside.transform.affine_inverse() * e.position): return false
		advance = e.button_index == MOUSE_BUTTON_LEFT
		skip = e.button_index == MOUSE_BUTTON_RIGHT
	elif e is InputEventKey and e.pressed and not e.echo:
		advance = e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
		skip = e.keycode == KEY_ESCAPE
	if not advance and not skip:
		return e.is_action_pressed("place_resonator") or e.is_action_pressed("resonator_volley") or e.is_action_pressed("crossbar")
	if advance and aside.is_typing(): aside.advance()
	else: tell("")
	return true

func _field_click(e: InputEventMouseButton, p: Vector2) -> void:
	var id := canvas.target_at(p)
	var destination := _cursor_target(id)
	if e.button_index==MOUSE_BUTTON_LEFT and destination in canvas.exits:
		adventure.deselect_prying_tool()
		if mode=="pry": mode = ""
		move(destination)
	elif e.button_index==MOUSE_BUTTON_LEFT and mode=="use":
		# A miss never fires a volley or starts the default action.
		if not id.is_empty() and _use_item(id,armed):
			mode = ""
			armed = ""
			ui.redraw_hud()
	elif e.is_action_pressed("place_resonator"):
		place(p)
	elif e.is_action_pressed("crossbar"):
		tool("pry")
	elif e.button_index==MOUSE_BUTTON_LEFT and id!="":
		_activate(id,p)
	elif mode!="" and e.button_index==MOUSE_BUTTON_LEFT:
		mode=""
		armed=""
		adventure.deselect_prying_tool()
		tell("")
		ui.redraw_hud()
	elif e.is_action_pressed("resonator_volley"):
		adventure.set_volley_down(true)
	get_viewport().set_input_as_handled()
