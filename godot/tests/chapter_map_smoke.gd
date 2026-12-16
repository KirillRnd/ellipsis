extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/chapter_map_smoke.gd

const Map := preload("res://scripts/chapter/ChapterMap.gd")
const State := preload("res://scripts/chapter/ChapterState.gd")
var sheet: Map
var model: State
var signals := []
var cues := []
var checks := 0
var failures := 0


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress: progress.persistence_enabled = false
	call_deferred("_run")


func _run() -> void:
	model = State.new(JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json")))
	sheet = Map.new()
	root.add_child(sheet)
	sheet.closed.connect(func(): signals.append("close"))
	sheet.travel.connect(func(id): signals.append(id))
	sheet.sound.connect(func(key): cues.append(key))
	_open("bank")
	await process_frame
	_check(sheet.visible and sheet.current == "violet", "начальное место")
	_check(not sheet.sheet_rect.intersects(Map.BAR) and not sheet.sheet_rect.intersects(Map.CLOSE), "бумага не заходит под кнопки и подсказку")
	_check(Map.VIEW.grow(-20).encloses(sheet.sheet_rect), "по всем сторонам листа видна фактура")
	for id in Map.DISCS:
		_check(sheet.sheet_rect.encloses(sheet._caption(id)), "подпись на бумаге " + id)
		_click(sheet._center(id))
	_check(signals.is_empty(), "новая игра не открывает остановки")
	model.s.seen.append_array(["vh", "camp", "hub"])
	_open("hub")
	for disc in MapDocument.DISC_IDS:
		if disc not in [&"violet", &"blue_violet"]:
			_click(sheet.document.disc_center(disc, sheet.sheet_rect))
	_click(Vector2(640, 320))
	_check(signals.is_empty(), "закрытые диски и чистый лист")
	_click(sheet._center("indigo"))
	_check(signals == ["indigo"] and model.s.room == "hub" and cues.back() == "travel", "маска Сине-фиолетового")
	_click(sheet._center("violet"))
	_check(signals.size() == 1, "один сигнал на переход")
	_open("camp")
	_click(sheet._center("violet"))
	_check(signals == ["violet"], "Фиолетовый")
	_open("camp")
	_click(sheet._center("blue"))
	_check(signals == ["blue"], "Синий")
	_open("vh")
	_click(sheet._caption("indigo").get_center())
	_check(signals == ["indigo"], "переход по подписи")
	_open("hub")
	_key(KEY_TAB)
	_key(KEY_ENTER)
	_check(signals == ["indigo"], "переход с клавиатуры")
	_open("song")
	model.s.results.song = "13"
	_click(sheet._center("blue"))
	_check(signals.is_empty() and "отчалили" in sheet.message(), "нельзя прервать отплытие")
	model.s.done.append("landed")
	for id in ["sea", "battle", "zoom-06", "fight", "vault"]:
		_open(id)
		_click(sheet._center("indigo"))
		_check(signals.is_empty() and sheet._tabs.is_empty() and not sheet.message().is_empty(), id)
	model.s.results.line = "23"
	_open("after")
	_click(sheet._center("violet"))
	_check(signals.is_empty(), "перед опознанием")
	model.s.seen.append("exit")
	_open("exit")
	_click(sheet._center("blue"))
	_check(signals == ["blue"], "от фонаря к Тиу")
	_open("vh")
	_click(sheet._center("exit"))
	_check(signals == ["exit"], "обратно к фонарю")
	_open("hub")
	_click(Map.CLOSE.get_center())
	_check(signals == ["close"], "закрытие крестиком")
	_open("hub")
	_key(KEY_ESCAPE)
	_check(signals == ["close"], "Esc")
	sheet.free()
	print("chapter_map_smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _open(room: String) -> void:
	model.s.room = room
	signals.clear()
	sheet.open_map(model)
	_check(sheet._tabs.size() == model.destinations().size(), "доступные диски в " + room)


func _click(pos: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = pos
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("chapter_map_smoke: " + label)
