extends SceneTree
const ORDER := [&"player-violet-third", &"player-violet-tyrian", &"player-violet-lissajous"]
## Three private slots. Exercise the real map mask, scene changes and disk save.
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

func _art_click(point: Vector2, code:=MOUSE_BUTTON_LEFT) -> void:
	await _click(current_scene.art_space.to_global(point).round(), code)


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
	if not old:
		progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": ORDER, "edge_item_ids": ["","",""]})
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
	return current_scene != null and current_scene.scene_file_path=="res://scenes/Violet.tscn"

func _map_and_resume() -> void:
	await _fixture(1,false)
	if not _check(current_scene is PrologueFourRooms and settings._document_open and settings._first_map_required,"map restored"): return
	var blueprint_button := settings._blueprint_button
	var map_button := settings._map_button
	var paper := settings._document_sheet
	var window := settings._document_root
	var rect := settings._document_rendered_rect()
	await _click(settings._document_host.map.disc_center(&"blue",rect))
	_check(not progress.story_flag(&"prologue.completed") and settings._document_open,"no shortcut into blue")
	await _click(settings._document_host.map.disc_center(&"violet",rect))
	if not _check(_in_chapter(),"Violet disc opens Chapter"): return
	_check(not settings._document_open and not paused,"closed prologue map")
	_check(progress.story_flag(&"prologue.completed") and progress.snapshot(&"player.resonators").equipped.size()==3,"retained inheritance")
	_check(current_scene.active_id=="bank" and not current_scene.model.has("Журнал"),"quiet bank")
	for key in ["map","plan"]:
		var button := map_button if key=="map" else blueprint_button
		_check(button.is_visible_in_tree(), "same prologue button visible in chapter " + key)
		await _click(button.get_global_rect().get_center())
		_check(settings.owns_documents(current_scene.model) and window.is_visible_in_tree() and paper.is_visible_in_tree(), key + " uses the very same document nodes as prologue")
		_check(settings._document_sheet == paper and settings._document_root == window, "no substitute paper")
		if key == "map":
			_check(settings._document_rendered_rect().is_equal_approx(rect), "map projection unchanged at handoff")
		else:
			_check(settings._blueprint_vertex_ids == ORDER and settings.blueprint_vertex_ids() == ORDER and current_scene.model.gear.vertices() == ORDER, "chapter uses inherited instruments")
		current_scene.close_page()
		await _frames(2)
		_check(not paused and not settings._document_open and current_scene.overlay=="", "return to bank")
	await _art_click(Vector2(479,504))
	if not _check(current_scene.active_id=="ferry" and not current_scene.model.has("Журнал"),"no journal before meeting Rahn"): return
	await _art_click(Vector2(883,489))
	if not _check(current_scene.speech.visible,"Rahn answers"): return
	current_scene.speech.skip()
	if not _check(!current_scene.model.has("Журнал"),"знакомство до помощи"): return
	await _frames()
	await _art_click(Vector2(595,588),MOUSE_BUTTON_RIGHT)
	await create_timer(.57).timeout
	await _art_click(Vector2(739,588),MOUSE_BUTTON_RIGHT)
	await _art_click(Vector2(266,479))
	await create_timer(1.0).timeout
	_check(current_scene.step("S1.1/G1") and not current_scene.speech.visible, "сначала видны оба стекла и паром")
	await create_timer(1.0).timeout
	print("receiver: ",current_scene.active_id," / ",current_scene.model.s.results," / ",current_scene.note," / ",current_scene.waves.balls.size())
	if not _check(current_scene.model.s.results.get("ferry")=="03" and current_scene.speech.visible,"two waves and dialogue"): return
	var line: Dictionary = current_scene.model.s.speech.duplicate(true)
	await _slot(1)
	if not _check(_in_chapter(),"resume from menu"): return
	_check(current_scene.active_id=="ferry" and current_scene.speech.visible and current_scene.model.s.speech==line,"resume dialogue")
	_check(current_scene.waves.balls.size()==2 and current_scene.model.s.bag.count("Журнал")==0,"после загрузки остаются приборы, Журнал ещё у Рахна")
	_check(ChapterOneJournal.path_totals(progress).golden==1,"one result, no duplicates")
	current_scene.speech.skip()
	await _frames()
	await _art_click(current_scene.canvas.ferry_rect().get_center())
	await create_timer(2.8).timeout
	_check(current_scene.active_id=="shore" and current_scene.step("S1.1/P3"),"crossing after loading")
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

var spoken_lines := 0
var replies := 0

