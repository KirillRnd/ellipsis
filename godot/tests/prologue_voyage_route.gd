extends "res://tests/prologue_voyage_battles.gd"
## Normal route from a fresh profile, then early assembly and the two crowbar cuts.
## Battles use the same live input driver as the retry / combat regression suite.
var menu: SettingsMenu

func _run() -> void:
	progress = root.get_node("Progress")
	progress.persistence_enabled = false
	menu = root.get_node("Settings")
	create_timer(320).timeout.connect(func():
		push_error("timeout at "+battle)
		quit(1))
	await _voyage()
	if failures==0: await _early()
	if is_instance_valid(game): await _close()
	if failures==0: await _slot_resume()
	root.get_node("Audio").stop_music(0)
	root.get_node("Audio").stop_all_sfx()
	print("voyage route %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func _slot_resume() -> void:
	battle = "profile"
	progress.deactivate_slot(false)
	progress.save_directory = OS.get_cache_dir().path_join("ellipsis-voyage-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	if not _check(DirAccess.make_dir_recursive_absolute(progress.save_directory)==OK,"private saves"): return
	progress.persistence_enabled = true
	for visit in 3:
		change_scene_to_file("res://scenes/MainMenu.tscn")
		for i in 8: await process_frame
		current_scene._select_slot(1)
		for i in 10: await process_frame
		game = current_scene
		if not _check(game.scene_file_path=="res://scenes/PrologueVoyage.tscn","new campaign from menu"): return
		match visit:
			0:
				_check(game.at=="home" and game.talk.active(),"fresh slot intro")
				await _read()
				await _hit("table")
				await _hit("handle")
			1:
				_check(game.at=="table" and game.done.has("handle") and not game.talk.active(),"resume by the table")
				await _hit("first")
				await _fit()
				await _back()
				await _hit("camp")
			2:
				_check(game.at=="camp" and game._equipped_resonators().size()==1,"saved camp and blueprint")
				_check(game.done.has("handle") and game.done.has("left"),"packed tools survive")
		_check(progress.commit_scene()==OK,"slot saved")
		progress.deactivate_slot(false)
		await _close()
	progress.persistence_enabled = false

func _fresh() -> void:
	progress.reset_for_new_game(false)
	await _start_scene()
	_check(game.talk.active() and game.at=="home","arrival")
	await _read()
	_check(game.done.has("intro") and not progress.is_blueprint_unlocked(),"no early documents")
	_check(menu._navigation_hud.bag_button.is_visible_in_tree(),"bag")
	_check(not menu._navigation_hud.journal_button.is_visible_in_tree(),"no journal")
	await _hit("table")
	await _hit("first")
	await _fit()
	_check(game._equipped_resonators().size()==1,"fitted the first Violet")

func _read() -> void:
	for click in 120:
		if not game.talk.active(): break
		game.talk.advance()
		await process_frame
	await process_frame

func _hit(id:String) -> void:
	var obj: AdventureItem = game.adventure.item_by_id(id)
	battle = game.at+"/"+id
	if not _check(is_instance_valid(obj),battle): return
	var p := obj.center_position()
	if id=="table": p = obj.current_rect().position+obj.current_rect().size*Vector2(.55,.82)
	if id=="boom": p = obj.current_rect().position+obj.current_rect().size*Vector2(.27,.42)
	if not _check(game.adventure._top_item_at(p)==obj, "accessible hotspot"): return
	await _click(p)

func _back() -> void:
	_check(game.tools.back.is_visible_in_tree(),"visible close-up exit")
	await _click(game.tools.back.get_global_rect().get_center())

func _fit() -> void:
	await process_frame
	if not _check(menu._document_open and menu._open_document_id==&"blueprint","open blueprint"): return
	for index in 3:
		if menu._blueprint_card_entries.is_empty(): break
		var pos := menu._blueprint_vertex_ids.find(&"")
		if pos<0: break
		var point: Vector2 = menu._blueprint_card_entries[0].rect.get_center()
		for down in [true,false]:
			var e := InputEventMouseButton.new()
			e.position = point if down else menu._blueprint_vertex_positions()[pos]
			e.global_position = e.position
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			root.push_input(e,true)
			await process_frame
	_check(menu._blueprint_lesson_complete(),"live drag")
	menu.close_document()
	await process_frame
	await process_frame

func _fire(id:String, count:int, extra:=false) -> void:
	battle = game.at+"/volley "+id
	var spot: AdventureItem = game.adventure.item_by_id(id)
	if not _check(spot!=null,"present"): return
	for i in count:
		var where := spot.center_position()+Vector2(0,64 if i==0 else -64)
		await _click(where,MOUSE_BUTTON_RIGHT)
		await create_timer(Rules.RESONATOR_PLACE_COOLDOWN).timeout
	if extra:
		await _click(game.adventure.item_by_id("helm").center_position()+Vector2(-62,61),MOUSE_BUTTON_RIGHT)
		await create_timer(Rules.RESONATOR_PLACE_COOLDOWN).timeout
	_check(game.adventure.resonance_field().placed_count()>=count+int(extra),"placement before firing")
	await _click(Vector2(784,564))
	await create_timer(2.2).timeout

func _arena(n:int) -> void:
	await _hit("range")
	if not _check(game._arena_active,"trial %d"%n): return
	battle="a%d"%n
	await _trial(n)

func _voyage() -> void:
	await _fresh()
	if failures: return
	await _back()
	await _hit("camp")
	await _fire("glass",1)
	if not _check(game.done.has("glass"),"ordinary wave frees the screen"): return
	await _arena(1)
	if failures: return
	await _hit("second")
	await _fit()
	await _hit("boom")
	await _fire("case",1)
	_check(not game.done.has("cargo"),"single front cannot release cargo")
	await _fire("case",2)
	if not _check(game.done.has("cargo") and game.at=="boom","FF transfers sail"): return
	await _back()
	await _hit("ship")
	await _hit("winch")
	await _hit("socket")
	_check(not game.done.has("mount"),"empty housing")
	await _back()
	await _hit("camp")
	await _arena(2)
	if failures: return
	await _hit("pin")
	await _hit("boom")
	await _hit("case")
	await _back()
	await _hit("home")
	await _hit("table")
	await _hit("handle")
	await _back()
	await _hit("camp")
	await _hit("ship")
	await _hit("winch")
	await _hit("socket")
	await _fire("case",2)
	_check(game.done.has("mount") and not game.done.has("sail"),"rattle")
	await _hit("slot")
	await _fire("case",2)
	_check(game.done.has("fix") and not game.done.has("sail"),"brake")
	await _hit("brake")
	await _fire("case",2)
	if not _check(game.done.has("sail") and game.at=="ship","hoisted"): return
	await _hit("third")
	await _fit()
	await _hit("camp")
	await _arena(3)
	if failures: return
	_check(game.done.has("empty") and not game.adventure.item_by_id("range"),"empty camp")
	await _hit("ship")
	await create_timer(1.65).timeout
	await _fire("bow",2)
	if not _check(game.done.has("test"),"joint volley"): return
	await _hit("camp")
	await _hit("home")
	_check(not game.adventure.item_by_id("packs"),"empty house")
	await _hit("camp")
	await _hit("ship")
	await _hit("astarim")
	game.talk.select_answer(2)
	await _read()
	if not _check(game.at=="duel" and game._arena_active,"oath"): return
	battle="duel"
	await _duel()
	if failures: return
	await _read()
	for i in 150:
		if game.done.has("bundle"): break
		var offset:Vector2 = game._legacy_death_position-game.player.global_position
		for action in ["move_up","move_down","move_left","move_right"]: Input.action_release(action)
		if absf(offset.x)>10: Input.action_press("move_left" if offset.x<0 else "move_right")
		if absf(offset.y)>10: Input.action_press("move_up" if offset.y<0 else "move_down")
		await process_frame
	for action in ["move_up","move_down","move_left","move_right"]: Input.action_release(action)
	if not _check(game.done.has("bundle"),"walking to inheritance"): return
	await _read()
	await _fit()
	await _read()
	if not _check(menu._document_open and menu._first_map_required,"map after legacy"): return
	await _click(menu._document_host.map.disc_center(&"violet",menu._document_rendered_rect()))
	_check(game.at=="solo" and not game.adventure.item_by_id("astarim"),"alone")
	await _hit("rope")
	await _fire("bow",2)
	_check(game.at=="solo" and game.done.has("loose"),"bow alone cannot sail")
	await _fire("bow",2,true)
	if not _check(game.at=="flight" and is_instance_valid(game._flight),"solo volley"): return
	game.perform_scene_transition = true
	current_scene = game
	await _until(func():return progress.story_flag(&"prologue.completed"),35)
	for i in 6: await process_frame
	game=current_scene
	_check(game.world.screen=="crash" and game.world.has_fact("visited:crash"),"flight to F-00")
	await _close()

func _early() -> void:
	await _fresh()
	await _back()
	await _hit("camp")
	await _hit("pin")
	game.adventure.select_prying_tool()
	await _hit("glass")
	if not _check(game.done.has("break"),"pry screen"): return
	await _arena(1)
	await _hit("second")
	await _fit()
	await _hit("boom")
	await _fire("case",2)
	await _hit("case")
	await _back()
	await _hit("ship")
	await _hit("winch")
	game.adventure.select_prying_tool()
	await _hit("brake")
	await _hit("socket")
	await _hit("case")
	await _fire("case",2)
	if not _check(game.done.has("rip") and game.done.has("fix") and not game.done.has("sail"),"idle drum"): return
	var saved := progress.serialize()
	await _close()
	progress.restore(saved,false)
	await _start_scene()
	_check(game.at=="winch" and game.done.has("fix"),"early assembly survives reload")
	await _back()
	await _hit("camp")
	await _arena(2)
	await _hit("ship")
	await _hit("winch")
	_check(not game.done.has("sail"),"must fire again")
	await _fire("case",2)
	_check(game.at=="ship" and game.done.has("sail"),"early route")
