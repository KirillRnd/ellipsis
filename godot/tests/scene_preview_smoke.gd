extends SceneTree
## --headless --fixed-fps 30 --path godot --script res://tests/scene_preview_smoke.gd
var checks := 0
var failures := 0
var preview
var settings: SettingsMenu
var progress: ProgressState


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1


func _frames(n:=5) -> void:
	for i in n: await process_frame


func _key(k: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.pressed = down
		e.keycode = k
		e.physical_keycode = k
		root.push_input(e,true)
		await process_frame
	await _frames()


func _start(id: String, mode: String, doc := "") -> void:
	_check(preview.launch({"id":id, "mode":mode, "variant":0, "document":doc}),"launch "+id)
	for i in 310:
		await process_frame
		if not preview._busy: break
	await _frames()
	_check(preview.active and not preview._busy and progress.active_slot==0 and not progress.persistence_enabled,"isolated entry "+id)


func _run() -> void:
	preview = root.get_node("ScenePreview")
	settings = root.get_node("Settings")
	progress = root.get_node("Progress")
	progress.save_directory = "user://preview-smoke"
	DirAccess.make_dir_recursive_absolute(progress.save_directory)
	_check(progress.create_slot(1)==OK, "create private profile")
	progress.set_progress_value(&"sentinel",123)
	progress.commit_scene()
	progress.deactivate_slot(false)
	var before := progress.serialize()
	var hash_before := FileAccess.get_sha256(progress.slot_save_path(1))
	change_scene_to_file(preview.LAB)
	await _frames()
	if await _checkpoints() != true: _check(false, "all checkpoints opened")
	_check(progress.persistence_enabled and progress.serialize()==before and progress.active_slot==0, "checkpoint profile restored")
	_check(FileAccess.get_sha256(progress.slot_save_path(1))==hash_before,"checkpoint session never wrote to slot")
	await _key(KEY_F6)
	_check(current_scene.find_child("SceneCatalog",true,false)!=null,"open catalogue")
	if await _exercise() != true: _check(false, "all steps finished")
	await _key(KEY_F6)
	_check(current_scene.scene_file_path==preview.LAB and not preview.active and not paused,"back from paused document")
	_check(progress.persistence_enabled and progress.serialize()==before and progress.active_slot==0,"restore exact previous state")
	_check(FileAccess.get_sha256(progress.slot_save_path(1))==hash_before,"never touch saves")
	unload_current_scene()
	var audio = root.get_node("Audio")
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for frame in 20:
		OS.delay_msec(10)
		await process_frame
	print("scene_preview_smoke: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _checkpoints() -> bool:
	_check(not preview.launch({"id":"save:unknown"}), "unknown save refused")
	await _key(KEY_F7)
	for i in 4:
		var pick = current_scene.find_child("SceneCatalog",true,false)
		if not pick or pick._group!="saves": return false
		await _key([KEY_1,KEY_2,KEY_3,KEY_4][i])
		await _key(KEY_TAB)
		_check(pick._index==i and not pick._modes.entry.visible and not pick._route_controls.visible, "fixed profile %d"%i)
		await _key(KEY_ENTER)
		if not preview.active or preview._busy: return false
		_check(progress.active_slot==0 and not progress.persistence_enabled,"disposable checkpoint session")
		_check(current_scene.active_id==["beacon","hub","hub","line"][i], "profile location %d"%i)
		var world = current_scene.world
		_check(world.save_state().gifts.size()==[2,2,6,6][i], "earned gifts %d"%i)
		_check(world.has_fact("flag:varn")== (i==3) and world.has_fact("flag:ready")== (i==3), "before and after well")
		_check(progress.story_flag(&"prologue.completed") and progress.story_flag(&"voyage.crash"),"full history")
		progress.set_story_flag(&"qa.checkpoint.changed")
		progress.commit_scene()
		await _key(KEY_F5)
		_check(preview.active and not progress.story_flag(&"qa.checkpoint.changed"),"F5 discards changes")
		_check(current_scene.world.save_state().gifts.size()==[2,2,6,6][i], "F5 restores gifts")
		await _key(KEY_F6)
		pick = current_scene.find_child("SceneCatalog",true,false)
		if not pick or pick._group!="saves" or pick._index!=i: return false
	await _key(KEY_ESCAPE)
	return not preview.active


func _exercise() -> bool:
	await _start("1.3","entry")
	_check(current_scene is PrologueFourRooms and current_scene.current_room==2,"prologue")
	await _start("4.2","action")
	_check(current_scene.current_room==11 and current_scene.arena.visible,"prologue boss")
	await _start("4.4","action")
	_check(settings._first_map_required and settings.is_open(),"required map")
	await _key(KEY_F6)
	_check(not paused and not settings.is_open() and not preview.active, "leave forced document")
	for id in ["sea","varn","race","battle","fight"]:
		await _start(id,"action")
		_check(current_scene.active_id==id and is_instance_valid(current_scene.trial) and id not in current_scene.model.s.cleared,"live trial "+id)
		_check(current_scene.model.has("Журнал") and current_scene.model.s.seen.size()>1,"inventory and journey "+id)
		var prev := current_scene.get_instance_id()
		await _key(KEY_F5)
		_check(prev!=current_scene.get_instance_id() and is_instance_valid(current_scene.trial),"restart "+id)
	await _start("varn","after")
	_check(not is_instance_valid(current_scene.trial) and "varn" in current_scene.model.s.cleared,"after actual encounter")
	await _start("zoom-02","action")
	_check(current_scene.is_detail() and current_scene.model.has("Журнал"),"zoom with parent and equipment")
	current_scene.leave_detail()
	await _frames()
	_check(current_scene.active_id=="stores","exit to port")
	for doc in ["book","bag","plan","map"]:
		await _start("exit","action",doc)
		_check(current_scene.overlay==doc,"document "+doc)
	return true
