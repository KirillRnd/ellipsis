class_name SettingsMenu
extends CanvasLayer

signal language_changed(language: String)
signal ui_material_changed
signal bindings_changed
signal settings_closed
signal document_closed(document_id: StringName)
signal chapter_travel_requested(disc: String)
signal chapter_gear_changed
signal chapter_navigation_requested(id: String)
signal chapter_inspect(held: bool)
signal blueprint_layout_changed(vertex_instance_ids: Array[StringName])
signal blueprint_modifiers_changed(edge_item_ids: Array[StringName])
signal map_destination_selected(destination_id: StringName, destination: Dictionary)
signal first_map_destination_selected(destination_id: StringName, destination: Dictionary)
signal debug_scene_navigation_requested(direction: int)


const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const DocumentSurface := preload("res://scripts/ui/DocumentSurface.gd")


class InlineOptionSelector:
	extends Control

	signal item_selected(index: int)
	signal popup_opened(selector)

	var selected := -1
	var item_count: int:
		get:
			return _items.size()

	var _items: Array[String] = []
	var _main_button: Button
	var _popup: Panel


	func _ready() -> void:
		clip_contents = false
		_main_button = Button.new()
		_main_button.name = "CurrentValue"
		_main_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_main_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		MenuSkin.button(_main_button)
		_main_button.pressed.connect(_toggle_popup)
		add_child(_main_button)

		_popup = Panel.new()
		_popup.name = "InlinePopup"
		_popup.position = Vector2(0.0, size.y + 4.0)
		_popup.size = Vector2(size.x, 4.0)
		_popup.add_theme_stylebox_override("panel", MenuSkin.inset())
		_popup.visible = false
		add_child(_popup)


	func add_item(text: String) -> void:
		var index := _items.size()
		_items.append(text)
		var item_button := Button.new()
		item_button.name = "Item%d" % index
		item_button.text = text
		item_button.position = Vector2(2.0, 2.0 + index * 40.0)
		item_button.size = Vector2(maxf(0.0, size.x - 4.0), 40.0)
		item_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		MenuSkin.button(item_button)
		item_button.pressed.connect(_select_from_popup.bind(index))
		_popup.add_child(item_button)
		_popup.size = Vector2(size.x, 4.0 + _items.size() * 40.0)
		if selected < 0:
			select(0)


	func clear() -> void:
		_items.clear()
		selected = -1
		_main_button.text = ""
		for child in _popup.get_children():
			_popup.remove_child(child)
			child.queue_free()
		_popup.size = Vector2(size.x, 4.0)
		collapse()


	func select(index: int) -> void:
		if index < 0 or index >= _items.size():
			return
		selected = index
		_main_button.text = "%s  ▾" % _items[index]


	func collapse() -> void:
		if is_instance_valid(_popup):
			_popup.visible = false


	func _toggle_popup() -> void:
		_popup.visible = not _popup.visible
		if _popup.visible:
			popup_opened.emit(self)


	func _select_from_popup(index: int) -> void:
		select(index)
		collapse()
		item_selected.emit(index)

const TOGGLE_ACTION := &"toggle_pause_menu"
const MAIN_MENU_SCENE := "res://scenes/MainMenu.tscn"
# Authored centers of the three outer circles in blueprint_sheet_alpha.png (995 × 991).
# Screen positions are derived from the TextureRect transform; they must never be hand-tuned
# after a document resize.
const BLUEPRINT_SLOT_TEXTURE_RADIUS := 49.0
const BLUEPRINT_SNAP_RADIUS := 94.0
const BLUEPRINT_SCROLL_TEXTURE := GlobalNavigationHud.BLUEPRINT_SCROLL_TEXTURE
const MAP_SCROLL_TEXTURE := GlobalNavigationHud.MAP_SCROLL_TEXTURE
const FIRST_MAP_DESTINATION := {
	"id": &"rahn_crossing", "disc_id": &"violet",
	"target_scene": "res://scenes/RahnCrossing.tscn", "entry_point": &"near_bank",
	"name": {"ru": "ПЕРЕПРАВА", "en": "CROSSING"}, "unlocked": true,
}
const DOCUMENT_MUSIC := &"prologue.mood.salt_and_still_water"

# A continuous scene score keeps its cursor while interface documents pause play.
var preserve_document_music := false
var _chapter_map_annotations: Control
var _chapter_map := preload("res://scripts/chapter/ChapterMap.gd").new()
var _chapter_model: RefCounted
const SETTINGS_RUNTIME_SCRIPT := preload("res://scripts/settings/SettingsRuntime.gd")
const MATERIAL_PICKER_SCRIPT := preload("res://scripts/settings/UiMaterialPicker.gd")
const DOCUMENT_HOST_SCRIPT := preload("res://scripts/documents/DocumentHost.gd")
const ALPHA_MASK_GLOW_SCRIPT := preload("res://scripts/ui/AlphaMaskGlow.gd")
const GLOBAL_NAVIGATION_HUD_SCRIPT := preload("res://scripts/ui/GlobalNavigationHud.gd")
const EDGE_AMPLIFIER_TEXTURE := preload("res://assets/items/pickup_white_glow.png")
const REBINDABLE_ACTIONS: Array[StringName] = [
	&"move_left",
	&"move_right",
	&"move_up",
	&"move_down",
	&"dash",
	&"crossbar",
	&"place_resonator",
	&"resonator_volley",
	&"cursor_left",
	&"cursor_right",
	&"cursor_up",
	&"cursor_down",
	&"toggle_pause_menu",
	&"show_hotspots",
	&"open_bag",
	&"open_journal",
	&"open_map",
	&"open_blueprint",
	&"dev_color_previous",
	&"dev_color_next",
	&"dev_remove_last",
	&"dev_clear",
	&"dev_toggle_simulation",
	&"dev_slower",
	&"dev_faster",
]
const ACTION_TEXT := {
	"move_left": {"ru": "Движение влево", "en": "Move left"},
	"move_right": {"ru": "Движение вправо", "en": "Move right"},
	"move_up": {"ru": "Движение вверх", "en": "Move up"},
	"move_down": {"ru": "Движение вниз", "en": "Move down"},
	"dash": {"ru": "Рывок", "en": "Dash"},
	"crossbar": {"ru": "Ковырялка", "en": "Crossbar"},
	"place_resonator": {"ru": "Поставить Резонатор", "en": "Place Resonator"},
	"resonator_volley": {"ru": "Залп Резонаторов", "en": "Resonator volley"},
	"cursor_left": {"ru": "Курсор влево", "en": "Cursor left"},
	"cursor_right": {"ru": "Курсор вправо", "en": "Cursor right"},
	"cursor_up": {"ru": "Курсор вверх", "en": "Cursor up"},
	"cursor_down": {"ru": "Курсор вниз", "en": "Cursor down"},
	"toggle_pause_menu": {"ru": "Меню / пауза", "en": "Menu / pause"},
	"show_hotspots": {"ru":"Подсветка предметов и выходов", "en":"Highlight objects and exits"},
	"open_bag": {"ru":"Сумка", "en":"Bag"},
	"open_journal": {"ru":"Журнал", "en":"Journal"},
	"open_map": {"ru":"Карта", "en":"Map"},
	"open_blueprint": {"ru":"Чертёж", "en":"Blueprint"},
	"dev_color_previous": {"ru": "Предыдущий цвет", "en": "Previous color"},
	"dev_color_next": {"ru": "Следующий цвет", "en": "Next color"},
	"dev_remove_last": {"ru": "Удалить последний", "en": "Remove last"},
	"dev_clear": {"ru": "Очистить полигон", "en": "Clear test room"},
	"dev_toggle_simulation": {"ru": "Пауза симуляции", "en": "Pause simulation"},
	"dev_slower": {"ru": "Замедлить симуляцию", "en": "Slower simulation"},
	"dev_faster": {"ru": "Ускорить симуляцию", "en": "Faster simulation"},
}

var _settings_runtime = SETTINGS_RUNTIME_SCRIPT.new()
var _material_picker := MATERIAL_PICKER_SCRIPT.new()
var _document_host = DOCUMENT_HOST_SCRIPT.new()
var _navigation_hud = GLOBAL_NAVIGATION_HUD_SCRIPT.new()
var current_language: String:
	get: return _settings_runtime.current_language
	set(value): _settings_runtime.current_language = value
var _sfx_volume: float:
	get: return _settings_runtime.sfx_volume
	set(value): _settings_runtime.sfx_volume = value
var _music_volume: float:
	get: return _settings_runtime.music_volume
	set(value): _settings_runtime.music_volume = value
var _fullscreen: bool:
	get: return _settings_runtime.fullscreen
	set(value): _settings_runtime.fullscreen = value
var _sfx_base_db: float:
	get: return _settings_runtime.sfx_base_db
var _music_base_db: float:
	get: return _settings_runtime.music_base_db
var _tree_was_paused := false
var _is_open := false
var _document_open: bool:
	get: return _document_host.is_open
	set(value): _document_host.is_open = value
var _open_document_id: StringName:
	get: return _document_host.document_id
	set(value): _document_host.document_id = value
var _menu_button_enabled := true
var _chapter_navigation := false
var voyage_navigation := false
var _chapter_documents := false
var _journal_available := false
var _default_input_events: Dictionary:
	get: return _settings_runtime.default_input_events
var _rebinding_action: StringName = &""
var _pending_input_event: InputEvent
var _pending_conflicts: Array[StringName] = []
var _document_previous_music_cue: StringName = &""
var _document_previous_music_playback: Dictionary = {}

var _menu_button: Button
var _blueprint_button: Button
var _map_button: Button
var _document_root: Control
var _document_surface := DocumentSurface.new()
var _document_title: Label
var _document_sheet: TextureRect
var _map_target_highlight
var _map_hover_highlight
var _map_hover_disc_id: StringName = &""
var _first_map_required := false
var _document_close_button: Button
var _map_target_required: bool:
	get: return _document_host.map.target_required
	set(value): _document_host.map.target_required = value
var _document_inventory: Control
var _blueprint_overlay: Control
var _blueprint_diagram: BlueprintResonanceDiagram
var _blueprint_entries: Array = []
var _blueprint_modifier_entries: Array = []
var _blueprint_center_id: StringName = &""
var _blueprint_hover_text := ""
var _blueprint_card_entries: Array[Dictionary] = []
var _blueprint_modifier_card_entries: Array[Dictionary] = []
var _blueprint_slot_controls: Array[Control] = []
var _blueprint_edge_controls: Array[Control] = []
var _blueprint_edge_ids: Array[StringName] = [&"", &"", &""]
var _blueprint_vertex_ids: Array[StringName]:
	get: return _document_host.blueprint.vertex_instance_ids
	set(value): _document_host.blueprint.vertex_instance_ids = value
