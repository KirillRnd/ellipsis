extends PrologueFourRooms

signal voyage_retreat
signal voyage_duel_won

const BATTLE_ROOMS := [ROOM_ARENA_CYAN, ROOM_ARENA_ZG, ROOM_ARENA_TRIO, ROOM_ASTARIM_BOSS]
const BATTLE_TITLES := [
	["Один источник", "One source"],
	["Встречные волны", "Crossing waves"],
	["Весь настил", "The whole platform"],
	["Астарим", "Astyrim"],
]
const BATTLE_HINTS := [
	["В разрывах волн можно пройти. Удерживай залп, чтобы стрелять сериями.",
		"Walk through gaps in the waves. Hold fire for repeated volleys."],
	["Два Фиолетовых в одном залпе дают дугу. Ею можно задеть мишень.",
		"Two Violets firing together produce an arc. It can strike a target."],
	["Когда все три Фиолетовых на поле, следующая установка переместит первый.",
		"Once all three Violets are on the field, the next placement moves the first."],
	["Его Фиолетовые бьют дальше моих.","His Violets reach farther than mine."],
]
const TRAINING_SPOTS := [
	[Vector2(640, 346)],
	[Vector2(822, 292), Vector2(458, 330)],
	[Vector2(640, 187), Vector2(326, 275), Vector2(932, 362)],
]
const PLACE_DELAY := ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN

var _battle_number := 0
var _battle_profile: Dictionary = {}
var _retreat_button: Button
var _battle_place_delay := 0.0


func _build_arena_ui() -> void:
	super._build_arena_ui()
	_arena_ability_hud.use_chapter_captions()
	_retreat_button = Button.new()
	_retreat_button.name = "Retreat"
	_retreat_button.position = Vector2(704, 16)
	_retreat_button.size = Vector2(160, 46)
	_retreat_button.focus_mode = Control.FOCUS_NONE
	_retreat_button.add_theme_font_size_override("font_size", 17)
	MenuSkin.button(_retreat_button)
	_retreat_button.hide()
	_retreat_button.pressed.connect(_leave_training)
	_arena_hud_layer.add_child(_retreat_button)
	player.defeat_started.connect(_on_voyage_player_down)


func voyage_begin_battle(number: int) -> void:
	assert(number in [1, 2, 3, 4] and current_room == BATTLE_ROOMS[number - 1])
	_battle_number = number
	_legacy_phase = &""
	_boss_intro_complete = true
	_battle_profile = super._arena_config(current_room)
	if number < 4:
		# The two opposing fronts must reach one another at their normal radius.
		var spots: Array = TRAINING_SPOTS[number - 1]
		_battle_profile.target.position = spots.front()
		for i in spots.size():
			_battle_profile.enemy_sources[i].position = spots[i]
		if number > 1:
			# The old south spawn was outside all the fronts. Here the player
			# has about five beats before the first wave reaches the start.
			_battle_profile.player_spawn = Vector2(640, 410)
			_battle_profile.safe_start_rect = Rect2(570, 380, 140, 72)
	_start_arena(current_room)


func _arena_config(room_index: int) -> Dictionary:
	if _battle_number > 0 and room_index == BATTLE_ROOMS[_battle_number - 1]:
		return _battle_profile
	return super._arena_config(room_index)


func _start_arena(room_index: int) -> void:
	_battle_place_delay = 0.0
	resonance_field.physical_pairs = true
	super._start_arena(room_index)
	# A completed lesson in a pre-voyage save belongs to the old curriculum.
	if _arena_exit_open:
		_arena_exit_open = false
		_exit_gate.set_open(false)
		_create_training_target(_battle_profile.target)
		_spawn_purple_opposition(_battle_profile.enemy_sources)
	for state in _enemy_source_states:
		state.node.defeated.connect(_on_voyage_source_down)
	if _battle_number == 1:
		_mount_training_glass()
	player.controls_enabled = true
	if is_instance_valid(_astarim_boss):
		_astarim_boss.combat_running = true
	_refresh_arena_language(_language())


func _mount_training_glass() -> void:
	# The same fitting that held the sail. The whole glass lights up on impact,
	# even when the player originally freed the catch with the prying tool.
	var glass := preload("res://scripts/adventure/PrologueVoyagePlaces.gd").prop("lamp")
	var sprite := _arena_target._sprite
	sprite.texture = glass
	sprite.offset = Vector2(1, -13)
	sprite.scale = ResonatorVisualCatalog.world_scale(glass)
	sprite.position = Vector2.ZERO
	var flare := Polygon2D.new()
	var rim := PackedVector2Array()
	for i in 40:
		rim.append(Vector2.from_angle(TAU * i / 40.0) * 66.0)
	flare.polygon = rim
	var light := CanvasItemMaterial.new()
	light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flare.material = light
	flare.modulate.a = 0.0
	sprite.add_child(flare)
	_arena_target.hit_points_changed.connect(func(_hp: int, _max_hp: int) -> void:
		flare.create_tween().tween_property(flare, "modulate:a", 0.0, CombatTargetFeedback.HIT_DURATION).from(1.0)
	)


func _show_scene_dialogue(dialogue: Dictionary, finish_action: StringName = &"", over_document := false) -> void:
	# The oath belongs to the voyage on deck. Retries start in combat.
	if finish_action != &"activate_arena":
		super._show_scene_dialogue(dialogue, finish_action, over_document)


