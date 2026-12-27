extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/reading_marks.gd
## Exercise a real handover and resume, not just the saved list of entries.

const Violet := preload("res://scripts/developer/VioletPresets.gd")
const Voyage := preload("res://scripts/developer/VoyagePresets.gd")
const Journal := preload("res://scripts/chapter/r26/VioletJournal.gd")
var progress: ProgressState
var nav: GlobalNavigationHud
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	return ok


func _frames(n := 5) -> void:
	for i in n: await process_frame


func _load(scene: String) -> bool:
	var slot := progress.active_slot
	if is_instance_valid(current_scene):
		unload_current_scene()
		await _frames()
	progress.deactivate_slot(false)
	if not _check(progress.activate_slot(slot)==OK,"load slot %d"%slot): return false
	if not _check(change_scene_to_file(scene)==OK,scene): return false
	await scene_changed
	await _frames()
	return true


func _marked(button: Button) -> bool:
	return button.get_node("Unread").visible


func _journal() -> void:
	if not _check(progress.create_slot(1)==OK,"fresh slot"): return
	Violet.prepare(progress,Violet.snapshot("shore",2))
	progress.commit_scene()
	if not await _load(Violet.SCENE): return
	var h = current_scene
	_check(h.in_dialogue() and not nav.journal_button.visible,"Rahn still has the journal")
	_check(not h.ui.has_node("PathPoint"),"no premature point")
	h.speech.skip()
	h.tell("Под латаным парусом мастерская.")
	await _frames()
	_check(h.receiving_document and not nav.journal_button.has_node("JournalPickup"),"an active monologue takes precedence")
	h.tell("")
	await _frames()
	_check(nav.journal_button.has_node("JournalPickup") and not h.ui.has_node("PathPoint"),"animated handover before point")
	h.document("book")
	_check(h.overlay=="","cannot consume the entry before the lesson")
	h.document("menu")
	await _frames(42)
	_check(h.settings.is_open() and not h.journal_gift.is_active(),"pause menu suspends pickup")
	h.settings.close_settings()
	await _frames(3)
	_check(nav.journal_button.has_node("JournalPickup"),"pickup resumes after settings")
	if not await _load(Violet.SCENE): return
	h = current_scene
	await _frames(55)
	if not _check(h.journal_gift.is_active() and paused,"resume pending handover after reload"): return
	_check(h.journal_gift._errand.title=="Поручение Астарима","live errand on the lesson card")
	var body: Label = h.journal_gift._body
	_check(body.get_line_count()>=3 and body.get_line_count()*body.get_line_height()<=body.size.y,"dot explanation fits the lesson")
	var preview: Button = h.journal_gift._button
	_check(_marked(preview) and preview.get_node("JournalCaption").get_theme_font_size("font_size")==24,"pinned preview and native caption size")
	_check(not h.ui.has_node("PathPoint") and _marked(nav.journal_button),"preview is not a read")
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	root.push_input(event,true)
	await _frames()
	_check(not paused and progress.is_tutorial_completed(&"violet.journal"),"lesson completed")
	_check(h.ui.has_node("PathPoint") and h.ui.get_node("PathPoint").text.contains("Серый"),"correct point after the lesson")
	h.document("book")
	if not _check(h.overlay=="book","journal opens"): return
	var book = h.pages.get_child(0)
	_check(not h.ui.reading.unread_entry(0,book.sections[0][0]),"read the displayed errand")
	_check(h.ui.reading.unread_entry(2,book.sections[2][1]) and _marked(nav.journal_button),"decision still unread")
	book._change(Journal.PATHS,0)
	_check(book.selected==1 and not h.ui.reading.unread_entry(2,book.sections[2][1]),"read the specific decision")
	for tab in book.sections.size():
		for i in book.sections[tab].size(): book._change(tab,i)
	_check(not _marked(nav.journal_button),"read all pages")
	h.close_page()
	if not await _load(Violet.SCENE): return
	h = current_scene
	_check(not h.receiving_document and not h.ui.has_node("PathPoint"),"no repeated delivery or point")
	_check(not _marked(nav.journal_button),"read state survived reload")
	h.actions.note("Книга Ладьи")
	h.actions.note("Книга Раковины")
	h.sync()
	h.document("book")
	book = h.pages.get_child(0)
	var notes: Array = book.sections[Journal.NOTES]
	book._change(Journal.NOTES,notes.size()-1)
	_check(_marked(nav.journal_button) and h.ui.reading.unread_entry(1,notes[-2]),"reading one note leaves the other")
	book._change(Journal.NOTES,notes.size()-2)
	_check(not _marked(nav.journal_button),"last note clears the mark")
	h.close_page()
	h.move("vh")
	if h.in_dialogue(): h.speech.skip()
	h.move("port")
	var updated: Array = Journal.entries(h.model)[Journal.TASKS]
	_check(h.ui.reading.unread_entry(0,updated[0]),"new information in the same errand")


