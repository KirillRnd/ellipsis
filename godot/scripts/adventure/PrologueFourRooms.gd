class_name PrologueFourRooms
extends Node2D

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
const ROOM_EPILOGUE := 12
const ROOM_COUNT := 13
const PROLOGUE_LAYOUT_VERSION := 2

const ARENA_EXIT_RECT := Rect2(1120.0, 250.0, 75.0, 220.0)
const ARENA_EXIT_TRIGGER := Rect2(1090.0, 250.0, 105.0, 220.0)
const CASCADE_INTERVAL := ResonatorGameplayRules.RESONATOR_VOLLEY_INTERVAL
const TUTORIAL_OVERLAY_SCENE := preload("res://scenes/TutorialOverlay.tscn")
const INTERLUDE_OVERLAY_SCENE := preload("res://scenes/InterludeOverlay.tscn")
const ASTARIM_BOSS_SCENE := preload("res://scenes/AstyrimBoss.tscn")
const PURPLE_TYRIAN := preload("res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png")
const PURPLE_LISSAJOUS := preload("res://assets/prologue/resonators/resonator_purple_lissajous_alpha_cropped.png")

@onready var adventure: Adventure = $Adventure
@onready var arena: Arena = $Arena
@onready var resonance_field: ArenaResonanceField = $Arena/ResonanceField
@onready var player: PlayerController = $Arena/Player

@export var perform_scene_transition := true
@export_file("*.tscn") var completion_scene_path := "res://main.tscn"

var current_room := ROOM_ASTARIM
var shared_world_state := AdventureWorldState.new()
var training_resonators: Array[ResonatorInstance] = []
var permanent_resonators: Array[ResonatorInstance] = []
var cyan_acquired := false
var green_acquired := false
var yellow_acquired := false
var legacy_acquired := false
var completed := false

var _selected_slot := 0
var _arena_active := false
var _arena_exit_open := false
var _arena_short_launches := 0
var _arena_cascade_steps := 0
var _arena_resonances: Dictionary = {}
var _volley_was_down := false
var _volley_cooldown := 0.0
var _enemy_volley_left := 0.0
var _enemy_volley_index := 0
var _enemy_resonator_sprites: Array[Sprite2D] = []
var _directional_aim_active := false
var _directional_origin := Vector2.ZERO
var _arena_hud_layer: CanvasLayer
var _arena_ability_hud: AbilityHud
var _room_label: Label
var _status_label: Label
var _target_label: Label
var _boss_hp_bar: ProgressBar
var _boss_hp_label: Label
var _exit_gate: ExitGate
var _arena_target: PrologueTrainingTarget
var _astarim_boss: AstyrimBoss
var _tutorial_overlay: TutorialOverlay
var _scene_dialogue_overlay: InterludeOverlay
var _scene_dialogue_finish_action: StringName = &""
var _pry_bypass_count := 0
var _advance_after_praise := false
var _audio: AudioRuntime


func _ready() -> void:
	_audio = get_node_or_null("/root/Audio") as AudioRuntime
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if is_instance_valid(settings):
		settings.set_menu_button_visible(true)
		settings.document_closed.connect(_on_interface_document_closed)
		settings.blueprint_layout_changed.connect(_on_blueprint_layout_changed)
		settings.debug_scene_navigation_requested.connect(_on_debug_scene_navigation_requested)
	_build_resonator_sets()
	_restore_progress()
	adventure.item_event.connect(_on_adventure_item_event)
	adventure.transition_requested.connect(_on_adventure_transition)
	adventure.playable_dialogue_finished.connect(_on_playable_dialogue_finished)
	resonance_field.player = player
	player.crossbar_drive_impact.connect(_on_crossbar_impact)
	player.died.connect(_restart_current_arena)
	_build_arena_ui()
	_tutorial_overlay = TUTORIAL_OVERLAY_SCENE.instantiate() as TutorialOverlay
	_tutorial_overlay.finished.connect(_on_tutorial_finished)
	add_child(_tutorial_overlay)
	_scene_dialogue_overlay = INTERLUDE_OVERLAY_SCENE.instantiate() as InterludeOverlay
	_scene_dialogue_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_scene_dialogue_overlay.allow_input_over_settings = true
	_scene_dialogue_overlay.finished.connect(_on_scene_dialogue_finished)
	add_child(_scene_dialogue_overlay)
	_scene_dialogue_overlay.layer = 1500
	_exit_gate = preload("res://scenes/ExitGate.tscn").instantiate() as ExitGate
	arena.add_child(_exit_gate)
	_show_room(current_room, false)


