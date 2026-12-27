class_name TutorialOverlay
extends CanvasLayer

signal finished(tutorial_id: String)

const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const PANEL_SIZE := Vector2(1080, 620)
const INPUT_PROMPTS := preload("res://scripts/ui/InputPromptCatalog.gd")

var _panel: Panel
var _title: Label
var _body: Label
var _footer: Label
var _footer_prompt: TextureRect
var _diagram: TutorialDiagram
var _tutorial_id := ""
var _language := "ru"
var _config := {}
var _active := false
var _input_armed := false
var _tree_was_paused := false


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	var settings = get_node_or_null("/root/Settings")
	if is_instance_valid(settings):
		settings.bindings_changed.connect(_on_bindings_changed)
		settings.language_changed.connect(set_language)
	visible = false


func show_card(config: Dictionary, language: String) -> void:
	if _active or config.is_empty():
		return
	_tutorial_id = config.get("id", "")
	_config = config
	_language = language
	_refresh_text()
	_diagram.set_diagram_kind(config.get("diagram", ""), config.get("part", ""))
	_tree_was_paused = get_tree().paused
	get_tree().paused = true
	_active = true
	_input_armed = false
	visible = true
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.set_overlay_active(SceneUiContract.OverlayType.TUTORIAL, true)
	call_deferred("_arm_input")


func is_active() -> bool:
	return _active


func set_language(language: String) -> void:
	_language = language
	if _active:
		_refresh_text()


func close_card() -> void:
	if not _active:
		return
	var completed_id := _tutorial_id
	_active = false
	_input_armed = false
	visible = false
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.set_overlay_active(SceneUiContract.OverlayType.TUTORIAL, false)
	get_tree().paused = _tree_was_paused
	finished.emit(completed_id)


func _exit_tree() -> void:
	# Changing scenes while reading is not an acknowledgement.
	if _active:
		get_tree().paused = _tree_was_paused
		_active = false
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.set_overlay_active(SceneUiContract.OverlayType.TUTORIAL, false)


func _arm_input() -> void:
	if _active:
		_input_armed = true


func _input(event: InputEvent) -> void:
	if not _active:
		return
	var settings := get_node_or_null("/root/Settings")
	if is_instance_valid(settings) and (
		settings.is_open() or settings.is_menu_button_pointer_event(event)
	):
		return
	var close_requested: bool = (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.pressed
	)
	close_requested = close_requested or (
		event is InputEventKey
		and event.keycode in [KEY_ENTER, KEY_KP_ENTER]
		and event.pressed
		and not event.echo
	)
	if close_requested:
		get_viewport().set_input_as_handled()
		if _input_armed:
			close_card()
	elif event is InputEventKey or event is InputEventMouseButton:
		if not event.is_action_pressed(&"toggle_pause_menu") and not (
			event is InputEventKey and event.keycode in [KEY_F5, KEY_F6]):
			get_viewport().set_input_as_handled()


func _localize(value) -> String:
	if typeof(value) == TYPE_DICTIONARY:
		var localized: Dictionary = value
		return str(localized.get(_language, localized.get("en", "")))
	return str(value)


func _refresh_text() -> void:
	_title.text = _localize(_config.get("title", ""))
	var settings := get_node("/root/Settings") as SettingsMenu
	var body := _localize(_config.get("body", ""))
	for action in [&"show_hotspots", &"place_resonator", &"resonator_volley", &"move_up",
			&"move_left", &"move_down", &"move_right", &"dash", &"crossbar"]:
		var token := "{%s}" % action
		if not body.contains(token): continue
		var key := settings.get_action_short_text(action)
		if _language == "ru":
			key = key.replace("LMB", "ЛКМ").replace("RMB", "ПКМ").replace("MMB", "СКМ").replace("SPACE", "Пробел")
		body = body.replace(token, key)
	_body.text = body
	_diagram.english = _language == "en"
	_diagram.queue_redraw()
	var trio := _tutorial_id == "prologue.arena.trio"
	var movement := bool(_config.get("movement_lesson", false))
	if movement:
		var volley := settings.get_action_short_text(&"resonator_volley")
		if _language == "ru": volley = volley.replace("LMB", "ЛКМ").replace("RMB", "ПКМ")
		_body.text = _body.text.replace("{volley}", volley)
		_body.text += "\n\n" + PrologueTutorialCatalog.movement_hint(settings, _language)
	_diagram.scale = Vector2.ONE * (0.75 if trio else 1.0)
	_diagram.position = Vector2((PANEL_SIZE.x - _diagram.size.x * _diagram.scale.x) / 2.0, 78)
	_body.position.y = 350 if trio else (392 if movement else 418)
	var body_height := 188 if trio else (152 if movement else 112)
	var font_size := 17 if trio else (19 if movement else 21)
	if _tutorial_id.begins_with("prologue.voyage."):
		_body.position.y = 403
		body_height = 65
		font_size = 23
		_body.add_theme_font_override("font", MenuSkin.Type.face())
	else:
		_body.remove_theme_font_override("font")
	# Long key combinations can wrap. Include the spacing between rendered lines.
	var spacing := _body.get_theme_constant("line_spacing")
	_body.add_theme_font_size_override("font_size", font_size)
	while font_size > 14:
		var lines := _body.get_line_count()
		if lines * _body.get_line_height() + (lines - 1) * spacing <= body_height:
			break
		font_size -= 1
		_body.add_theme_font_size_override("font_size", font_size)
	_body.size.y = body_height
	_footer.text = _localize({
		"en": "/ ENTER — CONTINUE",
		"ru": "/ ENTER — ПРОДОЛЖИТЬ",
	})


func _on_bindings_changed() -> void:
	if _active: _refresh_text()
	_diagram.queue_redraw()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = MenuSkin.SHADE
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(shade)

	_panel = Panel.new()
	_panel.size = PANEL_SIZE
	_panel.position = SceneUiContract.VIEW_RECT.get_center() - PANEL_SIZE * 0.5
	_panel.position.y = SceneUiContract.MENU_BUTTON_RECT.end.y + 10
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	MenuSkin.mount(_panel, 16, 70)
	root.add_child(_panel)

	_title = Label.new()
	_title.position = Vector2(42, 24)
	_title.size = Vector2(PANEL_SIZE.x - 84, 42)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 28)
	MenuSkin.title(_title, 1)
	_panel.add_child(_title)

	_diagram = TutorialDiagram.new()
	_diagram.position = Vector2(170, 78)
	_diagram.size = Vector2(700, 330)
	_diagram.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_diagram)

	_body = Label.new()
	_body.position = Vector2(72, 418)
	_body.size = Vector2(PANEL_SIZE.x - 144, 112)
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_size_override("font_size", 21)
	_body.add_theme_color_override("font_color", MenuSkin.PAPER)
	_panel.add_child(_body)

	_footer = Label.new()
	_footer.position = Vector2(436, 560)
	_footer.size = Vector2(300, 28)
	_footer.add_theme_font_size_override("font_size", 15)
	_footer.add_theme_color_override("font_color", MenuSkin.MUTED)
	_panel.add_child(_footer)

	_footer_prompt = TextureRect.new()
	_footer_prompt.position = Vector2(400, 555)
	_footer_prompt.size = Vector2(32, 32)
	_footer_prompt.texture = INPUT_PROMPTS.MOUSE_LEFT
	_footer_prompt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_footer_prompt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_footer_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_footer_prompt)
