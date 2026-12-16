class_name PrologueFourRooms
extends Node2D

const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const Surface := preload("res://scripts/ui/HudSurface.gd")

signal room_changed(room_index: int)
signal prologue_block_completed
signal prologue_completed

const ROOM_ASTARIM := 0
const ROOM_BLUEPRINT_CYAN := 1
const ROOM_ADVENTURE_CYAN := 2
const ROOM_ARENA_CYAN := 3
const ROOM_BLUEPRINT_GREEN := 4
const ROOM_ADVENTURE_ZG := 5
const ROOM_ARENA_ZG := 6
const ROOM_BLUEPRINT_YELLOW := 7
const ROOM_ADVENTURE_YELLOW := 8
const ROOM_ARENA_TRIO := 9
const ROOM_ADVENTURE_YZ := 10
const ROOM_ASTARIM_BOSS := 11
const ROOM_LEGACY_BLUEPRINT := 12
const ROOM_EPILOGUE := 13
const ROOM_COUNT := 14
const PROLOGUE_LAYOUT_VERSION := 3

const ARENA_EXIT_RECT := SceneUiContract.ARENA_TOP_EXIT_DOOR_RECT
const ARENA_EXIT_TRIGGER := SceneUiContract.ARENA_TOP_EXIT_TRIGGER_RECT
const CASCADE_INTERVAL := ResonatorGameplayRules.RESONATOR_VOLLEY_INTERVAL
const TUTORIAL_OVERLAY_SCENE := preload("res://scenes/TutorialOverlay.tscn")
const INTERLUDE_OVERLAY_SCENE := preload("res://scenes/InterludeOverlay.tscn")
const ASTARIM_BOSS_SCENE := preload("res://scenes/AstyrimBoss.tscn")
const STEEL_CROSSBAR_DRIVEN_SCENE := preload("res://scenes/SteelCrossbarDriven.tscn")
const PURPLE_TYRIAN := preload("res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png")
const PURPLE_LISSAJOUS := preload("res://assets/prologue/resonators/resonator_purple_lissajous_alpha_cropped.png")
const ARENA_CATALOG := preload("res://scripts/adventure/PrologueArenaCatalog.gd")
const METRONOME := preload("res://scripts/resonance/GameplayMetronome.gd")
const LEGACY_PICKUP_TEXTURE := preload("res://assets/items/pickup_white_glow.png")

@onready var _adventure_window: Control = $AdventureWindow
@onready var adventure: Adventure = $AdventureWindow/Adventure
@onready var _arena_canvas: CanvasLayer = $ArenaCanvas
@onready var _arena_window: Control = $ArenaCanvas/ArenaWindow
@onready var arena: Arena = $ArenaCanvas/ArenaWindow/Arena
@onready var resonance_field: ArenaResonanceField = arena.get_node("ResonanceField")
@onready var player: PlayerController = arena.get_node("Player")
var _surface := Surface.new()

@export var perform_scene_transition := true
@export_file("*.tscn") var completion_scene_path := "res://scenes/RahnCrossing.tscn"

var current_room := ROOM_ASTARIM
var shared_world_state := AdventureWorldState.new()
var training_resonators: Array[ResonatorInstance] = []
var permanent_resonators: Array[ResonatorInstance] = []
var cyan_acquired := false
var green_acquired := false
var yellow_acquired := false
var violet_legacy_acquired := false
var legacy_acquired := false
var completed := false

var _selected_slot := 0
var _arena_pointer_position := Vector2(640, 360)
var _arena_active := false
var _arena_exit_open := false
var _arena_short_launches := 0
var _arena_cascade_steps := 0
var _arena_placements := 0
var _arena_resonances: Dictionary = {}
var _volley_was_down := false
var _volley_requires_release := false
var _volley_cooldown := 0.0
var _enemy_volley_index := 0
var _enemy_resonator_targets: Array[PrologueTrainingTarget] = []
var _enemy_source_states: Array[Dictionary] = []
var _arena_metronome = METRONOME.new()
var _directional_aim_active := false
var _directional_origin := Vector2.ZERO
var _arena_hud_layer: CanvasLayer
var _arena_ability_hud: AbilityHud
var _exit_gate: ExitGate
var _arena_target: PrologueTrainingTarget
var _astarim_boss: AstyrimBoss
var _driven_crossbar: SteelCrossbarDriven
var _tutorial_overlay: TutorialOverlay
var _scene_dialogue_overlay: InterludeOverlay
var _scene_dialogue_finish_action: StringName = &""
var _pry_bypass_count := 0
var _advance_after_praise := false
var _audio: AudioRuntime
var _workshop_intro_active := false
var _workshop_reply_active := false
var _cyan_lesson_outcome: StringName = &""
var _cyan_lesson_phase: StringName = &""
var _cyan_result_left := 0.0
var _cyan_reaction_index := 0
var _cyan_reaction_offset := 0
var _zg_lesson_phase: StringName = &""
var _zg_result_left := 0.0
var _zg_reaction_index := 0
var _zg_reaction_offset := 0
var _zg_result_presentation: Dictionary = {}
var _yellow_lesson_phase: StringName = &""
var _yellow_result_left := 0.0
var _yellow_result_presentation: Dictionary = {}
var _order_lesson_phase: StringName = &""
var _order_result_left := 0.0
var _order_reaction_index := 0
var _order_reaction_offset := 0
var _order_result_presentation: Dictionary = {}
var _legacy_phase: StringName = &""
var _legacy_dialogue_index := 0
var _legacy_dialogue_offset := 0
var _legacy_grant_notice_shown := false
var _legacy_death_position := Vector2(640, 240)
var _legacy_player_position := Vector2(640, 560)
var _legacy_pickup_collected := false
var _legacy_pickup_armed := false
var _legacy_pickup: Sprite2D
var _boss_intro_index := 0
var _boss_intro_offset := 0
var _boss_intro_complete := false
var _first_map_phase: StringName = &""
var _first_map_index := 0
var _first_map_offset := 0
var _first_map_destination: StringName = &""


func _ready() -> void:
	# One canvas transform fits the whole deck, gate, actors, waves and aim.
	# Physics, saved positions and the metronome stay in authored coordinates.
	_arena_window.size = SceneUiContract.VIEW_RECT.size
	_arena_canvas.transform = SceneUiContract.fit_art(SceneUiContract.VIEW_RECT, SceneUiContract.ARENA_RECT)
	_surface.z_index = arena.z_index - 1
	_surface.size = SceneUiContract.VIEW_RECT.size
	add_child(_surface)
	arena.framed = true
	_aim_preview = preload("res://scripts/ui/DirectionAimPreview.gd").new()
	_aim_preview.z_index = 1000
	_arena_window.add_child(_aim_preview)
	var scene_ui := get_node("/root/SceneUI") as SceneUiRuntime
	scene_ui.contract_visibility_changed.connect(func() -> void:
		if not is_inside_tree(): return
		if not scene_ui.ability_visible():
			_directional_aim_active = false
			_aim_preview.hide()
	)
	_audio = get_node_or_null("/root/Audio") as AudioRuntime
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if is_instance_valid(settings):
		settings.set_menu_button_visible(true)
		settings.document_closed.connect(_on_interface_document_closed)
		settings.first_map_destination_selected.connect(_on_first_map_destination_selected)
		settings.blueprint_layout_changed.connect(_on_blueprint_layout_changed)
		settings.debug_scene_navigation_requested.connect(_on_debug_scene_navigation_requested)
		settings.bindings_changed.connect(_refresh_movement_hint)
		settings.language_changed.connect(_refresh_arena_language)
	_build_resonator_sets()
	_restore_progress()
	adventure.item_event.connect(_on_adventure_item_event)
	adventure.transition_requested.connect(_on_adventure_transition)
	adventure.playable_dialogue_finished.connect(_on_playable_dialogue_finished)
	resonance_field.player = player
	player.crossbar_action_started.connect(_on_crossbar_action_started)
	player.crossbar_drive_impact.connect(_on_crossbar_impact)
	player.hit_points_changed.connect(_on_player_hit_points_changed)
	player.died.connect(_restart_current_arena)
	_build_arena_ui()
	_tutorial_overlay = TUTORIAL_OVERLAY_SCENE.instantiate() as TutorialOverlay
	_tutorial_overlay.finished.connect(_on_tutorial_finished)
	add_child(_tutorial_overlay)
	_scene_dialogue_overlay = INTERLUDE_OVERLAY_SCENE.instantiate() as InterludeOverlay
	_scene_dialogue_overlay.finished.connect(_on_scene_dialogue_finished)
	add_child(_scene_dialogue_overlay)
	_exit_gate = preload("res://scenes/ExitGate.tscn").instantiate() as ExitGate
	# Match the side rope pegs marked by the author to the arena edge.
	_exit_gate.use_passage_textures(preload("res://assets/prologue/passage/closed.png"), preload("res://assets/prologue/passage/open.png"), 400.0, Vector2(580.5,280), 524.0)
	arena.add_child(_exit_gate)
	_show_room(current_room, false)