func _process(delta: float) -> void:
	if not _arena_active:
		return
	if _scene_dialogue_overlay != null and _scene_dialogue_overlay.is_active():
		return
	_volley_cooldown = maxf(0.0, _volley_cooldown - delta)
	if current_room != ROOM_ASTARIM_BOSS:
		_enemy_volley_left -= delta
		if _enemy_volley_left <= 0.0:
			_fire_purple_opposition()
			_enemy_volley_left += float(_arena_config(current_room).get("enemy_interval", 3.2))
	_advance_volley_input(Input.is_action_pressed("resonator_volley"))
	_collect_resonances()
	_evaluate_arena_completion()
	if _arena_exit_open and ARENA_EXIT_TRIGGER.has_point(player.global_position):
		_show_room(current_room + 1)


func _unhandled_input(event: InputEvent) -> void:
	if not _arena_active or (_tutorial_overlay != null and _tutorial_overlay.is_active()) or (_scene_dialogue_overlay != null and _scene_dialogue_overlay.is_active()):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and _directional_aim_active:
			_directional_aim_active = false
			_set_arena_status("Установка отменена. FIFO не изменён.")
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_RIGHT:
		return
	var equipped := _equipped_resonators()
	if equipped.is_empty():
		return
	var instance := equipped[_selected_slot]
	var directional: bool = String(ResonanceCatalog.color_spec(instance.color_index)["geometry"]) == "line"
	if event.pressed:
		if directional:
			_directional_aim_active = true
			_directional_origin = ResonatorGameplayRules.snap_position(event.position, Arena.ARENA_RECT)
		else:
			_place_selected(event.position, 0.0)
	else:
		if not directional or not _directional_aim_active:
			return
		if not event.canceled:
			var aim: Vector2 = event.position - _directional_origin
			_place_selected(_directional_origin, aim.angle() if aim.length_squared() > 16.0 else 0.0)
		_directional_aim_active = false
	get_viewport().set_input_as_handled()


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


func _show_room(room_index: int, save: bool = true) -> void:
	_dismiss_scene_dialogue()
	_advance_after_praise = false
	current_room = clampi(room_index, ROOM_ASTARIM, ROOM_EPILOGUE)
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
	room_changed.emit(current_room)
	if save or _is_blueprint_room(current_room):
		_save_progress()
	if current_room == ROOM_EPILOGUE and _progress().story_flag(&"prologue.astarim_dead") and not legacy_acquired:
		_show_astarim_map_scene()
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
	var config := PrologueFourRoomCatalog.room(current_room)
	adventure.configure_playable_scene(config, _equipped_resonators(), shared_world_state)
	_play_room_music(current_room)
	var dialogue: Dictionary = config.get("entry_dialogue", {}).duplicate(true)
	if current_room == ROOM_ADVENTURE_ZG and _pry_bypass_count > 0:
		dialogue.get_or_add("messages", []).append({
			"speaker": {"ru": "АСТАРИМ", "en": "ASTYRIM"}, "voice": &"astarim",
			"text": {"ru": "Я учёл длину твоей Ковырялки. Эту мишень металлом не достать.", "en": "I accounted for the reach of your Prying Tool. Metal cannot reach this target."},
		})
	if not dialogue.is_empty():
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
		settings.require_blueprint_instances([required_id], required_vertex)
		settings.open_blueprint()
	_show_scene_dialogue(PrologueFourRoomCatalog.scene_dialogue(current_room))


