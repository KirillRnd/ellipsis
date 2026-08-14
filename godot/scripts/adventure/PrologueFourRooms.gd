class_name PrologueFourRooms
extends Node2D

signal room_changed(room_index: int)
signal prologue_block_completed

const ROOM_ASTARIM := 0
const ROOM_BLUEPRINT := 1
const ROOM_ARENA_YELLOW := 2
const ROOM_ADVENTURE_YELLOW := 3
const ARENA_EXIT_RECT := Rect2(1120.0, 250.0, 75.0, 220.0)
const ARENA_EXIT_TRIGGER := Rect2(1090.0, 250.0, 105.0, 220.0)
const HAZARD_INTERVAL := 1.45
const CASCADE_INTERVAL := ResonatorGameplayRules.RESONATOR_VOLLEY_INTERVAL

@onready var adventure: Adventure = $Adventure
@onready var arena: Arena = $Arena
@onready var resonance_field: ArenaResonanceField = $Arena/ResonanceField
@onready var player: PlayerController = $Arena/Player

@export var perform_scene_transition := true
@export_file("*.tscn") var completion_scene_path := "res://scenes/MainMenu.tscn"

var current_room := ROOM_ASTARIM
var shared_world_state := AdventureWorldState.new()
var training_resonators: Array[ResonatorInstance] = []
var training_set_acquired := false
var completed := false
var _selected_slot := 0
var _arena_active := false
var _arena_exit_open := false
var _arena_short_launches := 0
var _arena_cascade_steps := 0
var _volley_was_down := false
var _volley_cooldown := 0.0
var _hazard_left := HAZARD_INTERVAL
var _hazard_index := 0
var _directional_aim_active := false
var _directional_origin := Vector2.ZERO
var _arena_hud_layer: CanvasLayer
var _arena_ability_hud: AbilityHud
var _room_label: Label
var _status_label: Label
var _exit_gate: ExitGate


func _ready() -> void:
	training_resonators = [
		ResonatorInstance.new(&"prologue-yellow-ring", 4, &"ring", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"prologue-yellow-fork", 4, &"fork", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"prologue-yellow-cage", 4, &"cage", ResonatorInstance.OwnershipState.BLUEPRINT),
	]
	adventure.item_event.connect(_on_adventure_item_event)
	adventure.transition_requested.connect(_on_adventure_transition)
	resonance_field.player = player
	player.crossbar_drive_impact.connect(_on_crossbar_impact)
	player.died.connect(_restart_yellow_arena)
	_build_arena_ui()
	_exit_gate = preload("res://scenes/ExitGate.tscn").instantiate() as ExitGate
	arena.add_child(_exit_gate)
	_show_room(ROOM_ASTARIM)


func _process(delta: float) -> void:
	if not _arena_active:
		return
	_volley_cooldown = maxf(0.0, _volley_cooldown - delta)
	_hazard_left -= delta
	if _hazard_left <= 0.0:
		_fire_training_hazard()
		_hazard_left += HAZARD_INTERVAL
	_advance_volley_input(Input.is_action_pressed("resonator_volley"))
	if _arena_exit_open and ARENA_EXIT_TRIGGER.has_point(player.global_position):
		_show_room(ROOM_ADVENTURE_YELLOW)
	_update_arena_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not _arena_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_3:
			_selected_slot = clampi(event.keycode - KEY_1, 0, training_resonators.size() - 1)
			_update_arena_hud()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE and _directional_aim_active:
			_directional_aim_active = false
			_set_arena_status("Установка отменена. FIFO не изменён.")
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_RIGHT:
		return
	if event.pressed:
		_directional_aim_active = true
		_directional_origin = ResonatorGameplayRules.snap_position(event.position, Arena.ARENA_RECT)
	else:
		if not _directional_aim_active:
			return
		if event.canceled:
			_directional_aim_active = false
			return
		var aim: Vector2 = event.position - _directional_origin
		var angle: float = aim.angle() if aim.length_squared() > 16.0 else 0.0
		_place_selected_yellow(_directional_origin, angle)
		_directional_aim_active = false
	get_viewport().set_input_as_handled()


