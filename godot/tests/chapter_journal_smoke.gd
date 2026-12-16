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
	# Mirror Chapter._ready and its modal state. The global Menu button
	# otherwise occupies the common upper-right document close target.
	var settings := root.get_node("Settings") as SettingsMenu
	settings.set_menu_button_visible(false)
	model = State.new(JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json")))
	book = Journal.new()
	root.add_child(book)
	book.closed.connect(func(): closed = true)
	book.sound.connect(func(key): sounds.append(key))
	for test in [_first_page, _spread, _overheard, _outcomes, _layout, _navigation, _long_entry]:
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


func _spread() -> bool:
	var paper := Journal.Document.fitted(Journal.BOOK, Journal.SPREAD)
	var button := book.get_node("CloseDocumentButton") as Button
	var common := (root.get_node("Settings") as SettingsMenu)._document_close_button
	_check(button.get_global_rect() == common.get_global_rect(), "единый выход из всех трёх документов")
	_check(not paper.intersects(button.get_global_rect()), "выход за пределами переплёта")
	_check(SceneUiContract.VIEW_RECT.grow(-20).encloses(paper), "фактура по всем сторонам книги")
	# The headless texture backend cannot report alpha. Check the PNG itself.
	var source := Image.new()
	if source.load_png_from_buffer(FileAccess.get_file_as_bytes(Journal.BOOK.resource_path)) != OK:
		return false
	_check(source.get_pixel(0, 0).a == 0.0 and source.get_pixelv(source.get_size() / 2).a > .95, "прозрачность внешнего контура")
	var left := Rect2(165, 115, 435, 516)
	var right := Rect2(680, 115, 435, 516)
	_check(left.encloses(Journal.PREV) and left.encloses(Journal.NEXT), "оглавление на левой странице")
	_check(right.encloses(Journal.PREV_LEAF) and right.encloses(Journal.NEXT_LEAF), "листание записи справа")
	for i in Journal.PER_PAGE:
		_check(left.encloses(book._row_rect(i)), "поля оглавления")
	for i in Journal.TABS.size():
		var tab := book._tab_rect(i)
		_check(tab.end.y <= 70 and not button.get_global_rect().intersects(tab), "закладка над листами")
		await _click(tab.get_center())
		_check(book.section == i and book._leaf == 0, "закладка " + Journal.TABS[i])
	book.open_book(State.new(model.data))
	await _click(book._tab_rect(Journal.CHANGES).get_center())
	_check(book.sections[Journal.CHANGES].is_empty() and not book._leaves[0].is_empty(), "чистый лист")
	return true


func _measure_pages() -> bool:
	for tab in book.sections.size():
		var entries: Array = book.sections[tab]
		for i in entries.size():
			var entry: Dictionary = entries[i]
			var title: String = entry.title
			book._select(tab, i)
			var lines := book._wrap(title, book._bold, 21, Journal.ROW_WIDTH)
			_check(lines.size() <= 2, "название в оглавлении " + title)
			_check(book._title.size() <= 3, "заголовок на странице " + title)
			for leaf in book._leaves.size():
				var y := book._body_y()
				for line in book._leaves[leaf]:
					_check(y <= book._last_line(leaf), "нижнее поле записи " + title)
					_check(book._roman.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x <= Journal.PAGE_WIDTH, "ширина строки " + title)
					y += book._step(line)
				if leaf == 0 and book._image:
					var item := book._figure_rect()
					_check(item.has_area() and item.position.y >= y - 1 and item.end.y <= Journal.FIGURE_BOTTOM + 1, "иллюстрация ниже текста " + title)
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
	book._select(Journal.TASKS, 0)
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
	await _click((book.get_node("CloseDocumentButton") as Button).get_global_rect().get_center())
	_check(closed and not book.visible and "book" in sounds and "button" in sounds, "закрытие и звуковые события")
	return true


func _long_entry() -> bool:
	book.open_book(model)
	var before := model.s.duplicate(true)
	var paragraph := "Записал имя на первом листе. Пусть всегда будет под рукой."
	var text := (paragraph + "\n\n").repeat(11) + "Отметка".repeat(12)
	book._entry(Journal.NOTES, "Длинная запись", text, "В гавани", "Журнал")
	var index: int = book.sections[Journal.NOTES].size() - 1
	book._select(Journal.NOTES, index)
	_check(book._leaves.size() >= 3, "длинная запись имеет продолжение")
	_check(book._target(Journal.PREV_LEAF.get_center()).is_empty(), "у первого листа нет стрелки назад")
	var words := ""
	for leaf in book._leaves.size():
		_check(book.selected == index and book._leaf == leaf, "переход внутри одной записи")
		for line in book._leaves[leaf]:
			words += line.replace(" ", "")
		if leaf + 1 < book._leaves.size():
			await _click(Journal.NEXT_LEAF.get_center())
	_check(book._target(Journal.NEXT_LEAF.get_center()).is_empty(), "последний лист")
	_check(words == text.replace(" ", "").replace("\n", ""), "сохранены все слова и длинное имя")
	await _click(Journal.PREV_LEAF.get_center())
	_check(book._leaf == book._leaves.size() - 2, "предыдущий лист")
	var key := InputEventKey.new()
	key.keycode = KEY_PAGEDOWN
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	_check(book._leaf == book._leaves.size() - 1 and book.selected == index, "листание с клавиатуры")
	await _click(book._tab_rect(Journal.TASKS).get_center())
	_check(book._leaf == 0 and book.selected == 0, "после смены раздела начинается первая запись")
	_check(model.s == before, "чтение не изменило прохождение")
	return true