func _show_astarim_map_scene() -> void:
	_clear_arena_entities()
	_arena_active = false
	player.controls_enabled = false
	resonance_field.clear_field()
	arena.visible = false
	_arena_hud_layer.visible = false
	adventure.leave_playable_scene()
	adventure.visible = false
	_play_room_music(ROOM_EPILOGUE)
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if is_instance_valid(settings):
		settings.unlock_map()
		settings.require_map_target(true)
		settings.open_map()
	_show_scene_dialogue(PrologueFourRoomCatalog.scene_dialogue(ROOM_EPILOGUE))


func _on_interface_document_closed(document_id: StringName) -> void:
	if document_id == &"blueprint" and _is_blueprint_room(current_room):
		_show_room(current_room + 1)
	elif document_id == &"blueprint" and current_room == ROOM_ADVENTURE_YZ:
		adventure.set_equipped_resonators(_equipped_resonators())
		adventure._set_status("Чертёж изменён. Новый порядок применяется немедленно.")
	elif document_id == &"map" and current_room == ROOM_EPILOGUE and _progress().story_flag(&"prologue.astarim_dead") and not legacy_acquired:
		_acquire_astarim_legacy(false)
		_finish_prologue()


func _on_debug_scene_navigation_requested(direction: int) -> void:
	if direction == 0:
		return
	if _tutorial_overlay != null and _tutorial_overlay.is_active():
		_tutorial_overlay.close_card()
	_show_room(current_room + signi(direction))


func _show_scene_dialogue(dialogue: Dictionary, finish_action: StringName = &"") -> void:
	_scene_dialogue_finish_action = finish_action
	if dialogue.is_empty():
		_on_scene_dialogue_finished()
		return
	_scene_dialogue_overlay.show_interlude(dialogue, _language())


func _dismiss_scene_dialogue() -> void:
	if _scene_dialogue_overlay == null or not _scene_dialogue_overlay.is_active():
		return
	_scene_dialogue_finish_action = &""
	while _scene_dialogue_overlay.is_active():
		_scene_dialogue_overlay.advance()


func _on_scene_dialogue_finished() -> void:
	var action := _scene_dialogue_finish_action
	_scene_dialogue_finish_action = &""
	if action == &"activate_arena":
		player.controls_enabled = true
		if is_instance_valid(_astarim_boss):
			_astarim_boss.combat_running = true
		_show_tutorial_if_needed(current_room)


func _on_blueprint_layout_changed(_vertex_instance_ids: Array[StringName]) -> void:
	if current_room in [ROOM_ADVENTURE_CYAN, ROOM_ADVENTURE_ZG, ROOM_ADVENTURE_YELLOW, ROOM_ADVENTURE_YZ, ROOM_EPILOGUE]:
		adventure.set_equipped_resonators(_equipped_resonators())


func _is_blueprint_room(room_index: int) -> bool:
	return room_index in [ROOM_BLUEPRINT_CYAN, ROOM_BLUEPRINT_GREEN, ROOM_BLUEPRINT_YELLOW]


func _show_entry_dialogue(dialogue: Dictionary) -> void:
	adventure.show_playable_dialogue(dialogue, _language())


func _on_adventure_item_event(event_id: StringName, _item_id: StringName, payload: Dictionary) -> void:
	match event_id:
		&"dialogue_requested":
			adventure.show_playable_dialogue(payload.get("dialogue", {}), _language())
		&"pry_bypass":
			_pry_bypass_count += 1
			_complete_adventure_lesson(&"pry_bypass")
		&"cyan_solved", &"yellow_solved":
			_complete_adventure_lesson(event_id)
		&"zg_discovered":
			if _audio != null:
				_audio.play_music(&"prologue.mood.celestial_archipelago")
			_complete_adventure_lesson(event_id)
		&"yz_discovered":
			if _audio != null:
				_audio.play_music(&"prologue.mood.salt_and_still_water")
			_complete_adventure_lesson(event_id)
		&"legacy_acquired":
			_acquire_astarim_legacy(true)
	_save_progress()


