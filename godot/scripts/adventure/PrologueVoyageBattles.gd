extends PrologueFourRooms

signal voyage_retreat
signal voyage_duel_won
signal voyage_crossbar_found

const BATTLE_ROOMS := [ROOM_ARENA_CYAN, ROOM_ARENA_ZG, ROOM_ARENA_TRIO, ROOM_ASTARIM_BOSS]
const BATTLE_TITLES := [
	["Две мишени", "Two targets"],
	["Два приёмника", "Two receivers"],
	["Обломки с Дисков", "Debris from the Discs"],
	["Астарим", "Astyrim"],
]
const BATTLE_HINTS := [
	["Сбей обе мишени. Удерживай залп, чтобы стрелять сериями.",
		"Knock down both targets. Hold fire for repeated volleys."],
	["Погаси оба приёмника. Они держат под напряжением третий Фиолетовый.",
		"Disable both receivers. They’re keeping the third Violet charged."],
	["Посмотрим, что на этот раз принесло с Дисков.",
		"Let’s see what’s come drifting down from the Discs this time."],
	["Его Фиолетовые бьют дальше моих.","His Violets reach farther than mine."],
]
const TRAINING_SPOTS := [
	[Vector2(492, 316), Vector2(788, 316)],
	[Vector2(822, 292), Vector2(458, 330)],
]
const PLACE_DELAY := ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN
const Discharge := preload("res://scripts/resonance/ResonanceDischarge.gd")
const Debris := preload("res://scripts/adventure/VoyageDebris.gd")

var _battle_number := 0
var _battle_profile: Dictionary = {}
var _retreat_button: Button
var _battle_place_delay := 0.0
var _third_mount: Node2D
var _drift: Debris
var _return_in := 0.0


func _build_arena_ui() -> void:
	super._build_arena_ui()
	_arena_ability_hud.use_chapter_captions()
	_retreat_button = Button.new()
	_retreat_button.name = "Retreat"
	var menu_rect := SceneUiContract.MENU_BUTTON_RECT
	_retreat_button.size = Vector2(160, menu_rect.size.y)
	_retreat_button.position = menu_rect.position - Vector2(_retreat_button.size.x + 12, 0)
	_retreat_button.focus_mode = Control.FOCUS_NONE
	preload("res://scripts/ui/MenuPlate.gd").decorate(_retreat_button)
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
		# This is a change of viewpoint on the same platform. There is no
		# curtain to walk through and no grid painted across the boards.
		_battle_profile.geometry = {"draw_guides":false}
		_battle_profile.exit = {"mode":&"platform", "trigger":Rect2()}
		if number == 1:
			_battle_profile.target.hit_points = 3
			_battle_profile.enemy_sources = [
				{"id":&"straw_left", "anchor":&"target", "hit_points":3},
				{"id":&"straw_right", "hit_points":3},
			]
		if number == 3:
			_battle_profile.target = {}
			_battle_profile.enemy_sources = []
			_battle_profile.player_spawn = Debris.START
			_battle_profile.safe_start_rect = Rect2(180, 465, 90, 100)
			_battle_profile.objective_text = BATTLE_HINTS[2][0]
			_battle_profile.objective_text_en = BATTLE_HINTS[2][1]
		else:
			var spots: Array = TRAINING_SPOTS[number - 1]
			_battle_profile.target.position = spots.front()
			for i in spots.size():
				_battle_profile.enemy_sources[i].position = spots[i]
		if number == 2:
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
	_return_in = 0.0
	resonance_field.physical_pairs = true
	_battle_profile.crossbar = _battle_number == 4 or (_battle_number == 3 and _voyage_has_crossbar())
	super._start_arena(room_index)
	_arena_ability_hud._crossbar_slot.visible = player.crossbar_enabled
	_arena_ability_hud.set_crossbar_help(player.crossbar_enabled)
	# A completed lesson in a pre-voyage save belongs to the old curriculum.
	if _arena_exit_open:
		_arena_exit_open = false
		_exit_gate.set_open(false)
		_create_training_target(_battle_profile.target)
		_spawn_purple_opposition(_battle_profile.enemy_sources)
	if _battle_number == 3:
		_drift = Debris.new()
		_drift.collected = player.crossbar_enabled
		arena.add_child(_drift)
		arena.move_child(_drift, 0)
	elif _battle_number < 4:
		_mount_trial_targets()
	player.controls_enabled = true
	if is_instance_valid(_astarim_boss):
		_astarim_boss.combat_running = true
	_refresh_arena_language(_language())


