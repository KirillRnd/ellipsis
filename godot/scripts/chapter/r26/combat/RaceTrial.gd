extends "res://scripts/chapter/ChapterTrial.gd"

## Глава сохраняет суммарное время по отсечкам. До прохождения
## седьмого створа попытка существует только на поле.
signal won
signal fallen
signal retried
signal withdrew

const SKIFF := preload("res://assets/chapter/r26/combat/skiff.png")
const SECTION := "res://scripts/chapter/r26/combat/Regatta.gd"
var elapsed_cs := 0
var checkpoint := 0
var rules: Dictionary
var _arrival := 0.0
var _race_state
signal pushed_off


func setup(host, world) -> void:
	_race_state = world
	withdrawn.connect(withdrew.emit)
	rules = world.current_arena()
	checkpoint = world.race_time_cs()
	hud.can_retreat = false
	hud.first_gate = int(rules.first_gate)
	hud.skiff = SKIFF
	var vertices: Array = world.blueprint().vertices
	var colors := vertices.map(func(id): return "С" if StringName(id) in Equipment.BLUE else "Ф")
	begin("sea", {"vertex_ids": vertices, "tri": colors})
	if world.battle == "defeat":
		super.fail("Створ пропущен")
	sound.connect(host.snd.cue)


func _create_board() -> Node2D:
	return load(SECTION).new()


func _start() -> void:
	var retrying := not hud.defeat.is_empty()
	elapsed_cs = 0
	hud.race_time_cs = checkpoint
	super._start()
	if retrying:
		retried.emit()


func _input(event: InputEvent) -> void:
	if room.is_empty() or _closed or get_tree().paused:
		return
	if not _active:
		super._input(event)
		return
	if not event.is_pressed() or event.is_echo() or not waiting_for_input:
		return
	for action in [&"move_up", &"move_left", &"move_right", &"move_down"]:
		if event.is_action_pressed(action):
			if _race_state.at_starting_jetty():
				if not _race_state.first_stroke(): return
				pushed_off.emit()
			_engage()
			# Единый расчёт уключин, сноса и носа лодки на прокрутке.
			player.set_physics_process(false)
			return


func menu_action() -> String:
	return "Выйти на причал" if not _closed and waiting_for_input and _race_state.at_starting_jetty() else ""


func fail(reason: String) -> void:
	if not _active: return
	super.fail(reason)
	fallen.emit()


func finish_at(seconds: float) -> void:
	if not _active: return
	elapsed_cs = maxi(1, roundi(seconds * 100.0))
	hud.race_time_cs = checkpoint + elapsed_cs
	super.finish()
	_arrival = Feedback.FieldWindow.DURATION


func _process(delta: float) -> void:
	if _arrival > 0:
		board.fade_effects(delta)
		board.queue_redraw()
		_arrival -= delta
		if _arrival <= 0.0: won.emit()
		return
	super._process(delta)
	if _active:
		hud.race_time_cs = checkpoint + roundi(clock.elapsed_seconds * 100.0)