func _acquire_astarim_legacy(open_blueprint_afterward: bool) -> void:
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
	_progress().set_snapshot(&"blueprint.layout", {"vertex_instance_ids": [&"", &"", &""]})
	if open_blueprint_afterward and is_instance_valid(settings):
		settings.require_blueprint_instances([
			&"player-violet-tyrian", &"player-violet-lissajous", &"player-violet-third",
		])
		settings.open_blueprint.call_deferred()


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


func _on_playable_dialogue_finished() -> void:
	if not _advance_after_praise:
		return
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
	match room_index:
		ROOM_ARENA_CYAN:
			return {"target_hp": 8, "background": "prologue_training", "crossbar": false, "enemy_count": 1, "enemy_interval": 3.4}
		ROOM_ARENA_ZG:
			return {"target_hp": 18, "background": "prologue_training", "crossbar": false, "enemy_count": 2, "enemy_interval": 2.6}
		ROOM_ARENA_TRIO:
			return {"target_hp": 28, "background": "prologue_training", "crossbar": true, "enemy_count": 2, "enemy_interval": 2.2}
		ROOM_ASTARIM_BOSS:
			return {"background": "prologue_astarim_ship", "crossbar": true}
		_:
			return {}


func _start_arena(room_index: int) -> void:
	adventure.leave_playable_scene()
	adventure.visible = false
	arena.visible = true
	_arena_hud_layer.visible = true
	_arena_active = true
	_arena_exit_open = false
	_arena_short_launches = 0
	_arena_cascade_steps = 0
	_arena_resonances.clear()
	_selected_slot = 0
	_volley_was_down = Input.is_action_pressed("resonator_volley")
	_volley_cooldown = 0.0
	_enemy_volley_left = 1.2
	_enemy_volley_index = 0
	_directional_aim_active = false
	_clear_arena_entities()
	resonance_field.clear_field()
	resonance_field.set_placement_limit(3)
	player.reset_for_encounter(Vector2(220, 560))
	player.controls_enabled = false
	player.dash_enabled = true
	player.crossbar_enabled = bool(_arena_config(room_index).get("crossbar", false))
	arena.set_background(String(_arena_config(room_index).get("background", "blue_guides")))
	_exit_gate.configure(ARENA_EXIT_RECT)
	_exit_gate.set_open(false)
	_room_label.text = "МОРЕ ОБЛОМКОВ · %s · %d/%d" % [PrologueFourRoomCatalog.room_title(room_index), room_index + 1, ROOM_COUNT]
	_boss_hp_bar.visible = room_index == ROOM_ASTARIM_BOSS
	_boss_hp_label.visible = room_index == ROOM_ASTARIM_BOSS
	_target_label.visible = room_index != ROOM_ASTARIM_BOSS
	if room_index == ROOM_ASTARIM_BOSS:
		_create_astarim_boss()
		_set_arena_status("Последний урок.")
	else:
		_create_training_target(int(_arena_config(room_index).get("target_hp", 12)))
		_spawn_purple_opposition(maxi(0, int(_arena_config(room_index).get("enemy_count", 1)) - 1))
		_set_arena_status(_arena_instruction(room_index))
	_play_room_music(room_index)
	_update_arena_hud()
	_show_scene_dialogue(PrologueFourRoomCatalog.scene_dialogue(room_index), &"activate_arena")


func _create_training_target(hit_points: int) -> void:
	_arena_target = PrologueTrainingTarget.new()
	_arena_target.name = "TrainingTarget"
	_arena_target.position = Vector2(820, 260)
	_arena_target.configure(hit_points, PURPLE_TYRIAN)
	_arena_target.hit_points_changed.connect(_on_target_hp_changed)
	arena.add_child(_arena_target)
	resonance_field.set_targets([_arena_target])
	_on_target_hp_changed(_arena_target.hit_points, _arena_target.max_hit_points)


func _create_astarim_boss() -> void:
	_astarim_boss = ASTARIM_BOSS_SCENE.instantiate() as AstyrimBoss
	_astarim_boss.position = Vector2(640, 220)
	_astarim_boss.player = player
	_astarim_boss.wave_manager = resonance_field
	_astarim_boss.hit_points_changed.connect(_on_boss_hp_changed)
	_astarim_boss.defeat_started.connect(_on_astarim_defeat_started)
	_astarim_boss.defeated.connect(_on_astarim_defeated)
	arena.add_child(_astarim_boss)
	_astarim_boss.combat_running = false
	resonance_field.set_targets([_astarim_boss])
	_on_boss_hp_changed(_astarim_boss.hit_points, _astarim_boss.max_hit_points)