func _voyage_has_crossbar() -> bool:
	return false


func _create_training_target(config: Dictionary) -> void:
	if _battle_number != 3:
		super._create_training_target(config)


func _spawn_purple_opposition(source_configs: Array) -> void:
	if _battle_number == 3:
		resonance_field.set_targets([])
	else:
		super._spawn_purple_opposition(source_configs)


func _mount_trial_targets() -> void:
	# Skin the live sources themselves, including the anchor. Their HP, recoil,
	# emission centre and defeat animation still belong to PrologueTrainingTarget.
	var face: Texture2D = preload("res://scripts/adventure/PrologueVoyagePlaces.gd").Bullseye
	if _battle_number == 2:
		face = preload("res://scripts/adventure/PrologueVoyagePlaces.gd").prop("lamp")
	for state in _enemy_source_states:
		var target := state.node as PrologueTrainingTarget
		target.defeated.connect(_on_voyage_source_down)
		target.art_scale = 1.05
		var sprite := target._sprite
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.texture = face
		sprite.scale = ResonatorVisualCatalog.world_scale(face) * target.art_scale
		sprite.position = Vector2.ZERO
		sprite.offset = Vector2(1,-13) if _battle_number == 2 else Vector2.ZERO
		# The grounded plate stays below the player and moving fronts.
		arena.move_child(target, 0)
	if _battle_number != 2: return
	# This is the actual instrument left for Adventure, never a third enemy.
	_third_mount = Node2D.new()
	_third_mount.name = "ThirdVioletMount"
	_third_mount.position = Vector2(640, 134)
	_third_mount.draw.connect(_draw_supply)
	arena.add_child(_third_mount)
	arena.move_child(_third_mount, 0)
	var instrument := Sprite2D.new()
	instrument.texture = ResonatorVisualCatalog.VIOLET_PLATFORM_TEXTURE
	# The torn plank and nails only come away when pried up in Adventure.
	instrument.region_enabled = true
	instrument.region_rect = ResonatorVisualCatalog.FASTENED_PLATFORM_REGION
	instrument.centered = false
	instrument.offset = instrument.region_rect.position - ResonatorVisualCatalog.anchor_px(instrument.texture)
	instrument.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	instrument.scale = ResonatorVisualCatalog.world_scale(instrument.texture)
	_third_mount.add_child(instrument)


func _draw_supply() -> void:
	# One live connection per surviving receiver. Draw it on the platform,
	# outside the damage model; it does not create another volley.
	if not is_instance_valid(_third_mount) or _arena_exit_open: return
	var clock: float = _arena_metronome.elapsed_seconds
	var phase: float = _arena_metronome.phase() * TAU
	var model := ResonanceRenderModel.new()
	for state in _enemy_source_states:
		var receiver := state.node as PrologueTrainingTarget
		if not receiver.active: continue
		var span := receiver.position - _third_mount.position
		var lateral := span.orthogonal().normalized()
		var path := PackedVector2Array()
		for i in 17:
			var t := i / 16.0
			var ripple := 4.0 * sin(phase + i * 2.3) + 2.0 * cos(phase * 2.0 - i)
			path.append(span * t + lateral * ripple * sin(PI * t))
		Discharge.arc(model, {"effect_age":clock, "points":[]}, path, 1.6, clock, [])
	DeveloperResonanceRenderer.draw(_third_mount, model.seal())


func _show_scene_dialogue(dialogue: Dictionary, finish_action: StringName = &"", over_document := false) -> void:
	# The oath belongs to the voyage on deck. Retries start in combat.
	if finish_action != &"activate_arena":
		super._show_scene_dialogue(dialogue, finish_action, over_document)


func _on_astarim_pattern_changed(_phase: StringName, _cycle: int) -> void:
	# The duel uses the boss's own telegraphs. The old tutorial narrated every phase.
	pass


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
	_retreat_button.visible = _battle_number < 4 and not (_battle_number == 3 and _arena_exit_open)
	if _arena_exit_open and _battle_number == 3:
		_set_arena_status("Found something!" if lang else "Нашёл!")
	elif _arena_exit_open:
		_retreat_button.text = "To training ground" if lang else "На площадку"
		_set_arena_status("Trial complete." if lang else "Испытание пройдено.")
	else:
		_retreat_button.text = "Retreat" if lang else "Отступить"
		_set_arena_status(BATTLE_HINTS[_battle_number - 1][lang])
	_update_arena_hud()