func _process(delta: float) -> void:
	if current_room == ROOM_ASTARIM_BOSS and _legacy_phase.is_empty() and _scene_dialogue_overlay.is_active():
		var index := _boss_intro_offset + _scene_dialogue_overlay._message_index
		if index != _boss_intro_index:
			_boss_intro_index = index
			_save_progress()
			_progress().commit_scene()
	_aim_preview.update_aim(_arena_active and _directional_aim_active and player.controls_enabled, _directional_origin, _arena_pointer_position, 4.01)
	if current_room == ROOM_EPILOGUE and _first_map_phase == &"entry" and _scene_dialogue_overlay.is_active():
		var index := _first_map_offset + _scene_dialogue_overlay._message_index
		if index != _first_map_index:
			_first_map_index = index
			_save_progress()
			_progress().commit_scene()
	if current_room in [ROOM_ASTARIM_BOSS, ROOM_LEGACY_BLUEPRINT] and _legacy_phase in [&"loss", &"received"] and _scene_dialogue_overlay.is_active():
		var index := _legacy_dialogue_offset + _scene_dialogue_overlay._message_index
		if index != _legacy_dialogue_index:
			_legacy_dialogue_index = index
			_save_progress()
			_progress().commit_scene()
	if current_room == ROOM_ADVENTURE_YZ:
		if _order_lesson_phase == &"result":
			_order_result_left = maxf(0.0, _order_result_left - delta)
			if _order_result_left <= 0.0: _show_order_reaction()
		elif _order_lesson_phase == &"reaction" and adventure.is_playable_dialogue_active():
			var index := _order_reaction_offset + adventure.presentation_overlay()._message_index
			if index != _order_reaction_index:
				_order_reaction_index = index
				_save_progress()
				_progress().commit_scene()
	if current_room == ROOM_ADVENTURE_YELLOW and _yellow_lesson_phase == &"result":
		_yellow_result_left = maxf(0.0, _yellow_result_left - delta)
		if _yellow_result_left <= 0.0:
			_yellow_lesson_phase = &"complete"
			_yellow_result_presentation.clear()
			_save_progress()
			_progress().commit_scene()
			_show_room.call_deferred(ROOM_ARENA_TRIO)
	if current_room == ROOM_ADVENTURE_ZG:
		if _zg_lesson_phase == &"result":
			_zg_result_left = maxf(0.0, _zg_result_left - delta)
			if _zg_result_left <= 0.0: _show_zg_reaction()
		elif _zg_lesson_phase == &"reaction" and adventure.is_playable_dialogue_active():
			var index := _zg_reaction_offset + adventure.presentation_overlay()._message_index
			if index != _zg_reaction_index:
				_zg_reaction_index = index
				_save_progress()
				_progress().commit_scene()
	if current_room == ROOM_ADVENTURE_CYAN and _cyan_lesson_phase == &"result":
		_cyan_result_left = maxf(0.0,_cyan_result_left-delta)
		if _cyan_result_left <= 0.0: _show_cyan_reaction()
	elif current_room == ROOM_ADVENTURE_CYAN and _cyan_lesson_phase == &"reaction" and adventure.is_playable_dialogue_active():
		var index := _cyan_reaction_offset + adventure.presentation_overlay()._message_index
		if index != _cyan_reaction_index:
			_cyan_reaction_index = index
			_save_progress()
			_progress().commit_scene()
	if current_room == ROOM_ASTARIM_BOSS and _legacy_phase == &"pickup_pending":
		_update_legacy_pickup()
		return
	if not _arena_active:
		return
	if _scene_dialogue_overlay != null and _scene_dialogue_overlay.is_active():
		return
	if not player.controls_enabled: return
	_volley_cooldown = maxf(0.0, _volley_cooldown - delta)
	if current_room != ROOM_ASTARIM_BOSS:
		_advance_purple_opposition(delta)
	var down := Input.is_action_pressed("resonator_volley")
	if not down:
		_volley_requires_release = false
	_advance_volley_input(down and not _volley_requires_release)
	_collect_resonances()
	_evaluate_arena_completion()
	var exit_config: Dictionary = _arena_config(current_room).get("exit", {})
	var exit_trigger: Rect2 = exit_config.get("trigger", ARENA_EXIT_TRIGGER)
	if _arena_exit_open and exit_trigger.has_point(player.global_position):
		_show_room(current_room + 1)


func _input(event: InputEvent) -> void:
	# A GUI press can reach the polled action even when the GUI consumes it.
	if not _arena_active or not event is InputEventMouseButton:
		return
	if event.is_action_pressed("resonator_volley"):
		_volley_requires_release = not player.controls_enabled or not _surface.window.has_point(event.position)


func _unhandled_input(event: InputEvent) -> void:
	if not _arena_active or not player.controls_enabled or (_tutorial_overlay != null and _tutorial_overlay.is_active()) or (_scene_dialogue_overlay != null and _scene_dialogue_overlay.is_active()):
		return
	if event is InputEventMouseMotion:
		_arena_pointer_position = _arena_canvas.transform.affine_inverse() * event.position
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and _directional_aim_active:
			_directional_aim_active = false
			_set_arena_feedback("Placement cancelled. The queue is unchanged." if _language() == "en" else "Установка отменена. Очередь не изменена.")
			get_viewport().set_input_as_handled()
			return
	if not event.is_action_pressed("place_resonator") and not event.is_action_released("place_resonator"):
		return
	var equipped := _equipped_resonators()
	if equipped.is_empty():
		return
	var instance := equipped[_selected_slot]
	var directional: bool = String(ResonanceCatalog.color_spec(instance.color_index)["geometry"]) == "line"
	if event is InputEventMouseButton:
		_arena_pointer_position = _arena_canvas.transform.affine_inverse() * event.position
	var pointer := _arena_pointer_position
	if event.is_action_pressed("place_resonator"):
		if not resonance_field.arena_rect.has_point(pointer):
			return
		if directional:
			_directional_aim_active = true
			_directional_origin = resonance_field.snap_placement_position(pointer)
		else:
			_place_selected(pointer, 0.0)
	else:
		if not directional or not _directional_aim_active:
			return
		if not (event is InputEventMouseButton and event.canceled):
			var aim: Vector2 = pointer - _directional_origin
			_place_selected(_directional_origin, aim.angle() if aim.length_squared() > 16.0 else 0.0)
		_directional_aim_active = false
	get_viewport().set_input_as_handled()


var _aim_preview: Node2D


func _build_resonator_sets() -> void:
	training_resonators = [
		ResonatorInstance.new(&"prologue-cyan-babylon", 2, &"babylon", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"prologue-green-celtic", 3, &"celtic", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"prologue-yellow-helios", 4, &"helios", ResonatorInstance.OwnershipState.BLUEPRINT),
	]
	permanent_resonators = [
		ResonatorInstance.new(&"player-violet-tyrian", 0, &"tyrian", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"player-violet-lissajous", 0, &"lissajous", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"player-violet-third", 0, &"violet-sibling-3", ResonatorInstance.OwnershipState.BLUEPRINT),
	]


func _frame_adventure() -> Transform2D:
	var source := SceneUiContract.VIEW_RECT
	var bounds := SceneUiContract.PLAYFIELD_RECT if current_room == ROOM_ASTARIM else SceneUiContract.GAMEPLAY_RECT
	var projection := SceneUiContract.fit_art(source, bounds)
	var window := projection * source
	_adventure_window.position = window.position
	_adventure_window.size = window.size
	_surface.window = _arena_canvas.transform * source if _is_arena_room(current_room) else window
	_surface.queue_redraw()
	adventure.position = -window.position
	var background := adventure.get_node("Background") as TextureRect
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.position = window.position
	background.size = window.size
	return projection


func _show_room(room_index: int, save: bool = true) -> void:
	_exit_gate.set_passage_active(false)
	_dismiss_scene_dialogue()
	_advance_after_praise = false
	current_room = clampi(room_index, ROOM_ASTARIM, ROOM_EPILOGUE)
	var projection := _frame_adventure()
	_configure_scene_ui()
	if current_room == ROOM_BLUEPRINT_CYAN:
		cyan_acquired = true
	elif current_room == ROOM_BLUEPRINT_GREEN:
		green_acquired = true
	elif current_room == ROOM_BLUEPRINT_YELLOW:
		yellow_acquired = true
	if current_room >= ROOM_BLUEPRINT_CYAN:
		var settings := get_node_or_null("/root/Settings") as SettingsMenu
		if is_instance_valid(settings):
			settings.unlock_blueprint()
	if current_room == ROOM_LEGACY_BLUEPRINT:
		if _legacy_phase.is_empty():
			_legacy_phase = &"blueprint" if violet_legacy_acquired else &"loss"
		if not violet_legacy_acquired and _legacy_phase in [&"loss", &"pickup_pending"]:
			current_room = ROOM_ASTARIM_BOSS
	room_changed.emit(current_room)
	if save or _is_blueprint_room(current_room):
		_save_progress()
		var progress := _progress()
		progress.set_completion_units(current_room)
		progress.commit_scene()
	# Loading between accepting a destination and leaving the map already
	# has the inheritance flag. Resume the map transaction in that case too.
	if current_room == ROOM_EPILOGUE:
		_show_astarim_map_scene()
		return
	if current_room == ROOM_LEGACY_BLUEPRINT:
		_show_legacy_scene()
		return
	if current_room == ROOM_ASTARIM_BOSS and _legacy_phase in [&"loss", &"pickup_pending"]:
		_show_legacy_pickup_arena()
		return
	if _is_blueprint_room(current_room):
		_show_blueprint_scene()
		return
	if _is_arena_room(current_room):
		_start_arena(current_room)
		return
	_clear_arena_entities()
	_arena_active = false
	player.controls_enabled = false
	resonance_field.clear_field()
	arena.visible = false
	_arena_hud_layer.visible = false
	adventure.visible = true
	var config := PrologueFourRoomCatalog.room(current_room).duplicate(true)
	for item in config["items"]:
		if item.has("quad"):
			item["quad"] = projection * PackedVector2Array(item["quad"])
		if item.has("rect"):
			item["rect"] = projection * Rect2(item["rect"])
		for state in item.get("state_rects", {}):
			item["state_rects"][state] = projection * Rect2(item["state_rects"][state])
	config["ui_id"] = SceneUiContract.prologue_scene_id(current_room)
	config["field_rect"] = _adventure_window.get_rect()
	config["tools_available"] = current_room != ROOM_ASTARIM
	adventure.configure_playable_scene(config, _equipped_resonators(), shared_world_state)
	if current_room == ROOM_ASTARIM:
		var authored_hint := PrologueFourRoomCatalog.workshop_ui("workshop.idle", _language())
		if not authored_hint.is_empty(): adventure._set_objective(authored_hint)
		var authored_label := PrologueFourRoomCatalog.workshop_ui("table.hover", _language())
		if not authored_label.is_empty(): adventure.item_by_id(&"blueprint_table").definition.label = authored_label
	_play_room_music(current_room)
	if current_room == ROOM_ADVENTURE_YZ and not _order_lesson_phase.is_empty():
		adventure.set_input_suspended(true)
		if _order_lesson_phase == &"complete":
			_show_room.call_deferred(ROOM_ASTARIM_BOSS)
		else:
			if _audio != null: _audio.play_music(&"prologue.mood.salt_and_still_water")
			adventure.resonance_field().restore_result_presentation(_order_result_presentation, _equipped_resonators())
			adventure._set_status(String(adventure.item_by_id(&"ordered_target").definition.effects["resonance"]["text"]))
			if _order_lesson_phase == &"reaction": _show_order_reaction.call_deferred()
		return
	if current_room == ROOM_ADVENTURE_YELLOW and not _yellow_lesson_phase.is_empty():
		adventure.set_input_suspended(true)
		if _yellow_lesson_phase == &"complete":
			_show_room.call_deferred(ROOM_ARENA_TRIO)
		else:
			adventure.resonance_field().restore_result_presentation(_yellow_result_presentation, _equipped_resonators())
			adventure._set_status(String(adventure.item_by_id(&"yellow_target").definition.effects["wave"]["text"]))
		return
	if current_room == ROOM_ADVENTURE_CYAN and not _cyan_lesson_outcome.is_empty():
		adventure.set_input_suspended(true)
		if _cyan_lesson_phase == &"complete": _show_room.call_deferred(ROOM_ARENA_CYAN)
		elif _cyan_lesson_phase == &"reaction": _show_cyan_reaction.call_deferred()
		return
	if current_room == ROOM_ADVENTURE_ZG and not _zg_lesson_phase.is_empty():
		adventure.set_input_suspended(true)
		if _zg_lesson_phase == &"complete":
			_show_room.call_deferred(ROOM_ARENA_ZG)
		else:
			if _audio != null: _audio.play_music(&"prologue.mood.celestial_archipelago")
			adventure.resonance_field().restore_result_presentation(_zg_result_presentation, _equipped_resonators())
			var target := adventure.item_by_id(&"resonance_target")
			adventure._set_status(String(target.definition.effects["resonance"]["text"]))
			if _zg_lesson_phase == &"reaction": _show_zg_reaction.call_deferred()
		return
	var dialogue: Dictionary = config.get("entry_dialogue", {}).duplicate(true)
	if current_room == ROOM_ADVENTURE_ZG and _pry_bypass_count > 0:
		dialogue.get_or_add("messages", []).append_array(PrologueFourRoomCatalog.story09_dialogue("prologue.zg.pry_distance")["messages"])
	if not dialogue.is_empty():
		if current_room == ROOM_ASTARIM:
			if _progress().story_flag(&"prologue.workshop_introduction_complete"): return
			_workshop_intro_active = true
		_show_entry_dialogue.call_deferred(dialogue)