func _clear_arena_entities() -> void:
	if is_instance_valid(_arena_target):
		_arena_target.queue_free()
	_arena_target = null
	if is_instance_valid(_astarim_boss):
		_astarim_boss.queue_free()
	_astarim_boss = null
	for sprite in _enemy_resonator_sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	_enemy_resonator_sprites.clear()


func _spawn_purple_opposition(extra_count: int) -> void:
	var positions := [Vector2(930, 470), Vector2(520, 170)]
	for index in range(extra_count):
		var sprite := Sprite2D.new()
		sprite.name = "PurpleOpponent%d" % (index + 2)
		sprite.texture = PURPLE_LISSAJOUS if index % 2 == 0 else PURPLE_TYRIAN
		sprite.position = positions[index % positions.size()]
		sprite.scale = Vector2.ONE * ResonatorVisualCatalog.scale_for_keypoint_span(sprite.texture, 96.0)
		sprite.offset = -(ResonatorVisualCatalog.anchor_px(sprite.texture) - sprite.texture.get_size() * 0.5)
		arena.add_child(sprite)
		_enemy_resonator_sprites.append(sprite)


func _fire_purple_opposition() -> void:
	var origins: Array[Vector2] = []
	if is_instance_valid(_arena_target) and _arena_target.active:
		origins.append(_arena_target.global_position)
	for sprite in _enemy_resonator_sprites:
		if is_instance_valid(sprite):
			origins.append(sprite.global_position)
	for index in range(origins.size()):
		var origin := origins[index]
		resonance_field.fire_external(0, origin, StringName("prologue-purple-%d-%d" % [current_room, index]), 0.0, &"enemy")
		if _audio != null:
			_audio.play_2d(&"wave.launch.purple", origin)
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
	_selected_slot = (_selected_slot + 1) % equipped.size()
	_set_arena_status("%s установлен. FIFO обновлён." % ResonanceCatalog.color_spec(instance.color_index)["ru"])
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
	var target_down := not is_instance_valid(_arena_target) or not _arena_target.active
	var passed := false
	match current_room:
		ROOM_ARENA_CYAN:
			passed = colors.has(2) and _arena_short_launches >= 1 and target_down
		ROOM_ARENA_ZG:
			passed = _arena_resonances.has(&"zg") and target_down
		ROOM_ARENA_TRIO:
			passed = colors.has(2) and colors.has(3) and colors.has(4) and _arena_short_launches >= 1 and _arena_cascade_steps >= 1 and _arena_resonances.has(&"zg") and target_down
	if passed:
		_arena_exit_open = true
		_exit_gate.set_open(true)
		_progress().mark_tutorial_completed(StringName("prologue.room.%d" % current_room))
		_set_arena_status("Испытание завершено. Открыт проход справа.")


func _on_crossbar_impact(origin: Vector2, _direction: Vector2, is_oriented: bool) -> void:
	if _arena_active:
		resonance_field.deploy_prying_tool(origin, is_oriented)


func _on_target_hp_changed(current: int, maximum: int) -> void:
	if is_instance_valid(_target_label):
		_target_label.text = "ФИОЛЕТОВЫЙ УЗЕЛ  %d/%d" % [current, maximum]


func _on_boss_hp_changed(current: int, maximum: int) -> void:
	if is_instance_valid(_boss_hp_bar):
		_boss_hp_bar.max_value = maximum
		_boss_hp_bar.value = current
		_boss_hp_bar.tooltip_text = "АСТАРИМ %d/%d" % [current, maximum]
	if is_instance_valid(_boss_hp_label):
		_boss_hp_label.text = "АСТАРИМ  %d/%d" % [current, maximum]