var _blueprint_drag_entry: Dictionary = {}
var _blueprint_drag_from_vertex := -1
var _blueprint_drag_visual: Control
var _blueprint_drag_source_control: Control
var _blueprint_drag_kind: StringName = &"resonator"
var _blueprint_slot_glow_texture: Texture2D
var _blueprint_placement_required: bool:
	get: return _document_host.blueprint.placement_required
	set(value): _document_host.blueprint.placement_required = value
var _blueprint_required_instance_ids: Array[StringName]:
	get: return _document_host.blueprint.required_instance_ids
	set(value): _document_host.blueprint.required_instance_ids = value
var _blueprint_required_vertex: int:
	get: return _document_host.blueprint.required_vertex
	set(value): _document_host.blueprint.required_vertex = value
var _modal_root: Control
var _panel: Panel
var _close_button: Button
var _title_label: Label
var _language_label: Label
var _language_option: InlineOptionSelector
var _screen_label: Label
var _screen_option: InlineOptionSelector
var _sfx_label: Label
var _sfx_slider: HSlider
var _sfx_value_label: Label
var _music_label: Label
var _music_slider: HSlider
var _music_value_label: Label
var _bindings_button: Button
var _main_menu_button: Button
var _bindings_panel: Panel
var _bindings_title: Label
var _bindings_help: Label
var _binding_buttons := {}
var _binding_conflict_label: Label
var _binding_confirm_button: Button
var _binding_cancel_button: Button
var _binding_reset_button: Button
var _binding_back_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 1000
	_settings_runtime.initialize(REBINDABLE_ACTIONS)
	_build_ui()
	_progress().interface_documents_changed.connect(_on_interface_documents_changed)
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.contract_visibility_changed.connect(_refresh_interface_buttons)
	_apply_saved_settings()
	_refresh_text()


func _exit_tree() -> void:
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.set_overlay_active(SceneUiContract.OverlayType.SETTINGS, false)
	if (_is_open or _document_open) and not _tree_was_paused and is_instance_valid(get_tree()):
		get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not _rebinding_action.is_empty():
		if _pending_input_event != null and not _pending_conflicts.is_empty():
			if event is InputEventKey and event.pressed and not event.echo:
				if event.keycode == KEY_ESCAPE:
					_cancel_pending_binding()
					get_viewport().set_input_as_handled()
				elif event.keycode == KEY_ENTER:
					_confirm_conflicting_binding()
					get_viewport().set_input_as_handled()
			return
		if _try_capture_binding_event(event):
			get_viewport().set_input_as_handled()
		return
	# Voyage has no next/previous scene. Dismissing its mandatory documents
	# without a destination would leave the player waiting for a lost signal.
	if not voyage_navigation and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_N, KEY_P]:
		_dismiss_interface_for_debug_navigation()
		debug_scene_navigation_requested.emit(1 if event.keycode == KEY_N else -1)
		get_viewport().set_input_as_handled()
		return
	if _document_open and _open_document_id == &"map":
		var handled := _chapter_map.handle_event(event) if _chapter_model != null else _handle_map_pointer(event)
		if handled:
			get_viewport().set_input_as_handled()
			return
	if _document_open and event.is_pressed() and not event.is_echo():
		if (_open_document_id == &"map" and event.is_action_pressed(&"open_map",false,true)) or (_open_document_id == &"blueprint" and event.is_action_pressed(&"open_blueprint",false,true)):
			get_viewport().set_input_as_handled()
			close_document()
			return
	if _document_open and _open_document_id == &"blueprint" and _handle_blueprint_pointer(event):
		get_viewport().set_input_as_handled()
		return
	if is_menu_button_pointer_event(event):
		get_viewport().set_input_as_handled()
		_navigate("menu")
		return
	if not event.is_action_pressed(TOGGLE_ACTION):
		return
	if event is InputEventKey and event.echo:
		return
	get_viewport().set_input_as_handled()
	if _document_open:
		close_document()
		return
	if _is_open:
		close_settings()
	else:
		open_settings()


func is_open() -> bool:
	return _is_open or _document_open


func is_menu_button_pointer_event(event: InputEvent) -> bool:
	if _is_open or not is_instance_valid(_menu_button) or not _menu_button.visible:
		return false
	var pointer_position := Vector2.ZERO
	if event is InputEventMouseButton:
		if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
			return false
		pointer_position = event.position
	elif event is InputEventScreenTouch:
		if not event.pressed:
			return false
		pointer_position = event.position
	else:
		return false
	return _menu_button.get_global_rect().has_point(pointer_position)


func open_settings() -> void:
	if _is_open:
		return
	_layout_general_settings()
	_material_picker.refresh(current_language)
	_tree_was_paused = get_tree().paused
	get_tree().paused = true
	_is_open = true
	(get_node("/root/SceneUI") as SceneUiRuntime).set_overlay_active(SceneUiContract.OverlayType.SETTINGS, true)
	_modal_root.visible = true
	_panel.visible = true
	_bindings_panel.visible = false
	_menu_button.visible = false
	_close_button.grab_focus()


func add_chapter_items(bag: Texture2D, journal: Texture2D) -> void:
	if _navigation_hud.bag_button != null: return
	_navigation_hud.add_chapter_items(bag, journal)
	_navigation_hud.bag_button.pressed.connect(_navigate.bind("bag"))
	_navigation_hud.journal_button.pressed.connect(_navigate.bind("book"))
	_navigation_hud.magnifier.button_down.connect(chapter_inspect.emit.bind(true))
	_navigation_hud.magnifier.button_up.connect(chapter_inspect.emit.bind(false))
	_navigation_hud.blueprint_button.mouse_entered.connect(_queue_hover.bind(true))
	_navigation_hud.blueprint_button.mouse_exited.connect(_queue_hover.bind(false))
	_navigation_hud.set_language(current_language)


func _queue_hover(active: bool) -> void:
	if _chapter_navigation:
		_navigation_hud.blueprint_caption.modulate = Color("9bfcff") if active else Color.WHITE


func navigation_caption() -> String:
	return _navigation_hud.hover_caption()


func over_blueprint_queue() -> bool:
	return _navigation_hud.over_queue()


func set_chapter_navigation(active: bool, journal := false, inspect := true, documents := true) -> void:
	documents = active and documents
	if active != _chapter_navigation or journal != _journal_available or documents != _chapter_documents:
		_chapter_navigation = active
		_chapter_documents = documents
		_journal_available = journal
		_navigation_hud.chapter_layout(active, journal)
		_navigation_hud.blueprint_caption.modulate = Color.WHITE
		_refresh_interface_buttons()
	var lens: Button = _navigation_hud.magnifier
	if lens == null: return
	if lens.disabled != (not inspect):
		lens.disabled = not inspect
		lens.modulate = Color.WHITE if inspect else Color(1,1,1,.48)


func _navigate(id: String) -> void:
	if _chapter_navigation:
		chapter_navigation_requested.emit(id)
		return
	match id:
		"menu": open_settings()
		"plan": open_blueprint()
		"map": open_map()


func set_menu_button_visible(enabled: bool) -> void:
	_menu_button_enabled = enabled
	if is_instance_valid(_main_menu_button):
		_main_menu_button.visible = enabled
		_layout_general_settings()
	_refresh_interface_buttons()


func _layout_general_settings() -> void:
	# Main menu has no selected save slot. In chapter one the regular
	# settings are opened through the chapter menu, with a slot active.
	var scene := get_tree().current_scene
	_material_picker.visible = _progress().active_slot > 0 and (scene == null or scene.scene_file_path != MAIN_MENU_SCENE)
	var extra := 112.0 if _material_picker.visible else 0.0
	var half_height := (283.0 if _menu_button_enabled else 250.0) + extra / 2.0
	_panel.offset_top = -half_height
	_panel.offset_bottom = half_height
	_bindings_button.position.y = 420.0 + extra
	_main_menu_button.position.y = 484.0 + extra


func get_ui_material() -> String:
	return _material_picker.material_id


func set_ui_material(id: String) -> bool:
	return _material_picker.select(id)


func set_ui_material_context(disc := "", seen: Array = [], rooms: Dictionary = {}) -> void:
	_material_picker.set_context(disc, seen, rooms)


func unlock_blueprint() -> void:
	_progress().unlock_blueprint()


func unlock_map() -> void:
	_progress().unlock_map()


func is_blueprint_unlocked() -> bool:
	return _progress().is_blueprint_unlocked()


func is_map_unlocked() -> bool:
	return _progress().is_map_unlocked()


func owns_documents(model: RefCounted) -> bool:
	return model != null and _chapter_model == model and _document_open


func open_chapter_document(id: StringName, model: RefCounted, read_only: bool) -> void:
	if is_open(): return
	_chapter_model = model
	_first_map_required = false
	_map_target_required = false
	require_blueprint_placement(false)
	_chapter_map.read_only = read_only
	if id == &"blueprint": open_blueprint()
	else: open_map()


func _travel_from_map(disc: String) -> void:
	close_document()
	chapter_travel_requested.emit(disc)


func open_blueprint() -> void:
	if _chapter_model != null or _progress().is_blueprint_unlocked():
		_open_document(
			"ЧЕРТЁЖ" if current_language == "ru" else "BLUEPRINT",
			DocumentSurface.BLUEPRINT,
			true,
			&"blueprint"
		)


func require_blueprint_placement(required: bool) -> void:
	_document_host.blueprint.require_placement(required)


func require_blueprint_instances(instance_ids: Array[StringName], required_vertex: int = -1) -> void:
	_document_host.blueprint.require_instances(instance_ids, required_vertex)


func blueprint_vertex_ids() -> Array[StringName]:
	if _chapter_model != null:
		return _chapter_model.gear.vertices()
	var entries: Array[StringName] = []
	var saved_vertices: Array = _progress().snapshot(&"blueprint.layout").get("vertex_instance_ids", [])
	for value in saved_vertices:
		entries.append(StringName(value))
	while entries.size() < 3:
		entries.append(&"")
	return entries


func open_map() -> void:
	if _chapter_model != null or _progress().is_map_unlocked():
		_open_document(
			"КАРТА АСТАРИМА" if current_language == "ru" else "ASTYRIM'S MAP",
			preload("res://scripts/documents/AstarimNotes.gd").sheet(),
			false,
			&"map"
		)


func require_map_target(required: bool) -> void:
	_document_host.map.target_required = required
	_refresh_map_target_highlight()


func require_first_map_destination(required: bool) -> void:
	_first_map_required = required
	require_map_target(required)


func close_document() -> void:
	if not _document_open:
		return
	if _open_document_id == &"blueprint" and _blueprint_placement_required and not _blueprint_lesson_complete():
		_set_blueprint_hint("Сначала закрепи новый прибор в указанной вершине." if current_language == "ru" else "First secure the new instrument in the indicated vertex.")
		return
	if _open_document_id == &"map" and _map_target_required:
		return
	_cancel_blueprint_drag()
	var closed_document_id: StringName = _document_host.close()
	_clear_map_hover()
	_document_root.visible = false
	(get_node("/root/SceneUI") as SceneUiRuntime).end_document()
	_restore_music_after_document()
	_release_chapter_document()
	if _tree_was_paused:
		get_tree().paused = true
	else:
		_resume_gameplay()
	_refresh_interface_buttons()
	document_closed.emit(closed_document_id)
	if closed_document_id == &"blueprint":
		_blueprint_placement_required = false
		_blueprint_required_instance_ids.clear()
		_blueprint_required_vertex = -1