func _show_room(room_index: int) -> void:
	current_room = room_index
	room_changed.emit(current_room)
	if current_room == ROOM_ARENA_YELLOW:
		_start_yellow_arena()
		return
	_arena_active = false
	player.controls_enabled = false
	resonance_field.clear_field()
	arena.visible = false
	_arena_hud_layer.visible = false
	adventure.visible = true
	var config := PrologueFourRoomCatalog.room(current_room)
	var equipped: Array[ResonatorInstance] = []
	if training_set_acquired or current_room == ROOM_ADVENTURE_YELLOW:
		equipped = training_resonators
	adventure.configure_playable_scene(config, equipped, shared_world_state)
	var entry_dialogue: Dictionary = config.get("entry_dialogue", {})
	if not entry_dialogue.is_empty():
		_show_entry_dialogue.call_deferred(entry_dialogue)


func _show_entry_dialogue(dialogue: Dictionary) -> void:
	adventure.show_playable_dialogue(dialogue, _language())


func _on_adventure_item_event(event_id: StringName, _item_id: StringName, payload: Dictionary) -> void:
	if event_id == &"dialogue_requested":
		adventure.show_playable_dialogue(payload.get("dialogue", {}), _language())
	elif event_id == &"training_set_acquired":
		training_set_acquired = true
		adventure.set_equipped_resonators(training_resonators)


func _on_adventure_transition(_transition_id: StringName) -> void:
	match current_room:
		ROOM_ASTARIM:
			_show_room(ROOM_BLUEPRINT)
		ROOM_BLUEPRINT:
			if training_set_acquired:
				_show_room(ROOM_ARENA_YELLOW)
		ROOM_ADVENTURE_YELLOW:
			completed = true
			prologue_block_completed.emit()
			if perform_scene_transition and not completion_scene_path.is_empty():
				get_tree().change_scene_to_file.call_deferred(completion_scene_path)


func _start_yellow_arena() -> void:
	adventure.leave_playable_scene()
	adventure.visible = false
	arena.visible = true
	_arena_hud_layer.visible = true
	_arena_active = true
	_arena_exit_open = false
	_arena_short_launches = 0
	_arena_cascade_steps = 0
	_selected_slot = 0
	_volley_was_down = false
	_volley_cooldown = 0.0
	_hazard_left = HAZARD_INTERVAL
	_hazard_index = 0
	resonance_field.clear_field()
	resonance_field.set_placement_limit(3)
	player.reset_for_encounter(Vector2(220.0, 360.0))
	player.controls_enabled = true
	player.dash_enabled = true
	player.crossbar_enabled = false
	arena.set_background("blue_guides")
	_exit_gate.configure(ARENA_EXIT_RECT)
	_exit_gate.set_open(false)
	_set_arena_status("Поставьте три Yellow. ЛКМ — точный залп, удержание — каскад. Затем войдите в открытый проход.")
	_update_arena_hud()


func _restart_yellow_arena() -> void:
	if _arena_active:
		_start_yellow_arena.call_deferred()


func _place_selected_yellow(position: Vector2, angle: float) -> bool:
	if training_resonators.is_empty():
		return false
	var instance := training_resonators[_selected_slot]
	if not resonance_field.place(instance, position, angle):
		return false
	_selected_slot = (_selected_slot + 1) % training_resonators.size()
	_set_arena_status("Yellow установлен. FIFO показывает порядок физических экземпляров.")
	_check_arena_lesson_complete()
	_update_arena_hud()
	return true


func _advance_volley_input(volley_down: bool) -> void:
	if not volley_down:
		if _volley_was_down:
			resonance_field.remove_persistent_waves()
		_volley_was_down = false
		return
	if not _volley_was_down:
		if resonance_field.fire_volley(false):
			_arena_short_launches += 1
			_volley_cooldown = CASCADE_INTERVAL
			_set_arena_status("Точный short-залп. Удерживайте ЛКМ для каскада.")
	elif _volley_cooldown <= 0.0 and resonance_field.fire_volley(true):
		_arena_cascade_steps += 1
		_volley_cooldown += CASCADE_INTERVAL
		_set_arena_status("Каскад повторяет фронты по общему метроному.")
	_volley_was_down = true
	_check_arena_lesson_complete()