func _on_astarim_defeat_started(_boss) -> void:
	_set_arena_status("Астарим побеждён. Его волны затихают.")
	resonance_field.clear_waves()
	player.controls_enabled = false
	if _audio != null:
		_audio.play_music(&"prologue.mood.last_tide", 1.2)


func _on_astarim_defeated(_boss) -> void:
	_progress().set_story_flag(&"prologue.astarim_dead")
	_show_room.call_deferred(ROOM_EPILOGUE)


func _arena_instruction(room_index: int) -> String:
	match room_index:
		ROOM_ARENA_CYAN: return "Поставьте Голубой по Чертежу, уклонитесь от Фиолетового фронта и сделайте короткий запуск."
		ROOM_ARENA_ZG: return "Воспроизведите Резонанс Зелёного и Голубого под давлением Фиолетовых фронтов."
		ROOM_ARENA_TRIO: return "Поставьте Голубой, Зелёный и Жёлтый; используйте короткий залп, каскад, Резонанс и Ковырялку."
		_: return ""


func _equipped_resonators() -> Array[ResonatorInstance]:
	if current_room == ROOM_EPILOGUE and legacy_acquired:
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
	for instance in available:
		if not ordered.has(instance):
			ordered.append(instance)
	return ordered


func _show_tutorial_if_needed(room_index: int) -> void:
	var config := PrologueTutorialCatalog.for_room(room_index)
	if config.is_empty():
		return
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
	if room_index == ROOM_ASTARIM:
		cue = &"prologue.mood.evening_blue"
	elif room_index in [ROOM_ARENA_CYAN, ROOM_ARENA_ZG, ROOM_ARENA_TRIO]:
		cue = &"prologue.sea_of_debris.bleached_coral"
	elif room_index in [ROOM_ADVENTURE_ZG, ROOM_ADVENTURE_YZ]:
		cue = &"prologue.mood.salt_and_stone"
	elif room_index == ROOM_ASTARIM_BOSS:
		cue = &"prologue.mood.salt_wind_resolve"
	elif room_index == ROOM_EPILOGUE:
		cue = &"prologue.mood.last_tide"
	_audio.play_music(cue)


func _build_arena_ui() -> void:
	_arena_hud_layer = CanvasLayer.new()
	_arena_hud_layer.name = "PrologueArenaHud"
	add_child(_arena_hud_layer)
	_arena_ability_hud = AbilityHud.new()
	_arena_ability_hud.name = "AbilityHud"
	_arena_hud_layer.add_child(_arena_ability_hud)
	var title_backdrop := ColorRect.new()
	title_backdrop.position = Vector2(16, 6)
	title_backdrop.size = Vector2(760, 42)
	title_backdrop.color = Color(0.025, 0.035, 0.055, 0.88)
	title_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_hud_layer.add_child(title_backdrop)
	_room_label = Label.new()
	_room_label.position = Vector2(24, 10)
	_room_label.size = Vector2(730, 34)
	_room_label.add_theme_font_size_override("font_size", 21)
	_arena_hud_layer.add_child(_room_label)
	_target_label = Label.new()
	_target_label.position = Vector2(790, 15)
	_target_label.size = Vector2(150, 30)
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_target_label.add_theme_font_size_override("font_size", 18)
	_arena_hud_layer.add_child(_target_label)
	_boss_hp_bar = ProgressBar.new()
	_boss_hp_label = Label.new()
	_boss_hp_bar.position = Vector2(430, 52)
	_boss_hp_bar.size = Vector2(420, 20)
	_boss_hp_bar.show_percentage = false
	_boss_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var boss_bar_background := StyleBoxFlat.new()
	boss_bar_background.bg_color = Color(0.035, 0.018, 0.050, 0.94)
	boss_bar_background.border_color = Color(0.62, 0.42, 0.78, 0.94)
	boss_bar_background.set_border_width_all(2)
	var boss_bar_fill := StyleBoxFlat.new()
	boss_bar_fill.bg_color = Color(0.52, 0.22, 0.78, 0.96)
	boss_bar_fill.border_color = Color(0.82, 0.58, 1.0, 0.96)
	boss_bar_fill.set_border_width_all(1)
	_boss_hp_bar.add_theme_stylebox_override("background", boss_bar_background)
	_boss_hp_bar.add_theme_stylebox_override("fill", boss_bar_fill)
	_arena_hud_layer.add_child(_boss_hp_bar)
	_boss_hp_label.position = _boss_hp_bar.position
	_boss_hp_label.size = _boss_hp_bar.size
	_boss_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_hp_label.add_theme_font_size_override("font_size", 14)
	_boss_hp_label.add_theme_color_override("font_color", Color("f3e7ff"))
	_boss_hp_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.01, 0.03, 0.95))
	_boss_hp_label.add_theme_constant_override("shadow_offset_x", 1)
	_boss_hp_label.add_theme_constant_override("shadow_offset_y", 1)
	_boss_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_hud_layer.add_child(_boss_hp_label)
	var status_backdrop := ColorRect.new()
	status_backdrop.position = Vector2(18, 666)
	status_backdrop.size = Vector2(930, 46)
	status_backdrop.color = Color(0.025, 0.035, 0.055, 0.88)
	status_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_hud_layer.add_child(status_backdrop)
	_status_label = Label.new()
	_status_label.position = Vector2(32, 673)
	_status_label.size = Vector2(900, 36)
	_status_label.add_theme_font_size_override("font_size", 16)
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


