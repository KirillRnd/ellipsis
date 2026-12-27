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
var _reading_note := false
var _navigation_hover := ""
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
var last_action_pointer := Vector2(-1,-1)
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

func close_page() -> void:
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
	close_page()
	armed = item
	mode = "use"
	tell(_item_label(item))
	ui.redraw_hud()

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
	if in_dialogue() or is_instance_valid(trial) or canvas.trip>=0: return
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


func _item_label(id: String) -> String:
	return inventory().entries.get(id,{}).get("label",id)

func _hover_label(id: String, person: String) -> String:
	return ui.hover_label(id, person)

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
	if hover in canvas.exits and (mode != "use" or canvas.cursor_hints):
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
		var desc := _hover_label(hover, contact)
		if hover!="" and hover not in canvas.exits:
			if mode=="pry": desc="Ковырялка    ·    "+desc
			if mode=="use": desc=_item_label(armed)+"    ·    "+desc
		_reading_note = nav.is_empty() and (hover.is_empty() or show_note)
		ui.message(nav if not nav.is_empty() else (note if _reading_note else desc))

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

func _field_click(e: InputEventMouseButton, p: Vector2) -> void:
	var id := canvas.target_at(p)
	if e.button_index==MOUSE_BUTTON_LEFT and mode=="use":
		# A miss is still an attempt with the held item. Don't follow an
		# exit, fire a volley or start the target's default action instead.
		if not id.is_empty() and id not in canvas.exits and _use_item(id,armed):
			mode = ""
			armed = ""
			ui.redraw_hud()
	elif e.is_action_pressed("place_resonator"):
		place(p)
	elif e.is_action_pressed("crossbar"):
		tool("pry")
	elif e.button_index==MOUSE_BUTTON_LEFT and id in canvas.exits:
		adventure.deselect_prying_tool()
		mode = ""
		armed = ""
		move(id)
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