func _show_blueprint_scene() -> void:
	_clear_arena_entities()
	_arena_active = false
	player.controls_enabled = false
	resonance_field.clear_field()
	arena.visible = false
	_arena_hud_layer.visible = false
	adventure.leave_playable_scene()
	adventure.visible = false
	_play_room_music(current_room)
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if is_instance_valid(settings):
		var required_id := &"prologue-cyan-babylon"
		var required_vertex := 0
		if current_room == ROOM_BLUEPRINT_GREEN:
			required_id = &"prologue-green-celtic"
			required_vertex = 1
		elif current_room == ROOM_BLUEPRINT_YELLOW:
			required_id = &"prologue-yellow-helios"
			required_vertex = 2
		if current_room == ROOM_LEGACY_BLUEPRINT:
			settings.require_blueprint_placement(false)
		else:
			settings.require_blueprint_instances([required_id], required_vertex)
		settings.open_blueprint()
	if current_room == ROOM_BLUEPRINT_CYAN:
		if (is_instance_valid(settings) and settings._blueprint_lesson_complete()) or _progress().story_flag(&"prologue.first_blueprint_instruction_complete"):
			return
		_show_scene_dialogue(PrologueFourRoomCatalog.scene_dialogue(current_room), &"first_blueprint_instruction", true)
	elif current_room != ROOM_LEGACY_BLUEPRINT:
		_show_scene_dialogue(PrologueFourRoomCatalog.scene_dialogue(current_room), &"", true)


func _show_legacy_scene() -> void:
	_surface.window = _adventure_window.get_rect()
	_surface.queue_redraw()
	if _legacy_phase == &"complete":
		_show_room.call_deferred(ROOM_EPILOGUE)
		return
	if _legacy_phase == &"blueprint":
		_show_blueprint_scene()
		var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
		if scene_ui != null:
			scene_ui.set_context(String(PrologueFourRoomCatalog.legacy_story()["ui"]["blueprint_hint"][_language()]))
		return
	_clear_arena_entities()
	_arena_active = false
	player.controls_enabled = false
	resonance_field.clear_field()
	arena.visible = false
	_arena_hud_layer.visible = false
	adventure.leave_playable_scene()
	adventure.clear_scene()
	adventure.set_background(PrologueFourRoomCatalog.FINAL_SHIP)
	adventure.visible = true
	_play_room_music(current_room)
	var show_notice := _legacy_phase == &"received" and not _legacy_grant_notice_shown
	if show_notice:
		_legacy_grant_notice_shown = true
		_save_progress()
		_progress().commit_scene()
	_show_legacy_dialogue(show_notice)


func _show_legacy_dialogue(notice: bool = false) -> void:
	var dialogue := PrologueFourRoomCatalog.legacy_dialogue(_legacy_phase)
	dialogue["messages"] = dialogue["messages"].slice(_legacy_dialogue_index)
	if notice:
		dialogue["notice"] = PrologueFourRoomCatalog.legacy_story()["ui"]["grant_notice"]
	_legacy_dialogue_offset = _legacy_dialogue_index
	_show_scene_dialogue(dialogue, &"legacy_enable_pickup" if _legacy_phase == &"loss" else &"legacy_open_blueprint")


func _show_legacy_pickup_arena() -> void:
	_surface.window = _arena_canvas.transform * SceneUiContract.VIEW_RECT
	_surface.queue_redraw()
	_clear_arena_entities(true)
	resonance_field.clear_field()
	_arena_active = false
	_directional_aim_active = false
	_arena_exit_open = false
	adventure.leave_playable_scene()
	adventure.visible = false
	var config := _arena_config(ROOM_ASTARIM_BOSS)
	var geometry: Dictionary = config.get("geometry", {})
	arena.configure_geometry(geometry.get("arena_rect", Arena.ARENA_RECT), bool(geometry.get("draw_guides", true)))
	resonance_field.configure_geometry(geometry)
	player.movement_bounds = geometry.get("player_bounds", PlayerController.ARENA_RECT)
	player.dash_movement_bounds = geometry.get("dash_bounds", Rect2())
	player.global_position = _legacy_player_position
	player.crossbar_enabled = false
	player.z_index = 1
	arena.set_background(String(config.get("background", "blue_guides")))
	arena.visible = true
	_arena_hud_layer.visible = false
	_exit_gate.set_passage_active(false)
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.clear_boss_health()
	_spawn_legacy_pickup()
	player.controls_enabled = _legacy_phase == &"pickup_pending"
	if _legacy_phase == &"loss":
		_show_legacy_dialogue()
	else:
		_set_arena_status("Collect Astyrim's inheritance." if _language() == "en" else "Подберите наследство Астарима.")


func _spawn_legacy_pickup() -> void:
	if is_instance_valid(_legacy_pickup):
		return
	_legacy_pickup = Sprite2D.new()
	_legacy_pickup.name = "AstyrimLegacyPickup"
	_legacy_pickup.texture = LEGACY_PICKUP_TEXTURE
	_legacy_pickup.scale = Vector2.ONE * (64.0 / LEGACY_PICKUP_TEXTURE.get_height())
	# Arena draws the floor at z=0 before its children; actors are at z=1.
	_legacy_pickup.z_index = 0
	arena.add_child(_legacy_pickup)
	_legacy_pickup.global_position = _legacy_death_position


func _update_legacy_pickup() -> void:
	if _legacy_pickup_collected or violet_legacy_acquired or not player.controls_enabled:
		return
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if get_tree().paused or (settings != null and (settings._is_open or settings._document_open)):
		return
	var inside := Rect2(_legacy_death_position - Vector2(27,27), Vector2(54,54)).has_point(player.global_position)
	if not _legacy_pickup_armed:
		if not inside:
			_legacy_pickup_armed = true
			_save_progress()
			_progress().commit_scene()
		return
	if not inside:
		return
	_legacy_pickup_collected = true
	_receive_violet_legacy()
	_legacy_phase = &"received"
	_legacy_dialogue_index = 0
	_show_room(ROOM_LEGACY_BLUEPRINT)


func _show_astarim_map_scene() -> void:
	if not violet_legacy_acquired:
		_show_room.call_deferred(ROOM_LEGACY_BLUEPRINT)
		return
	_clear_arena_entities()
	_arena_active = false
	player.controls_enabled = false
	resonance_field.clear_field()
	arena.visible = false
	_arena_hud_layer.visible = false
	adventure.leave_playable_scene()
	adventure.clear_scene()
	adventure.set_background(PrologueFourRoomCatalog.FINAL_SHIP)
	adventure.visible = true
	_play_room_music(ROOM_EPILOGUE)
	if _first_map_phase in [&"selection_accepted", &"complete"]:
		if _first_map_phase == &"selection_accepted": _finish_prologue()
		else: _show_prologue_ending(false)
		return
	if _first_map_phase == &"map_open":
		_open_first_map()
		return
	_first_map_phase = &"entry"
	_first_map_offset = _first_map_index
	_save_progress()
	_progress().commit_scene()
	var dialogue := PrologueFourRoomCatalog.first_map_dialogue()
	dialogue["messages"] = dialogue["messages"].slice(_first_map_index)
	_show_scene_dialogue(dialogue, &"open_first_map")


func _open_first_map() -> void:
	_first_map_phase = &"map_open"
	_save_progress()
	_progress().commit_scene()
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if is_instance_valid(settings):
		settings.unlock_map()
		settings.require_first_map_destination(true)
		settings.open_map()
		var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
		if scene_ui != null:
			scene_ui.set_context(String(PrologueFourRoomCatalog.first_map_story()["map_context"]["after"][_language()]))


func _on_first_map_destination_selected(destination_id: StringName, _destination: Dictionary) -> void:
	if current_room != ROOM_EPILOGUE or _first_map_phase != &"map_open" or destination_id != &"rahn_crossing": return
	_first_map_destination = destination_id
	_first_map_phase = &"selection_accepted"
	_acquire_astarim_legacy(false)
	_save_progress()
	_progress().commit_scene()
	_finish_prologue()