func _language() -> String:
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	return settings.current_language if is_instance_valid(settings) else "ru"


func _progress() -> ProgressState:
	return get_node("/root/Progress") as ProgressState


func _save_progress() -> void:
	var progress := _progress()
	progress.set_progress_value(&"prologue.room", current_room)
	progress.set_progress_value(&"prologue.layout_version", PROLOGUE_LAYOUT_VERSION)
	progress.set_progress_value(&"prologue.pry_bypasses", _pry_bypass_count)
	progress.set_story_flag(&"prologue.yellow_acquired", yellow_acquired)
	progress.set_story_flag(&"prologue.green_acquired", green_acquired)
	progress.set_story_flag(&"prologue.cyan_acquired", cyan_acquired)
	progress.set_snapshot(&"prologue.world", shared_world_state.serialize())
	progress.set_snapshot(&"blueprint.resonators", _resonator_snapshot(_available_blueprint_resonators()))


func _available_blueprint_resonators() -> Array[ResonatorInstance]:
	if legacy_acquired:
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
	if int(progress.progress_value(&"prologue.layout_version", 1)) < PROLOGUE_LAYOUT_VERSION:
		stored_room = _migrate_legacy_room(stored_room)
	current_room = clampi(stored_room, ROOM_ASTARIM, ROOM_EPILOGUE)
	_pry_bypass_count = int(progress.progress_value(&"prologue.pry_bypasses", 0))
	cyan_acquired = progress.story_flag(&"prologue.cyan_acquired") or current_room >= ROOM_BLUEPRINT_CYAN
	green_acquired = progress.story_flag(&"prologue.green_acquired") or current_room >= ROOM_BLUEPRINT_GREEN
	yellow_acquired = progress.story_flag(&"prologue.yellow_acquired") or current_room >= ROOM_BLUEPRINT_YELLOW
	legacy_acquired = progress.story_flag(&"prologue.legacy_acquired")
	var world_snapshot := progress.snapshot(&"prologue.world")
	if not world_snapshot.is_empty():
		shared_world_state.restore(world_snapshot)
	progress.set_snapshot(&"blueprint.resonators", _resonator_snapshot(_available_blueprint_resonators()))


func _migrate_legacy_room(legacy_room: int) -> int:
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
	completed = true
	var progress := _progress()
	progress.set_story_flag(&"prologue.completed")
	progress.set_progress_value(&"prologue.room", ROOM_EPILOGUE)
	progress.set_snapshot(&"player.resonators", _resonator_snapshot(permanent_resonators))
	prologue_block_completed.emit()
	prologue_completed.emit()
	if perform_scene_transition and not completion_scene_path.is_empty():
		get_tree().change_scene_to_file.call_deferred(completion_scene_path)
