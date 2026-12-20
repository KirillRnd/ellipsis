extends SceneTree
## --headless --path godot --fixed-fps 30 --script res://tests/prologue_voyage_battles.gd
## All damage to the training sources and Astyrim comes from the player's
## actual devices. Only the player's lethal hit is a fixture for the retry.

const Presets := preload("res://scripts/developer/VoyagePresets.gd")
const Voyage := preload("res://scenes/PrologueVoyage.tscn")
const T := GameplayMetronome.T
const Rules := preload("res://scripts/resonance/ResonatorGameplayRules.gd")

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
		if await _open(i):
			await _retreat()
		await _close()
		if await _open(i):
			await _trial(i)
		await _close()
	battle = "duel"
	if await _open(4):
		await _duel()
	await _close()
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	progress.restore(saved, false)
	progress.persistence_enabled = persist
	print("prologue_voyage_battles: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)


func _open(number: int) -> bool:
	Presets.prepare(progress, Presets.snapshot("voyage:" + battle))
	await _start_scene()
	if not _check(game._arena_active and game._battle_number == number, "battle is active"):
		return false
	_check(game._retreat_button.visible == (number < 4), "retreat only on the training platform")
	_check(game._equipped_resonators().size() == mini(3, number), "blueprint has the correct count")
	for device in game._equipped_resonators():
		_check(device.effect_radius() == Rules.TRAINING_VIOLET_RADIUS, "player uses handmade Violets")
	return _check(game.player.controls_enabled, "player can act immediately")


func _start_scene() -> void:
	game = Voyage.instantiate()
	game.perform_scene_transition = false
	root.add_child(game)
	await process_frame
	await process_frame


func _close() -> void:
	for action in ["move_up", "move_down", "resonator_volley"]:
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
	_check(game.resonance_field.placed_count() == 0, "retry clears placements")


func _trial(number: int) -> void:
	await _retry()
	if not _check(game._enemy_source_states.size() == number, "correct number of sources"):
		return
	# Let the first series pass without dodging. If the initial position is
	# completely safe, the fight can be completed without ever moving.
	await _until(func(): return game.player.hit_points < 30, 14.0 * T)
	_check(game.player.hit_points < 30, "enemy fronts reach the original spawn")
	var initial: Vector2 = game.player.global_position
	Input.action_press("move_down")
	await create_timer(1.0).timeout
	Input.action_release("move_down")
	_check(game.player.global_position.y > initial.y, "player can evade")
	var positions: Array[Vector2] = []
	for state in game._enemy_source_states:
		var offset := Vector2.DOWN * 90.0
		if state.node.position.x < 600: offset = Vector2.RIGHT * 90.0
		if state.node.position.x > 680: offset = Vector2.LEFT * 90.0
		positions.append(state.node.position + offset)
	for at in positions:
		await _place(at)
	if number == 3:
		var entries: Array = game.resonance_field.queue_entries()
		await _place(positions.front() + Vector2.DOWN * Rules.SNAP_STEP)
		var after: Array = game.resonance_field.queue_entries()
		_check(after.size() == 3 and entries.size() == 3 and after[0].source_id == entries[1].source_id
				and after[2].instance == entries[0].instance, "fourth placement moves the oldest device")
	Input.action_press("resonator_volley")
	await _until(func(): return game._arena_exit_open, 18.0 * T)
	Input.action_release("resonator_volley")
	if not _check(game._arena_exit_open and game._all_enemy_sources_down(), "player volleys defeat all sources"):
		return
	_check(progress.story_flag(StringName("voyage.cleared.%d" % number)), "victory saved before leaving")
	var before_gate := progress.serialize()
	if number == 2:
		await _click(game._retreat_button.get_global_rect().get_center())
	else:
		Input.action_press("move_up")
		await _until(func(): return not game._arena_active, 7.0 * T)
		Input.action_release("move_up")
	await process_frame
	var saved := progress.snapshot(Presets.KEY)
	_check(saved.at == "camp" and saved.done.has(battle), "exit records victory and returns to camp")
	_check(not game._retreat_button.is_visible_in_tree(), "camp has no combat controls")
	if number == 1:
		await _close()
		progress.restore(before_gate, false)
		await _start_scene()
		_check(game.at == "camp" and game.done.has(battle) and not game._arena_active,
				"reload after victory but before crossing the gate retains the win")


func _duel() -> void:
	await _retry()
	if not _check(is_instance_valid(game._astarim_boss) and game._astarim_boss.combat_running,
			"Astyrim fights immediately after retry"):
		return
	game.voyage_duel_won.connect(func(): duel_won = true)
	var boss := game._astarim_boss as AstyrimBoss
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
	await _until(func(): return duel_won, 6.0 * T)
	_check(duel_won and not game._arena_active, "duel ends with the victory signal")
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
