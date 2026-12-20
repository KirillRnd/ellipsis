extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/chapter_map_smoke.gd

const Map := preload("res://scripts/chapter/ChapterMap.gd")
const State := preload("res://scripts/chapter/ChapterState.gd")
const Surface := preload("res://scripts/ui/DocumentSurface.gd")
var sheet: Map
var model: State
var settings: SettingsMenu
var paper := Surface.fitted(Surface.MAP, SceneUiContract.MAP_SHEET_RECT)
var signals := []
var hints: Array[String] = []
var checks := 0
var failures := 0


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress: progress.persistence_enabled = false
	call_deferred("_run")


func _run() -> void:
	settings = root.get_node("Settings") as SettingsMenu
	model = State.new(JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json")))
	sheet = Map.new()
	root.add_child(sheet)
	sheet.closed.connect(func(): signals.append("close"))
	sheet.travel.connect(func(id):
		signals.append(id)
		model.fast_travel(id)
	)
	sheet.hint_changed.connect(func(value): hints.append(value))
	settings.require_first_map_destination(true)
	settings.require_blueprint_instances([&"prologue-cyan-babylon"], 0)
	settings._dismiss_interface_for_debug_navigation()
	_check(not settings._map_target_required and not settings._blueprint_placement_required, "уроки не остаются после смены сцены")
	settings.open_chapter_document(&"map", model, false)
	_check(settings._document_close_button.is_visible_in_tree() and settings._chapter_map.visible, "выход с Карты в главе")
	settings.close_document()
	_check(not settings.is_open() and not paused, "Карта отпускает управление")
	_open("bank")
	await process_frame
	_check(sheet.visible and sheet.current == "violet", "начальное место")
	var close := settings._document_close_button.get_global_rect()
	_check(not paper.intersects(SceneUiContract.CONTEXT_RECT) and not paper.intersects(close), "бумага не заходит под кнопки и подсказку")
	_check(SceneUiContract.VIEW_RECT.grow(-20).encloses(paper), "по всем сторонам листа видна фактура")
	_check(sheet.document == settings._document_host.map and sheet.sheet_rect == paper, "общая карта и границы листа")
	_check(sheet.mouse_filter == Control.MOUSE_FILTER_IGNORE and not sheet.is_processing_input(), "слой отметок не перехватывает ввод окна")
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
	_hover(sheet._center("indigo"))
	_check(sheet.selected == "indigo" and Map.STOPS.indigo in hints.back(), "подсказка при наведении на диск")
	_hover(close.get_center())
	_check(sheet.selected == "" and hints.back() == hints.front(), "возврат к подсказке карты")
	_click(sheet._center("indigo"))
	_check(signals == ["indigo"] and model.s.room == "camp", "маска Сине-фиолетового")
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
	_check(signals == ["indigo"] and model.s.room == "camp", "переход по подписи")
	sheet.read_only = true
	_open("hub")
	_click(sheet._center("indigo"))
	_key(KEY_ENTER)
	_check(model.s.room == "hub" and signals.is_empty() and sheet.selected.is_empty() and hints.back()=="Esc  Свернуть", "карта в диалоге открыта только для чтения")
	sheet.read_only = false
	_open("hub")
	_key(KEY_TAB)
	_check(Map.STOPS.indigo in hints.back() and "Enter" in hints.back(), "подсказка клавиатуры")
	_key(KEY_ENTER)
	_check(signals == ["indigo"] and model.s.room == "camp", "переход с клавиатуры")
	model.s.results.song = "13"
	_open("song")
	_click(sheet._center("blue"))
	_check(signals.is_empty() and "отчалили" in sheet.message(), "нельзя прервать отплытие")
	model.s.done.append("landed")
	for id in ["sea", "battle", "zoom-06", "fight", "vault"]:
		_open(id)
		_click(sheet._center("indigo"))
		_check(signals.is_empty() and sheet._tabs.is_empty() and "Enter" not in hints.back(), id)
		if id=="zoom-06": _check(hints.back()=="Esc  Свернуть","на крупном плане только сворачивание")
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
	_check(signals == ["exit"] and model.s.room == "exit", "обратно к фонарю")
	_open("hub")
	_check(not _click(close.get_center()) and not _key(KEY_ESCAPE) and not _key(KEY_M) and signals.is_empty(), "крестик, Esc и M обрабатывает общее окно")
	_click(sheet._center("indigo"), MOUSE_BUTTON_RIGHT)
	_check(signals == ["close"], "ПКМ сворачивает карту без перехода")
	paper = paper.grow(-42)
	_open("hub")
	_check(sheet._glows.indigo.get_rect().is_equal_approx(paper), "повторное открытие обновило маску по размерам листа")
	_click(sheet.document.disc_center(&"violet", paper).round())
	_check(model.s.room == "vh" and signals == ["violet"], "переход по маске на изменённом листе")
	sheet.free()
	print("chapter_map_smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _open(room: String) -> void:
	model.s.room = room
	signals.clear()
	hints.clear()
	sheet.open_map(model, paper, settings._document_host.map)
	var can_travel := not sheet.read_only and not model.destinations().is_empty()
	_check(sheet.selected.is_empty() and hints.size() == 1 and hints[0].ends_with("Esc  Свернуть") and ("Enter" in hints[0]) == can_travel, "начальная подсказка " + room)
	_check(sheet._tabs.size() == model.destinations().size(), "доступные диски в " + room)
	for id in Map.DISCS:
		_check(sheet._glows[id].visible == (not sheet.read_only and model.destinations().has(id)), "подсветка " + room + " → " + id)


func _hover(pos: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	sheet.handle_event(event)


func _click(pos: Vector2, button := MOUSE_BUTTON_LEFT) -> bool:
	var event := InputEventMouseButton.new()
	event.position = pos
	event.button_index = button
	event.pressed = true
	return sheet.handle_event(event)


func _key(code: Key) -> bool:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return sheet.handle_event(event)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("chapter_map_smoke: " + label)