func _press_button(button: Button) -> void:
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = button.get_global_rect().get_center()
		click.global_position = click.position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click,true)
		await process_frame

func _bag() -> void:
	if not _check(progress.create_slot(2)==OK,"bag slot"): return
	Voyage.prepare(progress,Voyage.snapshot("winch"))
	progress.set_progress_value(&"reading.voyage",{})
	progress.commit_scene()
	if not await _load(Voyage.SCENE): return
	var stage = current_scene.stage
	stage.document("bag")
	if not _check(stage.overlay=="bag" and _marked(nav.bag_button),"opening the bag alone reads nothing"): return
	stage.ui.pick("pin")
	_check(stage.ui.reading.unread_item("pin"),"selecting a part is not examining it")
	stage.inspect_good(stage.inventory().entries.pin.inspect)
	await process_frame
	_check(stage.inspecting() and stage.aside._panel.get_global_rect().end.y < 580,"observations leave Take in hand accessible")
	_check(not stage.ui.reading.unread_item("pin") and stage.ui.reading.unread_item("handle"),"examine only the wedge")
	var examine: Button
	var take: Button
	for button in stage.pages.find_children("*","Button",true,false):
		if button.text in ["Осмотреть","Examine"]: examine = button
		if button.text in ["Взять в руку","Take in hand"]: take = button
	if _check(is_instance_valid(examine) and is_instance_valid(take),"both bag actions visible while reading"):
		await _press_button(examine)
		_check(stage.inspecting() and not stage.aside.is_typing() and stage.aside._dialogue.visible_characters == -1,
				"repeated Examine shows the whole item description")
		await _press_button(take)
		_check(not stage.inspecting() and stage.overlay=="bag" and stage.armed.is_empty(),
				"closing the description cannot take the item")
		if is_instance_valid(take):
			await _press_button(take)
			_check(stage.armed=="pin","the next click takes the item")
	stage.close_page()
	if not await _load(Voyage.SCENE): return
	stage = current_scene.stage
	_check(not stage.ui.reading.unread_item("pin") and _marked(nav.bag_button),"per-item state survived reload")
	for id in stage.inventory().items:
		stage.document("bag")
		stage.ui.pick(id)
		stage.arm_item(id)
	_check(not _marked(nav.bag_button),"using the last item clears the mark")


func _migration() -> void:
	if not _check(progress.create_slot(3)==OK,"old slot"): return
	Violet.prepare(progress,Violet.snapshot("port",2,"action"))
	progress.commit_scene()
	if not await _load(Violet.SCENE): return
	_check(current_scene.model.has("Журнал") and not current_scene.receiving_document,"old journal without lesson")
	_check(not _marked(nav.journal_button) and not _marked(nav.bag_button),"no retroactive marks")
	current_scene.actions.note("Книга Ладьи")
	current_scene.sync()
	_check(_marked(nav.journal_button),"new information works after migration")


func _run() -> void:
	progress = root.get_node("Progress")
	nav = root.get_node("Settings")._navigation_hud
	progress.save_directory = OS.get_cache_dir().path_join("ellipse-reading-%s-%s"%[OS.get_process_id(),Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(progress.save_directory)!=OK:
		quit(2)
		return
	create_timer(60).timeout.connect(func(): push_error("reading check timed out"); quit(1))
	for test in [_journal,_bag,_migration]:
		await test.call()
		if is_instance_valid(current_scene): unload_current_scene()
		await _frames()
		progress.deactivate_slot(false)
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	# Let the audio thread release its final playback streams before shutdown.
	for i in 25:
		OS.delay_msec(10)
		await process_frame
	print("reading marks: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)
