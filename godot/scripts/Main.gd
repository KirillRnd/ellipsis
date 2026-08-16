extends Node2D

const DUNGEON_ID := "old_sluice_mvp"
const DEFAULT_BATTLE_LENGTH := 90.0
const DEFAULT_GAME_SPEED := 0.333333
const DEFAULT_KILLS_TO_WIN := 3
const DEFAULT_NEXT_EMITTER_DELAY := 2.0
const HUD_TOP_Y := 8.0
const HUD_SECOND_Y := 34.0
const HUD_BOTTOM_Y := 674.0
const HUD_TIMER_RECT := Rect2(Vector2(24, HUD_TOP_Y), Vector2(330, 28))
const HUD_CENTER_LABEL_RECT := Rect2(Vector2(360, HUD_TOP_Y), Vector2(560, 36))
const HUD_CONTROLS_RECT := Rect2(Vector2(70, HUD_BOTTOM_Y), Vector2(1140, 40))
const ENCOUNTER_CATALOG := preload("res://scripts/EncounterCatalog.gd")
const BLUE_BEACON_SCRIPT := preload("res://scripts/BlueBeacon.gd")
const WAVE_EMITTER_SCENE := preload("res://scenes/WaveEmitter.tscn")
const EXIT_GATE_SCENE := preload("res://scenes/ExitGate.tscn")
const STEEL_CROSSBAR_DRIVEN_SCENE := preload("res://scenes/SteelCrossbarDriven.tscn")
const RAHN_BOSS_SCENE := preload("res://scenes/RahnBoss.tscn")
const INTERLUDE_CATALOG := preload("res://scripts/InterludeCatalog.gd")
const TUTORIAL_OVERLAY_SCENE := preload("res://scenes/TutorialOverlay.tscn")
const TUTORIAL_CATALOG := preload("res://scripts/TutorialCatalog.gd")
const ABILITY_HUD_SCRIPT := preload("res://scripts/AbilityHud.gd")
const PICKUP_TEXTURE := preload("res://assets/items/pickup_white_glow.png")
const DEFAULT_RESONATOR_PLACE_RANGE := 190.0
const RESONATOR_PLACE_COOLDOWN := ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN
const RESONATOR_VOLLEY_INTERVAL := ResonatorGameplayRules.RESONATOR_VOLLEY_INTERVAL
const MAX_ACTIVE_RESONATORS := ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT
const MUSIC_DIALOGUE := &"dialogue"
const MUSIC_ROOMS := &"rooms"
const MUSIC_RAHN_DIALOGUE := &"rahn_dialogue"
const MUSIC_RAHN_BATTLE := &"rahn_battle"
const MUSIC_DEMO_CLEAR := &"demo_clear"
const RAHN_DEFEAT_MUSIC_FADE_SECONDS := 1.25
const RAHN_INTERLUDE_ID := "rahn_meeting"
const PICKUP_VISUAL_HEIGHT := 64.0
const DEFAULT_LANGUAGE := "ru"
const SUPPORTED_LANGUAGES := ["ru", "en"]
const UI_TEXT := {
	"blue_source": {"en": "BLUE SOURCE", "ru": "СИНИЙ ИСТОЧНИК"},
	"controls": {"en": "WASD move | Space dash | E Prying Tool | RMB resonator | LMB volley | Esc menu", "ru": "WASD ходьба | Space рывок | E Ковырялка | ПКМ резонатор | ЛКМ залп | Esc меню"},
	"counter_ready": {"en": "COUNTER READY", "ru": "КОНТРВОЛНА ГОТОВА"},
	"resonator_volley": {"en": "RESONATOR VOLLEY", "ru": "ЗАЛП РЕЗОНАТОРА"},
	"danger_node": {"en": "DANGER NODE", "ru": "ОПАСНЫЙ УЗЕЛ"},
	"defeat": {"en": "DEFEAT", "ru": "ПОРАЖЕНИЕ"},
	"demo_clear": {"en": "DEMO CLEAR", "ru": "ДЕМО ПРОЙДЕНО"},
	"exit_open": {"en": "EXIT OPEN", "ru": "ВЫХОД ОТКРЫТ"},
	"hp": {"en": "HP %d/30", "ru": "HP %d/30"},
	"reach_exit": {"en": "REACH THE EXIT", "ru": "ДОЙДИ ДО ВЫХОДА"},
	"hint_popup_footer": {"en": "Move, click, or wait to close", "ru": "Двигайся, кликни или подожди, чтобы закрыть"},
	"recharging": {"en": "RECHARGING", "ru": "ПЕРЕЗАРЯДКА"},
	"resonator_pickup": {"en": "RESONATOR ACQUIRED", "ru": "РЕЗОНАТОР ПОЛУЧЕН"},
	"second_resonator_pickup": {"en": "SECOND RESONATOR ACQUIRED", "ru": "ВТОРОЙ РЕЗОНАТОР ПОЛУЧЕН"},
	"resonator_set": {"en": "RESONATOR SET", "ru": "РЕЗОНАТОР ПОСТАВЛЕН"},
	"steel_crossbar_pickup": {"en": "STEEL CROSSBAR ACQUIRED", "ru": "СТАЛЬНАЯ ПОПЕРЕЧИНА ПОЛУЧЕНА"},
	"room_clear_timer": {"en": "ROOM %d/%d  KILLS %d/%d", "ru": "КОМ %d/%d  ЦЕЛИ %d/%d"},
	"room_boss_timer": {"en": "ROOM %d/%d  TIME %05.1f", "ru": "КОМ %d/%d  ВРЕМЯ %05.1f"},
	"room_route_timer": {"en": "ROOM %d/%d  TIME %05.1f  EXIT", "ru": "КОМ %d/%d  ВРЕМЯ %05.1f  ВЫХОД"},
	"room_timer": {"en": "ROOM %d/%d  TIME %05.1f  KILLS %d/%d", "ru": "КОМ %d/%d  ВРЕМЯ %05.1f  ЦЕЛИ %d/%d"},
	"safe_lane": {"en": "SAFE LANE", "ru": "БЕЗОПАСНЫЙ ПРОХОД"},
	"survive": {"en": "SURVIVE", "ru": "ВЫЖИВАЙ"},
	"target_down": {"en": "TARGET DOWN", "ru": "ЦЕЛЬ УНИЧТОЖЕНА"},
}

