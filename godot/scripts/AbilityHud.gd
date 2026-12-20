class_name AbilityHud
extends Control

const Surface := preload("res://scripts/ui/HudSurface.gd")

const CROSSBAR_TEXTURE := preload("res://assets/items/kovyryalka_driven.png")
const RESONATOR_TEXTURE := preload("res://assets/actors/resonator_crystal_base.png")
const LMB_TEXTURE := preload("res://assets/ui/input_prompts/mouse_left.png")
const RMB_TEXTURE := preload("res://assets/ui/input_prompts/mouse_right.png")
const E_TEXTURE := preload("res://assets/ui/input_prompts/keyboard_e.png")
const INPUT_PROMPTS := preload("res://scripts/ui/InputPromptCatalog.gd")

var _crossbar_slot: AbilitySlot
var _volley_slot: AbilitySlot
var _place_slot: AbilitySlot
var _queue_strip: ResonatorQueueStrip
var _chapter := false
var _scene_local_visible := true
var _crossbar_help_enabled := false


func _ready() -> void:
	Surface.watch(self, queue_redraw)
	position = SceneUiContract.ACTION_DOCK_RECT.position
	size = SceneUiContract.ACTION_DOCK_RECT.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crossbar_slot = _create_slot(SceneUiContract.ACTION_CROSSBAR_RECT, E_TEXTURE, CROSSBAR_TEXTURE, "crossbar", "КОВЫРЯЛКА")
	_volley_slot = _create_slot(SceneUiContract.ACTION_VOLLEY_RECT, LMB_TEXTURE, null, "wave", "ВОЛНА")
	_place_slot = _create_slot(SceneUiContract.ACTION_PLACE_RECT, RMB_TEXTURE, null, "resonator", "РЕЗОНАТОР")
	_queue_strip = ResonatorQueueStrip.new()
	_queue_strip.position = SceneUiContract.ACTION_QUEUE_RECT.position
	_queue_strip.size = SceneUiContract.ACTION_QUEUE_RECT.size
	_queue_strip.visible = false
	add_child(_queue_strip)
	var settings = get_node_or_null("/root/Settings")
	if is_instance_valid(settings):
		settings.bindings_changed.connect(_refresh_prompts)
		settings.language_changed.connect(func(language: String) -> void:
			_refresh_prompts()
			set_language(language)
		)
	_refresh_prompts()
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.contract_visibility_changed.connect(_refresh_contract_visibility)
	_refresh_contract_visibility()
	queue_redraw()


func _draw() -> void:
	var id := Surface.current(self)
	if id.is_empty():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.032, 0.042, 0.88))
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.0), Color(0.42, 0.48, 0.55, 0.92), false, 2.0)
	else:
		Surface.divider(self, Vector2(78, 177), id)


func set_scene_local_visible(is_visible: bool) -> void:
	_scene_local_visible = is_visible
	_refresh_contract_visibility()


func _refresh_contract_visibility() -> void:
	if not is_inside_tree():
		return
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	visible = _scene_local_visible and (scene_ui == null or scene_ui.ability_visible())


func _refresh_prompts() -> void:
	var settings = get_node_or_null("/root/Settings")
	if not is_instance_valid(_crossbar_slot):
		return
	_refresh_slot_prompt(_crossbar_slot, &"crossbar", E_TEXTURE, settings)
	_refresh_slot_prompt(_volley_slot, &"resonator_volley", LMB_TEXTURE, settings)
	_refresh_slot_prompt(_place_slot, &"place_resonator", RMB_TEXTURE, settings)
	_refresh_crossbar_help(settings)


func set_crossbar_help(enabled: bool) -> void:
	_crossbar_help_enabled = enabled
	_refresh_crossbar_help(get_node_or_null("/root/Settings"))


func _refresh_crossbar_help(settings) -> void:
	if not is_instance_valid(_crossbar_slot):
		return
	_crossbar_slot.mouse_filter = Control.MOUSE_FILTER_PASS if _crossbar_help_enabled else Control.MOUSE_FILTER_IGNORE
	if not _crossbar_help_enabled:
		_crossbar_slot.tooltip_text = ""
		return
	var key: String = settings.get_action_short_text(&"crossbar") if is_instance_valid(settings) else "E"
	var english: bool = is_instance_valid(settings) and settings.current_language == "en"
	_crossbar_slot.tooltip_text = (
		"%s — Prying Tool.\nPress and release: a short deployment.\nHold and release: a longer deployment.\nAffects waves that touch the deployment point." % key
		if english else
		"%s — Ковырялка.\nНажмите и отпустите: короткая установка.\nУдержите и отпустите: длительная установка.\nДействует на волны у места установки." % key
	)


func _refresh_slot_prompt(slot: AbilitySlot, action: StringName, fallback: Texture2D, settings) -> void:
	var texture := INPUT_PROMPTS.texture_for_action(action)
	if texture == null and not is_instance_valid(settings):
		texture = fallback
	var fallback_text: String = settings.get_action_short_text(action) if is_instance_valid(settings) else ""
	slot.set_prompt(texture, fallback_text)


func set_state(
	crossbar_readiness: float,
	crossbar_enabled: bool,
	volley_readiness: float,
	volley_enabled: bool,
	place_readiness: float,
	place_enabled: bool,
	resonator_count: int,
	resonator_limit: int
) -> void:
	_crossbar_slot.set_state(crossbar_readiness, crossbar_enabled)
	_volley_slot.set_state(
		volley_readiness,
		volley_enabled,
		"%d/%d" % [resonator_count, resonator_limit]
	)
	_place_slot.set_state(place_readiness, place_enabled)


func use_chapter_captions() -> void:
	_chapter = true
	_queue_strip.next_caption = "ДАЛЕЕ"
	set_language("ru")


func set_language(language: String) -> void:
	if language == "en":
		_crossbar_slot.set_caption("CROSSBAR")
		_volley_slot.set_caption("WAVE")
		_volley_slot.set_counter_caption("DEVICES")
		_place_slot.set_caption("RESONATOR")
	else:
		_crossbar_slot.set_caption("КОВЫРЯЛКА")
		_volley_slot.set_caption("ЗАЛП" if _chapter else "ВОЛНА")
		_volley_slot.set_counter_caption("УСТАНОВЛЕНО" if _chapter else "ПРИБОРЫ")
		_place_slot.set_caption("РЕЗОНАТОР")


func set_resonator_queue(entries: Array[Dictionary], limit: int, replacement_source_id: int = -1) -> void:
	if is_instance_valid(_queue_strip):
		_queue_strip.set_queue(entries, limit, replacement_source_id)
		# Legacy rooms only supply the placed queue, without a blueprint cycle.
		_place_slot.set_item_texture(RESONATOR_TEXTURE)


func set_resonator_cycle(
	cycle_entries: Array[Dictionary],
	active_index: int,
	queue_entries: Array[Dictionary],
	replacement_source_id: int = -1,
) -> void:
	if is_instance_valid(_queue_strip):
		_queue_strip.set_cycle(cycle_entries, active_index, queue_entries, replacement_source_id)
		var next: Dictionary = cycle_entries[posmod(active_index, cycle_entries.size())] if not cycle_entries.is_empty() else {}
		_place_slot.set_item_texture(next.get("texture"), String(next.get("symbol", "")))


func _create_slot(
	slot_rect: Rect2,
	prompt: Texture2D,
	item: Texture2D,
	kind: String,
	caption: String
) -> AbilitySlot:
	var slot := AbilitySlot.new()
	slot.position = slot_rect.position
	slot.size = slot_rect.size
	add_child(slot)
	slot.configure(prompt, item, kind, caption)
	return slot