func _on_interface_document_closed(document_id: StringName) -> void:
	if document_id == &"blueprint" and current_room == ROOM_LEGACY_BLUEPRINT:
		if _legacy_phase != &"blueprint": return
		_legacy_phase = &"complete"
		_save_progress()
		_progress().commit_scene()
		_show_room(ROOM_EPILOGUE)
	elif document_id == &"blueprint" and _is_blueprint_room(current_room):
		_show_room(current_room + 1)
	elif document_id == &"blueprint" and current_room == ROOM_ADVENTURE_YZ:
		adventure.set_equipped_resonators(_equipped_resonators())
		adventure._set_status(String(PrologueFourRoomCatalog.trio_order_story()["order"]["document_closed"]["text"][_language()]))


func _on_debug_scene_navigation_requested(direction: int) -> void:
	if direction == 0:
		return
	if _tutorial_overlay != null and _tutorial_overlay.is_active():
		_tutorial_overlay.close_card()
	_show_room(current_room + signi(direction))


func _show_scene_dialogue(dialogue: Dictionary, finish_action: StringName = &"", over_document := false) -> void:
	_scene_dialogue_finish_action = finish_action
	_scene_dialogue_overlay.set_over_document(over_document)
	if dialogue.is_empty():
		_on_scene_dialogue_finished()
		return
	var presentation := _local_dialogue_presentation(dialogue)
	if not over_document:
		presentation["in_field"] = true
	_scene_dialogue_overlay.show_interlude(presentation, _language())


func _dismiss_scene_dialogue() -> void:
	if _scene_dialogue_overlay == null or not _scene_dialogue_overlay.is_active():
		return
	_scene_dialogue_finish_action = &""
	while _scene_dialogue_overlay.is_active():
		_scene_dialogue_overlay.advance()


func _on_scene_dialogue_finished() -> void:
	var action := _scene_dialogue_finish_action
	_scene_dialogue_finish_action = &""
	if action == &"legacy_enable_pickup" and _legacy_phase == &"loss":
		_legacy_phase = &"pickup_pending"
		_legacy_dialogue_index = 0
		_legacy_pickup_armed = false
		player.controls_enabled = true
		_save_progress()
		_progress().commit_scene()
		_set_arena_status("Collect Astyrim's inheritance." if _language() == "en" else "Подберите наследство Астарима.")
		return
	if current_room == ROOM_EPILOGUE:
		if action == &"open_first_map" and _first_map_phase == &"entry": _open_first_map()
		return
	if current_room == ROOM_LEGACY_BLUEPRINT:
		if action == &"legacy_open_blueprint" and _legacy_phase == &"received":
			_legacy_phase = &"blueprint"
			_legacy_dialogue_index = 0
			_save_progress()
			_progress().commit_scene()
			_show_legacy_scene()
		return
	if action == &"first_blueprint_instruction":
		_progress().set_story_flag(&"prologue.first_blueprint_instruction_complete", true)
		_progress().commit_scene()
	if action == &"activate_arena":
		player.controls_enabled = true
		if is_instance_valid(_astarim_boss):
			_astarim_boss.combat_running = true
			_boss_intro_complete = true
			_save_progress()
			_progress().commit_scene()
		_show_tutorial_if_needed(current_room)


func _on_blueprint_layout_changed(_vertex_instance_ids: Array[StringName]) -> void:
	if current_room in [ROOM_ADVENTURE_CYAN, ROOM_ADVENTURE_ZG, ROOM_ADVENTURE_YELLOW, ROOM_ADVENTURE_YZ, ROOM_LEGACY_BLUEPRINT, ROOM_EPILOGUE]:
		adventure.set_equipped_resonators(_equipped_resonators())


func _is_blueprint_room(room_index: int) -> bool:
	return room_index in [ROOM_BLUEPRINT_CYAN, ROOM_BLUEPRINT_GREEN, ROOM_BLUEPRINT_YELLOW, ROOM_LEGACY_BLUEPRINT]


func _show_entry_dialogue(dialogue: Dictionary) -> void:
	adventure.show_playable_dialogue(_local_dialogue_presentation(dialogue), _language())


func _local_dialogue_presentation(dialogue: Dictionary) -> Dictionary:
	var result := dialogue.duplicate(true)
	if current_room <= ROOM_ASTARIM_BOSS and not (current_room == ROOM_ASTARIM_BOSS and not _legacy_phase.is_empty()) and not bool(result.get("right_is_item", false)):
		result["portrait_crop_fraction"] = 0.64
		result["portrait_voices"] = ["astarim", "colorless"]
	return result


func _on_adventure_item_event(event_id: StringName, item_id: StringName, payload: Dictionary) -> void:
	if event_id == &"yz_discovered":
		if current_room != ROOM_ADVENTURE_YZ or item_id != &"ordered_target" or not _order_lesson_phase.is_empty(): return
		if _audio != null: _audio.play_music(&"prologue.mood.salt_and_still_water")
		_order_lesson_phase = &"result"
		_order_result_left = 1.5
		_order_reaction_index = 0
		_order_result_presentation = adventure.resonance_field().freeze_result_presentation()
		adventure.set_input_suspended(true)
		_save_progress()
		_progress().commit_scene()
		return
	if event_id == &"yellow_solved":
		if current_room != ROOM_ADVENTURE_YELLOW or item_id != &"yellow_target" or not _yellow_lesson_phase.is_empty(): return
		_yellow_lesson_phase = &"result"
		_yellow_result_left = 1.2
		_yellow_result_presentation = adventure.resonance_field().freeze_result_presentation()
		adventure.set_input_suspended(true)
		_save_progress()
		_progress().commit_scene()
		return
	if event_id == &"zg_discovered":
		if current_room != ROOM_ADVENTURE_ZG or item_id != &"resonance_target" or not _zg_lesson_phase.is_empty(): return
		if _audio != null:
			_audio.play_music(&"prologue.mood.celestial_archipelago")
		_zg_lesson_phase = &"result"
		_zg_result_left = 1.5
		_zg_reaction_index = 0
		_zg_result_presentation = adventure.resonance_field().freeze_result_presentation()
		adventure.set_input_suspended(true)
		_save_progress()
		_progress().commit_scene()
		return
	if current_room == ROOM_ADVENTURE_CYAN and event_id in [&"cyan_solved",&"pry_bypass"]:
		if item_id != &"cyan_target" or not _cyan_lesson_outcome.is_empty(): return
		_cyan_lesson_outcome = event_id
		_cyan_lesson_phase = &"result"
		_cyan_result_left = 0.9
		if event_id == &"pry_bypass": _pry_bypass_count += 1
		adventure.set_input_suspended(true)
		_save_progress()
		_progress().commit_scene()
		return
	match event_id:
		&"workshop_blueprint_requested":
			if current_room == ROOM_ASTARIM:
				_show_room(ROOM_BLUEPRINT_CYAN)
		&"dialogue_requested":
			var response: Dictionary = payload.get("dialogue", {})
			if current_room == ROOM_ASTARIM and item_id == &"astarim":
				if _progress().story_flag(&"prologue.workshop_astarim_spoken"):
					response = PrologueFourRoomCatalog.workshop_dialogue("workshop.astarim.repeat")
				else:
					_workshop_reply_active = true
			adventure.show_playable_dialogue(_local_dialogue_presentation(response), _language())
		&"pry_bypass":
			_pry_bypass_count += 1
			_complete_adventure_lesson(&"pry_bypass")
		&"cyan_solved":
			_complete_adventure_lesson(event_id)
		&"legacy_acquired":
			_acquire_astarim_legacy(true)
	_save_progress()


func _acquire_astarim_legacy(open_blueprint_afterward: bool) -> void:
	if not violet_legacy_acquired:
		_receive_violet_legacy()
	legacy_acquired = true
	if _audio != null:
		_audio.play_music(&"prologue.mood.celestial_archipelago", 1.0)
	adventure.set_equipped_resonators(_equipped_resonators())
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if is_instance_valid(settings):
		settings.unlock_map()
	_progress().set_story_flag(&"prologue.legacy_acquired")
	_progress().set_snapshot(&"player.resonators", _resonator_snapshot(permanent_resonators))
	_progress().set_snapshot(&"blueprint.resonators", _resonator_snapshot(permanent_resonators))
	if open_blueprint_afterward and is_instance_valid(settings):
		settings.require_blueprint_instances([
			&"player-violet-tyrian", &"player-violet-lissajous", &"player-violet-third",
		])
		settings.open_blueprint.call_deferred()


func _receive_violet_legacy() -> void:
	if violet_legacy_acquired:
		return
	violet_legacy_acquired = true
	var progress := _progress()
	progress.set_story_flag(&"prologue.violet_legacy_acquired")
	progress.set_snapshot(&"player.resonators", _resonator_snapshot(permanent_resonators))
	progress.set_snapshot(&"blueprint.resonators", _resonator_snapshot(permanent_resonators))
	var previous_layout := progress.snapshot(&"blueprint.layout")
	progress.set_snapshot(&"blueprint.layout", {
		"vertex_instance_ids": [&"", &"", &""],
		"edge_item_ids": previous_layout.get("edge_item_ids", [&"", &"", &""]),
	})


func _complete_adventure_lesson(event_id: StringName) -> void:
	if _advance_after_praise:
		return
	_advance_after_praise = true
	var dialogue := PrologueFourRoomCatalog.completion_dialogue(event_id, current_room)
	if dialogue.is_empty():
		_advance_after_praise = false
		_show_room.call_deferred(current_room + 1)
		return
	adventure.show_playable_dialogue.call_deferred(dialogue, _language())

func _show_cyan_reaction() -> void:
	if current_room != ROOM_ADVENTURE_CYAN or _cyan_lesson_outcome.is_empty(): return
	_cyan_lesson_phase = &"reaction"
	_advance_after_praise = true
	_cyan_reaction_offset = _cyan_reaction_index
	_save_progress()
	_progress().commit_scene()
	var dialogue := PrologueFourRoomCatalog.completion_dialogue(_cyan_lesson_outcome,current_room)
	dialogue["messages"] = dialogue["messages"].slice(_cyan_reaction_index)
	adventure.show_playable_dialogue(_local_dialogue_presentation(dialogue),_language())