@onready var adventure: Adventure = $Adventure
@onready var arena: Arena = $Arena
@onready var player = $Arena/Player
@onready var resonance_field: ArenaResonanceField = $Arena/ResonanceField
@onready var _audio: AudioRuntime = get_node_or_null("/root/Audio") as AudioRuntime
@onready var _settings = get_node_or_null("/root/Settings")

var _state := "combat"
var _elapsed := 0.0
var _kills := 0
var _next_emitter_index := 1
var _encounter_index := 0
var _restart_was_down := false
var _next_room_was_down := false
var _previous_room_was_down := false
var _language_was_down := false
var _language := DEFAULT_LANGUAGE
var _resonator_place_was_down := false
var _resonator_place_cooldown := 0.0
var _resonator_volley_was_down := false
var _resonator_volley_active := false
var _resonator_volley_cooldown := 0.0
var _dungeon_sequence: Array[String] = []
var _current_encounter := {}
var _scheduled_active_times: Array = []
var _blue_beacon
var _blue_beacon_wave_config := {}
var _battle_length := DEFAULT_BATTLE_LENGTH
var _kills_to_win := DEFAULT_KILLS_TO_WIN
var _next_emitter_delay := DEFAULT_NEXT_EMITTER_DELAY
var _resonator_place_range := DEFAULT_RESONATOR_PLACE_RANGE
var _resonator_limit := MAX_ACTIVE_RESONATORS
var _objective := "defeat_emitters"
var _dash_available := true
var _crossbar_available := true
var _resonator_available := true
var _emitters: Array = []
var _equipped_resonators: Array[ResonatorInstance] = []
var _next_resonator_selection := 0
var _driven_crossbar: SteelCrossbarDriven
var _rahn_boss: RahnBoss
var _exit_unlocked := false
var _exit_trigger_rect := Rect2()
var _exit_door_rect := Rect2()
var _exit_gate: ExitGate
var _pickup_items: Array = []
var _timer_label: Label
var _hp_label: Label
var _status_label: Label
var _hint_label: Label
var _boss_hp_bar: ProgressBar
var _boss_hp_label: Label
var _shown_interludes := {}
var _tutorial_overlay: TutorialOverlay
var _shown_tutorials := {}
var _ability_hud: AbilityHud
var _pending_encounter_index := -1


func _ready() -> void:
	if is_instance_valid(_settings):
		_settings.set_menu_button_visible(true)
		_language = _settings.current_language
		_settings.language_changed.connect(_on_settings_language_changed)
	resonance_field.player = player
	player.crossbar_action_started.connect(_on_player_crossbar_action_started)
	player.crossbar_drive_impact.connect(_on_player_crossbar_drive_impact)
	player.hit_points_changed.connect(_on_player_hit_points_changed)
	player.defeat_started.connect(_on_player_defeat_started)
	player.died.connect(_on_player_died)
	resonance_field.danger_changed.connect(_on_danger_changed)

	_create_exit_door_visual()
	_create_ui()
	adventure.presentation_finished.connect(_on_interlude_finished)
	_create_tutorial_overlay()
	_restore_progress_equipment()

	_dungeon_sequence = ENCOUNTER_CATALOG.get_dungeon_sequence(DUNGEON_ID)
	_load_encounter(0)


