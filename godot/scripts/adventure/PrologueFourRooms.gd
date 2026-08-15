class_name PrologueFourRooms
extends Node2D

signal room_changed(room_index: int)
signal prologue_block_completed
signal prologue_completed

const ROOM_ASTARIM := 0
const ROOM_BLUEPRINT := 1
const ROOM_ARENA_YELLOW := 2
const ROOM_ADVENTURE_YELLOW := 3
const ROOM_GREEN := 4
const ROOM_ARENA_YELLOW_GREEN := 5
const ROOM_ADVENTURE_YZ := 6
const ROOM_ARENA_YZ := 7
const ROOM_CYAN := 8
const ROOM_ARENA_TRIO := 9
const ROOM_ADVENTURE_ZG := 10
const ROOM_ARENA_EXAM := 11
const ROOM_PREFINAL := 12
const ROOM_ASTARIM_BOSS := 13
const ROOM_EPILOGUE := 14
const ROOM_COUNT := 15

const ARENA_EXIT_RECT := Rect2(1120.0, 250.0, 75.0, 220.0)
const ARENA_EXIT_TRIGGER := Rect2(1090.0, 250.0, 105.0, 220.0)
const CASCADE_INTERVAL := ResonatorGameplayRules.RESONATOR_VOLLEY_INTERVAL
const TUTORIAL_OVERLAY_SCENE := preload("res://scenes/TutorialOverlay.tscn")
const ASTARIM_BOSS_SCENE := preload("res://scenes/AstyrimBoss.tscn")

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
var training_set_acquired := false
var green_acquired := false
var cyan_acquired := false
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
var _hazard_left := 1.5
var _hazard_index := 0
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
var _pry_bypass_count := 0
var _audio: AudioRuntime


func _ready() -> void:
	_audio = get_node_or_null("/root/Audio") as AudioRuntime
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if is_instance_valid(settings):
		settings.set_menu_button_visible(true)
	_build_resonator_sets()
	_restore_progress()
	adventure.item_event.connect(_on_adventure_item_event)
	adventure.transition_requested.connect(_on_adventure_transition)
	resonance_field.player = player
	player.crossbar_drive_impact.connect(_on_crossbar_impact)
	player.died.connect(_restart_current_arena)
	_build_arena_ui()
	_tutorial_overlay = TUTORIAL_OVERLAY_SCENE.instantiate() as TutorialOverlay
	_tutorial_overlay.finished.connect(_on_tutorial_finished)
	add_child(_tutorial_overlay)
	_exit_gate = preload("res://scenes/ExitGate.tscn").instantiate() as ExitGate
	arena.add_child(_exit_gate)
	_show_room(current_room, false)


func _process(delta: float) -> void:
	if not _arena_active:
		return
	_volley_cooldown = maxf(0.0, _volley_cooldown - delta)
	_hazard_left -= delta
	if current_room != ROOM_ASTARIM_BOSS and _hazard_left <= 0.0:
		_fire_training_hazard()
		_hazard_left += _arena_config(current_room).get("hazard_interval", 2.5)
	_advance_volley_input(Input.is_action_pressed("resonator_volley"))
	_collect_resonances()
	_evaluate_arena_completion()
	if _arena_exit_open and ARENA_EXIT_TRIGGER.has_point(player.global_position):
		_show_room(current_room + 1)
	_update_arena_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not _arena_active or (_tutorial_overlay != null and _tutorial_overlay.is_active()):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_3:
			_selected_slot = clampi(event.keycode - KEY_1, 0, _equipped_resonators().size() - 1)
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
		ResonatorInstance.new(&"prologue-yellow-helios", 4, &"helios", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"prologue-yellow-ring", 4, &"ring", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"prologue-yellow-fork", 4, &"fork", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"prologue-green-celtic", 3, &"celtic", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"prologue-cyan-babylon", 2, &"babylon", ResonatorInstance.OwnershipState.BLUEPRINT),
	]
	permanent_resonators = [
		ResonatorInstance.new(&"player-violet-tyrian", 0, &"tyrian", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"player-violet-lissajous", 0, &"lissajous", ResonatorInstance.OwnershipState.BLUEPRINT),
		ResonatorInstance.new(&"player-violet-third", 0, &"violet-sibling-3", ResonatorInstance.OwnershipState.BLUEPRINT),
	]