func _release_chapter_document() -> void:
	_chapter_map.hide()
	_chapter_map.model = null
	_chapter_model = null


func close_settings() -> void:
	if not _is_open:
		return
	_is_open = false
	(get_node("/root/SceneUI") as SceneUiRuntime).set_overlay_active(SceneUiContract.OverlayType.SETTINGS, false)
	_cancel_pending_binding()
	_language_option.collapse()
	_screen_option.collapse()
	_close_button.release_focus()
	_modal_root.visible = false
	_refresh_interface_buttons()
	settings_closed.emit()
	if _tree_was_paused:
		get_tree().paused = true
		return
	_resume_gameplay()


func toggle_settings() -> void:
	if _is_open:
		close_settings()
	else:
		open_settings()


func set_language(language: String) -> void:
	var normalized: String = _settings_runtime.normalize_language(language)
	var changed: bool = current_language != normalized
	current_language = normalized
	TranslationServer.set_locale(current_language)
	_select_language_option()
	_refresh_text()
	_save_settings()
	if changed:
		language_changed.emit(current_language)


func set_fullscreen(enabled: bool) -> void:
	_fullscreen = enabled
	_settings_runtime.apply_fullscreen()
	_select_screen_option()
	_save_settings()


func set_sfx_volume(value: float) -> void:
	_sfx_volume = clampf(value, 0.0, 100.0)
	_set_bus_level(&"SFX", _sfx_base_db, _sfx_volume)
	if is_instance_valid(_sfx_slider):
		_sfx_slider.set_value_no_signal(_sfx_volume)
	if is_instance_valid(_sfx_value_label):
		_sfx_value_label.text = "%d / 100" % roundi(_sfx_volume)
	_save_settings()


func set_music_volume(value: float) -> void:
	_music_volume = clampf(value, 0.0, 100.0)
	_set_bus_level(&"Music", _music_base_db, _music_volume)
	if is_instance_valid(_music_slider):
		_music_slider.set_value_no_signal(_music_volume)
	if is_instance_valid(_music_value_label):
		_music_value_label.text = "%d / 100" % roundi(_music_volume)
	_save_settings()


func get_sfx_volume() -> float:
	return _sfx_volume


func get_music_volume() -> float:
	return _music_volume


func is_fullscreen() -> bool:
	return _fullscreen


