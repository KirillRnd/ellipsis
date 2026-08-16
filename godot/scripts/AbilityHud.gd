class_name AbilityHud
extends Control

const CROSSBAR_TEXTURE := preload("res://assets/items/kovyryalka_driven.png")
const RESONATOR_TEXTURE := preload("res://assets/actors/resonator_crystal_base.png")
const LMB_TEXTURE := preload("res://assets/ui/input_prompts/mouse_left.png")
const RMB_TEXTURE := preload("res://assets/ui/input_prompts/mouse_right.png")
const E_TEXTURE := preload("res://assets/ui/input_prompts/keyboard_e.png")

var _crossbar_slot: AbilitySlot
var _volley_slot: AbilitySlot
var _place_slot: AbilitySlot
var _queue_strip: ResonatorQueueStrip


func _ready() -> void:
	position = Vector2(968.0, 552.0)
	size = Vector2(292.0, 116.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crossbar_slot = _create_slot(Vector2(0.0, 0.0), E_TEXTURE, CROSSBAR_TEXTURE, "crossbar", "КОВЫРЯЛКА")
	_volley_slot = _create_slot(Vector2(98.0, 0.0), LMB_TEXTURE, null, "wave", "ВОЛНА")
	_place_slot = _create_slot(Vector2(196.0, 0.0), RMB_TEXTURE, RESONATOR_TEXTURE, "resonator", "РЕЗОНАТОР")
	_queue_strip = ResonatorQueueStrip.new()
	# Keep the lower two blueprint vertices clear of the three ability slots.
	_queue_strip.position = Vector2(56.0, -172.0)
	_queue_strip.visible = false
	add_child(_queue_strip)
	var settings = get_node_or_null("/root/Settings")
	if is_instance_valid(settings):
		settings.bindings_changed.connect(_refresh_prompts)
	_refresh_prompts()


func _refresh_prompts() -> void:
	var settings = get_node_or_null("/root/Settings")
	if not is_instance_valid(settings) or not is_instance_valid(_crossbar_slot):
		return
	_crossbar_slot.set_prompt_text(settings.get_action_short_text(&"crossbar"))
	_volley_slot.set_prompt_text(settings.get_action_short_text(&"resonator_volley"))
	_place_slot.set_prompt_text(settings.get_action_short_text(&"place_resonator"))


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


func set_language(language: String) -> void:
	if language == "en":
		_crossbar_slot.set_caption("CROSSBAR")
		_volley_slot.set_caption("WAVE")
		_place_slot.set_caption("RESONATOR")
	else:
		_crossbar_slot.set_caption("КОВЫРЯЛКА")
		_volley_slot.set_caption("ВОЛНА")
		_place_slot.set_caption("РЕЗОНАТОР")


func set_resonator_queue(entries: Array[Dictionary], limit: int, replacement_source_id: int = -1) -> void:
	if is_instance_valid(_queue_strip):
		_queue_strip.set_queue(entries, limit, replacement_source_id)


func set_resonator_cycle(
	cycle_entries: Array[Dictionary],
	active_index: int,
	queue_entries: Array[Dictionary],
	replacement_source_id: int = -1,
) -> void:
	if is_instance_valid(_queue_strip):
		_queue_strip.set_cycle(cycle_entries, active_index, queue_entries, replacement_source_id)


func _create_slot(
	slot_position: Vector2,
	prompt: Texture2D,
	item: Texture2D,
	kind: String,
	caption: String
) -> AbilitySlot:
	var slot := AbilitySlot.new()
	slot.position = slot_position
	slot.size = Vector2(92.0, 108.0)
	add_child(slot)
	slot.configure(prompt, item, kind, caption)
	return slot