func _show_room(room_index: int, save: bool = true) -> void:
	current_room = clampi(room_index, ROOM_ASTARIM, ROOM_EPILOGUE)
	if current_room >= ROOM_BLUEPRINT:
		var settings := get_node_or_null("/root/Settings") as SettingsMenu
		if is_instance_valid(settings):
			settings.unlock_blueprint()
	room_changed.emit(current_room)
	if save:
		_save_progress()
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
	if current_room == ROOM_ADVENTURE_YZ and _pry_bypass_count > 0:
		dialogue.get_or_add("messages", []).append({
			"speaker": {"ru": "АСТАРИМ", "en": "ASTARIM"}, "voice": &"irvel",
			"text": {"ru": "Я учёл длину твоей Ковырялки. Эту мишень металлом не достать.", "en": "I accounted for the reach of your Prying Tool. Metal cannot reach this target."},
		})
	if not dialogue.is_empty():
		_show_entry_dialogue.call_deferred(dialogue)


func _show_entry_dialogue(dialogue: Dictionary) -> void:
	adventure.show_playable_dialogue(dialogue, _language())


func _on_adventure_item_event(event_id: StringName, _item_id: StringName, payload: Dictionary) -> void:
	match event_id:
		&"dialogue_requested":
			adventure.show_playable_dialogue(payload.get("dialogue", {}), _language())
		&"yellow_acquired":
			training_set_acquired = true
			adventure.set_equipped_resonators(_equipped_resonators())
		&"green_acquired":
			green_acquired = true
			adventure.set_equipped_resonators(_equipped_resonators())
		&"cyan_acquired":
			cyan_acquired = true
			adventure.set_equipped_resonators(_equipped_resonators())
		&"pry_bypass":
			_pry_bypass_count += 1
		&"legacy_acquired":
			legacy_acquired = true
			adventure.set_equipped_resonators(_equipped_resonators())
			var settings := get_node_or_null("/root/Settings") as SettingsMenu
			if is_instance_valid(settings):
				settings.unlock_map()
			_progress().set_story_flag(&"prologue.legacy_acquired")
			_progress().set_snapshot(&"player.resonators", _resonator_snapshot(permanent_resonators))
	_save_progress()


func _on_adventure_transition(_transition_id: StringName) -> void:
	if current_room == ROOM_BLUEPRINT and not training_set_acquired:
		return
	if current_room == ROOM_GREEN and not green_acquired:
		return
	if current_room == ROOM_CYAN and not cyan_acquired:
		return
	if current_room == ROOM_EPILOGUE:
		if not legacy_acquired:
			return
		_finish_prologue()
		return
	_show_room(current_room + 1)


func _is_arena_room(room_index: int) -> bool:
	return room_index in [ROOM_ARENA_YELLOW, ROOM_ARENA_YELLOW_GREEN, ROOM_ARENA_YZ, ROOM_ARENA_TRIO, ROOM_ARENA_EXAM, ROOM_ASTARIM_BOSS]


func _arena_config(room_index: int) -> Dictionary:
	match room_index:
		ROOM_ARENA_YELLOW:
			return {"target_hp": 8, "hazard_interval": 3.0, "background": "blue_guides", "crossbar": false}
		ROOM_ARENA_YELLOW_GREEN:
			return {"target_hp": 14, "hazard_interval": 2.75, "background": "blue_guides", "crossbar": false}
		ROOM_ARENA_YZ:
			return {"target_hp": 18, "hazard_interval": 2.4, "background": "red_fault", "crossbar": false}
		ROOM_ARENA_TRIO:
			return {"target_hp": 18, "hazard_interval": 2.25, "background": "blue_guides", "crossbar": false}
		ROOM_ARENA_EXAM:
			return {"target_hp": 28, "hazard_interval": 1.85, "background": "red_fault", "crossbar": true}
		ROOM_ASTARIM_BOSS:
			return {"background": "gold_boss", "crossbar": true}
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
	_hazard_left = 1.35
	_hazard_index = 0
	_directional_aim_active = false
	_clear_arena_entities()
	resonance_field.clear_field()
	resonance_field.set_placement_limit(3)
	player.reset_for_encounter(Vector2(220, 560))
	player.controls_enabled = true
	player.dash_enabled = true
	player.crossbar_enabled = bool(_arena_config(room_index).get("crossbar", false))
	arena.set_background(String(_arena_config(room_index).get("background", "blue_guides")))
	_exit_gate.configure(ARENA_EXIT_RECT)
	_exit_gate.set_open(false)
	_room_label.text = "МОРЕ ОБЛОМКОВ · %s · %d/15" % [PrologueFourRoomCatalog.room_title(room_index), room_index + 1]
	_boss_hp_bar.visible = room_index == ROOM_ASTARIM_BOSS
	_boss_hp_label.visible = room_index == ROOM_ASTARIM_BOSS
	_target_label.visible = room_index != ROOM_ASTARIM_BOSS
	if room_index == ROOM_ASTARIM_BOSS:
		_create_astarim_boss()
		_set_arena_status("Экзамен. Астарим больше не подсказывает.")
	else:
		_create_training_target(int(_arena_config(room_index).get("target_hp", 12)))
		_set_arena_status(_arena_instruction(room_index))
	_play_room_music(room_index)
	_update_arena_hud()
	_show_tutorial_if_needed(room_index)


