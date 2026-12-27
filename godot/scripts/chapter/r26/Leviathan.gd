extends "res://scripts/chapter/ChapterTrial.gd"

## Хост сохраняет только границы попыток. Поле, очередь, метроном, управление,
## Ковырялка, сигналы урона и экран поражения общие с остальными испытаниями.
signal won
signal fallen
signal retried
signal withdrew

const Board := preload("res://scripts/chapter/r26/LeviathanView.gd")
const DEFEAT := "Силы иссякли"
const INSERTS := {"cron": "Вставка Крона", "niche": "Вставка из ниши", "garden": "Вставка из галереи",
	"g": "Переплетение", "s": "Плотная спираль", "o": "Перекрестие"}

var rules: Dictionary
var _shoulder := 30
var _remaining := 0.0


func setup(host, world) -> void:
	room = world.screen
	_shoulder = world.player_maximum()
	rules = world.current_arena()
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
	player.hit_points = _shoulder
	_previous_hp = _shoulder
	hud.health_limit = _shoulder
	_tick_hud(0)
	field.physical_pairs = true
	if retrying:
		retried.emit()


func menu_action() -> String:
	return "" if _active and rules.retreat_mode != "free" else super.menu_action()


func _leave() -> void:
	if _active and rules.retreat_mode != "free":
		hud.hint("Складки за спиной сомкнулись.")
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
	if _remaining <= 0.0:
		super._process(delta)
		return
	board.fade_effects(delta)
	board.queue_redraw()
	_remaining -= delta
	if _remaining <= 0.0:
		won.emit()
