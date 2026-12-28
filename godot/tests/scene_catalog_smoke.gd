extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/scene_catalog_smoke.gd
const Catalog := preload("res://scripts/developer/SceneCatalog.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1


func _key(k: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = k
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func _click(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = down
		event.button_index = MOUSE_BUTTON_LEFT
		root.push_input(event, true)
		await process_frame


func _run() -> void:
	var settings := root.get_node("Settings") as SettingsMenu
	var language := settings.current_language
	root.get_node("Progress").persistence_enabled = false
	change_scene_to_file("res://scenes/DeveloperRoom.tscn")
	await scene_changed
	for lang in ["ru", "en"]:
		settings.set_language(lang)
		await process_frame
		if await _browse(lang) != true: _check(false, "completed test " + lang)
	settings.set_language(language)
	unload_current_scene()
	await process_frame
	print("scene_catalog_smoke: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _browse(lang: String) -> bool:
	await _click(current_scene.get_node("CheckpointsButton"))
	var saves := current_scene.find_child("SceneCatalog", true, false) as Catalog
	_check(saves._group == "saves" and saves._sections.saves.size()==4, "four developer checkpoints")
	await _click(saves._rows[2])
	_check(saves._index==2 and saves._checkpoint_note.visible and saves._checkpoint_note.size.x<=340,"checkpoint description")
	await _key(KEY_ESCAPE)
	await _click(current_scene.get_node("SceneCatalogButton"))
	var pick := current_scene.find_child("SceneCatalog", true, false) as Catalog
	_check(not current_scene.can_process() and pick.can_process(), "laboratory suspended")
	_check(pick.get_canvas_layer_node().layer > 0 and pick.get_child(0).color.a == 1.0, "picker covers all laboratory artwork")
	_check(root.get_visible_rect().encloses(pick._panel.get_global_rect()), "catalogue on screen")
	var total := 0
	for group in pick.GROUPS:
		await _click(pick._tabs[group])
		_check(pick._group == group and pick._index == 0, "section " + group)
		var scenes: Array = pick._sections[group]
		if group in ["prologue", "violet", "indigo", "blue"]: total += scenes.size()
		for i in scenes.size():
			if i != 0: await _key(KEY_DOWN)
			var b: Button = pick._rows[i % pick.PAGE_SIZE]
			var label := "%s %s %s" % [lang, group, scenes[i].id]
			_check(pick._index == i and b.is_visible_in_tree() and scenes[i].code in b.text, label)
			_check(pick._picture.texture != null and pick._panel.get_global_rect().encloses(b.get_global_rect()), "preview " + label)
			var font := b.get_theme_font("font")
			var size := b.get_theme_font_size("font_size")
			_check(font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x <= b.size.x - 28, "row text " + label)
			_check(pick._caption.size.x <= 348, "caption width " + label)
	_check(total == 60 and pick._sections.arena.size() == 14 and pick._sections.zoom.size() == 10 and pick._sections.docs.size() == 4, "all targets")
	await _click(pick._tabs.blue)
	await _click(pick._next)
	_check(pick._index == 10, "page through Blue")
	await _click(pick._tabs.zoom)
	await _click(pick._rows[1])
	await _click(pick._modes.after)
	await _click(pick._route_controls.get_node("NextRoute"))
	_check(pick._index == 1 and pick._mode == "after" and pick._variant == 1, "scales after completion")
	await _key(KEY_2)
	await _key(KEY_TAB)
	_check(pick._mode == "action" and pick._variant == 2, "keyboard mode and route")
	pick.open({"group":"blue","id":"fight","variant":3,"mode":"action"})
	_check(pick._index == 20 and pick._variant == 3 and pick._mode == "action", "restore third page")
	await _key(KEY_ESCAPE)
	_check(not paused and current_scene.can_process() and root.get_node("SceneUI").visible, "return to lab")
	return true