func _create_training_target(hit_points: int) -> void:
	_arena_target = PrologueTrainingTarget.new()
	_arena_target.name = "TrainingTarget"
	_arena_target.position = Vector2(820, 260)
	_arena_target.configure(hit_points)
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
	_astarim_boss.combat_running = true
	resonance_field.set_targets([_astarim_boss])
	_on_boss_hp_changed(_astarim_boss.hit_points, _astarim_boss.max_hit_points)


func _clear_arena_entities() -> void:
	if is_instance_valid(_arena_target):
		_arena_target.queue_free()
	_arena_target = null
	if is_instance_valid(_astarim_boss):
		_astarim_boss.queue_free()
	_astarim_boss = null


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
		ROOM_ARENA_YELLOW:
			passed = queue.size() == 3 and _arena_short_launches >= 1 and _arena_cascade_steps >= 2
		ROOM_ARENA_YELLOW_GREEN:
			passed = colors.has(4) and colors.has(3) and _arena_short_launches >= 2 and target_down
		ROOM_ARENA_YZ:
			passed = _arena_resonances.has(&"yz") and target_down
		ROOM_ARENA_TRIO:
			passed = colors.has(4) and colors.has(3) and colors.has(2) and _arena_short_launches >= 1 and target_down
		ROOM_ARENA_EXAM:
			passed = colors.has(4) and colors.has(3) and colors.has(2) and _arena_short_launches >= 1 and _arena_cascade_steps >= 1 and (_arena_resonances.has(&"yz") or _arena_resonances.has(&"zg")) and target_down
	if passed:
		_arena_exit_open = true
		_exit_gate.set_open(true)
		_progress().mark_tutorial_completed(StringName("prologue.room.%d" % current_room))
		_set_arena_status("Испытание завершено. Открыт проход справа.")


func _fire_training_hazard() -> void:
	var origins := [Vector2(920, 170), Vector2(940, 520), Vector2(650, 170), Vector2(430, 250)]
	var origin: Vector2 = origins[_hazard_index % origins.size()]
	resonance_field.fire_external(6, origin, StringName("prologue-hazard-%d-%d" % [current_room, _hazard_index]), 0.0, &"enemy")
	_hazard_index += 1


func _on_crossbar_impact(origin: Vector2, _direction: Vector2, is_oriented: bool) -> void:
	if _arena_active:
		resonance_field.deploy_prying_tool(origin, is_oriented)


func _on_target_hp_changed(current: int, maximum: int) -> void:
	if is_instance_valid(_target_label):
		_target_label.text = "МИШЕНЬ  %d/%d" % [current, maximum]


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
		ROOM_ARENA_YELLOW: return "Поставьте три Жёлтых. Сделайте точный залп и не менее двух тактов каскада."
		ROOM_ARENA_YELLOW_GREEN: return "Используйте Жёлтый и Зелёный. Поразите мишень обоими типами фронта."
		ROOM_ARENA_YZ: return "Воспроизведите Ж/З-Резонанс у мишени под давлением опасных фронтов."
		ROOM_ARENA_TRIO: return "Поставьте Жёлтый, Зелёный и Голубой. Победите мишень полной тройкой."
		ROOM_ARENA_EXAM: return "Контрольный бой: три цвета, точный и каскадный запуск, Резонанс, FIFO и Ковырялка."
		_: return ""