func get_action_binding_text(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "—"
	var labels: Array[String] = []
	for event in InputMap.action_get_events(action):
		labels.append(_event_text(event))
	return " / ".join(labels) if not labels.is_empty() else "—"


func get_action_short_text(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "—"
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return "—"
	return _short_event_text(events[0])


func _resume_gameplay() -> void:
	get_tree().paused = false


func _return_to_main_menu() -> void:
	var progress := get_node_or_null("/root/Progress") as ProgressState
	if is_instance_valid(progress):
		progress.deactivate_slot(true)
	close_settings()
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _set_bus_level(bus_name: StringName, base_db: float, value: float) -> void:
	_settings_runtime.apply_bus_volume(bus_name, base_db, value)


func _save_settings() -> void:
	_settings_runtime.save()


func _apply_saved_settings() -> void:
	_settings_runtime.apply()
	_sfx_slider.set_value_no_signal(_sfx_volume)
	_sfx_value_label.text = "%d / 100" % roundi(_sfx_volume)
	_music_slider.set_value_no_signal(_music_volume)
	_music_value_label.text = "%d / 100" % roundi(_music_volume)
	_select_language_option()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_navigation_hud.build(root)
	_menu_button = _navigation_hud.menu_button
	_blueprint_button = _navigation_hud.blueprint_button
	_map_button = _navigation_hud.map_button
	_menu_button.pressed.connect(_navigate.bind("menu"))
	_blueprint_button.pressed.connect(_navigate.bind("plan"))
	_map_button.pressed.connect(_navigate.bind("map"))

	_modal_root = Control.new()
	_modal_root.name = "SettingsModal"
	_modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_root.visible = false
	root.add_child(_modal_root)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = MenuSkin.SHADE
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_root.add_child(shade)

	_panel = Panel.new()
	_panel.name = "SettingsPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -300.0
	_panel.offset_top = -280.0
	_panel.offset_right = 300.0
	_panel.offset_bottom = 280.0
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	MenuSkin.mount(_panel, 16, 82)
	_modal_root.add_child(_panel)

	_title_label = _make_label(Vector2(38, 28), Vector2(524, 44), 28)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuSkin.title(_title_label)
	_panel.add_child(_title_label)

	_close_button = Button.new()
	_close_button.name = "CloseButton"
	_close_button.text = "×"
	_close_button.position = Vector2(528, 29)
	_close_button.size = Vector2(40, 40)
	_close_button.tooltip_text = "Esc"
	_close_button.add_theme_font_size_override("font_size", 28)
	MenuSkin.button(_close_button, "close")
	_close_button.pressed.connect(close_settings)
	_panel.add_child(_close_button)

	_language_label = _make_label(Vector2(54, 100), Vector2(220, 38), 20)
	_panel.add_child(_language_label)
	_language_option = InlineOptionSelector.new()
	_language_option.name = "LanguageOption"
	_language_option.position = Vector2(306, 98)
	_language_option.size = Vector2(238, 42)
	_panel.add_child(_language_option)
	_language_option.add_item("Русский")
	_language_option.add_item("English")
	_language_option.item_selected.connect(_on_language_selected)
	_language_option.popup_opened.connect(_on_selector_popup_opened)

	_screen_label = _make_label(Vector2(54, 164), Vector2(220, 38), 20)
	_panel.add_child(_screen_label)
	_screen_option = InlineOptionSelector.new()
	_screen_option.name = "ScreenOption"
	_screen_option.position = Vector2(306, 162)
	_screen_option.size = Vector2(238, 42)
	_panel.add_child(_screen_option)
	_screen_option.item_selected.connect(_on_screen_mode_selected)
	_screen_option.popup_opened.connect(_on_selector_popup_opened)

	_sfx_label = _make_label(Vector2(54, 236), Vector2(220, 34), 20)
	_panel.add_child(_sfx_label)
	_sfx_slider = _make_slider(Vector2(54, 274))
	_sfx_slider.name = "SfxSlider"
	_sfx_slider.value_changed.connect(set_sfx_volume)
	_panel.add_child(_sfx_slider)
	_sfx_value_label = _make_label(Vector2(450, 267), Vector2(94, 34), 17)
	_sfx_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sfx_value_label.add_theme_color_override("font_color", MenuSkin.GOLD)
	_panel.add_child(_sfx_value_label)

	_music_label = _make_label(Vector2(54, 326), Vector2(220, 34), 20)
	_panel.add_child(_music_label)
	_music_slider = _make_slider(Vector2(54, 364))
	_music_slider.name = "MusicSlider"
	_music_slider.value_changed.connect(set_music_volume)
	_panel.add_child(_music_slider)
	_music_value_label = _make_label(Vector2(450, 357), Vector2(94, 34), 17)
	_music_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_music_value_label.add_theme_color_override("font_color", MenuSkin.GOLD)
	_panel.add_child(_music_value_label)

	_material_picker.position = Vector2(54, 405)
	_material_picker.size = Vector2(490, 103)
	_panel.add_child(_material_picker)
	_material_picker.setup(_progress())
	_material_picker.material_changed.connect(ui_material_changed.emit)

	_bindings_button = Button.new()
	_bindings_button.name = "BindingsButton"
	_bindings_button.position = Vector2(54, 420)
	_bindings_button.size = Vector2(490, 46)
	_bindings_button.add_theme_font_size_override("font_size", 19)
	_bindings_button.pressed.connect(_open_bindings)
	MenuSkin.button(_bindings_button, "primary")
	_panel.add_child(_bindings_button)

	_main_menu_button = Button.new()
	_main_menu_button.name = "MainMenuButton"
	_main_menu_button.position = Vector2(54, 484)
	_main_menu_button.size = Vector2(490, 48)
	_main_menu_button.add_theme_font_size_override("font_size", 19)
	MenuSkin.button(_main_menu_button)
	_main_menu_button.pressed.connect(_return_to_main_menu)
	_panel.add_child(_main_menu_button)
	_layout_general_settings()

	_build_bindings_ui()
	_build_document_ui(root)
	_refresh_interface_buttons()


func _apply_global_rect(control: Control, rect: Rect2) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.position = rect.position
	control.size = rect.size


func _build_document_ui(root: Control) -> void:
	_document_root = Control.new()
	_document_root.name = "InterfaceDocument"
	_document_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_document_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_document_root.visible = false
	root.add_child(_document_root)

	_document_root.add_child(_document_surface)

	_document_title = _make_label(Vector2(100, 14), Vector2(1080, 52), 26)
	_document_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_document_title.add_theme_color_override("font_color", Color(0.96, 0.88, 0.68))
	_document_root.add_child(_document_title)
	_document_title.visible = false

	_document_sheet = TextureRect.new()
	_document_sheet.name = "Sheet"
	_apply_global_rect(_document_sheet, SceneUiContract.PLAYFIELD_RECT)
	_document_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_document_sheet.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_document_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_document_root.add_child(_document_sheet)
	_document_surface.sheet = _document_sheet

	_map_target_highlight = ALPHA_MASK_GLOW_SCRIPT.new()
	_map_target_highlight.name = "MapHintGlow"
	_map_target_highlight.stretch_mode = TextureRect.STRETCH_SCALE
	_map_target_highlight.configure(_document_host.map.target_glow_mask(), Color(0.52, 0.82, 1.0, 0.92), 4.5)
	_document_root.add_child(_map_target_highlight)

	_map_hover_highlight = ALPHA_MASK_GLOW_SCRIPT.new()
	_map_hover_highlight.name = "MapHoverGlow"
	_map_hover_highlight.stretch_mode = TextureRect.STRETCH_SCALE
	_map_hover_highlight.configure(null, Color(1.0, 0.94, 0.68, 1.0), 2.5, 0.0)
	_document_root.add_child(_map_hover_highlight)
	_document_root.add_child(_chapter_map)
	_chapter_map.closed.connect(close_document)
	_chapter_map.travel.connect(_travel_from_map)
	_chapter_map.hint_changed.connect(_set_blueprint_hint)

	_blueprint_overlay = Control.new()
	_blueprint_overlay.name = "BlueprintSlots"
	_blueprint_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blueprint_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blueprint_overlay.visible = false
	_document_root.add_child(_blueprint_overlay)

	_document_inventory = Control.new()
	_document_inventory.name = "AvailableResonators"
	_apply_global_rect(_document_inventory, SceneUiContract.DOCUMENT_INVENTORY_RECT)
	_document_inventory.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_document_inventory.visible = false
	_document_root.add_child(_document_inventory)

	_document_close_button = DocumentSurface.mount_close(_document_root, close_document)


func _open_document(title: String, texture: Texture2D, show_resonators: bool = false, document_id: StringName = &"") -> void:
	if _document_open or _is_open:
		return
	var audio := get_node_or_null("/root/Audio") as AudioRuntime
	if audio != null and not preserve_document_music and _chapter_model == null:
		_document_previous_music_cue = audio.current_music_cue_id()
		_document_previous_music_playback = audio.music_playback_snapshot()
		audio.play_music(DOCUMENT_MUSIC)
	_tree_was_paused = get_tree().paused
	get_tree().paused = true
	_document_host.open(document_id)
	_document_close_button.visible = not (document_id == &"map" and _map_target_required)
	_clear_map_hover()
	_document_title.text = title
	_document_sheet.texture = texture
	(get_node("/root/SceneUI") as SceneUiRuntime).begin_document(title, document_id == &"map")
	if document_id == &"map":
		_apply_global_rect(_document_sheet, SceneUiContract.MAP_SHEET_RECT)
	else:
		_apply_global_rect(
			_document_sheet,
			SceneUiContract.BLUEPRINT_SHEET_RECT if show_resonators else SceneUiContract.PLAYFIELD_RECT,
		)
	_document_surface.queue_redraw()
	_document_inventory.visible = show_resonators
	_blueprint_overlay.visible = show_resonators
	if show_resonators:
		_populate_blueprint_resonators()
	_refresh_map_target_highlight()
	if _chapter_model != null and document_id == &"map":
		_chapter_map.open_map(_chapter_model, _document_rendered_rect(), _document_host.map)
	_document_root.visible = true
	_refresh_interface_buttons()


func _handle_map_pointer(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		_refresh_map_hover(event.position)
		return not _map_hover_disc_id.is_empty()
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return false
	if _first_map_required:
		if _document_host.map.disc_at_point(event.position, _document_rendered_rect()) != &"violet":
			return false
		var first_destination: Dictionary = FIRST_MAP_DESTINATION.duplicate(true)
		_first_map_required = false
		_map_target_required = false
		close_document()
		# Prologue owns completion; free-travel listeners must not run as well.
		first_map_destination_selected.emit(&"rahn_crossing", first_destination)
		return true
	var destination_id: StringName = _document_host.map.destination_at_point(
		event.position,
		_document_rendered_rect(),
		_progress(),
		_map_target_required,
	)
	if destination_id.is_empty():
		return false
	var destination: Dictionary = _document_host.map.destination_state(destination_id, _progress())
	if _map_target_required:
		_map_target_required = false
	_clear_map_hover()
	_refresh_map_target_highlight()
	close_document()
	map_destination_selected.emit(destination_id, destination)
	return true


func _map_target_rect() -> Rect2:
	return _document_host.map.target_rect(_document_rendered_rect())


func _document_rendered_rect() -> Rect2:
	if not is_instance_valid(_document_sheet) or _document_sheet.texture == null:
		return Rect2()
	return DocumentSurface.fitted(_document_sheet.texture, _document_sheet.get_rect())


func _blueprint_vertex_positions() -> Array[Vector2]:
	return DocumentSurface.pins(_document_rendered_rect(), DocumentSurface.VERTICES)


func _blueprint_edge_positions() -> Array[Vector2]:
	return DocumentSurface.pins(_document_rendered_rect(), DocumentSurface.EDGES)


func _blueprint_modifier_positions() -> Array[Vector2]:
	return DocumentSurface.pins(_document_rendered_rect(), DocumentSurface.EDGES + [DocumentSurface.CENTRE])


func _blueprint_modifier_ids() -> Array[StringName]:
	var ids := _blueprint_edge_ids.duplicate()
	ids.append(_blueprint_center_id)
	return ids


func _blueprint_slot_radius() -> float:
	var rendered_rect := _document_rendered_rect()
	if not rendered_rect.has_area() or _document_sheet.texture == null:
		return BlueprintResonanceDiagram.DEFAULT_SAFE_ZONE_RADIUS
	return BLUEPRINT_SLOT_TEXTURE_RADIUS * rendered_rect.size.x / float(_document_sheet.texture.get_width())


func _refresh_map_target_highlight() -> void:
	if _chapter_model != null:
		_map_target_highlight.set_glow_active(false)
		_map_hover_highlight.set_glow_active(false)
		if is_instance_valid(_chapter_map_annotations): _chapter_map_annotations.hide()
		return
	_refresh_chapter_map_annotations()
	if not is_instance_valid(_map_target_highlight):
		return
	var state: Dictionary = _document_host.map.destination_state(&"old_sluice", _progress())
	var navigable := bool(state.get("unlocked", false))
	var active := _document_open and _open_document_id == &"map" and (_map_target_required or navigable)
	var completed := bool(state.get("completed", false)) and not _map_target_required
	_map_target_highlight.configure(
		_document_host.map.disc_glow_mask(&"violet") if _first_map_required else _document_host.map.target_glow_mask(),
		Color(0.58, 0.64, 0.70, 0.52) if completed else Color(0.52, 0.82, 1.0, 0.92),
		1.4 if completed else 4.5,
	)
	_map_target_highlight.set_glow_active(active)
	if active:
		var rendered_rect := _document_rendered_rect()
		_map_target_highlight.position = rendered_rect.position
		_map_target_highlight.size = rendered_rect.size


func _refresh_chapter_map_annotations() -> void:
	if not is_instance_valid(_chapter_map_annotations):
		_chapter_map_annotations = Control.new()
		_chapter_map_annotations.set_script(preload("res://scripts/documents/ChapterMapAnnotations.gd"))
		_document_root.add_child(_chapter_map_annotations)
	_chapter_map_annotations.visible = _document_open and _open_document_id == &"map" and not _progress().snapshot(&"chapter1.rahn_crossing.world").is_empty()
	if _chapter_map_annotations.visible:
		_chapter_map_annotations.configure(_progress(), _document_rendered_rect(), current_language)


func _refresh_map_hover(pointer: Vector2) -> void:
	if not is_instance_valid(_map_hover_highlight):
		return
	var rendered_rect := _document_rendered_rect()
	var disc_id: StringName = _document_host.map.disc_at_point(pointer, rendered_rect)
	var destination_id: StringName = _document_host.map.destination_for_disc(disc_id)
	if _first_map_required:
		if disc_id != &"violet": disc_id = &""
		else: destination_id = &"rahn_crossing"
	elif not (_map_target_required and disc_id == MapDocument.TARGET_DISC_ID):
		if destination_id.is_empty() or not bool(_document_host.map.destination_state(destination_id, _progress()).get("unlocked", false)):
			disc_id = &""
	if disc_id == _map_hover_disc_id:
		return
	_map_hover_disc_id = disc_id
	if disc_id.is_empty():
		_map_hover_highlight.set_glow_active(false)
		if _first_map_required:
			_set_blueprint_hint("Выберите подсвеченный диск на карте, чтобы продолжить путь." if current_language == "ru" else "Select the highlighted disc on the map to continue your journey.")
		return
	_map_hover_highlight.configure(
		_document_host.map.disc_glow_mask(disc_id),
		Color(1.0, 0.94, 0.68, 1.0),
		2.5,
		0.0,
	)
	_map_hover_highlight.position = rendered_rect.position
	_map_hover_highlight.size = rendered_rect.size
	_map_hover_highlight.set_glow_active(true)
	if not destination_id.is_empty():
		if _first_map_required:
			_set_blueprint_hint("ПЕРЕПРАВА · продолжить путь" if current_language == "ru" else "CROSSING · continue the journey")
			return
		var state: Dictionary = _document_host.map.destination_state(destination_id, _progress())
		var suffix := " · завершено" if bool(state.get("completed", false)) else " · есть незавершённое"
		if current_language != "ru":
			suffix = " · completed" if bool(state.get("completed", false)) else " · unfinished"
		_set_blueprint_hint(_document_host.map.localized_name(destination_id, current_language, _progress()) + suffix)


func _clear_map_hover() -> void:
	_map_hover_disc_id = &""
	if is_instance_valid(_map_hover_highlight):
		_map_hover_highlight.set_glow_active(false)


func _dismiss_interface_for_debug_navigation() -> void:
	# A forced prologue choice must not survive a direct change of scene.
	_first_map_required = false
	_map_target_required = false
	require_blueprint_placement(false)
	var was_open := _document_open or _is_open
	if not was_open:
		return
	if _document_open and _chapter_model != null:
		close_document()
		return
	if _document_open:
		_cancel_blueprint_drag()
		(get_node("/root/SceneUI") as SceneUiRuntime).end_document()
		_restore_music_after_document()
		_release_chapter_document()
		_document_open = false
		_open_document_id = &""
		_document_root.visible = false
		_map_target_highlight.visible = false
		_clear_map_hover()
	if _is_open:
		_is_open = false
		(get_node("/root/SceneUI") as SceneUiRuntime).set_overlay_active(SceneUiContract.OverlayType.SETTINGS, false)
		_cancel_pending_binding()
		_language_option.collapse()
		_screen_option.collapse()
		_modal_root.visible = false
	if not _tree_was_paused:
		get_tree().paused = false
	_refresh_interface_buttons()


func _restore_music_after_document() -> void:
	if preserve_document_music or _chapter_model != null:
		return
	var audio := get_node_or_null("/root/Audio") as AudioRuntime
	if audio == null:
		_document_previous_music_cue = &""
		_document_previous_music_playback.clear()
		return
	if _document_previous_music_cue.is_empty():
		audio.stop_music()
	elif not _document_previous_music_playback.is_empty():
		audio.restore_music_playback(_document_previous_music_playback)
	else:
		audio.play_music(_document_previous_music_cue)
	_document_previous_music_cue = &""
	_document_previous_music_playback.clear()

func document_close_rect() -> Rect2:
	if not _document_open: return Rect2()
	return (_document_root.get_node("CloseDocumentButton") as Control).get_global_rect()


func _populate_blueprint_resonators() -> void:
	_document_surface.captions.clear()
	for child in _document_inventory.get_children():
		_document_inventory.remove_child(child)
		child.queue_free()
	for child in _blueprint_overlay.get_children():
		_blueprint_overlay.remove_child(child)
		child.queue_free()
	_blueprint_card_entries.clear()
	_blueprint_modifier_card_entries.clear()
	_blueprint_slot_controls.clear()
	_blueprint_edge_controls.clear()

	_blueprint_diagram = BlueprintResonanceDiagram.new()
	_blueprint_diagram.name = "DragTargets"
	_blueprint_diagram.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blueprint_overlay.add_child(_blueprint_diagram)
	_blueprint_hover_text = ""
	if _chapter_model != null:
		_blueprint_entries = _chapter_model.gear.resonators()
		_blueprint_modifier_entries = _chapter_model.gear.modifiers()
	else:
		_blueprint_entries = _progress().snapshot(&"blueprint.resonators").get("equipped", [])
		if _blueprint_entries.is_empty() and _progress().story_flag(&"prologue.legacy_acquired"):
			_blueprint_entries = _progress().snapshot(&"player.resonators").get("equipped", [])
		_blueprint_modifier_entries = _progress().snapshot(&"modifier.inventory").get("items", [])
	_restore_blueprint_layout()
	_draw_spare_equipment()
	_place_equipment_on_sheet()
	_add_required_blueprint_slot_glow()
	_blueprint_default_hint()


func _inventory_heading(y: float, title: String) -> void:
	var heading := _make_label(Vector2(18, y), Vector2(394, 38), 19)
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuSkin.title(heading, 1)
	_document_surface.caption(heading)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_document_inventory.add_child(heading)


func _draw_spare_equipment() -> void:
	var inventory_index := 0
	for entry_value in _blueprint_entries:
		var entry: Dictionary = entry_value
		if _blueprint_vertex_ids.has(StringName(entry.get("instance_id", ""))):
			continue
		var color_index := int(entry.get("color_index", 0))
		var variant := StringName(entry.get("visual_variant_id", "standard"))
		if inventory_index == 0:
			_inventory_heading(14, "ДОСТУПНЫЕ РЕЗОНАТОРЫ" if current_language == "ru" else "AVAILABLE RESONATORS")
		var display_label := str(entry.get("label", ResonatorVisualCatalog.short_label(color_index, variant)))
		var starter_label := "" if _chapter_model != null else PrologueFourRoomCatalog.starter_label(String(entry.get("instance_id", "")), current_language)
		if not starter_label.is_empty(): display_label = starter_label

		var card := Control.new()
		card.name = "Resonator%d" % inventory_index
		card.position = Vector2(22 + (inventory_index % 2) * 198, 62 + (inventory_index / 2) * 172)
		card.size = Vector2(188, 160)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_document_inventory.add_child(card)
		_blueprint_card_entries.append({"rect": Rect2(_document_inventory.position + card.position, card.size), "entry": entry, "control": card})

		var portrait := ResonatorPortrait.new()
		portrait.name = "Sprite"
		portrait.position = Vector2(9, 0)
		portrait.size = Vector2(170, 126)
		portrait.texture = ResonatorVisualCatalog.texture_for(color_index, variant)
		portrait.keypoint_span = 108.0
		portrait.hover_glow_color = Color(ResonanceCatalog.color_spec(color_index)["color"], 0.96)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(portrait)

		var label := _make_label(Vector2(4, 126), Vector2(180, 30), 18)
		label.text = display_label
		if not starter_label.is_empty():
			label.size.y = 44
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.add_theme_font_size_override("font_size", 12)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_document_surface.caption(label)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(label)
		inventory_index += 1

	var heading_y := 14 + ceili(inventory_index / 2.0) * 186 + (30 if inventory_index else 0)
	var modifier_index := 0
	var installed := _blueprint_modifier_ids()
	for item in _blueprint_modifier_entries:
		if installed.has(StringName(item.get("instance_id", ""))):
			continue
		if modifier_index == 0:
			_inventory_heading(heading_y, "УСИЛИТЕЛИ" if current_language == "ru" else "AMPLIFIERS")
		var card := Control.new()
		card.name = "Amplifier%d" % modifier_index
		card.position = Vector2(22 + (modifier_index % 2) * 198, heading_y + 44 + (modifier_index / 2) * 136)
		card.size = Vector2(188, 124)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_document_inventory.add_child(card)
		var drag_entry: Dictionary = item.duplicate()
		drag_entry["item_type"] = &"modifier"
		_blueprint_modifier_card_entries.append({"rect": Rect2(_document_inventory.position + card.position, card.size), "entry": drag_entry, "control": card})
		var portrait := _make_amplifier_visual(item)
		portrait.position = Vector2(38, 0)
		portrait.size = Vector2(112, 90)
		card.add_child(portrait)
		var label := _make_label(Vector2(0, 90), Vector2(188, 32), 16)
		label.text = item.get("label", "Усилитель" if current_language == "ru" else "Amplifier")
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_document_surface.caption(label)
		card.add_child(label)
		modifier_index += 1


func _place_equipment_on_sheet() -> void:
	var vertex_positions := _blueprint_vertex_positions()
	for vertex_index in range(_blueprint_vertex_ids.size()):
		var instance_id := _blueprint_vertex_ids[vertex_index]
		var slot_control := Control.new()
		slot_control.name = "Vertex%d" % vertex_index
		slot_control.position = vertex_positions[vertex_index] - Vector2(38, 46)
		slot_control.size = Vector2(76, 92)
		slot_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_blueprint_overlay.add_child(slot_control)
		_blueprint_slot_controls.append(slot_control)
		if instance_id.is_empty():
			continue
		var placed_entry := _blueprint_entry_for_id(instance_id)
		if placed_entry.is_empty():
			continue
		var placed_portrait := ResonatorPortrait.new()
		placed_portrait.name = "Sprite"
		placed_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		placed_portrait.texture = ResonatorVisualCatalog.texture_for(int(placed_entry.get("color_index", 0)), StringName(placed_entry.get("visual_variant_id", "standard")))
		placed_portrait.keypoint_span = 72.0
		placed_portrait.hover_glow_color = Color(ResonanceCatalog.color_spec(int(placed_entry.get("color_index", 0)))["color"], 0.96)
		placed_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_control.add_child(placed_portrait)

	var positions := _blueprint_modifier_positions()
	var radius := _blueprint_slot_radius()
	var installed := _blueprint_modifier_ids()
	for i in installed.size():
		var mount := Control.new()
		mount.name = "Centre" if i == 3 else "Edge%d" % i
		mount.position = positions[i] - Vector2.ONE * radius
		mount.size = Vector2.ONE * radius * 2.0
		# The end caps of each insert meet the two lines entering its circle.
		if i < 3:
			var direction := vertex_positions[(i + 1) % 3] - vertex_positions[i]
			mount.pivot_offset = mount.size * 0.5
			mount.rotation = direction.angle() if direction.x >= 0 else (-direction).angle()
		mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_blueprint_overlay.add_child(mount)
		_blueprint_edge_controls.append(mount)
		if installed[i].is_empty():
			continue
		var portrait := _make_amplifier_visual(_modifier_entry_for_id(installed[i]))
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mount.add_child(portrait)
	_blueprint_diagram.set_layout(_blueprint_required_vertex if _blueprint_placement_required else -1, radius)


func _blueprint_default_hint() -> void:
	if _chapter_model != null:
		_set_blueprint_hint("")
		return
	if _blueprint_placement_required and not _blueprint_lesson_complete():
		var required_name := _required_blueprint_label()
		_set_blueprint_hint(("Возьми %s справа и закрепи в отмеченной вершине." % required_name) if current_language == "ru" else ("Take %s from the right and secure it in the marked vertex." % required_name))
	elif _blueprint_placement_required:
		_set_blueprint_hint("Прибор закреплён в нужной вершине. Чертёж готов — можно закрыть." if current_language == "ru" else "The instrument is in the required vertex. The Blueprint is ready to close.")
	elif not _blueprint_modifier_entries.is_empty() and _blueprint_modifier_card_entries.is_empty():
		_set_blueprint_hint("Чтобы снять усилитель, перетащи его с листа вправо." if current_language == "ru" else "Drag an amplifier off the sheet to the right to remove it.")
	elif not _blueprint_modifier_entries.is_empty():
		_set_blueprint_hint("Перетащи усилитель в круг на листе. Чтобы снять его, перетащи вправо." if current_language == "ru" else "Drag an amplifier onto a circle. Drag it to the right to remove it.")
	elif not _blueprint_card_entries.is_empty():
		_set_blueprint_hint("Перетащи резонатор в один из трёх кругов на вершинах." if current_language == "ru" else "Drag a resonator onto one of the three vertices.")
	elif not _blueprint_entries.is_empty():
		_set_blueprint_hint("Перетащи резонатор в другую вершину, чтобы поменять приборы местами." if current_language == "ru" else "Drag a resonator to another vertex to swap instruments.")
	else:
		_set_blueprint_hint("")


func _handle_blueprint_pointer(event: InputEvent) -> bool:
	if event is InputEventMouseMotion and not _blueprint_drag_entry.is_empty():
		_blueprint_drag_visual.position = event.position - _blueprint_drag_visual.size * 0.5
		return true
	if event is InputEventMouseMotion:
		_update_blueprint_hover(event.position)
		return true
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return false
	if event.pressed:
		var vertex_positions := _blueprint_vertex_positions()
		for card_data in _blueprint_card_entries:
			var card_rect: Rect2 = card_data["rect"]
			if card_rect.has_point(event.position):
				_begin_blueprint_drag(card_data["entry"], -1, event.position)
				return true
		for card_data in _blueprint_modifier_card_entries:
			var card_rect: Rect2 = card_data["rect"]
			if card_rect.has_point(event.position):
				_begin_blueprint_drag(card_data["entry"], -1, event.position)
				return true
		for vertex_index in range(vertex_positions.size()):
			if not _blueprint_vertex_ids[vertex_index].is_empty() and event.position.distance_to(vertex_positions[vertex_index]) <= _blueprint_slot_radius():
				_begin_blueprint_drag(_blueprint_entry_for_id(_blueprint_vertex_ids[vertex_index]), vertex_index, event.position)
				return true
		var edge_positions := _blueprint_modifier_positions()
		var installed := _blueprint_modifier_ids()
		for edge_index in range(edge_positions.size()):
			if not installed[edge_index].is_empty() and event.position.distance_to(edge_positions[edge_index]) <= _blueprint_slot_radius():
				var modifier_entry := _modifier_entry_for_id(installed[edge_index])
				modifier_entry["item_type"] = &"modifier"
				_begin_blueprint_drag(modifier_entry, edge_index, event.position)
				return true
		return false
	if _blueprint_drag_entry.is_empty():
		return false
	_finish_blueprint_drag(event.position)
	return true


func _begin_blueprint_drag(entry: Dictionary, from_vertex: int, pointer_position: Vector2) -> void:
	if entry.is_empty():
		return
	_cancel_blueprint_drag()
	_blueprint_hover_text = ""
	_blueprint_drag_entry = entry.duplicate()
	_blueprint_drag_from_vertex = from_vertex
	_blueprint_drag_kind = StringName(entry.get("item_type", &"resonator"))
	_blueprint_drag_source_control = null
	if from_vertex >= 0:
		var controls := _blueprint_edge_controls if _blueprint_drag_kind == &"modifier" else _blueprint_slot_controls
		if from_vertex < controls.size():
			_blueprint_drag_source_control = controls[from_vertex]
	else:
		var card_entries := _blueprint_modifier_card_entries if _blueprint_drag_kind == &"modifier" else _blueprint_card_entries
		var dragged_id := StringName(entry.get("instance_id", ""))
		for card_data in card_entries:
			if StringName((card_data["entry"] as Dictionary).get("instance_id", "")) == dragged_id:
				_blueprint_drag_source_control = card_data.get("control") as Control
				break
	if is_instance_valid(_blueprint_drag_source_control):
		_blueprint_drag_source_control.visible = false
	if _blueprint_drag_kind == &"modifier":
		_blueprint_drag_visual = _make_amplifier_visual(entry)
		_blueprint_diagram.show_targets(_blueprint_modifier_positions().slice(3) if entry.get("central", false) else _blueprint_edge_positions())
	else:
		var portrait := ResonatorPortrait.new()
		portrait.texture = ResonatorVisualCatalog.texture_for(int(entry.get("color_index", 0)), StringName(entry.get("visual_variant_id", "standard")))
		portrait.keypoint_span = 108.0
		portrait.hover_glow_color = Color(ResonanceCatalog.color_spec(int(entry.get("color_index", 0)))["color"], 0.96)
		_blueprint_drag_visual = portrait
		var targets := _blueprint_vertex_positions()
		for i in range(targets.size() - 1, -1, -1):
			if _protected_vertex(i): targets.remove_at(i)
		_blueprint_diagram.show_targets(targets)
	_blueprint_drag_visual.name = "DraggedBlueprintItem"
	_blueprint_drag_visual.size = Vector2(112, 132)
	_blueprint_drag_visual.position = pointer_position - _blueprint_drag_visual.size * 0.5
	_blueprint_drag_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blueprint_drag_visual.z_index = 20
	_document_root.add_child(_blueprint_drag_visual)
	if _chapter_model != null and not entry.get("central", false):
		var hint := ""
		if _blueprint_drag_kind == &"modifier":
			if from_vertex >= 0:
				hint = "Снять вставку — перетащить вправо за край листа."
			elif not _chapter_model.s.get("edge_installed", false) and _blueprint_edge_ids.all(func(id): return id == &""):
				hint = "Вставку можно перенести на любое ребро."
		_set_blueprint_hint(hint)
		return
	if _blueprint_drag_kind != &"modifier":
		_set_blueprint_hint("Поднеси резонатор к одной из трёх вершин." if current_language == "ru" else "Bring the resonator to one of the three vertices.")
	elif entry.get("central", false):
		_set_blueprint_hint("Помести вставку в центр треугольника." if current_language == "ru" else "Place the insert in the centre of the triangle.")
	else:
		_set_blueprint_hint("Выбери одно из трёх рёбер." if current_language == "ru" else "Choose one of the three edges.")


func _voyage_fitting() -> bool:
	return voyage_navigation and _blueprint_placement_required and _blueprint_required_vertex < 0


func _protected_vertex(index: int) -> bool:
	# A swap keeps both instruments on the sheet. Only a drop from the tray
	# can dislodge a required one. Obsolete equipment remains replaceable.
	return _voyage_fitting() and _blueprint_drag_from_vertex < 0 and _blueprint_vertex_ids[index] in _blueprint_required_instance_ids


func _finish_blueprint_drag(pointer_position: Vector2) -> void:
	if _blueprint_drag_kind == &"modifier":
		_finish_modifier_drag(pointer_position)
		return
	var target_vertex := -1
	var target_distance := BLUEPRINT_SNAP_RADIUS
	var vertex_positions := _blueprint_vertex_positions()
	for vertex_index in range(vertex_positions.size()):
		var distance := pointer_position.distance_to(vertex_positions[vertex_index])
		if distance < target_distance:
			target_distance = distance
			target_vertex = vertex_index
	if target_vertex == _blueprint_drag_from_vertex and target_vertex >= 0:
		_cancel_blueprint_drag()
		_blueprint_default_hint()
		return
	if target_vertex < 0:
		_cancel_blueprint_drag()
		_populate_blueprint_resonators()
		if _chapter_model != null:
			var on_mount := _blueprint_modifier_positions().any(func(at): return pointer_position.distance_to(at) < BLUEPRINT_SNAP_RADIUS)
			_set_blueprint_hint("Резонатор крепится в вершине." if on_mount else "")
			return
		_set_blueprint_hint("Отпусти корпус рядом с одной из трёх вершин." if current_language == "ru" else "Release the body close to one of the three vertices.")
		return
	if _protected_vertex(target_vertex):
		_cancel_blueprint_drag()
		_set_blueprint_hint("", true)
		return
	var dragged_id := StringName(_blueprint_drag_entry.get("instance_id", ""))
	var displaced_id := _blueprint_vertex_ids[target_vertex]
	_blueprint_vertex_ids[target_vertex] = dragged_id
	if _blueprint_drag_from_vertex >= 0 and _blueprint_drag_from_vertex != target_vertex:
		_blueprint_vertex_ids[_blueprint_drag_from_vertex] = displaced_id
	_save_blueprint_layout()
	_cancel_blueprint_drag()
	_populate_blueprint_resonators()
	if _blueprint_placement_required and not _blueprint_lesson_complete():
		_set_blueprint_hint("Прибор стоит в другой вершине. Перенеси его в отмеченный круг." if current_language == "ru" else "The instrument is in a different vertex. Move it to the marked circle.")
	elif _blueprint_placement_required:
		_set_blueprint_hint("Прибор закреплён. Чертёж готов — можно закрыть." if current_language == "ru" else "The instrument is secured. The Blueprint is ready to close.")
	blueprint_layout_changed.emit(_blueprint_vertex_ids.duplicate())


func _finish_modifier_drag(pointer_position: Vector2) -> void:
	var source := _blueprint_drag_from_vertex
	var installed := _blueprint_modifier_ids()
	if source >= 0 and pointer_position.x >= _document_inventory.position.x and SceneUiContract.PLAYFIELD_RECT.has_point(pointer_position):
		installed[source] = &""
	else:
		var positions := _blueprint_modifier_positions()
		var target := -1
		var nearest := BLUEPRINT_SNAP_RADIUS
		for i in positions.size():
			var distance := pointer_position.distance_to(positions[i])
			if distance < nearest:
				target = i
				nearest = distance
		var central := bool(_blueprint_drag_entry.get("central", false))
		if target < 0 or central != (target == 3):
			_cancel_blueprint_drag()
			if target < 0 and _chapter_model != null:
				_blueprint_default_hint()
				return
			if central:
				_set_blueprint_hint("Эта вставка подходит только для центра." if current_language == "ru" else "This insert fits only in the centre.")
			else:
				_set_blueprint_hint("Эта вставка подходит только для ребра." if current_language == "ru" else "This insert fits only on an edge.")
			return
		if source == target:
			_cancel_blueprint_drag()
			_blueprint_default_hint()
			return
		if source >= 0:
			installed[source] = installed[target]
		installed[target] = StringName(_blueprint_drag_entry.instance_id)
	_blueprint_edge_ids = installed.slice(0, 3)
	_blueprint_center_id = installed[3]
	_save_blueprint_layout()
	_cancel_blueprint_drag()
	_populate_blueprint_resonators()
	blueprint_modifiers_changed.emit(_blueprint_edge_ids.duplicate())


func _cancel_blueprint_drag() -> void:
	if is_instance_valid(_blueprint_diagram):
		_blueprint_diagram.show_targets([])
	if is_instance_valid(_blueprint_drag_visual):
		_blueprint_drag_visual.queue_free()
	_blueprint_drag_visual = null
	if is_instance_valid(_blueprint_drag_source_control):
		_blueprint_drag_source_control.visible = true
	_blueprint_drag_source_control = null
	_blueprint_drag_entry.clear()
	_blueprint_drag_from_vertex = -1
	_blueprint_drag_kind = &"resonator"


func _restore_blueprint_layout() -> void:
	_blueprint_vertex_ids = [&"", &"", &""]
	_blueprint_edge_ids = [&"", &"", &""]
	_blueprint_center_id = &""
	if _chapter_model != null:
		_blueprint_vertex_ids = _chapter_model.gear.vertices()
		for i in 3:
			_blueprint_edge_ids[i] = StringName(_chapter_model.s.amp[i])
		_blueprint_center_id = StringName(_chapter_model.s.amp[3])
		return
	var layout := _progress().snapshot(&"blueprint.layout")
	var saved_vertices: Array = layout.get("vertex_instance_ids", [])
	var accepted_ids := {}
	for entry in _blueprint_entries:
		accepted_ids[StringName(entry.get("instance_id", ""))] = true
	for vertex_index in range(mini(3, saved_vertices.size())):
		var instance_id := StringName(saved_vertices[vertex_index])
		if not instance_id.is_empty() and accepted_ids.has(instance_id) and not _blueprint_vertex_ids.has(instance_id):
			_blueprint_vertex_ids[vertex_index] = instance_id
	var accepted_modifiers := {}
	for item_value in _blueprint_modifier_entries:
		var item: Dictionary = item_value
		accepted_modifiers[StringName(item.get("instance_id", ""))] = true
	var saved_edges: Array = layout.get("edge_item_ids", [])
	for edge_index in range(mini(3, saved_edges.size())):
		var item_id := StringName(saved_edges[edge_index])
		if not item_id.is_empty() and accepted_modifiers.has(item_id) and not _blueprint_edge_ids.has(item_id):
			_blueprint_edge_ids[edge_index] = item_id


func _save_blueprint_layout() -> void:
	if _chapter_model != null:
		if _blueprint_edge_ids.any(func(id): return id != &""):
			_chapter_model.s.edge_installed = true
		_chapter_model.gear.apply(_blueprint_vertex_ids, _blueprint_modifier_ids())
		chapter_gear_changed.emit()
		return
	_progress().set_snapshot(&"blueprint.layout", {
		"vertex_instance_ids": _blueprint_vertex_ids.duplicate(),
		"edge_item_ids": _blueprint_edge_ids.duplicate(),
	})
	var modifier_inventory := _progress().snapshot(&"modifier.inventory")
	var items: Array = modifier_inventory.get("items", [])
	for item_value in items:
		var item: Dictionary = item_value
		var edge_index := _blueprint_edge_ids.find(StringName(item.get("instance_id", "")))
		item["ownership"] = &"blueprint_edge" if edge_index >= 0 else &"inventory"
		item["edge_index"] = edge_index
	_progress().set_snapshot(&"modifier.inventory", {"items": items})


func _blueprint_entry_for_id(instance_id: StringName) -> Dictionary:
	for entry_value in _blueprint_entries:
		var entry: Dictionary = entry_value
		if StringName(entry.get("instance_id", "")) == instance_id:
			return entry.duplicate(true)
	return {}


func _modifier_entry_for_id(instance_id: StringName) -> Dictionary:
	for item in _blueprint_modifier_entries:
		if StringName(item.get("instance_id", "")) == instance_id:
			return item.duplicate()
	return {}


func _make_amplifier_visual(item: Dictionary) -> TextureRect:
	var visual := TextureRect.new()
	visual.name = "Amplifier"
	visual.texture = item.get("texture", EDGE_AMPLIFIER_TEXTURE)
	visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	visual.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow = ALPHA_MASK_GLOW_SCRIPT.new()
	glow.name = "HoverGlow"
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.configure(visual.texture, Color(0.72, 0.48, 1.0, 0.96), 4.0, 0.0)
	visual.add_child(glow)
	return visual


func _update_blueprint_hover(pointer_position: Vector2) -> void:
	var hovered: Dictionary = {}
	for card_data in _blueprint_card_entries:
		var control := card_data.get("control") as Control
		var portrait := control.get_node_or_null("Sprite") as ResonatorPortrait if is_instance_valid(control) else null
		if portrait != null:
			portrait.set_hovered((card_data["rect"] as Rect2).has_point(pointer_position))
	for card_data in _blueprint_modifier_card_entries:
		var control := card_data.get("control") as Control
		var amplifier := control.get_node_or_null("Amplifier") as TextureRect if is_instance_valid(control) else null
		var inside := (card_data["rect"] as Rect2).has_point(pointer_position)
		_set_amplifier_hover(amplifier, inside)
		if inside: hovered = card_data.entry
	var vertex_positions := _blueprint_vertex_positions()
	for index in range(_blueprint_slot_controls.size()):
		var portrait := _blueprint_slot_controls[index].get_node_or_null("Sprite") as ResonatorPortrait
		if portrait != null:
			portrait.set_hovered(pointer_position.distance_to(vertex_positions[index]) <= _blueprint_slot_radius())
	var edge_positions := _blueprint_modifier_positions()
	for index in range(_blueprint_edge_controls.size()):
		var amplifier := _blueprint_edge_controls[index].get_node_or_null("Amplifier") as TextureRect
		var inside := pointer_position.distance_to(edge_positions[index]) <= _blueprint_slot_radius()
		_set_amplifier_hover(amplifier, inside)
		if inside and amplifier != null:
			hovered = _modifier_entry_for_id(_blueprint_modifier_ids()[index])
	var hint := str(hovered.get("hint", ""))
	if hint != _blueprint_hover_text:
		_blueprint_hover_text = hint
		if hint.is_empty():
			_blueprint_default_hint()
		else:
			_set_blueprint_hint("%s. %s" % [hovered.label, hint])


func _set_amplifier_hover(amplifier: TextureRect, active: bool) -> void:
	if amplifier == null:
		return
	var glow := amplifier.get_node_or_null("HoverGlow")
	if glow != null:
		glow.set_glow_active(active)


func _add_required_blueprint_slot_glow() -> void:
	if not _blueprint_placement_required or _blueprint_lesson_complete() or _blueprint_required_vertex < 0:
		return
	var positions := _blueprint_vertex_positions()
	if _blueprint_required_vertex >= positions.size():
		return
	var radius := _blueprint_slot_radius()
	var glow = ALPHA_MASK_GLOW_SCRIPT.new()
	glow.name = "RequiredSlotGlow"
	glow.position = positions[_blueprint_required_vertex] - Vector2.ONE * radius
	glow.size = Vector2.ONE * radius * 2.0
	glow.configure(_blueprint_circle_glow_mask(), Color(1.0, 0.72, 0.20, 0.98), 5.0, 0.10)
	glow.set_glow_active(true)
	_blueprint_overlay.add_child(glow)


func _blueprint_circle_glow_mask() -> Texture2D:
	if _blueprint_slot_glow_texture != null:
		return _blueprint_slot_glow_texture
	var mask_size := 96
	var image := Image.create(mask_size, mask_size, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var center := Vector2(mask_size, mask_size) * 0.5
	var mask_radius := float(mask_size) * 0.36
	for y in range(mask_size):
		for x in range(mask_size):
			if Vector2(x + 0.5, y + 0.5).distance_to(center) <= mask_radius:
				image.set_pixel(x, y, Color.WHITE)
	_blueprint_slot_glow_texture = ImageTexture.create_from_image(image)
	return _blueprint_slot_glow_texture


func _blueprint_lesson_complete() -> bool:
	return _document_host.blueprint.layout_complete()


func _required_blueprint_label() -> String:
	if _blueprint_required_instance_ids.is_empty():
		return "прибор" if current_language == "ru" else "the instrument"
	var entry := _blueprint_entry_for_id(_blueprint_required_instance_ids[0])
	if entry.is_empty():
		return "прибор" if current_language == "ru" else "the instrument"
	var starter := PrologueFourRoomCatalog.starter_label(String(entry.get("instance_id", "")), current_language, true)
	return starter if not starter.is_empty() else ResonatorVisualCatalog.short_label(int(entry.get("color_index", 0)), StringName(entry.get("visual_variant_id", "standard")))


func _set_blueprint_hint(text: String, occupied := false) -> void:
	if _voyage_fitting():
		if occupied:
			text = "Здесь уже стоит Фиолетовый. Перетащи новый в свободную вершину." if current_language == "ru" else "A Violet is already here. Drag the new one to a free vertex."
		elif _blueprint_drag_from_vertex >= 0:
			text = "Перетащи резонатор в другую вершину." if current_language == "ru" else "Drag the resonator to another vertex."
		elif _blueprint_lesson_complete():
			text = "Готово. Можно свернуть Чертёж." if current_language == "ru" else "Ready. You can roll up the Blueprint."
		elif _blueprint_required_instance_ids.size() == 3 and _progress().story_flag(&"prologue.violet_legacy_acquired"):
			text = "Размести три Фиолетовых Астарима в вершинах Чертежа." if current_language == "ru" else "Fit all three of Astarim’s Violets on the Blueprint."
		else:
			text = "Перетащи Фиолетовый справа в свободную вершину Чертежа." if current_language == "ru" else "Drag the Violet on the right to a free vertex."
	if _blueprint_placement_required and _blueprint_required_vertex == 0 and _blueprint_required_instance_ids == [&"prologue-cyan-babylon"]:
		var event := "blueprint.first.valid" if _blueprint_lesson_complete() else "blueprint.first.pending"
		if not _blueprint_lesson_complete() and _blueprint_vertex_ids.has(&"prologue-cyan-babylon"): event = "blueprint.first.invalid"
		var authored := PrologueFourRoomCatalog.workshop_ui(event, current_language)
		if not authored.is_empty(): text = authored
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.set_context(text)


func _refresh_interface_buttons() -> void:
	var show_buttons := (_menu_button_enabled or _chapter_navigation) and not _is_open and not _document_open
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	var show_documents := show_buttons and (not _chapter_navigation or _chapter_documents) and (scene_ui == null or scene_ui.navigation_documents_visible())
	if is_instance_valid(_menu_button):
		_menu_button.visible = show_buttons
	if is_instance_valid(_blueprint_button):
		_blueprint_button.visible = show_documents and ((_chapter_navigation and not voyage_navigation) or _progress().is_blueprint_unlocked())
	if is_instance_valid(_map_button):
		_map_button.visible = show_documents and ((_chapter_navigation and not voyage_navigation) or _progress().is_map_unlocked())
	if _navigation_hud.bag_button != null:
		_navigation_hud.magnifier.visible = show_documents and _chapter_navigation
		_navigation_hud.bag_button.visible = show_documents and _chapter_navigation
		_navigation_hud.journal_button.visible = show_documents and _chapter_navigation and _journal_available


func _on_interface_documents_changed(_blueprint_unlocked: bool, _map_unlocked: bool) -> void:
	_refresh_interface_buttons()


func _progress() -> ProgressState:
	return get_node("/root/Progress") as ProgressState


func _build_bindings_ui() -> void:
	_bindings_panel = Panel.new()
	_bindings_panel.name = "BindingsPanel"
	_bindings_panel.anchor_left = 0.5
	_bindings_panel.anchor_top = 0.5
	_bindings_panel.anchor_right = 0.5
	_bindings_panel.anchor_bottom = 0.5
	_bindings_panel.offset_left = -430.0
	_bindings_panel.offset_top = -330.0
	_bindings_panel.offset_right = 430.0
	_bindings_panel.offset_bottom = 330.0
	_bindings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	MenuSkin.mount(_bindings_panel, 16, 98)
	_bindings_panel.visible = false
	_modal_root.add_child(_bindings_panel)

	_bindings_title = _make_label(Vector2(42, 22), Vector2(776, 42), 28)
	_bindings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuSkin.title(_bindings_title)
	_bindings_panel.add_child(_bindings_title)
	_bindings_help = _make_label(Vector2(42, 62), Vector2(776, 30), 16)
	_bindings_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bindings_help.add_theme_color_override("font_color", MenuSkin.MUTED)
	_bindings_panel.add_child(_bindings_help)

	var scroll := ScrollContainer.new()
	scroll.name = "BindingsScroll"
	scroll.position = Vector2(36, 112)
	scroll.size = Vector2(788, 385)
	_bindings_panel.add_child(scroll)
	scroll.follow_focus = true
	var bar := scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", MenuSkin.inset())
	bar.add_theme_stylebox_override("grabber", MenuSkin.inset(Color("906d41"), MenuSkin.EDGE))
	for state in ["grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, MenuSkin.inset(MenuSkin.EDGE, MenuSkin.GOLD))
	bar.custom_minimum_size.x = 14
	var list := VBoxContainer.new()
	list.name = "BindingsList"
	list.custom_minimum_size.x = 764.0
	list.add_theme_constant_override("separation", 7)
	scroll.add_child(list)

	for action in REBINDABLE_ACTIONS:
		if not InputMap.has_action(action):
			continue
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 42.0
		list.add_child(row)
		var label := Label.new()
		label.name = "%sLabel" % action
		label.custom_minimum_size.x = 300.0
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 17)
		label.add_theme_color_override("font_color", MenuSkin.PAPER)
		row.add_child(label)
		var button := Button.new()
		button.name = "%sBinding" % action
		button.custom_minimum_size = Vector2(444.0, 40.0)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 16)
		MenuSkin.button(button, "quiet")
		button.pressed.connect(_begin_rebind.bind(action))
		row.add_child(button)
		_binding_buttons[action] = button

	_binding_conflict_label = _make_label(Vector2(42, 502), Vector2(776, 30), 15)
	_binding_conflict_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_binding_conflict_label.add_theme_color_override("font_color", Color(1.0, 0.70, 0.38))
	_bindings_panel.add_child(_binding_conflict_label)

	_binding_confirm_button = Button.new()
	_binding_confirm_button.name = "ConfirmConflictButton"
	_binding_confirm_button.position = Vector2(252, 536)
	_binding_confirm_button.size = Vector2(170, 42)
	_binding_confirm_button.pressed.connect(_confirm_conflicting_binding)
	MenuSkin.button(_binding_confirm_button, "danger")
	_bindings_panel.add_child(_binding_confirm_button)
	_binding_cancel_button = Button.new()
	_binding_cancel_button.name = "CancelBindingButton"
	_binding_cancel_button.position = Vector2(438, 536)
	_binding_cancel_button.size = Vector2(170, 42)
	_binding_cancel_button.pressed.connect(_cancel_pending_binding)
	MenuSkin.button(_binding_cancel_button, "normal")
	_bindings_panel.add_child(_binding_cancel_button)

	_binding_reset_button = Button.new()
	_binding_reset_button.name = "ResetBindingsButton"
	_binding_reset_button.position = Vector2(42, 584)
	_binding_reset_button.size = Vector2(300, 42)
	_binding_reset_button.pressed.connect(_reset_bindings)
	MenuSkin.button(_binding_reset_button, "normal")
	_bindings_panel.add_child(_binding_reset_button)
	_binding_back_button = Button.new()
	_binding_back_button.name = "BindingsBackButton"
	_binding_back_button.position = Vector2(518, 584)
	_binding_back_button.size = Vector2(300, 42)
	_binding_back_button.pressed.connect(_return_to_general_settings)
	MenuSkin.button(_binding_back_button, "primary")
	_bindings_panel.add_child(_binding_back_button)
	_set_conflict_controls_visible(false)

func _make_label(position: Vector2, size: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = position
	label.size = size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", MenuSkin.PAPER)
	return label


func _make_slider(position: Vector2) -> HSlider:
	var slider := HSlider.new()
	slider.position = position
	slider.size = Vector2(380, 30)
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = 100.0
	slider.tick_count = 11
	slider.ticks_on_borders = true
	MenuSkin.slider(slider)
	return slider


func _open_bindings() -> void:
	_cancel_pending_binding()
	_panel.visible = false
	_bindings_panel.visible = true
	_refresh_binding_rows()
	if not _binding_buttons.is_empty():
		var first_button = _binding_buttons.values()[0]
		if is_instance_valid(first_button):
			first_button.grab_focus()


func _return_to_general_settings() -> void:
	_cancel_pending_binding()
	_bindings_panel.visible = false
	_panel.visible = true
	_bindings_button.grab_focus()


func _begin_rebind(action: StringName) -> void:
	_rebinding_action = action
	_pending_input_event = null
	_pending_conflicts.clear()
	_set_conflict_controls_visible(false)
	_refresh_binding_rows()


func _try_capture_binding_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return false
		if event.keycode == KEY_ESCAPE:
			_cancel_pending_binding()
			return true
	elif event is InputEventMouseButton:
		if not event.pressed:
			return false
	elif event is InputEventJoypadButton:
		if not event.pressed:
			return false
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value) < 0.6:
			return false
	else:
		return false

	_pending_input_event = event.duplicate(true)
	_pending_conflicts = _find_binding_conflicts(_rebinding_action, _pending_input_event)
	if _pending_conflicts.is_empty():
		_apply_pending_binding(false)
	else:
		_set_conflict_controls_visible(true)
		_refresh_binding_rows()
	return true


func _find_binding_conflicts(target_action: StringName, event: InputEvent) -> Array[StringName]:
	var conflicts: Array[StringName] = []
	for action in REBINDABLE_ACTIONS:
		if action == target_action or not InputMap.has_action(action):
			continue
		for existing in InputMap.action_get_events(action):
			if existing.is_match(event):
				conflicts.append(action)
				break
	return conflicts


func _confirm_conflicting_binding() -> void:
	_apply_pending_binding(true)


func _apply_pending_binding(remove_conflicts: bool) -> void:
	if _rebinding_action.is_empty() or not is_instance_valid(_pending_input_event):
		return
	if remove_conflicts:
		for action in _pending_conflicts:
			for existing in InputMap.action_get_events(action):
				if existing.is_match(_pending_input_event):
					InputMap.action_erase_event(action, existing)
	InputMap.action_erase_events(_rebinding_action)
	InputMap.action_add_event(_rebinding_action, _pending_input_event)
	_rebinding_action = &""
	_pending_input_event = null
	_pending_conflicts.clear()
	_set_conflict_controls_visible(false)
	_save_settings()
	_refresh_binding_rows()
	bindings_changed.emit()


func _cancel_pending_binding() -> void:
	_rebinding_action = &""
	_pending_input_event = null
	_pending_conflicts.clear()
	_set_conflict_controls_visible(false)
	_refresh_binding_rows()


func _reset_bindings() -> void:
	_cancel_pending_binding()
	for action in REBINDABLE_ACTIONS:
		if not InputMap.has_action(action):
			continue
		InputMap.action_erase_events(action)
		for event in _default_input_events.get(action, []):
			InputMap.action_add_event(action, event.duplicate(true))
	_save_settings()
	_refresh_binding_rows()
	bindings_changed.emit()


func _set_conflict_controls_visible(visible: bool) -> void:
	if is_instance_valid(_binding_confirm_button):
		_binding_confirm_button.visible = visible
	if is_instance_valid(_binding_cancel_button):
		_binding_cancel_button.visible = visible
	if is_instance_valid(_binding_conflict_label) and not visible:
		_binding_conflict_label.text = ""


func _refresh_binding_rows() -> void:
	if not is_instance_valid(_bindings_panel):
		return
	for action in _binding_buttons:
		var button: Button = _binding_buttons[action]
		var label := button.get_parent().get_child(0) as Label
		label.text = ACTION_TEXT.get(str(action), {current_language: str(action)}).get(current_language, str(action))
		if action == _rebinding_action:
			button.text = "… " + ("НАЖМИТЕ КЛАВИШУ" if current_language == "ru" else "PRESS AN INPUT")
		else:
			button.text = get_action_binding_text(action)

	if not _pending_conflicts.is_empty():
		var names: Array[String] = []
		for action in _pending_conflicts:
			names.append(ACTION_TEXT.get(str(action), {current_language: str(action)}).get(current_language, str(action)))
		_binding_conflict_label.text = (
			"Уже используется: %s" % ", ".join(names)
			if current_language == "ru"
			else "Already used by: %s" % ", ".join(names)
		)


func _event_text(event: InputEvent) -> String:
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		var positive := motion.axis_value > 0
		if motion.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
			var right := motion.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]
			var horizontal := motion.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X]
			var stick := "Правый стик" if right else "Левый стик"
			if current_language == "en":
				stick = "Right stick" if right else "Left stick"
			var arrow := ("→" if positive else "←") if horizontal else ("↓" if positive else "↑")
			return "%s  %s" % [stick, arrow]
		return ("Ось %d %s" if current_language == "ru" else "Axis %d %s") % [event.axis, "+" if positive else "−"]
	var result := event.as_text()
	result = result.replace(" (Physical)", "")
	return result


func _short_event_text(event: InputEvent) -> String:
	var modifiers: Array[String] = []
	if event is InputEventWithModifiers:
		if event.ctrl_pressed: modifiers.append("CTRL")
		if event.alt_pressed: modifiers.append("ALT")
		if event.shift_pressed: modifiers.append("SHIFT")
		if event.meta_pressed: modifiers.append("WIN" if OS.get_name() == "Windows" else "CMD" if OS.get_name() == "macOS" else "META")
	var prefix := "+".join(modifiers) + ("+" if not modifiers.is_empty() else "")
	if event is InputEventKey:
		var code: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		return prefix + OS.get_keycode_string(code).to_upper()
	if event is InputEventMouseButton:
		var mouse_names := {
			MOUSE_BUTTON_LEFT: "LMB",
			MOUSE_BUTTON_RIGHT: "RMB",
			MOUSE_BUTTON_MIDDLE: "MMB",
			MOUSE_BUTTON_WHEEL_UP: "MW↑",
			MOUSE_BUTTON_WHEEL_DOWN: "MW↓",
		}
		return prefix + mouse_names.get(event.button_index, "M%d" % event.button_index)
	if event is InputEventJoypadButton:
		return "J%d" % event.button_index
	if event is InputEventJoypadMotion:
		return "J%d%s" % [event.axis, "+" if event.axis_value > 0.0 else "−"]
	return event.as_text()


func _refresh_text() -> void:
	if not is_instance_valid(_title_label):
		return
	var is_russian := current_language == "ru"
	_navigation_hud.set_language(current_language)
	_title_label.text = "НАСТРОЙКИ" if is_russian else "SETTINGS"
	_menu_button.text = "Меню" if is_russian else "Menu"
	_blueprint_button.text = ""
	_map_button.text = ""
	_language_label.text = "Язык" if is_russian else "Language"
	_screen_label.text = "Режим экрана" if is_russian else "Screen mode"
	_material_picker.refresh(current_language)
	_sfx_label.text = "Громкость звуков" if is_russian else "SFX volume"
	_music_label.text = "Громкость музыки" if is_russian else "Music volume"
	_bindings_button.text = "ПЕРЕНАЗНАЧИТЬ УПРАВЛЕНИЕ" if is_russian else "REMAP CONTROLS"
	_main_menu_button.text = "ГЛАВНОЕ МЕНЮ" if is_russian else "MAIN MENU"
	_bindings_title.text = "УПРАВЛЕНИЕ" if is_russian else "CONTROLS"
	_bindings_help.text = "Выберите действие, затем нажмите новый ввод" if is_russian else "Choose an action, then press a new input"
	_binding_confirm_button.text = "ЗАМЕНИТЬ" if is_russian else "REPLACE"
	_binding_cancel_button.text = "ОТМЕНА" if is_russian else "CANCEL"
	_binding_reset_button.text = "СБРОСИТЬ ПО УМОЛЧАНИЮ" if is_russian else "RESET TO DEFAULTS"
	_binding_back_button.text = "НАЗАД" if is_russian else "BACK"
	var selected_screen := _screen_option.selected if is_instance_valid(_screen_option) else 0
	if is_instance_valid(_screen_option):
		_screen_option.clear()
		_screen_option.add_item("В окне" if is_russian else "Windowed")
		_screen_option.add_item("Во весь экран" if is_russian else "Fullscreen")
		_screen_option.select(clampi(selected_screen, 0, 1))
	set_sfx_volume(_sfx_volume)
	set_music_volume(_music_volume)
	_select_language_option()
	_select_screen_option()
	_refresh_binding_rows()


func _select_language_option() -> void:
	if is_instance_valid(_language_option):
		_language_option.select(0 if current_language == "ru" else 1)


func _select_screen_option() -> void:
	if is_instance_valid(_screen_option) and _screen_option.item_count >= 2:
		_screen_option.select(1 if _fullscreen else 0)


func _on_language_selected(index: int) -> void:
	set_language("ru" if index == 0 else "en")


func _on_screen_mode_selected(index: int) -> void:
	set_fullscreen(index == 1)


func _on_selector_popup_opened(selector) -> void:
	# Godot dispatches GUI input in tree order, independently of z_index.
	_panel.move_child(selector, -1)
	if selector != _language_option:
		_language_option.collapse()
	if selector != _screen_option:
		_screen_option.collapse()