func _load_encounter(index: int, skip_interlude: bool = false) -> void:
	if not skip_interlude and _try_start_interlude(index):
		return
	_clear_current_encounter()
	_encounter_index = clampi(index, 0, max(0, _dungeon_sequence.size() - 1))
	var encounter_id := _dungeon_sequence[_encounter_index]
	_current_encounter = ENCOUNTER_CATALOG.get_encounter(encounter_id)
	_apply_encounter_settings(_current_encounter)

	_elapsed = 0.0
	_kills = 0
	_next_emitter_index = 1
	_state = "combat"
	_show_gameplay_entity(false)
	_exit_unlocked = _objective == "reach_exit"
	player.dash_enabled = _dash_available
	arena.set_background(_current_encounter.get("arena_background", "red_fault"))
	_set_exit_gate_open(_exit_unlocked)

	_create_emitters(_current_encounter.get("emitters", []))
	_scheduled_active_times.clear()
	for i in range(_emitters.size()):
		var emitter = _emitters[i]
		emitter.wave_manager = resonance_field
		_scheduled_active_times.append(emitter.active_at)
		emitter.defeated.connect(_on_emitter_defeated)

	_create_boss(_current_encounter.get("boss", {}))
	_sync_resonance_targets()
	if _audio != null:
		_audio.play_music(MUSIC_RAHN_BATTLE if is_instance_valid(_rahn_boss) else MUSIC_ROOMS)
	_create_blue_beacon(_current_encounter.get("blue_beacon", {}))
	_create_pickups(_current_encounter.get("pickups", []))
	_update_ui()
	_try_show_tutorial(TUTORIAL_CATALOG.get_room_entry(_encounter_index))


func _try_start_interlude(index: int) -> bool:
	var config: Dictionary = INTERLUDE_CATALOG.get_for_room(index)
	if config.is_empty():
		return false
	var interlude_id: String = config.get("id", "")
	if interlude_id.is_empty() or _shown_interludes.has(interlude_id):
		return false
	_shown_interludes[interlude_id] = true
	_pending_encounter_index = index
	_clear_current_encounter()
	_state = "interlude"
	_show_gameplay_entity(true)
	if _audio != null:
		_audio.play_music(
			MUSIC_RAHN_DIALOGUE if interlude_id == RAHN_INTERLUDE_ID else MUSIC_DIALOGUE
		)
	_exit_unlocked = false
	player.controls_enabled = false
	player.velocity = Vector2.ZERO
	_set_exit_gate_open(false)
	adventure.show_presentation(config, _language)
	return true


func _show_gameplay_entity(show_adventure: bool) -> void:
	adventure.visible = show_adventure
	arena.visible = not show_adventure


func _create_tutorial_overlay() -> void:
	_tutorial_overlay = TUTORIAL_OVERLAY_SCENE.instantiate()
	add_child(_tutorial_overlay)


func _try_show_tutorial(config: Dictionary) -> bool:
	var progress := get_node_or_null("/root/Progress") as ProgressState
	if is_instance_valid(progress) and progress.story_flag(&"prologue.completed"):
		return false
	if config.is_empty():
		return false
	var tutorial_id: String = config.get("id", "")
	if tutorial_id.is_empty() or _shown_tutorials.has(tutorial_id):
		return false
	_shown_tutorials[tutorial_id] = true
	_tutorial_overlay.show_card(config, _language)
	return true


func _on_interlude_finished() -> void:
	var next_index := _pending_encounter_index
	_pending_encounter_index = -1
	if next_index < 0:
		return
	_load_encounter(next_index, true)


func _clear_current_encounter() -> void:
	for emitter in _emitters:
		if is_instance_valid(emitter):
			emitter.queue_free()
	_emitters.clear()

	if is_instance_valid(_rahn_boss):
		_rahn_boss.queue_free()
	_rahn_boss = null
	_set_boss_hp_visible(false)

	if is_instance_valid(_blue_beacon):
		_blue_beacon.queue_free()
	_blue_beacon = null
	_blue_beacon_wave_config = {}

	resonance_field.clear_field()
	_next_resonator_selection = 0

	_clear_driven_crossbar()

	resonance_field.clear_waves()

	for pickup in _pickup_items:
		var visual = pickup.get("visual")
		if is_instance_valid(visual):
			visual.queue_free()
	_pickup_items.clear()


