extends "res://scripts/TutorialOverlay.gd"
## The ferry outcome has already changed the world. Show it to the player
## only after Rahn's goodbye, the handover and the journal lesson.

const Book := preload("res://scripts/chapter/ChapterJournal.gd")
const PENDING := &"violet.journal.pending"
const LESSON := {
	"id":"violet.journal",
	"title":{"ru":"Журнал", "en":"Journal"},
	"body":{
		"ru":"Бесцветный записывает сюда текущие дела, наблюдения и принятые решения.\nЗаписи обновляются автоматически.\nКрасная точка отмечает новые записи и предметы в Сумке.",
		"en":"The Colourless records current tasks, observations and decisions here.\nEntries update automatically.\nA red dot marks new entries and new items in the bag."
	}
}

var _host
var _flight: Tween
var _paused_flight := false
var _preview: Control
var _button: Button
var _errand: Dictionary


func _ready() -> void:
	super._ready()
	_host = get_parent()
	_diagram.hide()
	finished.connect(_acknowledge)
	set_process(false)
	if _host.progress.story_flag(PENDING) and _host.state.has("Журнал"):
		start()


func start() -> void:
	_host.receiving_document = true
	_host.progress.set_story_flag(PENDING)
	set_process(true)


func _process(_delta: float) -> void:
	if _host.in_dialogue() or _host.inspecting() or _host.overlay != "" or _host.settings.is_open():
		if _flight and _flight.is_running():
			_flight.pause()
			_paused_flight = true
		return
	var nav: GlobalNavigationHud = _host.settings._navigation_hud
	if not _flight:
		if not nav.journal_button.is_visible_in_tree(): return
		_flight = nav.show_journal_pickup()
		_host.snd.cue("book")
		return
	if _flight.is_valid():
		# A completed tween is still valid for the remainder of its final
		# frame. Only resume a flight we explicitly paused.
		if _paused_flight:
			_paused_flight = false
			_flight.play()
		return
	set_process(false)
	_preview = Control.new()
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.position = _diagram.position
	_preview.size = _diagram.size
	_panel.add_child(_preview)
	# Snapshot the actual button without its input connections. A preview
	# never opens an entry and therefore cannot consume its unread mark.
	_button = nav.journal_button.duplicate(0) as Button
	_button.position = Vector2(30,99)
	# Lay out the caption at its actual font size. Scaling the button would
	# also magnify its tiny rasterized navigation label.
	_button.size *= 1.9
	for part: Control in _button.get_children():
		part.position *= 1.9
		part.size *= 1.9
	_button.get_node("JournalCaption").add_theme_font_size_override("font_size",24)
	var pin: Control = _button.get_node("Unread")
	pin.scale = Vector2(1.9,1.9)
	pin.draw.connect(Book.Bead.paint.bind(pin,Vector2.ZERO))
	pin.show()
	_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.add_child(_button)
	_errand = Book.Violet.entries(_host.model)[Book.Violet.TASKS][0]
	_preview.draw.connect(_draw_page)
	show_card(LESSON,_host.settings.current_language)


func _refresh_text() -> void:
	super._refresh_text()
	if is_instance_valid(_button):
		_button.get_node("JournalCaption").text = _localize({"ru":"ЖУРНАЛ","en":"JOURNAL"})
		_preview.queue_redraw()


func _draw_page() -> void:
	var sheet := Book.Document.fitted(Book.BOOK,Book.SPREAD)
	var crop := Rect2(643,65,544,355).intersection(sheet)
	var source := Rect2((crop.position-sheet.position)/sheet.size*Book.BOOK.get_size(),crop.size/sheet.size*Book.BOOK.get_size())
	var pos := Vector2(214,6)
	var area := Rect2(pos,crop.size*.89)
	_preview.draw_texture_rect_region(Book.BOOK,area,source)
	var title: String = _errand.title
	var order: String = _errand.text.get_slice("\n",0)
	if _language == "en":
		title = "Astyrim’s errand"
		order = "Deliver Astyrim’s map to Pema Norbu in Tashi-Lo."
	_preview.draw_string(Book.Type.face(400,true),pos+Vector2(42,72),_errand.place,HORIZONTAL_ALIGNMENT_LEFT,382,20,Book.MUTED)
	_preview.draw_line(pos+Vector2(42,88),pos+Vector2(419,88),Book.MUTED,1,true)
	_preview.draw_string(Book.Type.face(700),pos+Vector2(42,128),title,HORIZONTAL_ALIGNMENT_LEFT,382,26,Book.RUBRIC)
	_preview.draw_multiline_string(Book.Type.face(),pos+Vector2(42,170),order,HORIZONTAL_ALIGNMENT_LEFT,378,23,-1,Book.INK)


func _acknowledge(id: String) -> void:
	_host.receiving_document = false
	_host.progress.set_story_flag(PENDING,false)
	_host.progress.mark_tutorial_completed(id)
	_host.save_game()
	for path in _host.world.PATHS:
		if _host.world.has_fact("result:S1.1:"+path):
			_host._announce_path(path)
			break


func _exit_tree() -> void:
	if _flight and _flight.is_valid():
		_flight.kill()
		var button: Button = _host.settings._navigation_hud.journal_button
		if button.has_node("JournalPickup"): button.get_node("JournalPickup").queue_free()
		_host.settings._navigation_hud.show_journal_art(true)
	super._exit_tree()
