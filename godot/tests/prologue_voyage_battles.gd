extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/prologue_voyage_battles.gd
## All damage to the training sources and Astyrim comes from the player's
## actual devices. Only the player's lethal hit is a fixture for the retry.

const Presets := preload("res://scripts/developer/VoyagePresets.gd")
const Voyage := preload("res://scenes/PrologueVoyage.tscn")
const T := GameplayMetronome.T
const Rules := preload("res://scripts/resonance/ResonatorGameplayRules.gd")
const Debris := preload("res://scripts/adventure/VoyageDebris.gd")
const RangeArt := preload("res://scripts/adventure/VoyageRange.gd")
const CENTRES := [Vector2(480, 256), Vector2(800, 256)]
const TRIAL_LESSONS := ["targets", "crossbar", "movement"]
const TRIAL_COUNTS := [2, 2, 0]

var game
var progress: ProgressState
var failures := 0
var checks := 0
var battle := ""
var duel_won := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	progress = root.get_node("Progress") as ProgressState
	var saved := progress.serialize()
	var persist := progress.persistence_enabled
	progress.persistence_enabled = false
	create_timer(180.0).timeout.connect(func() -> void:
		push_error("Voyage battle timed out at " + battle)
		quit(1)
	)
	for i in range(1, 4):
		battle = "a%d" % i
		if await _open(i, i == 2):
			if i == 2: await _return_fire()
			if i == 3: await _miss_tool()
			await _retreat()
		await _close()
		if await _open(i):
			await _trial(i)
		await _close()
	await _restore_tool()
	await _close()
	battle = "duel"
	if await _open(4):
		await _check_fifo()
		await _duel()
	await _close()
	await _finish_audio()
	progress.restore(saved, false)
	progress.persistence_enabled = persist
	print("prologue_voyage_battles: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)

func _finish_audio() -> void:
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	# The mixer uses wall time even under --fixed-fps.
	for i in 16:
		OS.delay_msec(10)
		await process_frame


func _open(number: int, removed_early := false) -> bool:
	var saved := Presets.snapshot("voyage:" + battle)
	if removed_early: saved.done.part = true
	Presets.prepare(progress, saved)
	await _start_scene()
	if not _check(game._arena_active and game._battle_number == number, "battle is active"):
		return false
	if number <= TRIAL_LESSONS.size():
		await _confirm_lesson(TRIAL_LESSONS[number - 1])
		_check_trial_art(number)
		if number == 2:
			_check(game._voyage_part_taken() == removed_early, "both crane states allow the second trial")
	else:
		_check(not game._tutorial_overlay.is_active(), "no interruption during the duel")
	_check(game._retreat_button.visible == (number < 4), "retreat only on the training platform")
	_check(game._equipped_resonators().size() == [1, 2, 2, 3][number - 1], "blueprint has the correct count")
	_check(game.player.crossbar_enabled == (number == 4)
			and game._arena_ability_hud._crossbar_slot.visible == (number == 4), "the tool is unavailable before landing")
	for device in game._equipped_resonators():
		_check(device.effect_radius() == Rules.TRAINING_VIOLET_RADIUS, "player uses handmade Violets")
	return _check(game.player.controls_enabled, "player can act immediately")


func _check_trial_art(number: int) -> void:
	_check(not game._exit_gate.visible and not game.arena._draw_guides, "training deck without gate or grid")
	_check(is_instance_valid(game._third_mount) and game._third_mount.is_visible_in_tree()
			and game._third_mount not in game.resonance_field._targets, "fixed Violet is scenery on all three decks")
	_check(game._voyage_part_taken() == game.done.has("part"), "crane socket follows the detachable receiver")
	if not _check(game._trial_boards.size() == 2, "both hinged shields stay on the deck"): return
	var pose: int = [RangeArt.Pose.READY, RangeArt.Pose.LIVE, RangeArt.Pose.DOWN][number - 1]
	for side in 2:
		var board = game._trial_boards[side]
		_check(board.is_visible_in_tree() and board.pose == pose and board.right == (side == 1),
				"correct target pose and orientation")
		if number == 3:
			_check(board.get_parent() == game._third_mount and board.tilt == 1.0, "folded beneath the debris")
	var visible_targets: Array[PrologueTrainingTarget] = []
	for node in game.arena.get_children():
		if node is PrologueTrainingTarget and node.is_visible_in_tree():
			visible_targets.append(node)
	_check(visible_targets.size() == TRIAL_COUNTS[number - 1], "visible target count, including the anchor")
	_check(game.resonance_field._targets.size() == TRIAL_COUNTS[number - 1], "only the visible sources take damage")
	for state in game._enemy_source_states:
		var target := state.node as PrologueTrainingTarget
		_check(target in visible_targets and target in game.resonance_field._targets, "visible damageable target")
		visible_targets.erase(target)
		var side := CENTRES.find(target.position)
		if _check(side >= 0, "emission centre on the painted rings"):
			var board = game._trial_boards[side]
			_check(board.get_parent() == target._sprite and board.to_global(CENTRES[side]).is_equal_approx(target.global_position),
					"the live shield inherits its own source's feedback")
		_check(target.hit_points == (3 if number == 1 else 9), "trial health unchanged")
	_check(visible_targets.is_empty(), "no additional target behind a source")
	_check(is_instance_valid(game._drift) == (number == 3), "only the third trial has passing debris")


func _return_fire() -> void:
	var east: Dictionary = game._enemy_source_states[0]
	var west: Dictionary = game._enemy_source_states[1]
	_check(east.node.position == CENTRES[1] and west.node.position == CENTRES[0]
			and east.next_beat == 2.0 and west.next_beat == 5.0, "staggered return fire")
	var field := game.resonance_field as ArenaResonanceField
	await _until(func(): return field._snapshot.groups_by_type.has("ff"), 12.0 * T)
	if not _check(field._snapshot.groups_by_type.has("ff"), "the two enemy fronts still resonate"): return
	_check(field._render_commands.any(func(cmd): return cmd.get("visual_role") == &"hostile_teeth"),
			"enemy fronts carry hatching")
	for centre in CENTRES:
		_check(field._snapshot.waves.any(func(w): return w.owner == &"enemy" and w.origin == centre),
				"wave originates at each shield")
	# Before the player's first volley the two targets must emit full circles.
	# Check collision geometry too, so no invisible sector grants free passage.
	for wave in field._snapshot.waves:
		if wave.owner != &"enemy": continue
		var whole := true
		for i in 32:
			var point: Vector2 = wave.origin + Vector2.from_angle(TAU * i / 32.0) * wave.extent
			if not Rules.point_in_wave_effect_zone(point,wave) or not DeveloperWaveGeometry.front_intersects_circle(wave,point,1.0):
				whole = false
				break
		_check(whole,"unopposed wave is a complete circle")
	# Straddle just the left target. The right one must keep firing on its own.
	for at in [Vector2(402, 256), Vector2(558, 256)]: await _place(at)
	Input.action_press("resonator_volley")
	await _until(func(): return not west.node.active, 14.0 * T)
	Input.action_release("resonator_volley")
	var last_volley: int = game._enemy_volley_index
	await create_timer(1.5 * T).timeout
	var recent: Array = field._snapshot.waves.filter(func(w): return w.owner == &"enemy" and w.age < T)
	_check(game._enemy_volley_index > last_volley and not recent.is_empty()
			and recent.all(func(w): return w.origin == CENTRES[1]) and not game._arena_exit_open,
			"only the standing target fires")
	_check(game._trial_boards[0].pose == RangeArt.Pose.DOWN and game._trial_boards[0].tilt == 1.0
			and game._trial_boards[1].pose == RangeArt.Pose.LIVE, "only the right supply line remains live")


func _confirm_lesson(key: String) -> void:
	var card: TutorialOverlay = game._tutorial_overlay
	var id := "prologue.voyage." + key
	if not _check(card.is_active() and paused and card._tutorial_id == id, "paused for " + id): return
	_check(not progress.is_tutorial_completed(StringName(id)), "opening does not count as reading")
	_check(card._diagram.diagram_kind == "voyage_" + key and not card._body.text.contains("{"),
			"illustration and bindings for " + key)
	await process_frame
	await _click(Vector2(640, 640))
	_check(not card.is_active() and not paused and progress.is_tutorial_completed(StringName(id)),
			"read and resumed " + key)


func _start_scene() -> void:
	game = Voyage.instantiate()
	game.perform_scene_transition = false
	root.add_child(game)
	await process_frame
	await process_frame


func _close() -> void:
	for action in ["move_up", "move_down", "move_left", "move_right", "dash", "resonator_volley"]:
		Input.action_release(action)
	game.queue_free()
	await process_frame
	await process_frame


func _retreat() -> void:
	var before: Dictionary = progress.snapshot(Presets.KEY).done
	await _click(game._retreat_button.get_global_rect().get_center())
	_check(not game._arena_active and game.adventure.visible, "retreat leaves the arena")
	_check(not game._retreat_button.is_visible_in_tree(), "retreat button disappears in camp")
	var saved := progress.snapshot(Presets.KEY)
	_check(saved.at == "camp" and not saved.done.has(battle), "retreat gives no victory")
	for step in before:
		_check(saved.done.has(step), "retreat retains " + step)


func _retry() -> void:
	await _place(Vector2(500, 380))
	game.player.take_hit(30)
	_check(game.player.is_defeated(), "lethal hit starts defeat")
	await _until(func(): return game.player.hit_points == 30 and game.player.controls_enabled, 3.0 * T)
	_check(game._arena_active and game.player.hit_points == 30 and game.player.controls_enabled,
			"death restarts this fight")
	_check(not game._scene_dialogue_overlay.is_active(), "retry has no old introduction")
	_check(not game._tutorial_overlay.is_active() and not paused, "no second lesson on retry")
	_check(game.resonance_field.placed_count() == 0, "retry clears placements")


func _check_fifo() -> void:
	# All three devices are finally available in the duel.
	for at in [Vector2(350, 280), Vector2(640, 310), Vector2(890, 360)]:
		await _place(at)
	var entries: Array = game.resonance_field.queue_entries()
	await _place(Vector2(350, 280 + Rules.SNAP_STEP))
	var after: Array = game.resonance_field.queue_entries()
	_check(after.size() == 3 and entries.size() == 3 and after[0].source_id == entries[1].source_id
			and after[2].instance == entries[0].instance, "fourth placement moves the oldest device")


func _miss_tool() -> void:
	# Cross above the bar. Reaching the far side is not the objective.
	Input.action_press("move_up")
	await _until(func(): return game.player.global_position.y <= Debris.TOOL.y - 100, 3.0)
	Input.action_release("move_up")
	Input.action_press("move_right")
	Input.action_press("dash")
	await _until(func(): return game.player.global_position.x >= 995, 6.0)
	Input.action_release("move_right")
	Input.action_release("dash")
	_check(game.player.global_position.x >= 995 and not game._arena_exit_open and game._drift.landed(),
			"passing the pickup leaves it on the deck")
	_check(not game.done.has("crossbar"), "no remote pickup")
	await _until(func(): return not game.player.is_invulnerable(), 3.0 * T)
	await _retry()
	_check(not game._drift.collected and not game.player.crossbar_enabled and not game._drift.landed(),
			"death before pickup restarts the flight without granting the tool")
	await _until(func(): return game._drift.landed(), 5.0 * T)
	_check(game._drift.landed() and not game._arena_exit_open, "the tool returns on retry")


func _restore_tool() -> void:
	# A checkpoint from the old lesson or a save between the pickup and
	# victory signals contains the tool and no A3 completion flag.
	var saved := Presets.snapshot("voyage:a3", "interactive")
	saved.done.crossbar = true
	Presets.prepare(progress, saved)
	await _start_scene()
	if game._arena_active:
		_check(game._drift.collected and not game._drift.landed(), "no second arrival on reload")
		await _until(func(): return not game._arena_active, 2.0 * T)
	_check(game.at == "camp" and game.done.has_all(["crossbar", "a3"]) and not game.done.has("third"),
			"an earlier pickup automatically completes the lesson after reload")


func _cross_deck() -> void:
	await create_timer(5.6 * T).timeout
	_check(game.player.global_position.distance_to(Debris.START) < 1 and game.player.hit_points == 30,
			"the start is safe through a full pass")
	_check(not game._arena_exit_open and game._enemy_volley_index == 0, "no timed victory or hostile waves")
	# Wait in the path of a low fragment to distinguish a hazard from moving scenery.
	Input.action_press("move_right")
	await _until(func(): return game.player.global_position.x >= 390, 2.0)
	Input.action_release("move_right")
	await _until(func(): return game.player.hit_points < 30, 6.0 * T)
	_check(game.player.hit_points == 30 - Debris.IMPACT, "first crossing deals a single hit")
	_check(not game._arena_exit_open, "taking a hit cannot end the lesson")
	_check(game._drift.landed() and not game.player.crossbar_enabled, "the tool is lying on the deck")
	Input.action_press("move_right")
	await _until(func(): return game.player.global_position.x >= Debris.TOOL.x, 3.0)
	Input.action_release("move_right")
	Input.action_press("move_up")
	await _until(func(): return game.done.has("crossbar"), 2.0)
	Input.action_release("move_up")
	_check(game._arena_exit_open and game._arena_ability_hud._crossbar_slot.visible
			and not game._retreat_button.visible, "pickup ends the lesson with a short visible handoff")
	_check(progress.snapshot(Presets.KEY).done.has("crossbar"), "pickup persists before leaving")
	_check(game._arena_placements == 0, "no devices needed")


func _trial(number: int) -> void:
	await _retry()
	_check_trial_art(number)
	var expected: int = TRIAL_COUNTS[number - 1]
	if not _check(game._enemy_source_states.size() == expected, "correct number of sources"):
		return
	if number == 3:
		await _cross_deck()
		await _return_to_camp(number)
		return
	if number == 1:
		await create_timer(9.0 * T).timeout
		_check(game.player.hit_points == 30 and game._enemy_volley_index == 0, "passive targets never fire")
	else:
		await _until(func(): return game.player.hit_points < 30, 14.0 * T)
		_check(game.player.hit_points < 30, "enemy fronts reach the original spawn")
	var initial: Vector2 = game.player.global_position
	var step := "move_up" if number == 1 else "move_down"
	Input.action_press(step)
	await create_timer(1.0).timeout
	Input.action_release(step)
	_check(game.player.global_position.distance_to(initial) > 20, "player can move")
	var positions: Array[Vector2] = []
	for state in game._enemy_source_states:
		var offset := Vector2.DOWN * 90.0
		if state.node.position.x < 600: offset = Vector2.RIGHT * 90.0
		if state.node.position.x > 680: offset = Vector2.LEFT * 90.0
		positions.append(state.node.position + offset)
	if number == 1:
		# A well-placed instrument can reach both, but a first attempt
		# near one board should also work after moving the same Violet.
		await _place(positions[0])
	else:
		for at in positions:
			await _place(at)
	var hits := {}
	for state in game._enemy_source_states:
		var target := state.node as PrologueTrainingTarget
		target.hit_points_changed.connect(func(hp: int, maximum: int):
			if hp < maximum and target._flash_left > 0.0:
				hits[target.sequence_id] = true)
	Input.action_press("resonator_volley")
	if number == 1:
		await _until(func(): return not game._arena_target.active, 12.0 * T)
		_check(not game._arena_target.active and game._enemy_source_states[1].node.active, "one hit area, one board down")
		_check(game._trial_boards[0].pose == RangeArt.Pose.DOWN and game._trial_boards[1].pose == RangeArt.Pose.READY,
				"the left shield folds independently")
		_check(not game._arena_exit_open and game._enemy_volley_index == 0, "the second board remains passive")
		await _place(positions[1])
		_check(game.resonance_field.placed_count() == 1, "same Violet moved to second board")
	await _until(func(): return game._arena_exit_open, 18.0 * T)
	Input.action_release("resonator_volley")
	if not _check(game._arena_exit_open and game._all_enemy_sources_down(), "player volleys defeat all sources"):
		return
	_check(hits.size() == expected, "each source loses HP and triggers impact feedback")
	await create_timer(PrologueTrainingTarget.DEFEAT_FADE + 0.1).timeout
	for board in game._trial_boards:
		_check(board.pose == RangeArt.Pose.DOWN and board.tilt == 1.0
				and board.get_parent() == game._third_mount and board.is_visible_in_tree(),
				"both shields remain folded after defeat feedback")
	_check(game._third_mount.is_visible_in_tree() and not game.done.has("third"), "leave the instrument for Adventure")
	await _return_to_camp(number)


func _return_to_camp(number: int) -> void:
	_check(progress.story_flag(StringName("voyage.cleared.%d" % number)), "victory saved before leaving")
	var before_return := progress.serialize()
	if number == 2:
		await _click(game._retreat_button.get_global_rect().get_center())
	else:
		await _until(func(): return not game._arena_active, 2.0 * T)
		_check(not game._arena_active, "automatic return without a gate")
	await process_frame
	var saved := progress.snapshot(Presets.KEY)
	_check(saved.at == "camp" and saved.done.has(battle), "exit records victory and returns to camp")
	_check(not game._retreat_button.is_visible_in_tree(), "camp has no combat controls")
	if number == 3:
		_check(game._fading <= 0 and not is_instance_valid(game.adventure.item_by_id("astarim")),
				"the return from the arena cuts straight to the portrait without a walking sprite")
		_check(game.talk.active() and game.talk.snapshot().get("kind") == "found",
				"Astyrim recognises the find back in camp")
	if number in [1,2]:
		await _close()
		progress.restore(before_return, false)
		await _start_scene()
		_check(game.at == "camp" and game.done.has(battle) and not game._arena_active,
				"reload after victory but before the camera returns retains the win")
		if number == 2:
			_check(game.talk.snapshot().get("kind") == "winch", "reload keeps Astyrim's message from the ship")


func _duel() -> void:
	await _retry()
	if not _check(is_instance_valid(game._astarim_boss) and game._astarim_boss.combat_running,
			"Astyrim fights immediately after retry"):
		return
	game.voyage_duel_won.connect(func(): duel_won = true)
	var boss := game._astarim_boss as AstyrimBoss
	var audit := preload("res://tests/arena_shared_resonance_smoke.gd").FrontAudit.new()
	var observe := func(): audit.observe(game.resonance_field, "astarim-violet-")
	process_frame.connect(observe)
	var start := boss.global_position
	await _until(func(): return boss._volleys_fired > 0, 9.0 * T)
	_check(boss.global_position.distance_to(start) > 40.0, "Astyrim takes a flank")
	_check(boss._resonators.size() == 3 and boss._volleys_fired > 0, "Astyrim fires a full trio")
	for device in boss._resonators:
		_check(device.effect_radius == Rules.RESONATOR_EFFECT_RADIUS, "Astyrim uses inherited reach")
	# Centre a thread on him at each new flank and let the live field decide
	# the contacts. Repositioning should not invalidate already flying waves.
	for cycle in 3:
		if _boss_down(): break
		for offset in [Vector2(-72, 0), Vector2(72, 0), Vector2(0, 72)]:
			if _boss_down(): break
			await _place(boss.global_position + offset)
		Input.action_press("resonator_volley")
		var next_flank := func() -> bool:
			return _boss_down() or (boss._pattern_cycle > cycle and boss._pattern_phase == &"placement")
		await _until(next_flank, 18.0 * T)
	Input.action_release("resonator_volley")
	process_frame.disconnect(observe)
	print(audit.report("Astyrim"))
	_check(audit.invalid == 0 and audit.player_pairs > 0 and audit.enemy_pairs > 0 and audit.cuts > 0,
			"Astyrim and player each form their own arcs and cut each other's fronts")
	await _until(func(): return duel_won, 6.0 * T)
	_check(duel_won and not game._arena_active, "duel ends with the victory signal")
	_check(game._arena_hud_layer.visible and game._ui.current_scene_type == SceneUiContract.SceneType.ARENA,
			"the deck remains in arena view until the player reaches the bundle")
	_check(is_instance_valid(game._legacy_pickup) and game._legacy_pickup.global_position == game._legacy_death_position,
			"one inheritance bundle remains where Astyrim fell")
	_check(game._legacy_player_position == game.player.global_position, "player stays at the place of victory")
	_check(not game._legacy_pickup_collected, "victory does not collect the inheritance automatically")


func _boss_down() -> bool:
	return not is_instance_valid(game._astarim_boss) or not game._astarim_boss.can_take_damage()


func _place(at: Vector2) -> void:
	var count: int = game._arena_placements
	await _click(game._arena_canvas.transform * at, MOUSE_BUTTON_RIGHT)
	_check(game._arena_placements == count + 1, "right click places a device")
	await create_timer(Rules.RESONATOR_PLACE_COOLDOWN).timeout


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame


func _until(predicate: Callable, seconds: float) -> void:
	var timer := create_timer(seconds)
	while not predicate.call() and timer.time_left > 0:
		await process_frame


func _check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		push_error(battle + " " + message)
	return condition
