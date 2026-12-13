extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/chapter_journal_smoke.gd

const Journal := preload("res://scripts/chapter/ChapterJournal.gd")
const State := preload("res://scripts/chapter/ChapterState.gd")
var book: Journal
var model: State
var failures := 0
var checks := 0
var sounds := []
var closed := false


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress:
		progress.persistence_enabled = false
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("chapter_journal: " + label)


func _run() -> void:
	model = State.new(JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json")))
	book = Journal.new()
	root.add_child(book)
	book.closed.connect(func(): closed = true)
	book.sound.connect(func(key): sounds.append(key))
	for test in [_first_page, _overheard, _outcomes, _layout, _navigation]:
		if await test.call() != true:
			_check(false, "%s interrupted" % test.get_method())
	book.queue_free()
	await process_frame
	print("chapter_journal_smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _first_page() -> bool:
	model.move("ferry")
	var prior := model.s.duplicate(true)
	book.open_book(model)
	await process_frame
	_check(book.visible and book.section == Journal.TASKS, "книга открыта на делах")
	_check(model.s == prior, "чтение ничего не меняет")
	_check(book.sections[Journal.TASKS].size() == 2, "в начале только два дела")
	_check("Пеме Норбу" in book.sections[Journal.TASKS][0].text, "поручение")
	_check(book._image != null, "иллюстрация на первом листе")
	_check(book.sections[Journal.NOTES].size() == 1, "наблюдение о пароме")
	_check(book.sections[Journal.CHANGES].is_empty(), "будущие изменения скрыты")
	model.act("ferry.01", "do")
	model.act("ferry.03", "pry")
	book.open_book(model)
	_check(book.sections[Journal.TASKS].size() == 1, "переправа закрыта")
	_check(book.sections[Journal.FINISHED].size() == 1, "состоявшееся решение")
	_check(book.sections[Journal.LAPSED].size() == 1, "обход больше не нужен")
	_check(book.sections[Journal.CHANGES].is_empty(), "берег ещё впереди")
	model.move("shore")
	book.open_book(model)
	_check(book.sections[Journal.CHANGES][0].text == model.data.goals["04"].effect, "изменение открыто")
	model.move("vh")
	model.move("port")
	model.act("port.03", "do")
	for i in 125:
		model.act("port.01" if i % 2 else "port.04", "look")
	book.open_book(model)
	var fragment: String = book.sections[Journal.EVIDENCE][0].text
	_check("Третью пену" in fragment and "Ветер" not in fragment and "Мыс" not in fragment, "только услышанные строки, независимо от длины истории")
	return true


func _measure_pages() -> bool:
	for tab in book.sections.size():
		var entries: Array = book.sections[tab]
		for i in entries.size():
			var entry: Dictionary = entries[i]
			var title: String = entry.title
			var lines := book._wrap(title, book._bold, 21, 398)
			_check(lines.size() <= 2, "название в оглавлении " + title)
			var y := 223 + 36 * book._wrap(title, book._bold, 29, 425).size() + 12
			for line in book._wrap(entry.text, book._roman, 22, 425):
				y += 15 if line.is_empty() else 31
			_check(y <= 596, "запись помещается на странице " + title + " / " + str(y))
			_check(not ("№" in entry.text or "КП-" in entry.text or "№" in title), "служебные обозначения " + title)
	return true


func _outcomes() -> bool:
	for goal in model.data.goals.values():
		model.restore({"room": goal.room, "bag": ["Журнал"], "seen": [goal.start, goal.room, goal.witness]})
		model.s.results[goal.start] = goal.number
		book.open_book(model)
		_check(book.sections[Journal.FINISHED].size() == 1, goal.number + " записано")
		_check(book.sections[Journal.CHANGES].is_empty(), goal.number + " прежнее посещение не открывает последствия")
		model.s.witnessed.append(goal.number)
		book.open_book(model)
		_check(book.sections[Journal.CHANGES].size() == 1 and book.sections[Journal.CHANGES][0].text == goal.effect, goal.number + " последствие")
		if not _measure_pages():
			return false
	return true


func _overheard() -> bool:
	model.restore({"room": "vh", "bag": ["Журнал"], "done": ["vh.03"]})
	book.open_book(model)
	_check(book.sections[Journal.NOTES].is_empty(), "обещание ещё не прозвучало")
	model.s.spoken.append_array(["vh-varn/0", "vh-cron/0", "vh-irvel/1", "vh-table", "vh-table/0"])
	book.open_book(model)
	_check(book.sections[Journal.NOTES].size() == 5, "записи о разговоре за столом")
	_check(_measure_pages(), "разговор за столом помещается")
	model.restore({"room": "song", "bag": ["Журнал"], "done": ["port.03"]})
	book.open_book(model)
	_check(book.sections[Journal.TASKS].size() == 1, "невыслушанный кормчий")
	for id in ["song.07", "song.01"]:
		model.act(id, "do")
	book.open_book(model)
	_check(book.sections[Journal.TASKS].size() == 2, "кормчий попросил помочь")
	_check(model.need_goal("11").is_empty() and not model.did("song.04"), "строки складываются сами")
	var lines: String = book.sections[Journal.EVIDENCE][0].text
	_check(lines.find("Мыс") < lines.find("Третью") and lines.find("Третью") < lines.find("Ветер"), "строки в порядке пения")
	return true


func _layout() -> bool:
	model.restore({"room": "hub", "seen": model.data.rooms.keys(), "bag": model.data.inventory.keys()})
	for room in model.data.rooms.values():
		for point in room.items:
			model.s.saw.append(point.id)
			model.s.done.append(point.id)
	model.s.done.append_array(["latch", "mirror", "gauge", "float", "weigh", "case", "arch"])
	for pair in model.data.pairs:
		model.s.mixes.append(pair.a + "|" + pair.b)
	book.open_book(model)
	_check(book.sections[Journal.NOTES].size() > 30, "наблюдения занимают несколько страниц")
	_check(book.sections[Journal.EVIDENCE].size() > 15, "свидетельства и сочетания")
	return _measure_pages()


func _click(p: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_screen_transform() * p
		event.global_position = event.position
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func _navigation() -> bool:
	await _click(book._tab_rect(Journal.NOTES).get_center())
	_check(book.section == Journal.NOTES, "закладка")
	await _click(Journal.NEXT.get_center())
	_check(book.selected == Journal.PER_PAGE, "следующая страница")
	await _click(book._row_rect(3).get_center())
	_check(book.selected == Journal.PER_PAGE + 3, "запись на второй странице")
	await _click(Journal.PREV.get_center())
	_check(book.selected == 0, "назад")
	var key := InputEventKey.new()
	key.keycode = KEY_END
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	_check(book.selected == book.sections[Journal.NOTES].size() - 1, "последняя запись")
	await _click(Journal.CLOSE.get_center())
	_check(closed and not book.visible and "book" in sounds and "button" in sounds, "закрытие и звуковые события")
	return true