func _refresh_arena_language(language: String) -> void:
	if not _arena_active or _battle_number == 0:
		return
	var lang := 1 if language == "en" else 0
	var ui := get_node("/root/SceneUI") as SceneUiRuntime
	ui.configure(SceneUiContract.SceneType.ARENA, "А–%02d" % _battle_number,
			String(BATTLE_TITLES[_battle_number - 1][lang]).to_upper())
	ui.set_player_health(player.hit_points, 30)
	if _battle_number == 4:
		_on_boss_hp_changed(_astarim_boss.hit_points, _astarim_boss.max_hit_points)
	else:
		ui.clear_boss_health()
	_retreat_button.visible = _battle_number < 4
	if _arena_exit_open:
		_retreat_button.text = "To camp" if lang else "В лагерь"
		_set_arena_status("Return to camp through the upper gate." if lang else "Путь в лагерь открыт. Проход наверху.")
	else:
		_retreat_button.text = "Retreat" if lang else "Отступить"
		_set_arena_status(BATTLE_HINTS[_battle_number - 1][lang])
		if _battle_number == 1:
			var keys := PackedStringArray()
			var settings := get_node("/root/Settings") as SettingsMenu
			for step in [&"move_up",&"move_left",&"move_down",&"move_right"]:
				keys.append(settings.get_action_short_text(step))
			var prompt := "Move with %s. Pass through the gaps." if lang else "Двигайся с помощью %s. В разрывах волн безопасно."
			ui.show_feedback(prompt % " · ".join(keys), 5.0)
	_update_arena_hud()


func _process(delta: float) -> void:
	if _arena_active and player.controls_enabled:
		_battle_place_delay = maxf(0.0, _battle_place_delay - delta)
	super._process(delta)
	if _arena_active and player.controls_enabled:
		var count := resonance_field.placed_count()
		_arena_ability_hud.set_state(player.get_crossbar_readiness(), player.crossbar_enabled,
				1.0 - _volley_cooldown / CASCADE_INTERVAL, count > 0,
				1.0 - _battle_place_delay / PLACE_DELAY, not _arena_exit_open, count)


func _place_selected(position: Vector2, angle: float) -> bool:
	if _arena_exit_open or _battle_place_delay > 0.0:
		return false
	var equipped := _equipped_resonators()
	if equipped.is_empty():
		return false
	_selected_slot %= equipped.size()
	if not resonance_field.place(equipped[_selected_slot], position, angle):
		return false
	if _audio != null:
		_audio.play_2d(&"resonator.place.player", position)
	_arena_placements += 1
	_battle_place_delay = PLACE_DELAY
	_selected_slot = (_selected_slot + 1) % equipped.size()
	_update_arena_hud()
	return true


func _advance_volley_input(volley_down: bool) -> void:
	if _arena_exit_open or (volley_down and not _volley_was_down and _volley_cooldown > 0.0):
		return
	super._advance_volley_input(volley_down)


func _fire_purple_source(index: int, state: Dictionary) -> void:
	var target := state.node as PrologueTrainingTarget
	if not is_instance_valid(target) or not target.active:
		return
	# A passage stays on the same side for a series of three beats. Store
	# the angle on each emitted front so it stays put as the next series starts.
	var shot := int(state.get("shot", 0))
	var series := floori(shot / 3.0)
	var side := -1.0 if (series + index) % 2 else 1.0
	var bearing := Vector2.DOWN.angle()
	var half_gap := 40.0 if shot < 3 else 26.0
	if _battle_number == 1:
		bearing += 0.0 if series == 0 else side * 0.65
	else:
		bearing = target.global_position.direction_to(Vector2(640, 436)).angle() + side * 0.5
		half_gap = 21.0 if _battle_number == 2 else 15.0
	target.front_angle = bearing
	target.resonator_instance.color_data["gap_half_angle"] = deg_to_rad(half_gap)
	state["shot"] = shot + 1
	super._fire_purple_source(index, state)


func _on_voyage_source_down(_target: PrologueTrainingTarget) -> void:
	if _all_enemy_sources_down():
		# The field resolves hits on sources first. A final killing blow must
		# not trade with a player's death on the same frame.
		resonance_field.hold_result_presentation()


func _evaluate_arena_completion() -> void:
	if _arena_exit_open or _battle_number == 4 or _enemy_source_states.is_empty() or not _all_enemy_sources_down():
		return
	_arena_exit_open = true
	_exit_gate.set_open(true)
	resonance_field.clear_field()
	player.crossbar_enabled = false
	_clear_driven_crossbar()
	_refresh_arena_language(_language())
	_progress().set_story_flag(StringName("voyage.cleared.%d" % _battle_number))
	_progress().commit_scene()


func _leave_training() -> void:
	if not _arena_active or not player.controls_enabled or _battle_number == 4:
		return
	_retreat_button.hide()
	if _arena_exit_open:
		_show_room(current_room + 1)
	else:
		voyage_retreat.emit()


func _on_voyage_player_down() -> void:
	if not _arena_active:
		return
	player.controls_enabled = false
	resonance_field.hold_result_presentation()
	if is_instance_valid(_astarim_boss):
		_astarim_boss.combat_running = false
	_retreat_button.hide()


func _on_astarim_defeated(boss) -> void:
	if current_room != ROOM_ASTARIM_BOSS or not _arena_active:
		return
	_legacy_death_position = boss.global_position
	_legacy_player_position = player.global_position
	_legacy_pickup_collected = false
	_legacy_pickup_armed = false
	_arena_active = false
	_clear_arena_entities(true)
	_spawn_legacy_pickup()
	resonance_field.clear_field()
	_arena_hud_layer.hide()
	(get_node("/root/SceneUI") as SceneUiRuntime).clear_boss_health()
	voyage_duel_won.emit()


func _clear_arena_entities(preserve_legacy_pickup: bool = false) -> void:
	if is_instance_valid(_retreat_button):
		_retreat_button.hide()
	super._clear_arena_entities(preserve_legacy_pickup)