func _show_zg_reaction() -> void:
	if current_room != ROOM_ADVENTURE_ZG or _zg_lesson_phase.is_empty() or _zg_lesson_phase == &"complete": return
	_zg_lesson_phase = &"reaction"
	_zg_reaction_offset = _zg_reaction_index
	_advance_after_praise = true
	_save_progress()
	_progress().commit_scene()
	var dialogue := PrologueFourRoomCatalog.completion_dialogue(&"zg_discovered", ROOM_ADVENTURE_ZG)
	dialogue["messages"] = dialogue["messages"].slice(_zg_reaction_index)
	adventure.show_playable_dialogue(_local_dialogue_presentation(dialogue), _language())


func _show_order_reaction() -> void:
	if current_room != ROOM_ADVENTURE_YZ or _order_lesson_phase.is_empty() or _order_lesson_phase == &"complete": return
	_order_lesson_phase = &"reaction"
	_order_reaction_offset = _order_reaction_index
	_advance_after_praise = true
	_save_progress()
	_progress().commit_scene()
	var dialogue := PrologueFourRoomCatalog.causality_completion_dialogue()
	dialogue["messages"] = dialogue["messages"].slice(_order_reaction_index)
	adventure.show_playable_dialogue(_local_dialogue_presentation(dialogue), _language())


func _on_playable_dialogue_finished() -> void:
	if _workshop_reply_active:
		_workshop_reply_active = false
		_progress().set_story_flag(&"prologue.workshop_astarim_spoken")
		_progress().commit_scene()
	if _workshop_intro_active:
		_workshop_intro_active = false
		_progress().set_story_flag(&"prologue.workshop_introduction_complete")
		_progress().commit_scene()
	if not _advance_after_praise:
		return
	if current_room == ROOM_ADVENTURE_CYAN:
		_cyan_lesson_phase = &"complete"
		_save_progress()
		_progress().commit_scene()
	elif current_room == ROOM_ADVENTURE_ZG and _zg_lesson_phase == &"reaction":
		_zg_lesson_phase = &"complete"
		_zg_result_presentation.clear()
		_save_progress()
		_progress().commit_scene()
	elif current_room == ROOM_ADVENTURE_YZ and _order_lesson_phase == &"reaction":
		_order_lesson_phase = &"complete"
		_order_result_presentation.clear()
		_save_progress()
		_progress().commit_scene()
	_advance_after_praise = false
	_show_room.call_deferred(current_room + 1)


func _on_adventure_transition(_transition_id: StringName) -> void:
	if current_room == ROOM_EPILOGUE:
		if not legacy_acquired:
			return
		_finish_prologue()
		return
	if current_room == ROOM_ADVENTURE_YZ and _audio != null:
		_audio.play_music(&"prologue.mood.salt_winds_warning", 0.3)
		adventure.set_input_suspended(true)
		await get_tree().create_timer(0.9).timeout
		adventure.set_input_suspended(false)
	_show_room(current_room + 1)


func _is_arena_room(room_index: int) -> bool:
	return room_index in [ROOM_ARENA_CYAN, ROOM_ARENA_ZG, ROOM_ARENA_TRIO, ROOM_ASTARIM_BOSS]


func _arena_config(room_index: int) -> Dictionary:
	return ARENA_CATALOG.profile(room_index)


func _start_arena(room_index: int) -> void:
	player.z_index = 1 if room_index == ROOM_ASTARIM_BOSS else 0
	var config := _arena_config(room_index)
	var geometry: Dictionary = config.get("geometry", {})
	arena.configure_geometry(geometry.get("arena_rect", Arena.ARENA_RECT), bool(geometry.get("draw_guides", true)))
	resonance_field.configure_geometry(geometry)
	player.movement_bounds = geometry.get("player_bounds", PlayerController.ARENA_RECT)
	player.dash_movement_bounds = geometry.get("dash_bounds", Rect2())
	adventure.leave_playable_scene()
	adventure.visible = false
	arena.visible = true
	_arena_hud_layer.visible = true
	_arena_active = true
	_arena_exit_open = false
	_arena_short_launches = 0
	_arena_cascade_steps = 0
	_arena_placements = 0
	_arena_resonances.clear()
	_selected_slot = 0
	_volley_was_down = false
	_volley_requires_release = Input.is_action_pressed("resonator_volley")
	_volley_cooldown = 0.0
	_enemy_volley_index = 0
	_arena_metronome.reset()
	_directional_aim_active = false
	_clear_arena_entities()
	resonance_field.clear_field()
	resonance_field.set_placement_limit(3)
	var player_spawn: Vector2 = config.get("player_spawn", ARENA_CATALOG.BASE_PLAYER_SPAWN)
	var safe_start_rect: Rect2 = config.get("safe_start_rect", Rect2())
	assert(safe_start_rect.has_point(player_spawn), "Arena spawn must be inside its safe start area")
	player.reset_for_encounter(player_spawn)
	player.controls_enabled = false
	player.dash_enabled = true
	player.crossbar_enabled = bool(config.get("crossbar", false))
	_arena_ability_hud.set_crossbar_help(room_index == ROOM_ASTARIM_BOSS)
	arena.set_background(String(config.get("background", "blue_guides")))
	var exit_config: Dictionary = config.get("exit", {})
	_exit_gate.set_passage_active(exit_config.get("mode", &"") == &"gate")
	_exit_gate.configure(exit_config.get("rect", ARENA_EXIT_RECT))
	_exit_gate.set_open(false)
	if room_index != ROOM_ASTARIM_BOSS and _progress().is_tutorial_completed(StringName("prologue.room.%d" % room_index)):
		_arena_exit_open = true
		_exit_gate.set_open(true)
		player.controls_enabled = true
		_set_arena_status("Trial complete. The passage at the top is open." if _language() == "en" else "Испытание завершено. Открыт проход сверху.")
		_play_room_music(room_index)
		_update_arena_hud()
		return
	if room_index == ROOM_ASTARIM_BOSS:
		_create_astarim_boss(config.get("boss", {}))
		var objective_key := "objective_text_en" if _language() == "en" else "objective_text"
		_set_arena_status(String(config.get(objective_key, config.get("objective_text", "Последний урок."))))
	else:
		_create_training_target(config.get("target", {}))
		_spawn_purple_opposition(config.get("enemy_sources", []))
		_set_arena_status(String(config.get("objective_text", _arena_instruction(room_index))))
		if room_index in [ROOM_ARENA_ZG, ROOM_ARENA_TRIO] and _language() == "en":
			_set_arena_status(String(config["objective_text_en"]))
		if room_index == ROOM_ARENA_CYAN and _language() == "en":
			_set_arena_status("Place Cyan, find an opening and hit the source with a short volley.")
	_play_room_music(room_index)
	_update_arena_hud()
	var entry := PrologueFourRoomCatalog.scene_dialogue(room_index)
	if room_index == ROOM_ASTARIM_BOSS:
		entry["messages"] = [] if _boss_intro_complete else entry["messages"].slice(_boss_intro_index)
		_boss_intro_offset = _boss_intro_index
	_show_scene_dialogue(entry, &"activate_arena")


func _create_training_target(config: Dictionary) -> void:
	_arena_target = PrologueTrainingTarget.new()
	_arena_target.name = "TrainingTarget"
	_arena_target.position = config.get("position", Vector2(820, 260))
	_arena_target.configure(
		int(config.get("hit_points", 12)),
		ResonatorInstance.new(
			StringName("prologue-target-%d" % current_room),
			0,
			&"tyrian",
			ResonatorInstance.OwnershipState.PLACED,
		),
		-2000 - current_room,
	)
	arena.add_child(_arena_target)
	resonance_field.set_targets([_arena_target])


func _create_astarim_boss(config: Dictionary) -> void:
	_astarim_boss = ASTARIM_BOSS_SCENE.instantiate() as AstyrimBoss
	_astarim_boss.position = config.get("position", Vector2(586, 300))
	_astarim_boss.configure_encounter(config)
	_astarim_boss.player = player
	_astarim_boss.wave_manager = resonance_field
	_astarim_boss.hit_points_changed.connect(_on_boss_hp_changed)
	_astarim_boss.defeat_started.connect(_on_astarim_defeat_started)
	_astarim_boss.defeat_midpoint.connect(_on_astarim_defeat_midpoint)
	_astarim_boss.defeated.connect(_on_astarim_defeated)
	_astarim_boss.pattern_changed.connect(_on_astarim_pattern_changed)
	_astarim_boss.z_index = 1
	arena.add_child(_astarim_boss)
	_astarim_boss.combat_running = false
	resonance_field.set_targets([_astarim_boss])
	_on_boss_hp_changed(_astarim_boss.hit_points, _astarim_boss.max_hit_points)


func _clear_arena_entities(preserve_legacy_pickup: bool = false) -> void:
	if not preserve_legacy_pickup:
		if is_instance_valid(_legacy_pickup):
			_legacy_pickup.queue_free()
		_legacy_pickup = null
	_clear_driven_crossbar()
	if is_instance_valid(_arena_target):
		_arena_target.queue_free()
	_arena_target = null
	if is_instance_valid(_astarim_boss):
		_astarim_boss.queue_free()
	_astarim_boss = null
	for target in _enemy_resonator_targets:
		if is_instance_valid(target):
			target.queue_free()
	_enemy_resonator_targets.clear()
	_enemy_source_states.clear()


func _spawn_purple_opposition(source_configs: Array) -> void:
	for index in range(source_configs.size()):
		var source_config: Dictionary = source_configs[index]
		var source_node: Node2D = _arena_target if StringName(source_config.get("anchor", &"")) == &"target" else null
		var variant := StringName(source_config.get("variant", &"tyrian"))
		var direction := Vector2(source_config.get("direction", Vector2.DOWN))
		if source_node == null:
			var enemy_target := PrologueTrainingTarget.new()
			enemy_target.name = "PurpleOpponent%d" % (index + 1)
			enemy_target.position = source_config.get("position", Vector2.ZERO)
			enemy_target.configure(
				int(source_config.get("hit_points", 8)),
				ResonatorInstance.new(
					StringName("prologue-%s" % source_config.get("id", "violet_%d" % index)),
					0,
					variant,
					ResonatorInstance.OwnershipState.PLACED,
				),
				-2100 - current_room * 10 - index,
				direction.angle(),
			)
			arena.add_child(enemy_target)
			_enemy_resonator_targets.append(enemy_target)
			source_node = enemy_target
		else:
			_arena_target.max_hit_points = int(source_config.get("hit_points", _arena_target.max_hit_points))
			_arena_target.hit_points = _arena_target.max_hit_points
			_arena_target.front_angle = direction.angle()
		_enemy_source_states.append({
			"id": StringName(source_config.get("id", "violet_%d" % index)),
			"node": source_node,
			"next_beat": float(source_config.get("first_beat", 2.0)),
		})
	var damage_targets: Array = [_arena_target]
	damage_targets.append_array(_enemy_resonator_targets)
	resonance_field.set_targets(damage_targets)