func _process(delta: float) -> void:
	if _arena_active and player.controls_enabled:
		_battle_place_delay = maxf(0.0, _battle_place_delay - delta)
	super._process(delta)
	if _arena_active and player.controls_enabled:
		if _return_in > 0.0:
			_return_in -= delta
			if _return_in <= 0.0:
				_leave_training()
				return
		if is_instance_valid(_third_mount) and not _arena_exit_open:
			_third_mount.queue_redraw()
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


func _advance_purple_opposition(delta: float) -> void:
	# Two inert practice boards. The player's real waves still damage them,
	# but there is no opposing metronome or enemy emission until trial two.
	if _battle_number == 3:
		var before := _drift.landed()
		_arena_metronome.advance(delta)
		if _drift.advance(_arena_metronome.beat(), player, not _drift.collected) and _audio:
			_audio.play_material("stone")
		if not before and _drift.landed() and _audio:
			_audio.play_2d(&"crossbar.install.charged", Debris.TOOL)
		if _drift.within_reach(player.global_position) and not player.is_defeated():
			_drift.collect()
			player.crossbar_enabled = true
			_arena_ability_hud._crossbar_slot.show()
			_arena_ability_hud.set_crossbar_help(true)
			if _audio: _audio.play_material("latch")
			voyage_crossbar_found.emit()
	elif _battle_number == 2 and not _arena_exit_open:
		super._advance_purple_opposition(delta)


func _fire_purple_source(index: int, state: Dictionary) -> void:
	var target := state.node as PrologueTrainingTarget
	if not is_instance_valid(target) or not target.active:
		return
	# A passage stays on the same side for a series of three beats. Store
	# the angle on each emitted front so it stays put as the next series starts.
	var shot := int(state.get("shot", 0))
	var series := floori(shot / 3.0)
	var side := -1.0 if (series + index) % 2 else 1.0
	var bearing := target.global_position.direction_to(Vector2(640, 436)).angle() + side * 0.5
	target.front_angle = bearing
	target.resonator_instance.color_data["gap_half_angle"] = deg_to_rad(21.0)
	state["shot"] = shot + 1
	super._fire_purple_source(index, state)


func _on_voyage_source_down(_target: PrologueTrainingTarget) -> void:
	if _all_enemy_sources_down():
		# The field resolves hits on sources first. A final killing blow must
		# not trade with a player's death on the same frame.
		resonance_field.hold_result_presentation()


func _evaluate_arena_completion() -> void:
	if _arena_exit_open or _battle_number == 4 or player.is_defeated():
		return
	if _battle_number == 3:
		# Also handles a save made after pickup but before leaving A–03.
		if not _drift.collected: return
	elif _enemy_source_states.is_empty() or not _all_enemy_sources_down():
		return
	_arena_exit_open = true
	if is_instance_valid(_third_mount): _third_mount.queue_redraw()
	_return_in = 0.65 if _battle_number == 3 else 1.15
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
	voyage_duel_won.emit()


func _show_pickup_hud() -> void:
	# The combat simulation has stopped, but the player still walks the deck.
	var ui := get_node("/root/SceneUI") as SceneUiRuntime
	ui.configure(SceneUiContract.SceneType.ARENA, "А–04", "Корабль" if _language()=="ru" else "Ship")
	ui.clear_boss_health()
	ui.set_player_health(player.hit_points, 30)
	_arena_hud_layer.show()
	_arena_ability_hud.set_crossbar_help(false)
	_update_arena_hud()
	_arena_ability_hud.set_state(0.0, false, 0.0, false, 0.0, false, 0)


func _clear_arena_entities(preserve_legacy_pickup: bool = false) -> void:
	if is_instance_valid(_drift):
		_drift.queue_free()
		_drift = null
	if is_instance_valid(_third_mount):
		_third_mount.queue_free()
		_third_mount = null
	if is_instance_valid(_retreat_button):
		_retreat_button.hide()
	super._clear_arena_entities(preserve_legacy_pickup)