func _apply_encounter_settings(encounter: Dictionary) -> void:
	Engine.time_scale = encounter.get("game_speed", DEFAULT_GAME_SPEED)
	_battle_length = encounter.get("battle_length", DEFAULT_BATTLE_LENGTH)
	_kills_to_win = encounter.get("kills_to_win", DEFAULT_KILLS_TO_WIN)
	_next_emitter_delay = encounter.get("next_emitter_delay", DEFAULT_NEXT_EMITTER_DELAY)
	_resonator_place_range = encounter.get("resonator_place_range", DEFAULT_RESONATOR_PLACE_RANGE)
	_resonator_limit = clampi(
		encounter.get("resonator_limit", MAX_ACTIVE_RESONATORS),
		1,
		ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT
	)
	var progress := get_node_or_null("/root/Progress") as ProgressState
	var post_prologue := is_instance_valid(progress) and progress.story_flag(&"prologue.completed")
	if post_prologue:
		_resonator_limit = ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT
	_ensure_equipped_resonators(_resonator_limit)
	resonance_field.set_placement_limit(_resonator_limit)
	_resonator_place_was_down = Input.is_action_pressed("place_resonator")
	_resonator_place_cooldown = 0.0
	_resonator_volley_was_down = Input.is_action_pressed("resonator_volley")
	_resonator_volley_active = false
	_resonator_volley_cooldown = 0.0
	_objective = encounter.get("objective", "defeat_emitters")
	_dash_available = encounter.get("dash_enabled", true)
	_crossbar_available = encounter.get("crossbar_enabled", true)
	_resonator_available = encounter.get("resonator_enabled", true)
	if post_prologue:
		_dash_available = true
		_crossbar_available = true
		_resonator_available = true
	player.reset_for_encounter(encounter.get("player_position", player.global_position))
	player.dash_enabled = _dash_available
	player.crossbar_enabled = _crossbar_available

	var exit_config: Dictionary = encounter.get("exit", {})
	_exit_door_rect = exit_config.get("door_rect", Rect2())
	_exit_trigger_rect = exit_config.get("trigger_rect", Rect2())


func _create_emitters(emitter_configs: Array) -> void:
	for emitter_config in emitter_configs:
		var emitter = WAVE_EMITTER_SCENE.instantiate()
		emitter.name = emitter_config.get("name", "WaveEmitter")
		emitter.global_position = emitter_config.get("position", Vector2.ZERO)
		emitter.wave_kind = emitter_config.get("wave_kind", emitter.wave_kind)
		emitter.visual_kind = emitter_config.get("visual_kind", emitter.visual_kind)
		emitter.interval = emitter_config.get("interval", emitter.interval)
		emitter.initial_delay = emitter_config.get("initial_delay", emitter.initial_delay)
		emitter.active_at = emitter_config.get("active_at", emitter.active_at)
		emitter.max_hit_points = emitter_config.get("max_hit_points", emitter.max_hit_points)
		emitter.wave_config = emitter_config.get("wave", {})
		emitter.damage_mode = emitter_config.get("damage_mode", emitter.damage_mode)
		arena.add_child(emitter)
		_emitters.append(emitter)


func _create_boss(config: Dictionary) -> void:
	if config.is_empty():
		_set_boss_hp_visible(false)
		return
	_rahn_boss = RAHN_BOSS_SCENE.instantiate()
	_rahn_boss.name = config.get("name", "RahnBoss")
	_rahn_boss.global_position = config.get("position", Vector2(640.0, 190.0))
	_rahn_boss.max_hit_points = config.get("max_hit_points", _rahn_boss.max_hit_points)
	_rahn_boss.move_speed = config.get("move_speed", _rahn_boss.move_speed)
	_rahn_boss.volley_interval = config.get("volley_interval", _rahn_boss.volley_interval)
	_rahn_boss.reposition_interval = config.get(
		"reposition_interval",
		_rahn_boss.reposition_interval
	)
	_rahn_boss.player = player
	_rahn_boss.wave_manager = resonance_field
	_rahn_boss.hit_points_changed.connect(_on_boss_hit_points_changed)
	_rahn_boss.defeat_started.connect(_on_rahn_defeat_started)
	_rahn_boss.defeated.connect(_on_rahn_defeated)
	arena.add_child(_rahn_boss)
	_on_boss_hit_points_changed(_rahn_boss.hit_points, _rahn_boss.max_hit_points)
	_set_boss_hp_visible(true)


func _on_player_crossbar_drive_impact(
	origin: Vector2,
	direction: Vector2,
	is_oriented: bool,
) -> void:
	_clear_driven_crossbar()
	_driven_crossbar = STEEL_CROSSBAR_DRIVEN_SCENE.instantiate()
	arena.add_child(_driven_crossbar)
	_driven_crossbar.setup(origin, direction, is_oriented)
	resonance_field.deploy_prying_tool(origin, is_oriented)
	if _audio != null:
		_audio.play_2d(
			&"crossbar.install.charged" if is_oriented else &"crossbar.install.quick",
			origin,
		)


func _on_player_crossbar_action_started(_animation_name: StringName) -> void:
	_clear_driven_crossbar()


func _clear_driven_crossbar() -> void:
	if is_instance_valid(_driven_crossbar):
		_driven_crossbar.visible = false
		_driven_crossbar.queue_free()
	_driven_crossbar = null