func _advance_purple_opposition(delta: float) -> void:
	_arena_metronome.advance(delta)
	var combat_beat := _arena_metronome.beat()
	for index in range(_enemy_source_states.size()):
		var state := _enemy_source_states[index]
		while combat_beat + 0.00001 >= float(state["next_beat"]):
			_fire_purple_source(index, state)
			state["next_beat"] = float(state["next_beat"]) + ResonatorGameplayRules.AUTOMATIC_RESONATOR_VOLLEY_BEATS
		_enemy_source_states[index] = state


func _fire_purple_source(index: int, state: Dictionary) -> void:
	var source_node := state.get("node") as Node2D
	if not is_instance_valid(source_node) or (source_node is PrologueTrainingTarget and not (source_node as PrologueTrainingTarget).active):
		return
	if resonance_field.fire_resonator(source_node as GameplayResonator, &"enemy"):
		_enemy_volley_index += 1


func _restart_current_arena() -> void:
	if _arena_active:
		_start_arena.call_deferred(current_room)


func _place_selected(position: Vector2, angle: float) -> bool:
	var equipped := _equipped_resonators()
	if equipped.is_empty():
		return false
	var instance := equipped[_selected_slot]
	if not resonance_field.place(instance, position, angle):
		return false
	_arena_placements += 1
	_selected_slot = (_selected_slot + 1) % equipped.size()
	if current_room == ROOM_ARENA_TRIO:
		var text: Dictionary = PrologueFourRoomCatalog.trio_order_story()["trio"]["placement_feedback"]["text"]
		_set_arena_feedback(String(text[_language()]))
	else:
		var names: Dictionary = ResonanceCatalog.color_spec(instance.color_index)
		_set_arena_feedback(("%s placed. FIFO updated." % names["en"]) if _language() == "en" else ("%s установлен. FIFO обновлён." % names["ru"]))
	_update_arena_hud()
	return true


func _all_enemy_sources_down() -> bool:
	for state in _enemy_source_states:
		var source_node := state.get("node") as Node2D
		if source_node is PrologueTrainingTarget and (source_node as PrologueTrainingTarget).active:
			return false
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
	elif _volley_cooldown <= 0.0 and resonance_field.fire_volley(true):
		_arena_cascade_steps += 1
		_volley_cooldown += CASCADE_INTERVAL
	_volley_was_down = true


func _collect_resonances() -> void:
	for resonance_id in resonance_field.runtime_snapshot().get("groups_by_type", {}):
		_arena_resonances[StringName(resonance_id)] = true


func _evaluate_arena_completion() -> void:
	if _arena_exit_open or current_room == ROOM_ASTARIM_BOSS:
		return
	var queue := resonance_field.queue_entries()
	var colors := {}
	for entry in queue:
		colors[(entry["instance"] as ResonatorInstance).color_index] = true
	var target_down := _all_enemy_sources_down()
	var passed := false
	match StringName(_arena_config(current_room).get("objective", &"")):
		&"cyan_short_volley":
			passed = colors.has(2) and _arena_short_launches >= 1 and target_down
		&"zg_under_pressure":
			passed = _arena_resonances.has(&"zg") and target_down
		&"full_trio_fifo":
			var conditions := {"colors": colors.has(2) and colors.has(3) and colors.has(4), "placements": _arena_placements >= 4, "short": _arena_short_launches >= 1, "cascade": _arena_cascade_steps >= 1, "zg": _arena_resonances.has(&"zg")}
			passed = target_down and not conditions.values().has(false)
			if not passed:
				_update_trio_remaining(conditions, target_down)
	if passed:
		_arena_exit_open = true
		_exit_gate.set_open(true)
		_progress().mark_tutorial_completed(StringName("prologue.room.%d" % current_room))
		_set_arena_status("Trial complete. The passage at the top is open." if _language() == "en" else "Испытание завершено. Открыт проход сверху.")
		_save_progress()
		_progress().commit_scene()


func _update_trio_remaining(conditions: Dictionary, sources_down: bool) -> void:
	var texts: Dictionary = PrologueFourRoomCatalog.trio_order_story()["trio"]["remaining_context"]
	var remaining := PackedStringArray()
	for fragment in texts["fragments"]:
		if not conditions[fragment["key"]]:
			remaining.append(String(fragment["text"][_language()]).replace("{count}", str(_arena_placements)))
	var template: String = texts["sources_destroyed" if sources_down else "sources_active"][_language()]
	var message := template.replace("{список}", "; ".join(remaining)).replace("{list}", "; ".join(remaining))
	if remaining.is_empty():
		message = template.get_slice(". ", 0) + "."
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null: scene_ui.set_objective(message)


func _on_crossbar_impact(origin: Vector2, direction: Vector2, is_oriented: bool) -> void:
	if not _arena_active:
		return
	_clear_driven_crossbar()
	_driven_crossbar = STEEL_CROSSBAR_DRIVEN_SCENE.instantiate() as SteelCrossbarDriven
	arena.add_child(_driven_crossbar)
	_driven_crossbar.setup(origin, direction, is_oriented)
	resonance_field.deploy_prying_tool(origin, is_oriented)
	if _audio != null:
		_audio.play_2d(
			&"crossbar.install.charged" if is_oriented else &"crossbar.install.quick",
			origin,
		)


func _on_crossbar_action_started(_animation_name: StringName) -> void:
	_clear_driven_crossbar()


func _clear_driven_crossbar() -> void:
	if is_instance_valid(_driven_crossbar):
		_driven_crossbar.visible = false
		_driven_crossbar.queue_free()
	_driven_crossbar = null


func _on_boss_hp_changed(current: int, maximum: int) -> void:
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.set_boss_health("АСТАРИМ", current, maximum)


func _on_player_hit_points_changed(current: int) -> void:
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.set_player_health(current, 30)


func _on_astarim_defeat_started(_boss) -> void:
	_set_arena_status("Astyrim is defeated. His waves are fading." if _language() == "en" else "Астарим побеждён. Его волны затихают.")
	resonance_field.hold_result_presentation()
	player.controls_enabled = false
	if _audio != null:
		_audio.play_music(&"prologue.mood.last_tide", 1.2)


func _on_astarim_defeat_midpoint(boss) -> void:
	if current_room != ROOM_ASTARIM_BOSS or not _arena_active:
		return
	_legacy_death_position = boss.global_position
	_spawn_legacy_pickup()


func _on_astarim_pattern_changed(phase: StringName, _cycle: int) -> void:
	var messages := {
		&"reposition": ["Астарим переходит на другой фланг. Подготовьте свои приборы.", "Astyrim moves to the other flank. Prepare your devices."],
		&"placement": ["Астарим ставит тройку перед собой. Залп ещё не начался.", "Astyrim places three devices ahead of him. The volley has not begun."],
		&"windup": ["Приборы готовы. Отойдите от тройки перед залпом.", "Devices ready. Move away from the trio before the volley."],
		&"volley": ["Три Фиолетовых залпа. Уклонитесь или ответьте из просвета.", "Three Violet volleys. Dodge or counter from an opening."],
		&"recovery": ["Пауза Астарима: его приборы молчат. Ответьте своим залпом.", "Astyrim pauses: his devices are silent. Answer with your own volley."],
	}
	_set_arena_status(String(messages[phase][0 if _language() == "ru" else 1]))


func _on_astarim_defeated(boss) -> void:
	if current_room != ROOM_ASTARIM_BOSS or not _arena_active: return
	_legacy_death_position = boss.global_position
	_legacy_player_position = player.global_position
	_legacy_phase = &"loss"
	_legacy_dialogue_index = 0
	_legacy_pickup_collected = false
	_legacy_pickup_armed = false
	_arena_active = false
	_progress().set_story_flag(&"prologue.astarim_dead")
	_save_progress()
	_progress().commit_scene()
	_show_legacy_pickup_arena.call_deferred()


func _arena_instruction(room_index: int) -> String:
	match room_index:
		ROOM_ARENA_CYAN: return "Поставьте Голубой по Чертежу, уклонитесь от Фиолетового фронта и сделайте короткий запуск."
		ROOM_ARENA_ZG: return "Воспроизведите Резонанс Зелёного и Голубого под давлением Фиолетовых фронтов."
		ROOM_ARENA_TRIO: return "Поставьте Голубой, Зелёный и Жёлтый; используйте короткий залп, каскад, Резонанс и Ковырялку."
		_: return ""


func _equipped_resonators() -> Array[ResonatorInstance]:
	if current_room >= ROOM_LEGACY_BLUEPRINT and violet_legacy_acquired:
		return _ordered_by_blueprint(permanent_resonators)
	if not cyan_acquired and current_room <= ROOM_BLUEPRINT_CYAN:
		return []
	return _ordered_by_blueprint(_available_blueprint_resonators())


func _ordered_by_blueprint(available: Array[ResonatorInstance]) -> Array[ResonatorInstance]:
	var by_id := {}
	for instance in available:
		by_id[instance.resonator_instance_id] = instance
	var ordered: Array[ResonatorInstance] = []
	var vertices: Array = _progress().snapshot(&"blueprint.layout").get("vertex_instance_ids", [])
	for value in vertices:
		var instance_id := StringName(value)
		if by_id.has(instance_id):
			ordered.append(by_id[instance_id])
	if current_room == ROOM_ADVENTURE_YZ:
		return ordered
	for instance in available:
		if not ordered.has(instance):
			ordered.append(instance)
	return ordered


