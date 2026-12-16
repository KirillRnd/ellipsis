class_name SceneUiRuntime
extends CanvasLayer

signal contract_visibility_changed

const Surface := preload("res://scripts/ui/HudSurface.gd")
const Lens := preload("res://scripts/ui/HealthLens.gd")

const FEEDBACK_SECONDS := 2.0
const PROLOGUE_TITLES_EN := {
	"1.1": "ASTYRIM'S REST", "1.2": "CYAN BLUEPRINT", "1.3": "THE CIRCLE", "1.4": "ARENA 1",
	"2.1": "GREEN BLUEPRINT", "2.2": "FIRST NATURAL RESONANCE", "2.3": "ARENA 2",
	"3.1": "YELLOW BLUEPRINT", "3.2": "DIRECTIONAL FRONT", "3.3": "ARENA 3 · THE FULL TRIO",
	"4.1": "BLUEPRINT AS CAUSE", "4.2": "ASTYRIM", "4.3": "ASTYRIM'S LEGACY", "4.4": "ASTYRIM'S MAP",
}

var current_scene_type := SceneUiContract.SceneType.MAIN_MENU
var _field_dialogue := false
var current_scene_id := "0.0"
var current_scene_title := "ГЛАВНОЕ МЕНЮ"

var _profile: Dictionary = {}
var _objective := ""
var _focus_context := ""
var _feedback := ""
var _feedback_left := 0.0
var _boss_present := false
var _overlay_states := {}
var _document_snapshot: Dictionary = {}
var _document_depth := 0
var _title_on_paper := false

var _scene_id_label: Label
var _player_health_bar: Control
var _player_hp := 30
var _player_max := 30
var _player_health_label: Label
var _boss_health_bar: Control
var _boss_hp := 0
var _boss_max := 1
var _boss_health_label: Label
var _context_panel: Panel
var _context_label: Label
var _debug_root: Control


func _ready() -> void:
	# Above every modal overlay: the debug ID and contract guides must remain observable on all scenes.
	layer = 2000
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_watch_settings.call_deferred()
	configure(SceneUiContract.SceneType.MAIN_MENU, "0.0", "ГЛАВНОЕ МЕНЮ")


func _watch_settings() -> void:
	# Settings enters the tree after SceneUI.
	Surface.watch(self, _apply_material)
	_apply_material()


func _apply_material() -> void:
	var on_frame := current_scene_type in [SceneUiContract.SceneType.ADVENTURE, SceneUiContract.SceneType.ARENA]
	# Rooms 4.3 and 4.4 also show the ship before opening the document.
	if current_scene_type == SceneUiContract.SceneType.DOCUMENT and _document_depth == 0:
		on_frame = true
	var material := Surface.current(self) if on_frame else ""
	var light_backing := _title_on_paper or current_scene_type == SceneUiContract.SceneType.MAIN_MENU
	Surface.caption(_scene_id_label, "coral" if light_backing else material)
	Surface.caption(_player_health_label, material)
	Surface.caption(_boss_health_label, material)
	if _player_hp > 0 and _player_hp * 10 <= _player_max:
		_player_health_label.add_theme_color_override("font_color", Color("951a0a") if material == "coral" else Color("ffb298"))
	var style := _context_panel.get_theme_stylebox("panel") as StyleBoxFlat
	style.border_color = Surface.rim(material) if on_frame else Color("aa8251")
	style.bg_color = Color(0.025, 0.032, 0.042, 0.94) if on_frame else Color("19130ff2")


func _process(delta: float) -> void:
	if _feedback_left <= 0.0:
		return
	_feedback_left = maxf(0.0, _feedback_left - delta)
	if _feedback_left <= 0.0:
		_feedback = ""
		_refresh_context_text()