# Read a complete exchange. Wait for the text animation even when the next
# click could reveal the sentence instantly. Only the displayed controls act.
func _listen() -> bool:
	var speech = current_scene.speech
	var stage = speech._overlay
	var field := SceneUiContract.GAMEPLAY_RECT
	for step in 90:
		if not speech.visible: return true
		if not _check(current_scene.ui.visible and current_scene.scene_ui.ability_visible(), "visible navigation during conversation"): return false
		if not _check(field.encloses(stage._panel.get_global_rect()), "conversation inside frame"): return false
		if speech._options.is_empty():
			for frame in 600:
				if not stage.is_typing(): break
				await process_frame
			if not _check(not stage.is_typing(), "complete line at " + current_scene.active_id): return false
			if not _check(stage._dialogue.get_line_count() <= stage._dialogue.get_visible_line_count(), "line fits: " + stage._dialogue.text): return false
			spoken_lines += 1
			await _click(Vector2(505, 555))
		else:
			var picked := 0
			for i in speech._options.size():
				var box: Rect2 = stage.answer_rect(i)
				if not _check(field.encloses(box), "visible reply: " + speech._options[i].text): return false
			# Ask the available questions in order, then leave the conversation.
			var key: String = speech._options[picked].key
			if not _check(speech._options[picked].number.is_empty(), "unexpected outcome " + key): return false
			replies += 1
			await _click(stage.answer_rect(picked).get_center())
	return _check(false, "conversation did not end in " + current_scene.active_id)


func _walk_to_bench() -> void:
	await _fixture(3, false)
	if not _check(current_scene is PrologueFourRooms and settings._first_map_required, "walk starts on the map"): return
	await _click(settings._document_host.map.disc_center(&"violet", settings._document_rendered_rect()))
	if not _check(_in_chapter() and current_scene.active_id=="bank", "walk reaches near shore"): return
	await _art_click(Vector2(479,504))
	await _art_click(Vector2(883,489))
	if not _check(current_scene.active_id=="ferry" and current_scene.speech.visible, "met Rahn"): return
	if not await _listen(): return
	if not _check(!current_scene.model.has("Журнал"), "Журнал пока у Рахна"): return
	await _art_click(Vector2(595,588),MOUSE_BUTTON_RIGHT)
	await create_timer(.57).timeout
	await _art_click(Vector2(739,588),MOUSE_BUTTON_RIGHT)
	await _art_click(Vector2(266,479))
	await create_timer(1.0).timeout
	if not _check(current_scene.model.s.results.get("ferry")=="03", "wave starts crossing"): return
	await create_timer(1.0).timeout
	if not await _listen(): return
	await _art_click(current_scene.canvas.ferry_rect().get_center())
	await create_timer(2.8).timeout
	if not _check(current_scene.active_id=="shore", "landed"): return
	_check(not current_scene.ui.has_node("PathPoint"), "Рахн ещё не попрощался")
	if not await _listen(): return
	_check(current_scene.model.s.bag.count("Журнал")==1, "Журнал получен один раз после переправы")
	var gift = current_scene.journal_gift
	for frame in 200:
		if gift.is_active() and gift._input_armed: break
		await process_frame
	if not _check(gift.is_active() and not current_scene.ui.has_node("PathPoint"), "Рахн ушёл, появился урок Журнала"): return
	await _click(gift._panel.get_global_rect().get_center())
	_check(not gift.is_active() and current_scene.ui.has_node("PathPoint"), "первое очко видно после урока")
	await _art_click(Vector2(873,214))
	if not _check(current_scene.active_id=="vh", "entered workshop"): return
	if not await _listen(): return
	await _art_click(Vector2(580,301))
	if not await _listen(): return
	await _art_click(Vector2(604,542))
	if not _check(current_scene.active_id=="z01" and current_scene.step("P1/T1"), "opened workbench after Kron's offer"): return
	if not await _listen(): return
	_check(spoken_lines > 30 and replies >= 3, "full dialogue with answers")
	_check(current_scene.ui.has_node("LeaveDetail"), "workbench has a way back")
	print("Map to workbench through input: %d lines, %d replies" % [spoken_lines, replies])


func _run() -> void:
	progress = root.get_node("Progress") as ProgressState
	settings = root.get_node("Settings") as SettingsMenu
	progress.save_directory = OS.get_cache_dir().path_join("ellipsis-handoff-%s-%s" % [OS.get_process_id(),Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(progress.save_directory)!=OK:
		quit(2)
		return
	await _map_and_resume()
	await _legacy()
	await _walk_to_bench()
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