func _show_tutorial_if_needed(room_index: int) -> void:
	var config := PrologueTutorialCatalog.for_room(room_index)
	if config.is_empty():
		return
	var arena_profile := _arena_config(room_index)
	if not arena_profile.is_empty():
		config["id"] = String(arena_profile.get("tutorial_id", config.get("id", "")))
	var tutorial_id := StringName(config.get("id", ""))
	if _progress().is_tutorial_completed(tutorial_id):
		return
	_tutorial_overlay.show_card.call_deferred(config, _language())


func _on_tutorial_finished(tutorial_id: String) -> void:
	_progress().mark_tutorial_completed(StringName(tutorial_id))


func _play_room_music(room_index: int) -> void:
	if _audio == null:
		return
	var cue := &"prologue.sea_of_debris.salt_whitened_memory"
	if room_index == ROOM_EPILOGUE and completed:
		cue = &"prologue.mood.celestial_archipelago"
	elif room_index == ROOM_LEGACY_BLUEPRINT:
		cue = &"prologue.mood.last_tide"
	elif _is_blueprint_room(room_index) or room_index == ROOM_EPILOGUE:
		cue = &"prologue.mood.salt_and_still_water"
	elif room_index == ROOM_ASTARIM:
		cue = &"prologue.mood.evening_blue"
	elif room_index in [ROOM_ARENA_CYAN, ROOM_ARENA_ZG, ROOM_ARENA_TRIO]:
		cue = &"prologue.sea_of_debris.bleached_coral"
	elif room_index in [ROOM_ADVENTURE_ZG, ROOM_ADVENTURE_YZ]:
		cue = &"prologue.mood.salt_and_stone"
	elif room_index == ROOM_ASTARIM_BOSS:
		cue = &"prologue.mood.salt_wind_resolve"
	_audio.play_music(cue)


func _build_arena_ui() -> void:
	_arena_hud_layer = CanvasLayer.new()
	_arena_hud_layer.name = "PrologueArenaHud"
	_arena_hud_layer.layer = _arena_canvas.layer + 1
	add_child(_arena_hud_layer)
	_arena_ability_hud = AbilityHud.new()
	_arena_ability_hud.name = "AbilityHud"
	_arena_hud_layer.add_child(_arena_ability_hud)
	_arena_hud_layer.visible = false


func _set_arena_status(text: String) -> void:
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		if current_room == ROOM_ARENA_CYAN and _arena_active and not _arena_exit_open:
			text += "  ·  " + PrologueTutorialCatalog.movement_hint(get_node("/root/Settings"), _language(), true)
		scene_ui.set_context(text)


func _refresh_movement_hint() -> void:
	if current_room != ROOM_ARENA_CYAN or not _arena_active or _arena_exit_open: return
	_set_arena_status("Place Cyan, find an opening and hit the source with a short volley." if _language() == "en" else "Поставьте Голубой, найдите просвет и поразите источник коротким залпом.")


func _refresh_arena_language(_language_value: String) -> void:
	if not _arena_active: return
	_configure_scene_ui()
	_update_arena_hud()
	if _arena_exit_open:
		_set_arena_status("Trial complete. The passage at the top is open." if _language() == "en" else "Испытание завершено. Открыт проход сверху.")
	elif current_room == ROOM_ARENA_CYAN:
		_refresh_movement_hint()
	elif current_room == ROOM_ASTARIM_BOSS and is_instance_valid(_astarim_boss) and _astarim_boss._pattern_phase != &"idle":
		_on_astarim_pattern_changed(_astarim_boss._pattern_phase, _astarim_boss._pattern_cycle)
	else:
		var config := _arena_config(current_room)
		_set_arena_status(String(config.get("objective_text_en" if _language() == "en" else "objective_text", _arena_instruction(current_room))))


func _set_arena_feedback(text: String) -> void:
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.show_feedback(text)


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
			"symbol": spec["symbol"],
			"texture": ResonatorVisualCatalog.texture_for_instance(instance),
			"show_sequence": false,
		})
	var cycle_entries: Array[Dictionary] = []
	for instance in _equipped_resonators():
		var spec := ResonanceCatalog.color_spec(instance.color_index)
		cycle_entries.append({
			"resonator_instance_id": instance.resonator_instance_id,
			"color": spec["color"],
			"symbol": spec["symbol"],
			"texture": ResonatorVisualCatalog.texture_for_instance(instance),
		})
	var replacement_id := int(queue_entries[0]["source_id"]) if not queue_entries.is_empty() else -1
	_arena_ability_hud.set_language(_language())
	_arena_ability_hud.set_state(1.0, player.crossbar_enabled, 1.0, not queue_entries.is_empty(), 1.0, true, queue_entries.size(), 3)
	_arena_ability_hud.set_resonator_cycle(cycle_entries, _selected_slot, queue_entries, replacement_id)


func _configure_scene_ui() -> void:
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui == null:
		return
	scene_ui.configure(
		SceneUiContract.prologue_scene_type(current_room),
		SceneUiContract.prologue_scene_id(current_room),
		("CIRCLE" if current_room == ROOM_ADVENTURE_CYAN and _language() == "en" else "ARENA #1 · CYAN" if current_room == ROOM_ARENA_CYAN and _language() == "en" else PrologueFourRoomCatalog.room_title(current_room).to_upper()),
	)
	scene_ui.set_player_health(player.hit_points, 30)


func _language() -> String:
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	return settings.current_language if is_instance_valid(settings) else "ru"


func _progress() -> ProgressState:
	return get_node("/root/Progress") as ProgressState


func _cyan_reaction_event() -> String:
	return "prologue.cyan.completion.pry" if _cyan_lesson_outcome == &"pry_bypass" else "prologue.cyan.completion.wave"

func _store_story_position(key: StringName, event_id: String, index: int) -> void:
	var snapshot := _progress().snapshot(key)
	snapshot["story_revision"] = 6
	snapshot["story_message_id"] = PrologueFourRoomCatalog.message_id(event_id, index)
	if key == &"prologue.cyan_lesson": snapshot["dialogue_message_index"] = index
	_progress().set_snapshot(key, snapshot)

func _save_progress() -> void:
	var progress := _progress()
	progress.set_progress_value(&"prologue.room", current_room)
	progress.set_progress_value(&"prologue.layout_version", PROLOGUE_LAYOUT_VERSION)
	progress.set_progress_value(&"prologue.pry_bypasses", _pry_bypass_count)
	progress.set_snapshot(&"prologue.cyan_lesson",{"outcome":String(_cyan_lesson_outcome),"phase":String(_cyan_lesson_phase),"result_left":_cyan_result_left})
	progress.set_snapshot(&"prologue.zg_lesson",{"phase":String(_zg_lesson_phase),"result_left":_zg_result_left,"reaction_index":_zg_reaction_index,"presentation":_zg_result_presentation})
	progress.set_snapshot(&"prologue.yellow_lesson", {"phase": String(_yellow_lesson_phase), "result_left": _yellow_result_left, "presentation": _yellow_result_presentation})
	progress.set_snapshot(&"prologue.order_lesson", {"phase": String(_order_lesson_phase), "result_left": _order_result_left, "reaction_index": _order_reaction_index, "presentation": _order_result_presentation})
	if current_room == ROOM_ASTARIM_BOSS and _legacy_phase in [&"loss", &"pickup_pending"]:
		_legacy_player_position = player.global_position
	progress.set_snapshot(&"prologue.legacy.presentation", {"phase": String(_legacy_phase), "dialogue_message_index": _legacy_dialogue_index, "grant_notice_shown": _legacy_grant_notice_shown, "death_position": [_legacy_death_position.x,_legacy_death_position.y], "player_position": [_legacy_player_position.x,_legacy_player_position.y], "pickup_collected": _legacy_pickup_collected, "pickup_armed": _legacy_pickup_armed})
	progress.set_snapshot(&"prologue.first_map.presentation", {"phase": String(_first_map_phase), "dialogue_message_index": _first_map_index, "destination_id": String(_first_map_destination)})
	progress.set_snapshot(&"prologue.boss.presentation", {"dialogue_message_index":_boss_intro_index, "complete":_boss_intro_complete})
	_store_story_position(&"prologue.boss.presentation", "prologue.astarim.battle.entry", _boss_intro_index)
	_store_story_position(&"prologue.cyan_lesson", _cyan_reaction_event(), _cyan_reaction_index)
	_store_story_position(&"prologue.zg_lesson", "prologue.zg.completion", _zg_reaction_index)
	_store_story_position(&"prologue.order_lesson", "prologue.order.completion", _order_reaction_index)
	_store_story_position(&"prologue.legacy.presentation", "prologue.legacy.loss" if _legacy_phase == &"loss" else "prologue.legacy.received", _legacy_dialogue_index)
	_store_story_position(&"prologue.first_map.presentation", "prologue.first_map.entry", _first_map_index)
	progress.set_story_flag(&"prologue.yellow_acquired", yellow_acquired)
	progress.set_story_flag(&"prologue.green_acquired", green_acquired)
	progress.set_story_flag(&"prologue.cyan_acquired", cyan_acquired)
	progress.set_story_flag(&"prologue.violet_legacy_acquired", violet_legacy_acquired)
	progress.set_snapshot(&"prologue.world", shared_world_state.serialize())
	progress.set_snapshot(&"blueprint.resonators", _resonator_snapshot(_available_blueprint_resonators()))


func _available_blueprint_resonators() -> Array[ResonatorInstance]:
	if violet_legacy_acquired:
		return permanent_resonators
	var available: Array[ResonatorInstance] = []
	if cyan_acquired:
		available.append(training_resonators[0])
	if green_acquired:
		available.append(training_resonators[1])
	if yellow_acquired:
		available.append(training_resonators[2])
	return available