func configure(scene_type: int, scene_id: String, scene_title: String = "") -> void:
	current_scene_type = scene_type
	current_scene_id = scene_id
	current_scene_title = scene_title
	_profile = SceneUiContract.profile(scene_type)
	var scene_id_rect := (
		SceneUiContract.DEVELOPER_SCENE_ID_RECT
		if scene_type == SceneUiContract.SceneType.DEVELOPER
		else SceneUiContract.SCENE_ID_RECT
	)
	if scene_type == SceneUiContract.SceneType.ADVENTURE:
		scene_id_rect = SceneUiContract.ADVENTURE_TITLE_RECT
	if scene_type == SceneUiContract.SceneType.DOCUMENT:
		scene_id_rect.position = Vector2(68 if _title_on_paper else 26, 22)
	if scene_type == SceneUiContract.SceneType.MAIN_MENU:
		scene_id_rect = Rect2(26, 677, 390, 28)
	_scene_id_label.add_theme_font_size_override("font_size", 14 if scene_type == SceneUiContract.SceneType.MAIN_MENU else 18)
	_scene_id_label.position = scene_id_rect.position
	_scene_id_label.size = scene_id_rect.size
	_scene_id_label.text = scene_id if scene_title.is_empty() else "%s · %s" % [scene_id, scene_title]
	if _document_depth == 0 and TranslationServer.get_locale().begins_with("en") and PROLOGUE_TITLES_EN.has(scene_id):
		_scene_id_label.text = "%s · %s" % [scene_id, PROLOGUE_TITLES_EN[scene_id]]
	_apply_material()
	set_context("")
	if scene_type != SceneUiContract.SceneType.ARENA and _document_depth == 0:
		clear_boss_health()
	_refresh_visibility()


func set_player_health(current: int, maximum: int = 30) -> void:
	var safe_maximum := maxi(1, maximum)
	var hp := clampi(current, 0, safe_maximum)
	if _player_hp == hp and _player_max == safe_maximum and not _player_health_label.text.is_empty():
		return
	_player_hp = hp
	_player_max = safe_maximum
	_player_health_label.text = "%d/%d" % [hp, safe_maximum]
	_player_health_bar.queue_redraw()
	_apply_material()


func _draw_lens() -> void:
	Lens.draw(_player_health_bar, Rect2(Vector2.ZERO, _player_health_bar.size), _player_hp, _player_max)


func set_boss_health(name: String, current: int, maximum: int) -> void:
	var safe_maximum := maxi(1, maximum)
	var hp := clampi(current, 0, safe_maximum)
	if name == "АСТАРИМ" and TranslationServer.get_locale().begins_with("en"):
		name = "ASTYRIM"
	if _boss_hp != hp or _boss_max != safe_maximum:
		_boss_hp = hp
		_boss_max = safe_maximum
		_boss_health_bar.queue_redraw()
	_boss_health_label.text = "%s  %d/%d" % [name, hp, safe_maximum]
	if _boss_present:
		return
	_boss_present = true
	_refresh_visibility()


func _draw_boss_lens() -> void:
	Lens.draw(_boss_health_bar, Rect2(Vector2.ZERO, _boss_health_bar.size), _boss_hp, _boss_max, true)


func clear_boss_health() -> void:
	_boss_present = false
	_boss_health_bar.visible = false
	_boss_health_label.visible = false


func set_context(text: String) -> void:
	_objective = text
	_focus_context = ""
	_feedback = ""
	_feedback_left = 0.0
	_refresh_context_text()


func set_objective(text: String) -> void:
	_objective = text
	if _feedback_left <= 0.0:
		_refresh_context_text()


func set_focus_context(text: String) -> void:
	_focus_context = text
	if _feedback_left <= 0.0:
		_refresh_context_text()


func clear_focus_context() -> void:
	set_focus_context("")


func show_feedback(text: String, duration: float = FEEDBACK_SECONDS) -> void:
	_feedback = text
	_feedback_left = maxf(0.0, duration)
	_refresh_context_text()


