extends SceneTree
## Two private slots. Exercise the real map mask, scene changes and disk save.
var failures := 0
var checks := 0
var progress: ProgressState
var settings: SettingsMenu

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	return ok

func _frames(n:=10) -> void:
	for i in n: await process_frame

func _click(pos: Vector2, code:=MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.global_position = pos
		e.button_index = code
		e.pressed = down
		root.push_input(e,true)
	await _frames()

func _slot(n: int) -> void:
	change_scene_to_file("res://scenes/MainMenu.tscn")
	await _frames()
	current_scene._select_slot(n)
	await _frames(15)

func _fixture(slot: int, old: bool) -> void:
	_check(progress.create_slot(slot)==OK, "create private slot")
	progress.unlock_blueprint()
	progress.unlock_map()
	progress.set_story_flag(&"prologue.violet_legacy_acquired")
	progress.set_progress_value(&"prologue.layout_version", PrologueFourRooms.PROLOGUE_LAYOUT_VERSION)
	progress.set_progress_value(&"prologue.room", 13)
	if old:
		progress.set_story_flag(&"prologue.completed")
		progress.set_story_flag(&"prologue.announcement_reached")
		progress.set_session_location(&"prologue_end",&"announcement",&"prologue_end")
		progress.set_snapshot(&"prologue.first_map.presentation",{"phase":"complete","destination_id":"rahn_crossing"})
	else:
		progress.set_snapshot(&"prologue.first_map.presentation",{"phase":"map_open"})
	_check(progress.commit_scene()==OK,"save map fixture")
	await _slot(slot)

func _in_chapter() -> bool:
	return current_scene != null and current_scene.scene_file_path=="res://scenes/Chapter.tscn"

func _map_and_resume() -> void:
	await _fixture(1,false)
	if not _check(current_scene is PrologueFourRooms and settings._document_open and settings._first_map_required,"map restored"): return
	var rect := settings._document_rendered_rect()
	await _click(settings._document_host.map.disc_center(&"blue",rect))
	_check(not progress.story_flag(&"prologue.completed") and settings._document_open,"no shortcut into blue")
	await _click(settings._document_host.map.disc_center(&"violet",rect))
	if not _check(_in_chapter(),"Violet disc opens Chapter"): return
	_check(not settings._document_open and not paused,"closed prologue map")
	_check(progress.story_flag(&"prologue.completed") and progress.snapshot(&"player.resonators").equipped.size()==3,"retained inheritance")
	_check(current_scene.active_id=="bank" and not current_scene.model.has("Журнал"),"quiet bank")
	await _click(Vector2(479,504))
	if not _check(current_scene.active_id=="ferry" and current_scene.speech.visible and current_scene.model.has("Журнал"),"journal on meeting Rahn"): return
	current_scene.speech.skip()
	await _frames()
	await _click(Vector2(595,588),MOUSE_BUTTON_RIGHT)
	await _click(Vector2(739,588),MOUSE_BUTTON_RIGHT)
	await _click(Vector2(266,479))
	await create_timer(1.0).timeout
	print("receiver: ",current_scene.active_id," / ",current_scene.model.s.results," / ",current_scene.note," / ",current_scene.waves.balls.size())
	if not _check(current_scene.model.s.results.get("ferry")=="03" and current_scene.speech.visible,"two waves and dialogue"): return
	var line: Dictionary = current_scene.model.s.speech.duplicate(true)
	await _slot(1)
	if not _check(_in_chapter(),"resume from menu"): return
	_check(current_scene.active_id=="ferry" and current_scene.speech.visible and current_scene.model.s.speech==line,"resume dialogue")
	_check(current_scene.waves.balls.size()==2 and current_scene.model.s.bag.count("Журнал")==1,"retained devices and journal")
	_check(ChapterOneJournal.path_totals(progress).golden==1,"one result, no duplicates")
	current_scene.speech.skip()
	await _frames()
	await _click(current_scene.canvas.ferry_rect().get_center())
	await create_timer(2.8).timeout
	_check(current_scene.active_id=="shore" and "03" in current_scene.model.s.witnessed,"crossing after loading")
	_check(progress.session_location().scene_id==&"shore","saved arrival")

func _legacy() -> void:
	await _fixture(2,true)
	if not _check(current_scene is PrologueFourRooms,"old announcement"): return
	var enter = current_scene.find_child("ContinueToChapter",true,false)
	if not _check(is_instance_valid(enter),"continue control on old announcement"): return
	await _click(enter.get_global_rect().get_center())
	_check(_in_chapter() and current_scene.active_id=="bank" and current_scene.model.s.results.is_empty(),"old slot enters empty chapter")
	await _slot(2)
	_check(_in_chapter(),"do not repeat announcement")
	await _slot(1)
	_check(_in_chapter() and current_scene.active_id=="shore" and current_scene.model.s.results.get("ferry")=="03","slots independent")

func _run() -> void:
	progress = root.get_node("Progress") as ProgressState
	settings = root.get_node("Settings") as SettingsMenu
	progress.save_directory = OS.get_cache_dir().path_join("ellipsis-handoff-%s-%s" % [OS.get_process_id(),Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(progress.save_directory)!=OK:
		quit(2)
		return
	await _map_and_resume()
	await _legacy()
	if is_instance_valid(current_scene): current_scene.queue_free()
	await _frames(3)
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	progress.deactivate_slot(false)
	# При --fixed-fps таймер игры опережает реальный аудиопоток.
	for i in 30:
		OS.delay_msec(10)
		await process_frame
	print("chapter_handoff: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