func _restore_progress() -> void:
	var progress := _progress()
	var stored_room := int(progress.progress_value(&"prologue.room", ROOM_ASTARIM))
	var stored_layout_version := int(progress.progress_value(&"prologue.layout_version", 1))
	if stored_layout_version < PROLOGUE_LAYOUT_VERSION:
		stored_room = _migrate_legacy_room(stored_room, stored_layout_version)
	current_room = clampi(stored_room, ROOM_ASTARIM, ROOM_EPILOGUE)
	_pry_bypass_count = int(progress.progress_value(&"prologue.pry_bypasses", 0))
	var cyan_lesson := progress.snapshot(&"prologue.cyan_lesson")
	_cyan_lesson_outcome = StringName(cyan_lesson.get("outcome",""))
	_cyan_lesson_phase = StringName(cyan_lesson.get("phase",""))
	_cyan_result_left = float(cyan_lesson.get("result_left",0.9))
	_cyan_reaction_index = PrologueFourRoomCatalog.resume_index(cyan_lesson, _cyan_reaction_event(), int(cyan_lesson.get("dialogue_message_index", 0)), "prologue.cyan_lesson") if _cyan_lesson_phase == &"reaction" else 0
	var zg_lesson := progress.snapshot(&"prologue.zg_lesson")
	_zg_lesson_phase = StringName(zg_lesson.get("phase",""))
	_zg_result_left = float(zg_lesson.get("result_left",1.5))
	_zg_reaction_index = PrologueFourRoomCatalog.resume_index(zg_lesson, "prologue.zg.completion", int(zg_lesson.get("reaction_index",0)), "prologue.zg_lesson")
	_zg_result_presentation = zg_lesson.get("presentation",{}).duplicate(true)
	var yellow_lesson := progress.snapshot(&"prologue.yellow_lesson")
	_yellow_lesson_phase = StringName(yellow_lesson.get("phase", ""))
	_yellow_result_left = float(yellow_lesson.get("result_left", 1.2))
	_yellow_result_presentation = yellow_lesson.get("presentation", {}).duplicate(true)
	var order_lesson := progress.snapshot(&"prologue.order_lesson")
	_order_lesson_phase = StringName(order_lesson.get("phase", ""))
	_order_result_left = float(order_lesson.get("result_left", 1.5))
	_order_reaction_index = PrologueFourRoomCatalog.resume_index(order_lesson, "prologue.order.completion", int(order_lesson.get("reaction_index", 0)), "prologue.order_lesson")
	_order_result_presentation = order_lesson.get("presentation", {}).duplicate(true)
	cyan_acquired = progress.story_flag(&"prologue.cyan_acquired") or current_room >= ROOM_BLUEPRINT_CYAN
	green_acquired = progress.story_flag(&"prologue.green_acquired") or current_room >= ROOM_BLUEPRINT_GREEN
	yellow_acquired = progress.story_flag(&"prologue.yellow_acquired") or current_room >= ROOM_BLUEPRINT_YELLOW
	var legacy_presentation := progress.snapshot(&"prologue.legacy.presentation")
	var boss_intro := progress.snapshot(&"prologue.boss.presentation")
	_boss_intro_complete = bool(boss_intro.get("complete", false)) or progress.is_tutorial_completed(&"prologue.arena.astarim")
	_boss_intro_index = PrologueFourRoomCatalog.resume_index(boss_intro, "prologue.astarim.battle.entry", int(boss_intro.get("dialogue_message_index", 0)), "prologue.boss.presentation") if not boss_intro.is_empty() else 0
	_legacy_phase = StringName(legacy_presentation.get("phase", ""))
	if _legacy_phase.is_empty() and progress.story_flag(&"prologue.astarim_dead") and current_room in [ROOM_ASTARIM_BOSS, ROOM_LEGACY_BLUEPRINT]:
		_legacy_phase = &"loss"
	_legacy_dialogue_index = PrologueFourRoomCatalog.resume_index(legacy_presentation, "prologue.legacy.loss" if _legacy_phase == &"loss" else "prologue.legacy.received", int(legacy_presentation.get("dialogue_message_index", 0)), "prologue.legacy.presentation.loss" if _legacy_phase == &"loss" else "prologue.legacy.presentation.received")
	_legacy_grant_notice_shown = bool(legacy_presentation.get("grant_notice_shown", false))
	var death: Array = legacy_presentation.get("death_position", [640,240])
	_legacy_death_position = Vector2(death[0],death[1])
	var last_player: Array = legacy_presentation.get("player_position", [640,560])
	_legacy_player_position = Vector2(last_player[0],last_player[1])
	_legacy_pickup_collected = bool(legacy_presentation.get("pickup_collected", false))
	_legacy_pickup_armed = bool(legacy_presentation.get("pickup_armed", false))
	violet_legacy_acquired = progress.story_flag(&"prologue.violet_legacy_acquired") or _legacy_phase in [&"received", &"blueprint", &"complete"]
	for entry in progress.snapshot(&"player.resonators").get("equipped", []):
		if String(entry.get("instance_id", "")).begins_with("player-violet-"):
			violet_legacy_acquired = true
	if violet_legacy_acquired:
		_legacy_pickup_collected = true
		if current_room == ROOM_ASTARIM_BOSS and progress.story_flag(&"prologue.astarim_dead"):
			current_room = ROOM_LEGACY_BLUEPRINT
		if _legacy_phase in [&"loss", &"pickup_pending"]:
			_legacy_phase = &"blueprint"
			current_room = ROOM_LEGACY_BLUEPRINT
		progress.set_snapshot(&"player.resonators", _resonator_snapshot(permanent_resonators))
	legacy_acquired = progress.story_flag(&"prologue.legacy_acquired")
	var first_map := progress.snapshot(&"prologue.first_map.presentation")
	_first_map_phase = StringName(first_map.get("phase", ""))
	_first_map_index = PrologueFourRoomCatalog.resume_index(first_map, "prologue.first_map.entry", int(first_map.get("dialogue_message_index", 0)), "prologue.first_map.presentation.entry")
	_first_map_destination = StringName(first_map.get("destination_id", ""))
	completed = progress.story_flag(&"prologue.completed")
	if completed: _first_map_phase = &"complete"
	var world_snapshot := progress.snapshot(&"prologue.world")
	if not world_snapshot.is_empty():
		shared_world_state.restore(world_snapshot)
	progress.set_snapshot(&"blueprint.resonators", _resonator_snapshot(_available_blueprint_resonators()))


func _migrate_legacy_room(legacy_room: int, layout_version: int) -> int:
	if layout_version == 2:
		return legacy_room + 1 if legacy_room >= 12 else legacy_room
	if legacy_room <= 4:
		return legacy_room
	if legacy_room <= 7:
		return ROOM_ADVENTURE_ZG
	return clampi(legacy_room - 2, ROOM_ARENA_ZG, ROOM_EPILOGUE)


func _resonator_snapshot(resonators: Array[ResonatorInstance]) -> Dictionary:
	var entries: Array[Dictionary] = []
	for instance in resonators:
		entries.append({"instance_id": instance.resonator_instance_id, "color_index": instance.color_index, "visual_variant_id": instance.visual_variant_id})
	return {"equipped": entries}


func _finish_prologue() -> void:
	if completed: return
	if _first_map_phase != &"selection_accepted" or _first_map_destination != &"rahn_crossing": return
	completed = true
	_first_map_phase = &"complete"
	var progress := _progress()
	_save_progress()
	progress.set_story_flag(&"prologue.completed")
	progress.set_session_location(&"chapter_one", &"bank", &"bank")
	progress.set_progress_value(&"prologue.room", ROOM_EPILOGUE)
	progress.set_snapshot(&"player.resonators", _resonator_snapshot(permanent_resonators))
	progress.set_completion_units(ProgressState.PROLOGUE_COMPLETION_UNITS)
	progress.commit_scene()
	prologue_block_completed.emit()
	prologue_completed.emit()
	if perform_scene_transition:
		_enter_chapter.call_deferred()
	else:
		_show_prologue_ending(true)


func _enter_chapter() -> void:
	if not is_inside_tree(): return
	var settings := get_node("/root/Settings") as SettingsMenu
	settings.require_first_map_destination(false)
	settings.close_document()
	get_tree().change_scene_to_file("res://scenes/Chapter.tscn")


var _ending_layer: CanvasLayer

func _show_prologue_ending(fade: bool) -> void:
	if is_instance_valid(_ending_layer): return
	(get_node("/root/SceneUI") as SceneUiRuntime).hide()
	player.controls_enabled = false
	adventure.set_input_suspended(true)
	var settings := get_node("/root/Settings") as SettingsMenu
	settings.set_menu_button_visible(false)
	_ending_layer = CanvasLayer.new()
	_ending_layer.layer = 1800
	add_child(_ending_layer)
	var black := ColorRect.new()
	black.size = Vector2(1280,720)
	black.color = Color.BLACK
	black.modulate.a = 0.0 if fade else 1.0
	_ending_layer.add_child(black)
	var content := Panel.new()
	content.position = Vector2(204, 160)
	content.size = Vector2(872, 400)
	MenuSkin.mount(content, 18, 194)
	content.modulate.a = 0.0 if fade else 1.0
	black.add_child(content)
	var title := Label.new()
	title.position = Vector2(58, 32)
	title.size = Vector2(756, 150)
	MenuSkin.title(title, 1)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 36)
	title.text = "История продолжается на Фиолетовом диске" if _language() == "ru" else "The story continues on the Violet disc"
	content.add_child(title)
	var menu := Button.new()
	menu.position = Vector2(256, 298 if not fade else 250)
	menu.size = Vector2(360,58)
	menu.text = "В главное меню" if _language() == "ru" else "Main menu"
	menu.add_theme_font_size_override("font_size", 23)
	MenuSkin.button(menu)
	menu.disabled = fade
	menu.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/MainMenu.tscn"))
	content.add_child(menu)
	# Pre-chapter 8.0 profiles resume here without replaying the inheritance.
	if not fade:
		var enter := Button.new()
		enter.name = "ContinueToChapter"
		enter.position = Vector2(256, 222)
		enter.size = Vector2(360,58)
		enter.text = "На Фиолетовый диск" if _language()=="ru" else "To the Violet disc"
		enter.add_theme_font_size_override("font_size",23)
		MenuSkin.button(enter, "primary")
		enter.pressed.connect(_enter_chapter)
		content.add_child(enter)
		enter.grab_focus()
	if fade:
		var tween := create_tween()
		tween.tween_property(black, "modulate:a", 1.0, 0.8)
		tween.tween_property(content, "modulate:a", 1.0, 0.6)
		tween.tween_callback(func() -> void: menu.disabled = false; menu.grab_focus())

func _exit_tree() -> void:
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null: scene_ui.show()