func _create_pickups(pickup_configs: Array) -> void:
	for pickup_config in pickup_configs:
		var position: Vector2 = pickup_config.get("position", Vector2.ZERO)
		var size := Vector2(36, 36)
		var visual := Sprite2D.new()
		visual.name = pickup_config.get("name", "Pickup")
		visual.texture = PICKUP_TEXTURE
		visual.global_position = position
		var visual_scale := PICKUP_VISUAL_HEIGHT / float(PICKUP_TEXTURE.get_height())
		visual.scale = Vector2.ONE * visual_scale
		visual.z_index = 5
		arena.add_child(visual)
		_pickup_items.append({
			"kind": pickup_config.get("kind", ""),
			"rect": Rect2(position - size * 0.75, size * 1.5),
			"visual": visual,
		})


func _update_pickups() -> void:
	for i in range(_pickup_items.size() - 1, -1, -1):
		var pickup: Dictionary = _pickup_items[i]
		var rect: Rect2 = pickup.get("rect", Rect2())
		if not rect.has_point(player.global_position):
			continue
		_apply_pickup(pickup.get("kind", ""))
		var visual = pickup.get("visual")
		if is_instance_valid(visual):
			visual.queue_free()
		_pickup_items.remove_at(i)


func _apply_pickup(kind: String) -> void:
	if kind == "resonator":
		_resonator_available = true
		_status_label.text = _t("resonator_pickup")
	elif kind == "resonator_capacity":
		_resonator_limit = mini(MAX_ACTIVE_RESONATORS, maxi(2, _resonator_limit + 1))
		_ensure_equipped_resonators(_resonator_limit)
		resonance_field.set_placement_limit(_resonator_limit)
		_status_label.text = _t("second_resonator_pickup")
	elif kind == "steel_crossbar":
		_crossbar_available = true
		player.crossbar_enabled = true
		_status_label.text = _t("steel_crossbar_pickup")
	_try_show_tutorial(TUTORIAL_CATALOG.get_pickup(kind))


func _process(delta: float) -> void:
	_handle_restart()
	_handle_debug_room_navigation()
	_handle_language_toggle()
	if _state == "room_clear":
		_update_emitters(false)
		_update_blue_beacon(false)
		_handle_room_exit()
		_update_ui()
		return
	if _state != "combat":
		_update_emitters(false)
		_update_blue_beacon(false)
		return

	_elapsed += delta
	_resonator_place_cooldown = maxf(0.0, _resonator_place_cooldown - delta)
	_resonator_volley_cooldown = maxf(0.0, _resonator_volley_cooldown - delta)
	player.dash_enabled = _dash_available
	player.crossbar_enabled = _crossbar_available
	_update_emitters(true)
	_update_blue_beacon(true)
	_update_pickups()
	_handle_resonator_input()
	if _objective == "reach_exit":
		_handle_room_exit()
	_update_ui()


func _handle_restart() -> void:
	var restart_down := Input.is_key_pressed(KEY_R)
	if restart_down and not _restart_was_down:
		_load_encounter(_encounter_index)
	_restart_was_down = restart_down


func _handle_debug_room_navigation() -> void:
	var next_down := Input.is_key_pressed(KEY_N)
	if next_down and not _next_room_was_down and _encounter_index + 1 < _dungeon_sequence.size():
		_load_encounter(_encounter_index + 1)
	_next_room_was_down = next_down

	var previous_down := Input.is_key_pressed(KEY_P)
	if previous_down and not _previous_room_was_down and _encounter_index > 0:
		_load_encounter(_encounter_index - 1)
	_previous_room_was_down = previous_down


func _handle_language_toggle() -> void:
	var language_down := Input.is_key_pressed(KEY_F2)
	if language_down and not _language_was_down:
		_cycle_language()
	_language_was_down = language_down


func _cycle_language() -> void:
	var current_index := SUPPORTED_LANGUAGES.find(_language)
	if current_index < 0:
		current_index = 0
	var next_language: String = SUPPORTED_LANGUAGES[(current_index + 1) % SUPPORTED_LANGUAGES.size()]
	if is_instance_valid(_settings):
		_settings.set_language(next_language)
	else:
		_on_settings_language_changed(next_language)


func _on_settings_language_changed(language: String) -> void:
	_language = language if language in SUPPORTED_LANGUAGES else DEFAULT_LANGUAGE
	_refresh_visible_text()


func _refresh_visible_text() -> void:
	if is_instance_valid(adventure):
		adventure.set_language(_language)
	if is_instance_valid(_tutorial_overlay):
		_tutorial_overlay.set_language(_language)
	_update_ui()


func _handle_room_exit() -> void:
	if not _exit_unlocked:
		return
	if _exit_trigger_rect.has_point(player.global_position):
		if _encounter_index + 1 < _dungeon_sequence.size():
			_load_encounter(_encounter_index + 1)
		else:
			_set_state("victory")


func _unlock_exit() -> void:
	_state = "room_clear"
	_exit_unlocked = true
	_update_emitters(false)
	_update_blue_beacon(false)
	resonance_field.clear_waves()
	_set_boss_hp_visible(false)
	_set_exit_gate_open(true)
	_status_label.text = _t("exit_open")
	_set_controls_text()


