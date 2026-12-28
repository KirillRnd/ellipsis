extends CanvasLayer
## One disposable play session. Use the actual scenes, including their regular
## _ready, dialogue, transitions, retry and save calls, with disk writes off.
const PrologueEntry := preload("res://scripts/developer/ProloguePresets.gd")
const VoyageEntry := preload("res://scripts/developer/VoyagePresets.gd")
const VioletEntry := preload("res://scripts/developer/VioletPresets.gd")
const Checkpoints := preload("res://scripts/developer/ChapterCheckpoints.gd")
const LAB := "res://scenes/DeveloperRoom.tscn"
const CHAPTER := "res://scenes/Chapter.tscn"
const PROLOGUE := "res://scenes/PrologueFourRooms.tscn"
const MENU := "res://scenes/MainMenu.tscn"
var selection := {}
var active := false
var _busy := false
var _back := false
var _before: Dictionary
var _previous_slot := 0
var _persist := true
var _presets
@onready var progress := get_node("/root/Progress") as ProgressState
@onready var settings := get_node("/root/Settings") as SettingsMenu


func _ready() -> void:
	layer = 1001
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process_input(false)
	get_tree().scene_changed.connect(_check_scene)
	for i in 2:
		var b := Button.new()
		b.name = "Restart" if i == 0 else "Return"
		b.text = "F5\nЗаново" if i == 0 else "F6\nКаталог"
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(9, 534 + 58*i)
		b.size = Vector2(64, 50)
		b.add_theme_font_size_override("font_size", 12)
		preload("res://scripts/ui/MenuSkin.gd").button(b, "normal")
		b.pressed.connect(_switch.bind(i == 1))
		add_child(b)


func returning() -> bool:
	var answer := _back
	_back = false
	return answer


func launch(options: Dictionary) -> bool:
	if _busy: return false
	var id := str(options.get("id",""))
	var index := PrologueEntry.IDS.find(id)
	var state := {}
	if id.begins_with("save:"):
		state = Checkpoints.read(id)
		if state.is_empty(): return false
		options = {"id": id, "group": "saves", "mode": "entry"}
	elif id.begins_with("voyage:"):
		state = VoyageEntry.snapshot(id, options.get("mode", "entry"))
		if state.is_empty(): return false
	elif id.begins_with("r26:"):
		# Встречи без свободного управления открываются на первой реплике.
		# Иначе на мосту не принимают сдачу, а Варн уже закончил говорить.
		if id in ["r26:bridge","r26:d07/talk"]:
			options=options.duplicate()
			options.mode="entry"
		state = VioletEntry.snapshot(id, int(options.get("variant",0)), options.get("mode", "entry"))
		if state.is_empty(): return false
	elif index < 0:
		if _presets == null:
			_presets = load("res://scripts/developer/ChapterPresets.gd").new()
		state = _presets.snapshot(id, int(options.get("variant",0)), options.get("mode") == "after")
		if state.is_empty(): return false
	var restarting := active
	if not active:
		_before = progress.serialize()
		_previous_slot = progress.active_slot
		_persist = progress.persistence_enabled
		progress.persistence_enabled = false
		progress.active_slot = 0
	selection = options.duplicate(true)
	active = true
	_busy = true
	_open.call_deferred(index, state.duplicate(true), restarting)
	return true


func _open(index: int, state: Dictionary, restarting: bool) -> void:
	_reset_overlay()
	var voyage := str(selection.id).begins_with("voyage:")
	var checkpoint := Checkpoints.ROWS.has(selection.id)
	var violet := checkpoint or str(selection.id).begins_with("r26:")
	var path := PROLOGUE if index >= 0 else (VioletEntry.SCENE if violet else CHAPTER)
	if voyage: path = VoyageEntry.SCENE
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		if restarting:
			_busy = false
		else:
			_restore()
		return
	if index >= 0:
		PrologueEntry.prepare(progress, index)
	elif voyage:
		VoyageEntry.prepare(progress, state)
	elif checkpoint:
		progress.restore(state, false)
	elif violet:
		VioletEntry.prepare(progress, state)
	else:
		progress.reset_for_new_game(false)
		progress.unlock_blueprint()
		progress.unlock_map()
		progress.set_story_flag(&"prologue.completed")
		progress.set_snapshot(&"chapter1.adventure", state)
		progress.set_session_location(&"chapter_one", StringName(state.room), StringName(state.room))
	await get_tree().scene_changed
	var scene := get_tree().current_scene
	if index >= 0 and selection.get("mode") == "action":
		# Advance only the introduction using the regular input path.
		await get_tree().process_frame
		for i in 120:
			if not is_instance_valid(scene) or not scene is PrologueFourRooms or scene.current_room != index: break
			if not (scene.adventure.is_playable_dialogue_active() or scene._scene_dialogue_overlay.is_active() or scene._tutorial_overlay.is_active()): break
			for down in [true,false]:
				var key := InputEventKey.new()
				key.keycode = KEY_ENTER
				key.pressed = down
				get_viewport().push_input(key, true)
				await get_tree().process_frame
	elif index < 0 and not voyage and selection.get("document","") in ["map","plan","book","bag"]:
		scene.document(selection.document)
	_busy = false
	visible = active
	set_process_input(active)


func skip_opening(room: String) -> bool:
	return active and _busy and selection.get("id") not in PrologueEntry.IDS and not room.is_empty() and selection.get("mode") != "entry"


func _input(event: InputEvent) -> void:
	if active and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_F5, KEY_F6]:
		get_viewport().set_input_as_handled()
		_switch(event.keycode == KEY_F6)


func _switch(leave: bool) -> void:
	if _busy or not active: return
	if leave:
		_busy = true
		_back = true
		_return_to_lab.call_deferred()
	else:
		launch(selection)


func _return_to_lab() -> void:
	_reset_overlay()
	if get_tree().change_scene_to_file(LAB) != OK:
		_busy = false
		_back = false
		return
	_restore()


func _check_scene() -> void:
	if active and get_tree().current_scene != null and get_tree().current_scene.scene_file_path in [MENU,LAB]:
		_restore()


func _reset_overlay() -> void:
	settings._dismiss_interface_for_debug_navigation()
	get_tree().paused = false
	get_node("/root/SceneUI").set_interlude(false)
	get_node("/root/SceneUI").show()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _restore() -> void:
	active = false
	_busy = false
	hide()
	set_process_input(false)
	progress.active_slot = _previous_slot
	progress.restore(_before,false)
	progress.persistence_enabled = _persist
	_before.clear()
	settings.set_ui_material_context()