func _equipped_resonators() -> Array[ResonatorInstance]:
	if current_room == ROOM_EPILOGUE and legacy_acquired:
		return permanent_resonators
	if not training_set_acquired and current_room <= ROOM_BLUEPRINT:
		return []
	if not green_acquired or current_room <= ROOM_ADVENTURE_YELLOW:
		return [training_resonators[0], training_resonators[1], training_resonators[2]]
	if not cyan_acquired or current_room <= ROOM_ARENA_YZ:
		return [training_resonators[0], training_resonators[3], training_resonators[1]]
	return [training_resonators[0], training_resonators[3], training_resonators[4]]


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
	if room_index in [ROOM_ARENA_YELLOW, ROOM_ARENA_YELLOW_GREEN, ROOM_ARENA_YZ, ROOM_ARENA_TRIO, ROOM_ARENA_EXAM, ROOM_ASTARIM_BOSS]:
		cue = &"prologue.sea_of_debris.bleached_coral"
	elif room_index == ROOM_PREFINAL:
		cue = &"prologue.mood.salt_and_still_water"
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
	_boss_hp_label.position = Vector2(790, 5)
	_boss_hp_label.size = Vector2(150, 24)
	_boss_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_label.add_theme_font_size_override("font_size", 15)
	_boss_hp_label.add_theme_color_override("font_color", Color("d7b3ff"))
	_arena_hud_layer.add_child(_boss_hp_label)
	_boss_hp_bar.position = Vector2(790, 31)
	_boss_hp_bar.size = Vector2(150, 14)
	_boss_hp_bar.show_percentage = false
	var boss_bar_background := StyleBoxFlat.new()
	boss_bar_background.bg_color = Color(0.04, 0.025, 0.06, 0.94)
	boss_bar_background.border_color = Color(0.55, 0.40, 0.72, 0.9)
	boss_bar_background.set_border_width_all(1)
	var boss_bar_fill := StyleBoxFlat.new()
	boss_bar_fill.bg_color = Color(0.52, 0.22, 0.78, 0.96)
	boss_bar_fill.corner_radius_top_left = 3
	boss_bar_fill.corner_radius_top_right = 3
	boss_bar_fill.corner_radius_bottom_left = 3
	boss_bar_fill.corner_radius_bottom_right = 3
	_boss_hp_bar.add_theme_stylebox_override("background", boss_bar_background)
	_boss_hp_bar.add_theme_stylebox_override("fill", boss_bar_fill)
	_arena_hud_layer.add_child(_boss_hp_bar)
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
		queue_entries.append({"source_id": int(entry["source_id"]), "resonator_instance_id": instance.resonator_instance_id, "color": spec["color"], "symbol": spec["symbol"]})
	var replacement_id := int(queue_entries[0]["source_id"]) if queue_entries.size() >= 3 else -1
	_arena_ability_hud.set_language(_language())
	_arena_ability_hud.set_state(1.0, player.crossbar_enabled, 1.0, not queue_entries.is_empty(), 1.0, true, queue_entries.size(), 3)
	_arena_ability_hud.set_resonator_queue(queue_entries, 3, replacement_id)


func _language() -> String:
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	return settings.current_language if is_instance_valid(settings) else "ru"


func _progress() -> ProgressState:
	return get_node("/root/Progress") as ProgressState


func _save_progress() -> void:
	var progress := _progress()
	progress.set_progress_value(&"prologue.room", current_room)
	progress.set_progress_value(&"prologue.pry_bypasses", _pry_bypass_count)
	progress.set_story_flag(&"prologue.yellow_acquired", training_set_acquired)
	progress.set_story_flag(&"prologue.green_acquired", green_acquired)
	progress.set_story_flag(&"prologue.cyan_acquired", cyan_acquired)
	progress.set_snapshot(&"prologue.world", shared_world_state.serialize())
	progress.set_snapshot(&"blueprint.resonators", _resonator_snapshot(_available_blueprint_resonators()))


func _available_blueprint_resonators() -> Array[ResonatorInstance]:
	if legacy_acquired:
		return permanent_resonators
	var available: Array[ResonatorInstance] = []
	if training_set_acquired:
		available.append_array([training_resonators[0], training_resonators[1], training_resonators[2]])
	if green_acquired:
		available.append(training_resonators[3])
	if cyan_acquired:
		available.append(training_resonators[4])
	return available


func _restore_progress() -> void:
	var progress := _progress()
	current_room = clampi(int(progress.progress_value(&"prologue.room", ROOM_ASTARIM)), ROOM_ASTARIM, ROOM_EPILOGUE)
	_pry_bypass_count = int(progress.progress_value(&"prologue.pry_bypasses", 0))
	training_set_acquired = progress.story_flag(&"prologue.yellow_acquired") or current_room > ROOM_BLUEPRINT
	green_acquired = progress.story_flag(&"prologue.green_acquired") or current_room > ROOM_GREEN
	cyan_acquired = progress.story_flag(&"prologue.cyan_acquired") or current_room > ROOM_CYAN
	legacy_acquired = progress.story_flag(&"prologue.legacy_acquired")
	var world_snapshot := progress.snapshot(&"prologue.world")
	if not world_snapshot.is_empty():
		shared_world_state.restore(world_snapshot)
	progress.set_snapshot(&"blueprint.resonators", _resonator_snapshot(_available_blueprint_resonators()))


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