func _create_exit_door_visual() -> void:
	_exit_gate = EXIT_GATE_SCENE.instantiate()
	arena.add_child(_exit_gate)


func _set_exit_gate_open(is_open: bool) -> void:
	if not is_instance_valid(_exit_gate):
		return
	_exit_gate.visible = _exit_door_rect.size.length_squared() > 0.0
	_exit_gate.configure(_exit_door_rect)
	_exit_gate.set_open(is_open)


func _update_emitters(running: bool) -> void:
	for emitter in _emitters:
		emitter.combat_time = _elapsed
		emitter.combat_running = running
	if is_instance_valid(_rahn_boss):
		_rahn_boss.combat_running = running


func _update_blue_beacon(running: bool) -> void:
	if not is_instance_valid(_blue_beacon):
		return
	_blue_beacon.combat_time = _elapsed
	_blue_beacon.combat_running = running


func _create_blue_beacon(config: Dictionary) -> void:
	if config.is_empty():
		return
	_blue_beacon = BLUE_BEACON_SCRIPT.new()
	_blue_beacon.name = config.get("name", "BlueBeacon")
	_blue_beacon.global_position = config.get("position", Vector2.ZERO)
	_blue_beacon.interval = config.get("interval", _blue_beacon.interval)
	_blue_beacon.initial_delay = config.get("initial_delay", _blue_beacon.initial_delay)
	_blue_beacon.active_at = config.get("active_at", _blue_beacon.active_at)
	_blue_beacon_wave_config = config.get("wave", {})
	_blue_beacon.fired_friendly_wave.connect(_on_blue_beacon_fired)
	arena.add_child(_blue_beacon)


func _on_blue_beacon_fired(origin: Vector2) -> void:
	resonance_field.fire_external(1, origin, &"arena-blue-beacon")
	_status_label.text = _t("blue_source")


func _handle_resonator_input() -> void:
	_advance_resonator_place_input(Input.is_action_pressed("place_resonator"))
	_advance_resonator_volley_input(Input.is_action_pressed("resonator_volley"))


func _advance_resonator_place_input(resonator_place_down: bool) -> void:
	if (
		resonator_place_down
		and not _resonator_place_was_down
		and _resonator_available
		and _resonator_place_cooldown <= 0.0
	):
		if _place_resonator(_get_resonator_target_position()):
			_resonator_place_cooldown = RESONATOR_PLACE_COOLDOWN
	_resonator_place_was_down = resonator_place_down


func _advance_resonator_volley_input(resonator_volley_down: bool) -> void:
	if not resonator_volley_down:
		_resonator_volley_active = false
		_resonator_volley_was_down = false
		return

	if not _resonator_volley_was_down:
		_resonator_volley_active = (
			_resonator_volley_cooldown <= 0.0
			and _fire_resonator_volley()
		)
		if _resonator_volley_active:
			_resonator_volley_cooldown = RESONATOR_VOLLEY_INTERVAL
	elif _resonator_volley_active and _resonator_volley_cooldown <= 0.0:
		if _fire_resonator_volley():
			_resonator_volley_cooldown += RESONATOR_VOLLEY_INTERVAL
		else:
			_resonator_volley_active = false

	_resonator_volley_was_down = true


func _fire_resonator_volley() -> bool:
	if not resonance_field.fire_volley():
		return false
	_status_label.text = _t("resonator_volley")
	return true


func _get_resonator_target_position() -> Vector2:
	var target := _get_pointer_world_position()
	var offset: Vector2 = target - player.global_position
	if offset.length() > _resonator_place_range:
		target = player.global_position + offset.normalized() * _resonator_place_range
	return target.clamp(PlayerController.ARENA_RECT.position, PlayerController.ARENA_RECT.end)


func _get_pointer_world_position() -> Vector2:
	var phase_cursor := get_tree().get_first_node_in_group("phase_cursor")
	if is_instance_valid(phase_cursor) and phase_cursor.has_method("get_world_position"):
		return phase_cursor.get_world_position()
	return get_global_mouse_position()


func _place_resonator(target: Vector2) -> bool:
	if _equipped_resonators.is_empty():
		return false
	var available_count := mini(_resonator_limit, _equipped_resonators.size())
	var instance := _equipped_resonators[_next_resonator_selection % available_count]
	_next_resonator_selection = (_next_resonator_selection + 1) % available_count
	if not resonance_field.place(instance, target):
		return false
	if _audio != null:
		_audio.play_2d(&"resonator.place.player", target)
	player.play_action(&"place_resonator", target - player.global_position)
	_status_label.text = _t("resonator_set")
	return true