func _refresh_context_text() -> void:
	if _feedback_left > 0.0 and not _feedback.is_empty():
		_context_label.text = _feedback
	elif not _focus_context.is_empty():
		_context_label.text = _focus_context
	else:
		_context_label.text = _objective
	var font_size := 13 if current_scene_id == "3.3" else 17
	var bounds := SceneUiContract.CONTEXT_RECT
	if current_scene_type == SceneUiContract.SceneType.DEVELOPER:
		# The lab panel extends to the bottom. Leave Settings and Back accessible.
		bounds.position.x = SceneUiContract.DEVELOPER_PLAYFIELD_RECT.position.x
		bounds.size.x = SceneUiContract.CONTEXT_RECT.end.x - bounds.position.x
	var text_width := _context_label.get_theme_font("font").get_string_size(_context_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var multiline := current_scene_id == "3.3" or text_width > bounds.size.x - 32.0 or "\n" in _context_label.text
	_context_label.add_theme_font_size_override("font_size", font_size)
	_context_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if multiline else TextServer.AUTOWRAP_OFF
	if multiline:
		# Share the extra height between the two margins below the playfield.
		var margin := minf(bounds.position.y - SceneUiContract.PLAYFIELD_RECT.end.y, SceneUiContract.VIEW_RECT.end.y - bounds.end.y)
		var extra := maxf(0, margin - 4)
		bounds = bounds.grow_individual(0, extra, 0, extra)
	_context_panel.position = bounds.position
	_context_panel.size = bounds.size
	_context_label.position.y = 3 if multiline else 6
	_context_label.size = bounds.size - 2 * _context_label.position


func set_overlay_active(overlay_type: int, active: bool) -> void:
	_overlay_states[overlay_type] = active
	_refresh_visibility()


func begin_document(title: String, title_on_paper := false) -> void:
	if _document_depth == 0:
		_document_snapshot = {
			"type": current_scene_type,
			"id": current_scene_id,
			"title": current_scene_title,
			"context": _objective,
		}
	_document_depth += 1
	_title_on_paper = title_on_paper
	configure(SceneUiContract.SceneType.DOCUMENT, current_scene_id, title.to_upper())


func end_document() -> void:
	if _document_depth <= 0:
		return
	_document_depth -= 1
	if _document_depth > 0 or _document_snapshot.is_empty():
		return
	var snapshot := _document_snapshot.duplicate(true)
	_document_snapshot.clear()
	_title_on_paper = false
	configure(int(snapshot["type"]), String(snapshot["id"]), String(snapshot["title"]))
	set_context(String(snapshot["context"]))


func scene_profile() -> Dictionary:
	return _profile.duplicate(true)


func set_interlude(active: bool, in_field := false) -> void:
	_field_dialogue = active and in_field
	set_overlay_active(SceneUiContract.OverlayType.INTERLUDE, active)


func ability_visible() -> bool:
	return current_scene_id != "1.1" and bool(_profile.get("show_ability", false)) \
		and not bool(_overlay_states.get(SceneUiContract.OverlayType.SETTINGS, false)) \
		and navigation_documents_visible()


func navigation_documents_visible() -> bool:
	var full_screen := not _field_dialogue and bool(_overlay_states.get(SceneUiContract.OverlayType.INTERLUDE, false))
	return not full_screen and not bool(_overlay_states.get(SceneUiContract.OverlayType.TUTORIAL, false))


func _refresh_visibility() -> void:
	var settings_active := bool(_overlay_states.get(SceneUiContract.OverlayType.SETTINGS, false))
	var modal_text_active := not navigation_documents_visible()
	_scene_id_label.visible = bool(_profile.get("show_scene_id", true))
	var health_visible := bool(_profile.get("show_player_health", false)) and not settings_active and not modal_text_active
	_player_health_bar.visible = health_visible
	_player_health_label.visible = health_visible
	var boss_visible := (
		_boss_present
		and current_scene_type == SceneUiContract.SceneType.ARENA
		and not settings_active
		and not modal_text_active
	)
	_boss_health_bar.visible = boss_visible
	_boss_health_label.visible = boss_visible
	_context_panel.visible = not _field_dialogue and bool(_profile.get("show_context", false)) and not modal_text_active and not settings_active
	_debug_root.visible = SceneUiContract.show_debug_guides()
	contract_visibility_changed.emit()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "SceneUiRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_scene_id_label = _label(SceneUiContract.SCENE_ID_RECT, 18)
	_scene_id_label.name = "SceneId"
	_scene_id_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	root.add_child(_scene_id_label)

	_player_health_bar = Control.new()
	_player_health_bar.position = SceneUiContract.PLAYER_LENS_RECT.position
	_player_health_bar.size = SceneUiContract.PLAYER_LENS_RECT.size
	_player_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_health_bar.draw.connect(_draw_lens)
	_player_health_bar.name = "PlayerHealth"
	root.add_child(_player_health_bar)
	_player_health_label = _label(Rect2(22, 38, 74, 32), 18)
	_player_health_label.name = "PlayerHealthText"
	root.add_child(_player_health_label)

	var boss := SceneUiContract.BOSS_HEALTH_RECT
	_boss_health_bar = Control.new()
	_boss_health_bar.position = Vector2(boss.position.x, SceneUiContract.PLAYER_LENS_RECT.position.y)
	_boss_health_bar.size = Vector2(boss.size.x, SceneUiContract.PLAYER_LENS_RECT.size.y)
	_boss_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_health_bar.draw.connect(_draw_boss_lens)
	_boss_health_bar.name = "BossHealth"
	root.add_child(_boss_health_bar)
	_boss_health_label = _label(Rect2(boss.position.x, 6, boss.size.x, 26), 16)
	_boss_health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_health_label.name = "BossHealthText"
	root.add_child(_boss_health_label)
	clear_boss_health()

	_context_panel = Panel.new()
	_context_panel.name = "ContextLine"
	_context_panel.position = SceneUiContract.CONTEXT_RECT.position
	_context_panel.size = SceneUiContract.CONTEXT_RECT.size
	var context_style := StyleBoxFlat.new()
	context_style.bg_color = Color(0.025, 0.032, 0.042, 0.94)
	context_style.border_color = Color(0.42, 0.48, 0.55, 0.92)
	context_style.set_border_width_all(2)
	context_style.set_corner_radius_all(5)
	_context_panel.add_theme_stylebox_override("panel", context_style)
	root.add_child(_context_panel)
	_context_label = _label(Rect2(16.0, 6.0, SceneUiContract.CONTEXT_RECT.size.x - 32.0, 34.0), 17)
	_context_label.name = "ContextText"
	_context_panel.add_child(_context_label)

	_build_debug_guides(root)
	set_player_health(30, 30)


func _build_debug_guides(root: Control) -> void:
	_debug_root = Control.new()
	_debug_root.name = "SceneUiDebugGuides"
	_debug_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_debug_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_root.z_index = 2000
	root.add_child(_debug_root)
	_add_guide(Rect2(0.0, SceneUiContract.TOP_UI_RECT.end.y, 1280.0, 2.0), SceneUiContract.DEBUG_TOP_COLOR, "TOP UI")
	_add_guide(Rect2(0.0, SceneUiContract.CONTEXT_RECT.position.y - 6.0, SceneUiContract.VIEW_RECT.size.x, 2.0), SceneUiContract.DEBUG_CONTEXT_COLOR, "CONTEXT")
	var gameplay := SceneUiContract.GAMEPLAY_RECT
	_add_rect_guide(gameplay, SceneUiContract.DEBUG_PLAYFIELD_COLOR, "GAMEPLAY")
	var action_dock := SceneUiContract.ACTION_DOCK_RECT
	_add_rect_guide(action_dock, SceneUiContract.DEBUG_ACTION_COLOR, "ACTIONS")
	var arena := SceneUiContract.ARENA_RECT
	_add_rect_guide(arena, SceneUiContract.DEBUG_PLAYFIELD_COLOR, "ARENA")


func _add_rect_guide(rect: Rect2, color: Color, label_text: String = "") -> void:
	_add_guide(Rect2(rect.position, Vector2(rect.size.x, 1.0)), color, label_text)
	_add_guide(Rect2(Vector2(rect.position.x, rect.end.y - 1.0), Vector2(rect.size.x, 1.0)), color)
	_add_guide(Rect2(rect.position, Vector2(1.0, rect.size.y)), color)
	_add_guide(Rect2(Vector2(rect.end.x - 1.0, rect.position.y), Vector2(1.0, rect.size.y)), color)


func _add_guide(rect: Rect2, color: Color, label_text: String = "") -> void:
	var line := ColorRect.new()
	line.position = rect.position
	line.size = rect.size
	line.color = color
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_root.add_child(line)
	if label_text.is_empty():
		return
	var guide_label := _label(Rect2(rect.position + Vector2(6.0, 2.0), Vector2(110.0, 20.0)), 11)
	guide_label.text = label_text
	guide_label.add_theme_color_override("font_color", color)
	_debug_root.add_child(guide_label)


func _label(rect: Rect2, font_size: int) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	return label