func _check_arena_lesson_complete() -> void:
	if _arena_exit_open:
		return
	if resonance_field.placed_count() < 3 or _arena_short_launches < 1 or _arena_cascade_steps < 2:
		return
	_arena_exit_open = true
	_exit_gate.set_open(true)
	_set_arena_status("Урок выполнен. Пройдите через открытый выход справа.")


func _fire_training_hazard() -> void:
	var origins := [Vector2(930.0, 180.0), Vector2(930.0, 540.0), Vector2(700.0, 360.0)]
	var origin: Vector2 = origins[_hazard_index % origins.size()]
	resonance_field.fire_external(0, origin, StringName("prologue-hazard-%d" % _hazard_index), 0.0, &"environment")
	_hazard_index += 1


func _on_crossbar_impact(origin: Vector2, _direction: Vector2, is_oriented: bool) -> void:
	if _arena_active:
		resonance_field.deploy_prying_tool(origin, is_oriented)


func _build_arena_ui() -> void:
	_arena_hud_layer = CanvasLayer.new()
	_arena_hud_layer.name = "PrologueArenaHud"
	add_child(_arena_hud_layer)
	_arena_ability_hud = AbilityHud.new()
	_arena_hud_layer.add_child(_arena_ability_hud)
	var title_backdrop := ColorRect.new()
	title_backdrop.position = Vector2(16.0, 6.0)
	title_backdrop.size = Vector2(690.0, 42.0)
	title_backdrop.color = Color(0.025, 0.035, 0.055, 0.86)
	title_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_hud_layer.add_child(title_backdrop)
	_room_label = Label.new()
	_room_label.position = Vector2(24.0, 10.0)
	_room_label.size = Vector2(650.0, 34.0)
	_room_label.add_theme_font_size_override("font_size", 22)
	_room_label.text = "МОРЕ ОБЛОМКОВ · ARENA #1 — YELLOW · 3/4"
	_arena_hud_layer.add_child(_room_label)
	var status_backdrop := ColorRect.new()
	status_backdrop.position = Vector2(52.0, 666.0)
	status_backdrop.size = Vector2(900.0, 46.0)
	status_backdrop.color = Color(0.025, 0.035, 0.055, 0.86)
	status_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_hud_layer.add_child(status_backdrop)
	_status_label = Label.new()
	_status_label.position = Vector2(70.0, 674.0)
	_status_label.size = Vector2(850.0, 36.0)
	_status_label.add_theme_font_size_override("font_size", 17)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_arena_hud_layer.add_child(_status_label)
	_arena_hud_layer.visible = false


func _set_arena_status(text: String) -> void:
	if is_instance_valid(_status_label):
		_status_label.text = text


func _update_arena_hud() -> void:
	if not is_instance_valid(_arena_ability_hud):
		return
	var queue_entries: Array[Dictionary] = []
	for entry in resonance_field.queue_entries():
		var instance: ResonatorInstance = entry["instance"]
		var spec := ResonanceCatalog.color_spec(instance.color_index)
		queue_entries.append({
			"source_id": int(entry["source_id"]),
			"resonator_instance_id": instance.resonator_instance_id,
			"color": spec["color"],
			"symbol": "%s%s" % [spec["symbol"], _variant_suffix(instance.visual_variant_id)],
		})
	var replacement_id := int(queue_entries[0]["source_id"]) if queue_entries.size() >= 3 else -1
	_arena_ability_hud.set_language(_language())
	_arena_ability_hud.set_state(1.0, false, 1.0, not queue_entries.is_empty(), 1.0, true, queue_entries.size(), 3)
	_arena_ability_hud.set_resonator_queue(queue_entries, 3, replacement_id)


func _variant_suffix(variant_id: StringName) -> String:
	match variant_id:
		&"ring":
			return "①"
		&"fork":
			return "②"
		_:
			return "③"


func _language() -> String:
	var settings := get_node_or_null("/root/Settings")
	return settings.current_language if is_instance_valid(settings) else "ru"