func _ensure_equipped_resonators(required_count: int) -> void:
	while _equipped_resonators.size() < required_count:
		var number := _equipped_resonators.size() + 1
		_equipped_resonators.append(ResonatorInstance.new(
			StringName("player-violet-%03d" % number),
			0,
			StringName("violet-sibling-%d" % ((number - 1) % 3)),
			ResonatorInstance.OwnershipState.BLUEPRINT
		))


func _restore_progress_equipment() -> void:
	var progress := get_node_or_null("/root/Progress") as ProgressState
	if not is_instance_valid(progress):
		return
	var saved := progress.snapshot(&"player.resonators")
	var entries: Array = saved.get("equipped", [])
	if entries.is_empty():
		return
	_equipped_resonators.clear()
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		_equipped_resonators.append(ResonatorInstance.new(
			StringName(entry.get("instance_id", "")),
			int(entry.get("color_index", 0)),
			StringName(entry.get("visual_variant_id", "violet")),
			ResonatorInstance.OwnershipState.BLUEPRINT
		))


func _sync_resonance_targets() -> void:
	var targets := _emitters.duplicate()
	if is_instance_valid(_rahn_boss):
		targets.append(_rahn_boss)
	resonance_field.set_targets(targets)


func _on_player_hit_points_changed(hit_points: int) -> void:
	if is_instance_valid(_hp_label):
		_hp_label.text = _t("hp") % max(hit_points, 0)


func _on_player_defeat_started() -> void:
	_set_state("defeat_transition")
	_clear_driven_crossbar()
	_resonator_volley_active = false
	_set_boss_hp_visible(false)
	resonance_field.clear_waves()


func _on_player_died() -> void:
	_set_state("defeat")


func _on_emitter_defeated(_emitter) -> void:
	if _state != "combat":
		return
	_kills += 1
	if _objective != "defeat_emitters":
		_update_ui()
		return
	if _kills >= _kills_to_win:
		_unlock_exit()
		return
	_accelerate_next_scheduled_emitter()
	_status_label.text = _t("target_down")
	_update_ui()


func _on_boss_hit_points_changed(current: int, maximum: int) -> void:
	if not is_instance_valid(_boss_hp_bar) or not is_instance_valid(_boss_hp_label):
		return
	_boss_hp_bar.max_value = maximum
	_boss_hp_bar.value = current
	_boss_hp_label.text = "RAHN  %d/%d" % [current, maximum]


func _on_rahn_defeat_started(boss) -> void:
	if boss != _rahn_boss or _state != "combat":
		return
	if _audio != null:
		_audio.stop_music(RAHN_DEFEAT_MUSIC_FADE_SECONDS)


func _on_rahn_defeated(boss) -> void:
	if boss != _rahn_boss or _state != "combat":
		return
	_unlock_exit()


func _accelerate_next_scheduled_emitter() -> void:
	while _next_emitter_index < _emitters.size():
		var next_emitter = _emitters[_next_emitter_index]
		if not is_instance_valid(next_emitter) or next_emitter.is_destroyed():
			_next_emitter_index += 1
			continue
		if _elapsed >= next_emitter.active_at:
			_next_emitter_index += 1
			continue
		next_emitter.active_at = minf(next_emitter.active_at, _elapsed + _next_emitter_delay)
		_next_emitter_index += 1
		return


func _on_danger_changed(danger_value: int) -> void:
	if _state != "combat":
		return
	if danger_value < 0:
		_status_label.text = _t("safe_lane")
	elif danger_value > 1:
		_status_label.text = _t("danger_node")


func _set_state(new_state: String) -> void:
	if _state == new_state:
		return
	_state = new_state
	_set_exit_gate_open(false)
	if _state == "victory":
		_status_label.text = _t("demo_clear")
		if _audio != null:
			_audio.play_music(MUSIC_DEMO_CLEAR)
		_set_controls_text()
	elif _state == "defeat":
		_status_label.text = _t("defeat")
		_set_controls_text()


