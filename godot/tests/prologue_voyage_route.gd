extends "res://tests/prologue_voyage_battles.gd"
## Normal route from a fresh profile, then a visit without equipment and early assembly.
## Battles use the same live input driver as the retry / combat regression suite.
const Places := preload("res://scripts/adventure/PrologueVoyagePlaces.gd")
const ChapterInterface := preload("res://scripts/chapter/ChapterInterface.gd")
var menu: SettingsMenu
var continuous_profile:=false
var full_read:bool = "--read" in OS.get_cmdline_user_args()
var prologue_lines:=0

func finish_line(panel) -> void:
	if not full_read: return
	for tick in 1200:
		if not panel.is_typing(): break
		await process_frame
	_check(not panel.is_typing(),"печатание реплики закончилось")
	for hold in 12: await process_frame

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
	if failures==0: await _old_crane_saves()
	if failures==0: await _old_winch_saves()
	if failures==0: await _slot_resume()
	await _finish_audio()
	print("voyage route %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func _old_crane_saves() -> void:
	# In the previous version an inventory pickup and the second instrument
	# were independent. Restore both orders without producing a second sail.
	for equipped in [false,true]:
		var packed := Presets.snapshot("voyage:boom")
		packed.done.bundle_sail = true
		if not equipped: packed.done.erase("second")
		Presets.prepare(progress,packed)
		await _start_scene()
		if not equipped:
			await _receive_second()
		else:
			await _confirm_lesson("hook")
		_check(not game.done.has("bundle_sail") and not game.done.has("hung")
				and not game.stage.inventory().items.has("bundle_sail"),"carried sail migrates to the deck")
		_points({"netted":Vector2(926,293),"crane_hook":Vector2(926,122)})
		await _close()
	for delivered in [false,true]:
		var legacy := Presets.snapshot("voyage:boom")
		legacy.at = "boom"
		legacy.devices = {"voyage_boom":[{"position":Vector2(647,370)}]}
		if delivered: legacy.done.cargo = true
		Presets.prepare(progress,legacy)
		await _start_scene()
		_check(game.at=="camp" and not game.stage.is_detail(),"old crane save returns to the camp")
		_check(not game.stage.board.devices.has("voyage_boom"),"retired field discarded")
		_check("bundle_sail" not in game.stage.inventory().items,"no duplicate sail after migration")
		if delivered:
			_absent(["load","bundle_sail"])
			await _hit("case")
			_check("part" in game.stage.inventory().items,"old delivery still permits pickup")
		else:
			await _confirm_lesson("arc")
			_check(game.done.has("hung") and is_instance_valid(game.adventure.item_by_id("load")),"loaded crane restored")
		await _close()

func _old_winch_saves() -> void:
	for assembled in [false,true]:
		var legacy := Presets.snapshot("voyage:winch", "interactive" if assembled else "entry")
		legacy.at = "winch"
		legacy.devices = {"voyage_winch":{"balls":[{"p":Vector2(647,370),"i":0}]}}
		if assembled:
			# A broken lock used to replace a trip for the crank.
			legacy.done.erase("handle")
			legacy.done.erase("turn")
			legacy.done.rip = true
		Presets.prepare(progress,legacy)
		await _start_scene()
		_check(game.at=="ship" and not game.stage.is_detail(),"old winch save opens the deck")
		_check(not game.stage.board.devices.has("voyage_winch") and game.adventure.resonance_field().placed_count()==0,
				"retired winch coordinates are discarded")
		_absent(["brake","brake_out","slot"])
		if assembled:
			_check(game.done.has_all(["mount","fix","turn"]) and game.stage.inventory().items.is_empty(),
					"assembled winch still works without a trip home")
			await _wind(true)
			await _fire("case",2)
			_check(game.at=="ship" and game.done.has("sail"),"hoisted from old save")
			await _search_task()
		else:
			_check(game.stage.inventory().items.size()==3,"all three loose parts restored")
			_points({"socket":Vector2(514,410),"axle":Vector2(349,379)})
		await _close()

func _slot_resume() -> void:
	battle = "profile"
	progress.deactivate_slot(false)
	progress.save_directory = OS.get_cache_dir().path_join("ellipsis-voyage-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	if not _check(DirAccess.make_dir_recursive_absolute(progress.save_directory)==OK,"private saves"): return
	progress.persistence_enabled = true
	for visit in 4:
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
				await _confirm_lesson("inspect")
				await _hit("table")
				await _hit("handle")
				await _until(func(): return game._tutorial_overlay.is_active(),1.7)
				await _confirm_lesson("bag")
			1:
				_check(game.at=="table" and game.done.has("handle") and not game.talk.active(),"resume by the table")
				await _hit("first")
				await _fit()
				await _back()
				await _hit("camp")
				_check(game._tutorial_overlay.is_active() and paused,"save an unread lesson")
			2:
				_check(game.at=="camp" and game._equipped_resonators().size()==1,"saved camp and blueprint")
				_check(game.done.has("handle") and game.done.has("left"),"packed tools survive")
				await _confirm_lesson("receiver")
				await _field_controls()
				await _click(game.stage.art_space.to_global(Vector2(540,540)),MOUSE_BUTTON_RIGHT)
				_check(game.adventure.resonance_field().placed_count()==1,"one handmade instrument")
				await _hit("case")
				_check(game.at=="camp" and not game._tutorial_overlay.is_active(),"receiver is on the camp field")
				await _read_note(game.stage)
				await _hit("home")
				_check(game.adventure.resonance_field().placed_count()==0,"separate house field")
				await _hit("camp")
				_check(game.adventure.resonance_field().placed_count()==1,"camp layout survives a trip home")
			3:
				_check(not game._tutorial_overlay.is_active() and not paused,"read lesson survives reload")
				var queue: Array = game.adventure.resonance_field().queue_entries()
				if _check(game.at=="camp" and queue.size()==1,"camp layout survives loading"):
					_check(queue[0].position.distance_to(Vector2(540,540))<1,"restored in painting coordinates")
					_check(queue[0].instance.effect_radius()==Rules.TRAINING_VIOLET_RADIUS,"no full instrument borrowed from the chapter")
		_check(progress.commit_scene()==OK,"slot saved")
		progress.deactivate_slot(false)
		await _close()
	progress.persistence_enabled = false

func _field_controls() -> void:
	var field = game.stage
	var nav = menu._navigation_hud
	_check(field.canvas.get_global_rect().size==SceneUiContract.STAGE_RECT.size,"common fixed frame")
	await _key(KEY_J)
	await _key(KEY_M)
	_check(not menu._document_open and field.overlay=="","no unavailable documents on hotkeys")
	await _click(nav.blueprint_button.get_global_rect().get_center())
	_check(menu._document_open and field.overlay=="plan","FIFO opens the existing blueprint")
	await _key(KEY_B)
	_check(field.overlay=="" and not menu.is_open(),"B closes the document")
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.physical_keycode = KEY_TAB
	key.pressed = true
	root.push_input(key,true)
	await process_frame
	_check(field.canvas.hint,"Tab reveals field")
	field.canvas._find_hint_points()
	_check(not field.canvas.hint_points.has("astarim"), "teacher is still working at home")
	for id in ["glass","pin","ship","home","range","crane_hook","case"]:
		if _check(field.canvas.hint_points.has(id),"marker for "+id):
			var local: Vector2 = field.canvas.hint_points[id]
			_check(field.canvas.target_at(local)==id,"clickable marker for "+id)
	key.pressed = false
	root.push_input(key,true)
	await process_frame
	_check(not field.canvas.hint,"Tab release")
	await _click(nav.menu_button.get_global_rect().get_center())
	_check(field.overlay=="menu" and field._paused_field,"pause from active field")
	_check(not nav.blueprint_button.visible,"no legacy scroll on top of pause")
	await _key(KEY_ESCAPE)
	_check(field.overlay=="" and not field._paused_field,"resume by Escape")

func _arrival() -> void:
	if not continuous_profile:
		progress.reset_for_new_game(false)
		await _start_scene()
	_check(game.talk.active() and game.at=="home","arrival")
	var intro: Dictionary = game.talk.snapshot()
	await _click(menu._navigation_hud.bag_button.get_global_rect().get_center())
	_check(game.stage.overlay=="bag" and not game.talk._overlay.visible,"inspect bag without advancing dialogue")
	await _key(KEY_ESCAPE)
	_check(game.talk._overlay.visible and game.talk.snapshot()==intro,"resume the same line")
	var dialogue: InterludeOverlay = game.talk._overlay
	_check(dialogue.is_typing(),"the greeting is still typing")
	if full_read:
		await finish_line(dialogue)
		prologue_lines+=1
	else:
		await _click(dialogue._panel.get_global_rect().get_center())
	_check(game.talk.snapshot()==intro and not dialogue.is_typing() and (full_read or dialogue._dialogue.visible_characters==-1),
			"click reveals the whole greeting without changing speakers")
	await _click(dialogue._panel.get_global_rect().get_center())
	_check(dialogue._message_index==1 and dialogue.is_typing(),"next click starts the reply once")
	await _read()
	var diagram: TutorialDiagram = game._tutorial_overlay._diagram
	_check(is_instance_valid(diagram._wide) and is_instance_valid(diagram._detail)
			and diagram._wide.is_visible_in_tree() and not diagram._detail.visible,
			"the table lesson starts with the whole hut")
	await _until(func(): return diagram._clock >= 2.92, 3.2)
	_check(diagram._detail.is_visible_in_tree() and diagram._detail.modulate.a > .99, "the table lesson approaches the worktop")
	await _confirm_lesson("inspect")
	_check(game.done.has("intro") and not progress.is_blueprint_unlocked(),"no early documents")
	_check(game.stage.ui is ChapterInterface, "shared chapter HUD")
	_check(menu._navigation_hud.bag_button.is_visible_in_tree(),"bag")
	_check(not menu._navigation_hud.journal_button.is_visible_in_tree(),"no journal")
	# Check the painting as well as the object ids. The generic driver can
	# find the last exposed pixel of a prop even if the real landing is blocked.
	_points({"astarim":Vector2(358,214),"camp":Vector2(1095,362),
		"stones":Vector2(114,461),"chart":Vector2(291,516),"table_plan":Vector2(514,496),
		"table_first":Vector2(640,455),"table_handle":Vector2(758,455)})
	await _hit("masks")
	var remark: String = game.stage.note
	_check(game.stage.aside.is_typing() and not remark.is_empty(),"mask observation in progress")
	await _hit("masks")
	_check(game.stage.note==remark and game.stage.inspecting() and not game.stage.aside.is_typing()
			and game.stage.aside._dialogue.visible_characters==-1,"repeat inspection reveals the masks line")
	await _key(KEY_ENTER)
	_check(not game.stage.inspecting(),"Enter dismisses the revealed observation")
	await _hit("masks")
	var line := Vector2(392,598)
	_check(game.stage.aside._dialogue.get_global_rect().has_point(line) and
			not game.stage.canvas.target_at(game.stage.art_space.to_local(line)).is_empty(),
			"the observation covers the table")
	await _click(line)
	_check(game.at=="home" and game.stage.note==remark and game.stage.aside._dialogue.visible_characters==-1,
			"clicking the typing line reveals it without opening the table behind it")
	await _click(line)
	_check(game.at=="home" and not game.stage.inspecting(),"dismissing the line still leaves the table closed")
	for point in [Vector2(394,631),Vector2(514,496),Vector2(640,455),Vector2(758,455)]:
		await _point_cursor(point)
		var compass: PhaseCursor = game.adventure.field_cursor()
		_check(compass._side == &"T" and is_equal_approx(compass._bearing,deg_to_rad(-68)), "one bearing onto the desk and its three props")

func _point_cursor(p: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = game.stage.art_space.to_global(p).round()
	motion.global_position = motion.position
	root.push_input(motion, true)
	await process_frame
	await process_frame
	_check((root.get_node("SceneUI") as SceneUiRuntime)._context_label.text.is_empty(), "hover alone writes no feedback")

func _fresh() -> void:
	await _arrival()
	await _advice("desk")
	await _oral()
	await _hit("table")
	_points({"stones":Vector2(159,316),"chart":Vector2(270,390)})
	await _hit("stones")
	_check(game.stage.aside.is_typing(),"observation at the desk")
	await _hit("first")
	_check(game.stage.inspecting() and not game.stage.aside.is_typing() and not game.done.has("first"),
			"pressing the Violet reveals the observation in close-up")
	await _hit("first")
	_check(not game.stage.inspecting() and not game.done.has("first"),"closing the observation leaves the Violet on the desk")
	await _hit("first")
	await _fit()
	_check(game._equipped_resonators().size()==1,"fitted the first Violet")

func _points(points: Dictionary) -> void:
	for id in points:
		var point: Vector2 = game.stage.art_space.to_global(points[id]).round()
		var actual: String = game.stage.canvas.target_at(game.stage.art_space.to_local(point))
		_check(actual==id, "%s %s at %s, got %s" % [game.at,id,point,actual])

func _absent(ids: Array) -> void:
	for id in ids:
		_check(not is_instance_valid(game.adventure.item_by_id(id)), game.at+" cleared "+id)

func _read() -> void:
	for click in 120:
		if not game.talk.active(): break
		if continuous_profile:
			await _key(KEY_ENTER)
		else:
			game.talk.advance()
			await process_frame
	await process_frame

func _read_note(stage) -> void:
	if not stage.inspecting(): return
	if stage.aside.is_typing():
		await _key(KEY_ENTER)
		if not _check(stage.inspecting() and not stage.aside.is_typing(),"Enter reveals the observation"): return
	await _key(KEY_ENTER)
	_check(not stage.inspecting(),"Enter closes the observation")

func _hit(id:String) -> void:
	var obj: AdventureItem = game.adventure.item_by_id(id)
	battle = game.at+"/"+id
	if not _check(is_instance_valid(obj),battle): return
	var stage = game.stage
	var rect := obj.current_rect()
	# A transparent centre or an overlapping object is not clickable. Check
	# the actual hit mask at the same rounded screen pixel we will press.
	var points := PackedVector2Array([obj.center_position()])
	for y in 9:
		for x in 9:
			points.append(stage.art_space.to_global(rect.position + rect.size * Vector2(x+.5,y+.5)/9.0))
	for point in points:
		var p: Vector2 = point.round()
		if not SceneUiContract.STAGE_RECT.has_point(p): continue
		if game.at in Places.DETAILS and SceneUiContract.DETAIL_BACK.has_point(p): continue
		if stage.canvas.target_at(stage.art_space.to_local(p))!=id: continue
		await _click(p)
		return
	_check(false, "no exposed part of hotspot")

func _key(code: Key) -> void:
	if full_read and code==KEY_ENTER and is_instance_valid(game):
		if game is PrologueFourRooms:
			if game.talk.active() and game.talk._answers.is_empty():
				await finish_line(game.talk._overlay)
				prologue_lines+=1
		elif game.speech.visible:
			await finish_line(game.speech._overlay)
			prologue_lines+=1
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)
	await process_frame
	await process_frame

func _back(escape:=false) -> void:
	var parent: String = Places.DETAILS.get(game.at,"")
	var back := game.stage.ui.get_node_or_null("LeaveDetail") as Button
	if not _check(back!=null and back.is_visible_in_tree() and not back.disabled,"visible close-up exit"): return
	_check(back.get_global_rect()==SceneUiContract.DETAIL_BACK and back.text=="Отойти","chapter return button")
	if escape: await _key(KEY_ESCAPE)
	else: await _click(back.get_global_rect().get_center())
	_check(game.at==parent and game.stage.overlay=="","return to "+parent)

func _bag_button(caption: String) -> bool:
	for node in game.stage.pages.find_children("*","Button",true,false):
		var button := node as Button
		if not button.is_visible_in_tree() or button.disabled: continue
		# Item captions are Labels under the button; the action has its own text.
		var label := button.text
		for child in button.get_children():
			if child is Label: label = child.text
		if label==caption:
			await _click(button.get_global_rect().get_center())
			return true
	return _check(false,"missing bag button "+caption)

func _arm(id: String) -> void:
	await _read_note(game.stage)
	battle = game.at+"/bag/"+id
	var icon: Button = menu._navigation_hud.bag_button
	if not _check(icon.is_visible_in_tree() and not icon.disabled,"bag available"): return
	await _click(icon.get_global_rect().get_center())
	if not _check(game.stage.overlay=="bag","bag opens from navigation"): return
	_check(not menu._navigation_hud.blueprint_button.visible,"no duplicate blueprint above the bag")
	if not await _bag_button(Places.PARTS[id][0]): return
	if not _check(game.stage.ui.selection==id,"card selects "+id): return
	if not await _bag_button("Взять в руку"): return
	_check(game.stage.overlay=="" and game.stage.mode=="use" and game.stage.armed==id,"held "+id)

func _pry() -> void:
	for binding in InputMap.action_get_events(&"crossbar"):
		if not binding is InputEventKey: continue
		var code: Key = binding.physical_keycode if binding.physical_keycode!=KEY_NONE else binding.keycode
		await _key(code)
		_check(game.stage.inspecting() and not game.adventure.is_prying_tool_selected(),"observation blocks the crossbar")
		await _read_note(game.stage)
		await _key(code)
		_check(game.stage.mode=="pry" and game.stage.armed=="","crossbar selected through input")
		return
	_check(false,"missing crossbar key")

func _fit() -> void:
	await process_frame
	if not _check(menu._document_open and menu._open_document_id==&"blueprint","open blueprint"): return
	var first: bool = game._pending=="first"
	var third: bool = game._pending=="third"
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
	if first: await _confirm_lesson("resonator")
	if third: await _confirm_lesson("trio")

func _fire(id:String, count:int, extra:=false) -> void:
	await _read_note(game.stage)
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
	var shot: Vector2 = game.stage.art_space.to_global(Vector2(485,481)) if game.at=="camp" else Vector2(784,564)
	if not _check(game.stage.canvas.target_at(game.stage.art_space.to_local(shot))=="","clear volley point"): return
	await _click(shot)
	await create_timer(2.2).timeout
	if game.at=="camp" and game._fading>0:
		await _until(func(): return game._fading<=0, 4.0)

func _ring_lesson() -> void:
	_check(game._after == "ring" and game.stage._paused_field, "the stands rise after the briefing")
	await _until(func(): return game._tutorial_overlay.is_active(), 1.4)
	_check(game._after == "" and game.stage.plate._rise == 1.0, "ring glint completes before the lesson")
	for id in ["target0","target1"]:
		var item: AdventureItem = game.adventure.item_by_id(id)
		_check(item.position == item.current_rect().position and item.scale == Vector2.ONE and item.rotation == 0,
			"stand upright in its field position")
	await _confirm_lesson("ring")

func _arena(n:int) -> void:
	await _read_note(game.stage)
	if n==2:
		_absent(["third"])
		_check(is_instance_valid(game.adventure.item_by_id("fixed_violet")),"live mounting before second trial")
	# Click the painted circle, independent of the hotspot definition.
	_points({"range":Vector2(630,462), "":Vector2(630,634)})
	_check(game.stage.canvas.exits.has("range"), "trial %d has a ring entrance"%n)
	var point: Vector2 = [Vector2(520,434),Vector2(730,480),Vector2(630,462)][n-1]
	await _point_cursor(point)
	_check(game.stage.arena_exit("range") and game.adventure.field_cursor()._side == &"arena",
			"the ring is a combat entrance for both Tab and the live cursor")
	_check(is_equal_approx(game.adventure.field_cursor()._bearing, deg_to_rad(3.0)),
			"the claw points along the firing line in trial %d" % n)
	await _click(game.stage.art_space.to_global(point).round())
	if not _check(game._arena_active,"trial %d"%n): return
	battle="a%d"%n
	await _confirm_lesson(TRIAL_LESSONS[n-1])
	await _trial(n)
	if n==3 and failures==0:
		_check(game.done.has("crossbar") and not game.done.has("third"),"tool came from the debris")
		if not _check(game.talk.snapshot().get("kind")=="found" and not game._tutorial_overlay.is_active(),
				"pickup leads straight to the conversation before the tool lesson"): return
		await _key(KEY_ENTER)
		await _key(KEY_ENTER)
		_check(game.talk._find.is_visible_in_tree(),"teacher sees the actual bar")
		var line:Dictionary = game.talk.snapshot()
		if not continuous_profile:
			var saved := progress.serialize()
			await _close()
			progress.restore(saved,false)
			await _start_scene()
		_check(line==game.talk.snapshot() and game.talk._find.is_visible_in_tree(), "resume at the find, not back on the platform")
		await _read()
		_check(not game.done.has("find_pending") and not game.talk.active(), "one comment on the nickname")
		await _confirm_lesson("pry")
	if n==2 and failures==0:
		_check(game.talk.snapshot().get("kind")=="winch","Astyrim reports that the sail is tied to the yard")
		await _read()
		_absent(["fixed_violet"])
		_points({"third":Vector2(644,245)})
		_check(not game.done.has("third") and game._equipped_resonators().size()==2,"victory releases the mounting without collecting the device")

func _extract_third() -> void:
	await _read_note(game.stage)
	var bypasses: int = game._pry_bypass_count
	_points({"third":Vector2(644,245)})
	await _hit("third")
	if not _check(not game.done.has("third") and not menu._document_open and is_instance_valid(game.adventure.item_by_id("third")),
			"inspection leaves the third Violet in the platform"): return
	await _pry()
	await _hit("third")
	_check(game._after=="pry" and not game.done.has("third"),"lever acts before the board breaks")
	await _until(func(): return game.done.has("third"),1.4)
	if not _check(game.done.has("third") and game._pending=="third" and game.at=="camp","pry the freed device out on the platform"): return
	_check(game._pry_bypass_count==bypasses,"the prying tool is the intended action")
	await _fit()
	_absent(["third","fixed_violet"])
	_check(game._equipped_resonators().size()==3,"all three fitted in the Blueprint")
	_check(game.stage.plate._removed, "a scar replaces the torn plank")
	for i in 3:
		var unit: ResonatorInstance = game.training_resonators[i]
		_check(ResonatorVisualCatalog.texture_for_instance(unit) == ResonatorVisualCatalog.TRAINING_TEXTURES[i],
				"distinct instrument artwork %d" % (i+1))

func _advice(key:String) -> void:
	await _read_note(game.stage)
	await _hit("astarim")
	if not _check(game.talk.snapshot().get("advice")==key, "advice: "+key): return
	await _key(KEY_1)
	_check(game.talk.snapshot().get("page")=="advice", "asked the current question")
	for step in 4:
		if game.talk.snapshot().get("page")!="advice": break
		await _key(KEY_ENTER)
	_check(game.talk._answers.size()==3,"return to advice, oral exam and goodbye")
	await _key(KEY_3)
	_check(not game.talk.active(),"leave teacher")

func _oral() -> void:
	await _hit("astarim")
	await _key(KEY_2)
	for topic in 6:
		for line in 12:
			if game.talk.snapshot().get("page")=="topics": break
			await _key(KEY_ENTER)
		if not _check(game.talk._answers.size()==6, "five oral exam topics and a way out"): return
		if topic > 0: _check(game.done.has("topic%d"%(topic-1)), "student answered the question")
		await _key(KEY_1+topic)
	_check(game.talk.snapshot().get("page")=="grade", "Astarim lets the misunderstanding stand")
	await _read()
	_check(not game.done.has("oath") and not game.done.has("a1"),"answers never replace the real trials")


func _search_task() -> void:
	if not _check(game.talk.snapshot().get("kind")=="scavenge", "teacher sends the player to search the debris"): return
	await _read()
	_check(not game.done.has("search_pending") and not game.done.has("crossbar"), "no reward until the pickup")


func _wind(held:bool) -> void:
	await _read_note(game.stage)
	await _hit("crank")
	_check(game._fading>0 and not game.done.has("taut"),"the crank turns in real time")
	await create_timer(2.2).timeout
	_check(game.done.has("taut")==held,"the pawl must hold the drum")


func _no_tool() -> void:
	await _read_note(game.stage)
	await _key(KEY_E)
	game.stage.tool("pry")
	_check(not game.adventure._ability_hud._crossbar_slot.visible and game.stage.mode!="pry"
			and not game.adventure.is_prying_tool_selected(),"no inventory tool or key before the fall")


func _voyage() -> void:
	await _fresh()
	if failures: return
	await _back()
	_absent(["table_first","table_plan"])
	await _hit("camp")
	await _lesson_controls()
	await _confirm_lesson("receiver")
	_absent(["astarim"])
	_points({"home":Vector2(115,155),
		"pin":Vector2(171,408),"glass":Vector2(247,170),"cloth":Vector2(354,182),
		"case":Vector2(1082,227),"crane_hook":Vector2(926,122),"ship":Vector2(1072,315),"range":Vector2(630,462)})
	_check(not game.stage.canvas.exits.has("range"),"no trial exit behind raised sail")
	await _read_note(game.stage)
	await _hit("home")
	_points({"astarim":Vector2(358,214),"chart":Vector2(291,516)})
	await _advice("sail")
	await _hit("camp")
	_check(not game._tutorial_overlay.is_active(),"no repeat when coming back for the screen")
	await _fire("glass",1)
	if not _check(game.done.has("glass"),"ordinary wave frees the screen"): return
	_absent(["glass","cloth"])
	_check(game.adventure.resonance_field().placed_count()==0,"no player device under the lowered sail")
	_check(game.talk.snapshot().get("kind")=="exam", "teacher comes to explain the first trial")
	_check(game._fading<=0 and not game.adventure.item_by_id("astarim").visible,
			"the briefing covers Astyrim's arrival")
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	var line:Dictionary = game.talk.snapshot()
	if not continuous_profile:
		var saved := progress.serialize()
		await _close()
		progress.restore(saved,false)
		await _start_scene()
	_check(game.talk.snapshot()==line,"resume at the same exam line")
	_check(game.stage.plate._rise==0.0, "the stands stay down during the briefing")
	await _read()
	await _ring_lesson()
	_points({"astarim":Vector2(237,254)})
	_absent(["target2","sentinel_l","sentinel_r"])
	_points({"target0":Vector2(493,255),"target1":Vector2(801,255),"fixed_violet":Vector2(644,245)})
	_check(game.stage.canvas.exits.has("range") and not game.stage.canvas.exits.has("down"),"single training entrance")
	await _hit("target0")
	_check(game.at=="camp" and game.stage.inspecting(),"inspecting a target never starts a battle")
	await _click(game.stage.art_space.to_global(Vector2(540,540)),MOUSE_BUTTON_RIGHT)
	_check(not game.stage.inspecting() and game.adventure.resonance_field().placed_count()==0,
			"right click dismisses the observation without placing a Violet")
	await _hit("down")
	_check(game.at=="camp" and not game._arena_active,"sail inspection stays in Adventure")
	await _key(KEY_SPACE)
	_check(game.stage.inspecting() and not game.stage.aside.is_typing(),"Space reveals the sail observation")
	await _key(KEY_SPACE)
	_check(not game.stage.inspecting(),"Space closes the sail observation")
	await _advice("trial")
	await _hit("home")
	_absent(["astarim","chart","distant_sail"])
	await _hit("camp")
	_check(not game.talk.active() and game.done.has("briefed") and not game._tutorial_overlay.is_active(),"no second automatic briefing or ring lesson")
	await _arena(1)
	if failures: return
	await _receive_second()
	if failures: return
	await _hit("ship")
	await _advice("hang")
	await _hit("camp")
	await _fire("case",2)
	_check(not game.done.has("cargo") and not game.done.has("hung"), "arc cannot transport a sail on the ground")
	await _read_note(game.stage)
	await _hit("netted")
	_check(not game.done.has("hung") and game.stage.inventory().items.is_empty(), "the net is inspected, never pocketed")
	await _read_note(game.stage)
	await _hook()
	if not continuous_profile:
		var caught := progress.serialize()
		await _close()
		progress.restore(caught,false)
		await _start_scene()
	_check(game.done.has("hung") and not game._tutorial_overlay.is_active(),"the catch survives a save without repeating the lesson")
	_points({"load":Vector2(926,276)})
	var landed: AdventureItem = game.adventure.item_by_id("distant_bonnet")
	_check(is_instance_valid(landed) and not landed.visible, "single bundle before lifting")
	await _hit("ship")
	await _advice("crane")
	await _hit("camp")
	_check(game.adventure.resonance_field().z_index>game.adventure.item_by_id("case").z_index,"wave passes in front of the receiver")
	await _fire("case",2)
	if not _check(game.done.has("cargo") and game.at=="camp","FF transfers sail on the camp field"): return
	_check(game.talk.snapshot().get("kind")=="delivery","teacher calls back from the deck")
	await _read()
	await _until(func():return game._fading<=0,1.3)
	_absent(["load","bundle_sail","netted"])
	landed = game.adventure.item_by_id("distant_bonnet")
	_check(is_instance_valid(landed) and landed.visible and not landed.interaction_enabled, "bundle on deck, out of reach from the training ground")
	_check(game.adventure.resonance_field().placed_count()==0,"cargo transfer frees both instruments")
	await _hit("ship")
	await _advice("cargo")
	_check(is_instance_valid(game.adventure.item_by_id("load")),"the bundle reached the ship")
	_points({"bow":Vector2(148,305),"helm":Vector2(1151,426),
		"camp":Vector2(1032,357),"winch":Vector2(470,372),"astarim":Vector2(793,287),
		"socket":Vector2(514,410),"axle":Vector2(349,379)})
	await _hit("winch")
	_check(game.at=="ship" and not game.stage.is_detail() and not game.stage.canvas.exits.has("winch"),
			"inspecting the drum keeps the player on deck")
	_absent(["brake","brake_out","slot"])
	await _read_note(game.stage)
	await _hit("socket")
	_check(not game.done.has("mount"),"empty housing")
	await _read_note(game.stage)
	await _hit("camp")
	await _no_tool()
	await _hit("fixed_violet")
	_check(not game.done.has("third") and game._pending=="","charged mount stays bolted until both targets are down")
	await _arena(2)
	if failures: return
	_absent(["load","sentinel_l","sentinel_r"])
	_points({"target0":Vector2(466,279),"target1":Vector2(829,278)})
	await _hit("ship")
	await _advice("pickup")
	_absent(["third"])
	await _hit("camp")
	await _hit("case")
	_check("part" in game.stage.inventory().items,"receiver removed from camp")
	_check(menu._navigation_hud.bag_button.has_node("BagPickup") and not game._tutorial_overlay.is_active(),"first receiver pickup flies into the bag")
	await _until(func(): return game._tutorial_overlay.is_active(),1.7)
	await _confirm_lesson("bag")
	if not continuous_profile:
		var packed := progress.serialize()
		await _close()
		progress.restore(packed,false)
		await _start_scene()
	_check(game.stage.ui.reading.unread_item("part") and not game._tutorial_overlay.is_active(),"unseen receiver, read lesson after reload")
	await _arm("part")
	_check(not game.stage.ui.reading.unread_item("part"),"holding the receiver clears its dot")
	await _click(game.stage.art_space.to_global(Vector2(485,481)))
	_check(game.stage.armed=="part" and game.stage.mode=="use", "miss on the boards keeps the receiver in hand")
	await _hit("home")
	await _hit("table")
	_check(game.stage.is_detail() and game.stage.armed=="part", "receiver survives close-up")
	game.stage.leave_detail()
	await process_frame
	await _hit("camp")
	await _hit("ship")
	_check(game.at=="ship" and game.stage.armed=="part","held receiver reaches ship")
	await _key(KEY_ESCAPE)
	await _advice("mount")
	await _arm("part")
	await _key(KEY_ESCAPE)
	_check(game.at=="ship" and game.stage.mode=="" and game.stage.armed=="" and game.stage.overlay=="",
			"Escape puts the part away without opening the menu")
	await _hit("socket")
	_check(not game.done.has("mount"),"carrying the receiver is not enough")
	await _arm("part")
	await _hit("socket")
	_points({"case":Vector2(514,410)})
	_absent(["socket","slot"])
	_check(game.at=="ship" and "part" not in game.stage.inventory().items,"receiver fitted on deck")
	_check(game.adventure.resonance_field().z_index>game.adventure.item_by_id("case").z_index,"ship waves above receiver")
	await _fire("case",2)
	_check(game.done.has("mount") and not game.done.has("sail"),"rattle")
	await _advice("find_pin")
	await _hit("camp")
	await _hit("pin")
	_absent(["pin","case"])
	await _hit("ship")
	await _advice("fix")
	await _arm("pin")
	await _hit("pawl")
	await _fire("case",2)
	_check(game.done.has("fix") and not game.done.has("sail"),"drum still needs the crank")
	await _advice("find_handle")
	await _hit("camp")
	await _hit("home")
	_absent(["astarim","chart","table_first","table_plan"])
	await _hit("table")
	await _hit("handle")
	await _back()
	_absent(["table_handle"])
	await _hit("camp")
	await _hit("ship")
	await _advice("turn")
	await _arm("handle")
	await _hit("axle")
	_check(game.done.has("turn") and is_instance_valid(game.adventure.item_by_id("crank")),"crank fitted on the axle")
	await _advice("wind")
	await _fire("case",2)
	_check(not game.done.has("sail"),"the fitted handle must be turned")
	await _wind(true)
	await _advice("hoist")
	_check(game._equipped_resonators().size()==2 and not game.done.has("third"),"two handmade Violets for the winch")
	await _fire("case",2)
	if not _check(game.done.has("sail") and game.at=="ship","hoisted"): return
	_check(game.adventure.resonance_field().placed_count()==0,"winch placements leave a free field for the joint test")
	await _search_task()
	await _advice("trial3")
	_absent(["heavy","furled","load","third"])
	await _hit("camp")
	await _no_tool()
	await _hit("third")
	_check(not game.done.has("third"),"the bolts still hold")
	await _arena(3)
	if failures: return
	await _read_note(game.stage)
	await _hit("ship")
	await _advice("third")
	_check(not is_instance_valid(game.adventure.resonance_field()._ally),"no test without third")
	await _hit("camp")
	await _extract_third()
	if failures: return
	_check(not game.adventure.item_by_id("range"),"empty camp")
	_check(game.adventure.resonance_field().placed_count()==0,"no abandoned devices on the cleared platform")
	_absent(["astarim","target2","glass","second","third","fixed_violet","load","pin"])
	_points({"target0":Vector2(466,279),"target1":Vector2(829,278)})
	await _read_note(game.stage)
	await _hit("ship")
	await create_timer(1.65).timeout
	await _advice("pair")
	await _fire("bow",2)
	if not _check(game.done.has("test"),"joint volley"): return
	_check(game.adventure.resonance_field().placed_count()==0,"joint exercise returns the instruments")
	if not _check(game.talk.snapshot().get("page") == "ready" and not game.done.has("oath"),
			"the joint volley opens the conversation, not the duel"): return
	for step in 5:
		if game.talk.snapshot().get("page") != "ready": break
		await _key(KEY_ENTER)
	if not _check(game.talk._answers.size() == 3, "questions, postpone, ready"): return
	await _key(KEY_2)
	_check(not game.talk.active() and not game.done.has("departure_pending"), "postpone without another volley")
	await _hit("camp")
	await _hit("home")
	_check(not game.adventure.item_by_id("packs"),"empty house")
	await _hit("camp")
	await _hit("ship")
	_check(not game.talk.active(), "no repeat on returning to the deck")
	await _hit("astarim")
	await _key(KEY_3)
	await _read()
	if not _check(game.at=="duel" and game._arena_active,"oath"): return
	battle="duel"
	await _duel()
	if failures: return
	_check(game.talk.snapshot().get("kind") == "loss", "loss before pickup")
	_check(game._audio.current_music_cue_id() == &"voyage.loss", "quiet passage after the duel")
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
	_check(game._audio.current_music_cue_id() == &"voyage.loss", "inheritance continues the lament")
	await _fit()
	_check(game.talk.snapshot().get("kind") == "legacy" and game.at == "solo", "alone at the helm after fitting")
	_check(game._audio.current_music_cue_id() == &"voyage.setting_sail", "departure rhythm")
	await _read()
	_check(not menu._document_open and not menu.is_map_unlocked(), "no course before filling the sail")
	_check(game.at=="solo" and not game.adventure.item_by_id("astarim"),"alone")
	_absent(["camp","third","heavy"])
	_points({"rope":Vector2(990,281),"wheel":Vector2(1106,380)})
	await _hit("rope")
	_check(game.adventure.item_by_id("rope").definition.texture==null,"released rope leaves only the ring")
	_check(game.stage.canvas.target_at(Vector2(990,281))=="","no invisible rope across empty sky")
	await _fire("bow",2)
	_check(game.at=="solo" and game.done.has("loose"),"bow alone cannot sail")
	await _fire("bow",2,true)
	if not _check(game.at=="solo" and game.done.has("solo") and game.talk.snapshot().get("kind") == "map", "sail filled before the course"): return
	await _read()
	if not _check(menu._document_open and menu._first_map_required, "map immediately before flight"): return
	await _click(menu._document_host.map.disc_center(&"violet",menu._document_rendered_rect()))
	if not _check(game.at=="flight" and is_instance_valid(game._flight),"selected Violet launches the ship"): return
	_check(game._audio.current_music_cue_id() == &"prologue.mood.celestial_archipelago", "flight theme")
	game.perform_scene_transition = true
	current_scene = game
	await _until(func():return progress.story_flag(&"prologue.completed"),35)
	for i in 6: await process_frame
	game=current_scene
	_check(game.world.screen=="crash" and game.world.has_fact("visited:crash"),"flight to F-00")
	if not failures:
		await _landing()
	if not continuous_profile: await _close()

func _landing() -> void:
	# Continue in the actual chapter instance created by the flight.
	if not _check(game.speech.visible and game.speech._partner.is_empty(), "alone on the shore"): return
	for i in 8:
		if not game.speech.visible: break
		await _key(KEY_ENTER)
	_check(not game.speech.visible,"control after arrival")
	var touches := {"wreck":Vector2(539,374),"tideline":Vector2(310,252)}
	for spot in touches:
		var point: Vector2 = touches[spot]
		if not _check(game.canvas.target_at(point) == spot, "landing inspection " + spot): return
		await _click(game.art_space.to_global(point))
		_check(game.active_id == "crash" and not game.note.is_empty(), "on-site observation " + spot)
		await _read_note(game)
	for id in ["bank", "crash", "bank", "ferry"]:
		var route_found := false
		for route in game.model.room().routes:
			if route.to != id: continue
			var point := Vector2(route.pin[0], route.pin[1])
			if not _check(game.canvas.target_at(point) == id, "visible exit to " + id): return
			await _click(game.art_space.to_global(point))
			route_found = true
			break
		if not _check(route_found and game.world.screen == id, "walk to " + id): return
		await _read_note(game)
	_check(not game.speech.visible, "return to shore without repeating the monologue")
	_check(game.canvas.target_at(Vector2(881,485)) == "ferry.01", "Rahn is reachable after landing")
	_check(not game.model.has("Журнал"), "no journal before the crossing")

func _lesson_controls() -> void:
	var card: TutorialOverlay = game._tutorial_overlay
	await _key(KEY_ESCAPE)
	_check(menu.is_open() and card.is_active() and paused,"pause key stays available")
	await _key(KEY_ESCAPE)
	await _click(menu._menu_button.get_global_rect().get_center())
	_check(menu.is_open() and card.is_active() and paused, "menu over the lesson")
	await _key(KEY_ESCAPE)
	_check(not menu.is_open() and card.is_active() and paused, "resume reading")
	await _key(KEY_B)
	await _click(Vector2(520,360),MOUSE_BUTTON_RIGHT)
	_check(card.is_active() and not menu._document_open and game.adventure.resonance_field().placed_count()==0,
			"reading blocks the underlying field and documents")
	var action := &"place_resonator"
	var bindings := InputMap.action_get_events(action)
	var event := InputEventKey.new()
	event.keycode = KEY_F8
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action,event)
	menu.bindings_changed.emit()
	_check(not card._body.text.contains("F8") and menu.get_action_short_text(action)=="F8"
			and card._diagram.INPUT_PROMPTS.texture_for_action(action)==null,"binding goes into the keycap")
	card.set_language("en")
	_check(card._title.text=="VIOLET RECEIVERS" and card._diagram.english and not card._body.text.contains("F8"),"translated lesson")
	card.set_language("ru")
	InputMap.action_erase_events(action)
	for binding in bindings: InputMap.action_add_event(action,binding)
	menu.bindings_changed.emit()
	_check(not card._body.text.contains("F8"),"restored bindings")


func _receive_second() -> void:
	await _until(func():return game.talk.active(),1.25)
	if not _check(game.talk.snapshot().get("kind")=="crane","teacher hands over the second Violet after the first trial"): return
	_absent(["sentinel_l","sentinel_r","second","bundle_sail","down"])
	_check(game.done.has_all(["second","gift_pending"]) and not menu._document_open,"presentation before fitting")
	await _read()
	_check(menu._document_open and game._fading<=0 and not is_instance_valid(game.adventure.item_by_id("astarim")),
			"the Blueprint opens directly over Astyrim's departure")
	await _fit()
	await _confirm_lesson("hook")
	_check(game._equipped_resonators().size()==2 and not game.done.has("gift_pending"),"second equipped during handover")
	_absent(["astarim","second","load"])
	_points({"fixed_violet":Vector2(644,245),"netted":Vector2(926,293),"crane_hook":Vector2(926,122)})
	_check("bundle_sail" not in game.stage.inventory().items,"no sail in the bag")

func _hook() -> void:
	await _hit("crane_hook")
	_check(game.done.has("hung") and game._after=="catch","only the hook catches the net")
	await _until(func():return game._tutorial_overlay.is_active(),1.6)
	await _confirm_lesson("arc")
	_absent(["netted","crane_hook","bundle_sail"])
	_check(game.stage.armed=="" and game.at=="camp" and not game.done.has("cargo"),"net hangs from hook until a pair fires")
	_points({"load":Vector2(926,276)})

func _early() -> void:
	await _arrival()
	await _hit("camp")
	_check(not game._tutorial_overlay.is_active(),"the wave lesson waits for an instrument")
	await _read_note(game.stage)
	await _hit("pin")
	_check(menu._navigation_hud.bag_button.has_node("BagPickup") and not game._tutorial_overlay.is_active(),
			"early wedge points to the bag before lesson")
	await _until(func():return game._tutorial_overlay.is_active(),1.7)
	await _confirm_lesson("bag")
	await _no_tool()
	await _hit("glass")
	if not _check(not game.done.has("break") and is_instance_valid(game.adventure.item_by_id("glass")), "no early shortcut"): return
	await _read_note(game.stage)
	await _hit("range")
	_check(game.at=="camp" and not game._arena_active,"no exam without a Violet")
	await _read_note(game.stage)
	await _hit("home")
	await _advice("desk")
	await _hit("table")
	await _hit("handle")
	await _hit("first")
	await _fit()
	await _back(true)
	await _hit("camp")
	await _confirm_lesson("receiver")
	await _fire("glass",1)
	await _read()
	await _ring_lesson()
	await _advice("trial")
	await _arena(1)
	await _receive_second()
	if failures: return
	await _hook()
	await _fire("case",1)
	_check(not game.done.has("cargo"),"single front cannot release cargo")
	await _fire("case",2)
	await _read()
	await _until(func():return game._fading<=0,1.3)
	await _hit("case")
	_check(not game._tutorial_overlay.is_active(),"no repeat bag lesson")
	await _read_note(game.stage)
	await _hit("ship")
	await _advice("trial2")
	await _no_tool()
	await _arm("handle")
	await _hit("winch")
	_check(game.done.has("turn") and not game.done.has("mount"),"crank can go on first")
	await _wind(false)
	await _arm("pin")
	await _hit("socket")
	_check(not game.done.has("mount") and not game.done.has("fix") and game.stage.armed=="pin",
			"the wedge stays in hand after trying the receiver socket")
	await _arm("part")
	await _hit("winch")
	await _arm("pin")
	await _hit("winch")
	await _wind(true)
	await _fire("case",2)
	if not _check(game.done.has("turn") and game.done.has("fix") and not game.done.has("sail"),"idle drum"): return
	if not continuous_profile:
		var saved := progress.serialize()
		await _close()
		progress.restore(saved,false)
		await _start_scene()
	_check(game.at=="ship" and game.done.has_all(["fix","turn","taut"]) and not game.done.has("a2"),"early assembly survives reload")
	_check(game.stage.inventory().items.is_empty() and is_instance_valid(game.adventure.item_by_id("crank")),
			"assembled parts stay on deck")
	await _hit("camp")
	await _arena(2)
	if failures: return
	await _hit("range")
	if not _check(game.at=="camp" and not game._arena_active, "must hoist before the debris lesson"): return
	await _read_note(game.stage)
	await _hit("ship")
	_check(not game.done.has("sail"),"must fire again")
	await _fire("case",2)
	_check(game.at=="ship" and game.done.has("sail") and not game.done.has("third"),"early route")
	await _search_task()
	await _hit("camp")
	_check(game.stage.canvas.exits.has("range"),"third trial opens with two instruments")
	await _arena(3)
	if not failures: await _extract_third()
