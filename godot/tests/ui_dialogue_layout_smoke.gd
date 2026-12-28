extends SceneTree
## Exercise both story sources through the same actual panel. A successful
## dialogue state change alone does not guarantee its last line can be read.
const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const ChapterInterface := preload("res://scripts/chapter/ChapterInterface.gd")
var checks := 0
var failures := 0
var overlay := InterludeOverlay.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 12:
			push_error(detail)


func _fits(label: Label) -> void:
	_check(label.get_line_count() <= label.get_visible_line_count(), "Cut off: " + label.text)
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var px := label.get_theme_font_size("font_size")
		var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		_check(width <= label.size.x, "Too wide: " + label.text)


func _message(message: Dictionary, language := "ru") -> void:
	overlay.show_interlude({"in_field": true, "messages": [message]}, language)
	var box := overlay._panel.get_global_rect()
	_check(SceneUiContract.STAGE_RECT.encloses(box), "Dialogue outside frame")
	_check(not overlay._left.flip_h, "Asymmetric player portrait reversed")
	_fits(overlay._speaker)
	if overlay._answer_count == 0:
		overlay._finish_typing()
		_fits(overlay._dialogue)
		_check(overlay._counter.visible and box.encloses(overlay._counter.get_global_rect()), "Dialogue counter inside panel")
	else:
		var end := overlay._speaker.get_global_rect().end.y
		for i in overlay._answer_count:
			var rect := overlay.answer_rect(i)
			_check(box.encloses(rect) and rect.position.y >= end, "Overlapping answer %d" % i)
			end = rect.end.y
			_fits(overlay._answers[i])
		_check(not overlay._counter.visible, "No navigation hints below the answers")


func _observations() -> void:
	var tube := "Та самая башня, с которой мне ответили. И ведь с воды до неё было каких-нибудь полмили!"
	for inset in [0.0, SceneUiContract.DETAIL_BACK.size.y, 85.0]:
		for sample in [["ru", tube], ["en", "That tower!"], ["ru", (tube + "\n").repeat(3) + tube]]:
			overlay.observe(sample[1], sample[0], inset)
			var panel := overlay._panel.get_global_rect()
			var label := overlay._dialogue
			var lines := label.get_line_count()
			_check(overlay.is_typing() and label.visible_characters == 0, "Start with a blank line")
			_check(overlay._surface.get_global_rect().encloses(panel), "Observation outside the field")
			overlay.advance()
			_check(overlay.is_active() and not overlay.is_typing(), "First click reveals the line")
			_check(label.visible_characters == -1 and label.text == sample[1], "Entire observation")
			_check(label.get_line_count() == lines and overlay._panel.get_global_rect() == panel, "Wrapping changed while speaking")
			_check(panel.encloses(label.get_global_rect()), "Text outside the observation")
			_fits(label)
			overlay.advance()


func _run() -> void:
	root.add_child(overlay)
	var hud := root.get_node("SceneUI") as SceneUiRuntime
	hud.configure(SceneUiContract.SceneType.ADVENTURE, "1.1")
	var surface := overlay._panel.get_node("MenuSurface")
	_check(is_instance_valid(surface) and hud._context_panel.has_node("MenuSurface"), "Missing material backing")
	_check(overlay._dialogue.get_theme_font("font") == MenuSkin.Type.face(), "Dialogue font")
	_check(hud._context_label.get_theme_font("font") == MenuSkin.Type.face(), "Hint font")
	for event in PrologueFourRoomCatalog.story09().events.values():
		for line in event.messages:
			_message(line, "ru")
			_message(line, "en")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json"))
	for story in data.dialogs.values():
		var rows: Array = story.lines.duplicate()
		var choices := []
		for choice in story.choices:
			choices.append(choice.label)
			rows.append_array(choice.lines)
			rows.append_array(choice.after)
		if not choices.is_empty():
			_message({"speaker": "Бесцветный", "answers": choices})
		for row in rows:
			_message({"speaker": row[0], "text": row[1]})
	overlay.finish()
	_observations()
	var ui := ChapterInterface.new()
	root.add_child(ui)
	var card := ui.panel(ui, Rect2(0, 0, 497, 270), 11, 54)
	for room in data.rooms.values():
		for item in room.items:
			for key in ["look", "need", "revisit"]:
				if item.get(key, "").is_empty(): continue
				var label := ui.text(card, Rect2(22,59,453,84), item[key], 16)
				_fits(label)
				label.free()
				hud.set_context(item[key])
				_fits(hud._context_label)
	for name in data.inventory:
		var label := ui.text(card, Rect2(4,62,106,43), name, 12, MenuSkin.PAPER, true)
		_fits(label)
		label.free()
	ui.queue_free()
	overlay.queue_free()
	await process_frame
	print("ui_dialogue_layout_smoke: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
