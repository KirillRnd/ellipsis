extends "res://scripts/chapter/ChapterTrial.gd"

## Хост сохраняет только границы попыток. Поле, очередь, метроном, управление,
## Ковырялка, сигналы урона и экран поражения общие с остальными испытаниями.
signal won
signal fallen
signal retried
signal withdrew
signal proceed(to: String)

const Board := preload("res://scripts/chapter/r26/LeviathanView.gd")
const DEFEAT := "Силы иссякли"
const BACK := Rect2(330, 487, 236, 48)
const DEEPER := Rect2(606, 487, 236, 48)
const INSERTS := {"cron": "Вставка Крона", "niche": "Вставка из ниши", "garden": "Вставка из галереи"}

var rules: Dictionary
var crossroads := false
var _remaining := 0.0


func setup(host, world) -> void:
	room = world.screen
	rules = world.current_arena()
	crossroads = room == "d01/A5" and world.battle == "clear"
	var gear: Dictionary = world.blueprint()
	_ids.assign(gear.vertices.map(func(id): return StringName(id)))
	_tri = _ids.map(func(id): return "С" if id in Equipment.BLUE else "Ф")
	_amp = gear.edges.map(func(edge): return INSERTS.get(edge, ""))
	_amp.append("Вставка Варна" if gear.center == "varn" else "")
	withdrawn.connect(withdrew.emit)
	_start()
	if world.battle == "defeat":
		super.fail(DEFEAT)
		player.hit_points = 0
		_tick_hud(0)
	sound.connect(host.snd.cue)


func _create_board() -> Node2D:
	return Board.new()


func _start() -> void:
	var retrying := not hud.defeat.is_empty()
	super._start()
	field.physical_pairs = true
	hud.allow_exit = not crossroads and rules.retreat_mode == "free"
	if crossroads:
		_active = false
		player.controls_enabled = false
		hud.waiting = false
		hud.controls = ""
	if retrying:
		retried.emit()


func _input(event: InputEvent) -> void:
	if _closed or room.is_empty() or get_tree().paused:
		return
	if crossroads:
		if event.is_pressed() and not event.is_echo():
			var go_back := event.is_action_pressed("toggle_pause_menu")
			var onward := false
			if event is InputEventKey:
				go_back = go_back or event.keycode == KEY_ESCAPE
				onward = event.keycode in [KEY_ENTER, KEY_KP_ENTER]
			elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
				var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
				go_back = BACK.has_point(p)
				onward = DEEPER.has_point(p)
			if go_back or onward:
				_closed = true
				sound.emit("travel")
				proceed.emit("d01/gap" if go_back else "d01/B6")
		get_viewport().set_input_as_handled()
		return
	super._input(event)


func _leave() -> void:
	if _active and rules.retreat_mode != "free":
		hud.hint("За спиной сомкнулись складки.")
		return
	super._leave()


func fail(_reason: String) -> void:
	if _active:
		super.fail(DEFEAT)
		fallen.emit()


func finish() -> void:
	if not _active:
		return
	super.finish()
	_remaining = 1.15 if rules.win == "boss" else Feedback.FieldWindow.DURATION
	_tick_hud(0)


func _process(delta: float) -> void:
	if crossroads:
		board.queue_redraw()
		return
	if _remaining <= 0.0:
		super._process(delta)
		return
	board.fade_effects(delta)
	board.queue_redraw()
	_remaining -= delta
	if _remaining <= 0.0:
		won.emit()