func _create_ui() -> void:
	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)

	_timer_label = Label.new()
	_timer_label.position = HUD_TIMER_RECT.position
	_timer_label.size = HUD_TIMER_RECT.size
	_timer_label.clip_text = true
	_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_label.add_theme_font_size_override("font_size", 20)
	ui.add_child(_timer_label)

	_hp_label = Label.new()
	_hp_label.position = Vector2(24, HUD_SECOND_Y)
	_hp_label.add_theme_font_size_override("font_size", 18)
	ui.add_child(_hp_label)

	_status_label = Label.new()
	_status_label.position = HUD_CENTER_LABEL_RECT.position
	_status_label.size = HUD_CENTER_LABEL_RECT.size
	_status_label.clip_text = true
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 26)
	ui.add_child(_status_label)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.position = Vector2(430, 52)
	_boss_hp_bar.size = Vector2(420, 20)
	_boss_hp_bar.show_percentage = false
	_boss_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var boss_bar_background := StyleBoxFlat.new()
	boss_bar_background.bg_color = Color(0.025, 0.015, 0.018, 0.92)
	boss_bar_background.border_color = Color(0.55, 0.44, 0.40, 0.92)
	boss_bar_background.set_border_width_all(2)
	_boss_hp_bar.add_theme_stylebox_override("background", boss_bar_background)
	var boss_bar_fill := StyleBoxFlat.new()
	boss_bar_fill.bg_color = Color(0.72, 0.06, 0.10, 0.96)
	boss_bar_fill.border_color = Color(1.0, 0.30, 0.24, 0.95)
	boss_bar_fill.set_border_width_all(1)
	_boss_hp_bar.add_theme_stylebox_override("fill", boss_bar_fill)
	ui.add_child(_boss_hp_bar)

	_boss_hp_label = Label.new()
	_boss_hp_label.position = _boss_hp_bar.position
	_boss_hp_label.size = _boss_hp_bar.size
	_boss_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_hp_label.add_theme_font_size_override("font_size", 14)
	_boss_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_boss_hp_label)
	_set_boss_hp_visible(false)

	_hint_label = Label.new()
	_hint_label.position = HUD_CONTROLS_RECT.position
	_hint_label.size = HUD_CONTROLS_RECT.size
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_font_size_override("font_size", 16)
	ui.add_child(_hint_label)

	_ability_hud = ABILITY_HUD_SCRIPT.new()
	ui.add_child(_ability_hud)

	_on_player_hit_points_changed(player.hit_points)


func _t(key: String) -> String:
	return _localize(UI_TEXT.get(key, key))


func _set_controls_text() -> void:
	if is_instance_valid(_hint_label):
		_hint_label.text = _t("controls")


func _set_boss_hp_visible(is_visible: bool) -> void:
	if is_instance_valid(_boss_hp_bar):
		_boss_hp_bar.visible = is_visible
	if is_instance_valid(_boss_hp_label):
		_boss_hp_label.visible = is_visible


func _localize(value) -> String:
	if typeof(value) == TYPE_DICTIONARY:
		var localized: Dictionary = value
		return str(localized.get(_language, localized.get(DEFAULT_LANGUAGE, localized.get("en", ""))))
	return str(value)


func _update_ui() -> void:
	_update_ability_hud()
	if _state == "room_clear":
		_timer_label.text = _t("room_clear_timer") % [_encounter_index + 1, _dungeon_sequence.size(), _kills, _kills_to_win]
		_status_label.text = _t("exit_open")
		_set_controls_text()
		return

	var time_left := maxf(0.0, _battle_length - _elapsed)
	if _objective == "reach_exit":
		_timer_label.text = _t("room_route_timer") % [
			_encounter_index + 1,
			_dungeon_sequence.size(),
			time_left,
		]
	elif _objective == "defeat_boss":
		_timer_label.text = _t("room_boss_timer") % [
			_encounter_index + 1,
			_dungeon_sequence.size(),
			time_left,
		]
	else:
		_timer_label.text = _t("room_timer") % [
			_encounter_index + 1,
			_dungeon_sequence.size(),
			time_left,
			_kills,
			_kills_to_win,
		]

	if _state == "combat":
		if _objective == "reach_exit":
			_status_label.text = _t("reach_exit")
		elif _resonator_volley_cooldown > 0.0:
			_status_label.text = _t("recharging")
		else:
			_status_label.text = _localize(_current_encounter.get("title", _t("counter_ready"))).to_upper()
		_set_controls_text()


func _update_ability_hud() -> void:
	if not is_instance_valid(_ability_hud):
		return
	var place_readiness := 1.0 - _resonator_place_cooldown / RESONATOR_PLACE_COOLDOWN
	var volley_readiness := 1.0 - _resonator_volley_cooldown / RESONATOR_VOLLEY_INTERVAL
	var in_gameplay := _state in ["combat", "room_clear"]
	_ability_hud.set_language(_language)
	_ability_hud.set_state(
		player.get_crossbar_readiness(),
		in_gameplay and _crossbar_available,
		clampf(volley_readiness, 0.0, 1.0),
		in_gameplay and _resonator_available and resonance_field.placed_count() > 0,
		clampf(place_readiness, 0.0, 1.0),
		in_gameplay and _resonator_available,
		resonance_field.placed_count(),
		_resonator_limit
	)
	var queue_entries: Array[Dictionary] = []
	for entry in resonance_field.queue_entries():
		var instance: ResonatorInstance = entry["instance"]
		var spec := ResonanceCatalog.color_spec(instance.color_index)
		queue_entries.append({
			"source_id": int(entry["source_id"]),
			"resonator_instance_id": instance.resonator_instance_id,
			"color": spec["color"],
			"symbol": spec["symbol"],
			"show_sequence": false,
		})
	var replacement_id := int(queue_entries[0]["source_id"]) if queue_entries.size() >= _resonator_limit else -1
	_ability_hud.set_resonator_queue(queue_entries, _resonator_limit, replacement_id)
