extends "res://scripts/chapter/ChapterTrial.gd"

## На судне одна точка входа для трёх участков №13 и перехода с преемницей.
## Границы попыток принадлежат главе. Состояние мира здесь только читается.
signal won
signal fallen
signal retried
signal withdrew

const Course := preload("res://scripts/chapter/r26/SeaCourse.gd")
const Crossing := preload("res://scripts/chapter/r26/SeaCrossing.gd")
const GROUNDED := "Три пробоины. Судно село на мель."
var _arena: Dictionary
var _section := 0
var _calm := false
var _place := ""
var _arrival := 0.0
var _singing: Node


func setup(host, world) -> void:
	_calm = world.screen == "vout"
	_place = world.data.screens[world.screen].title
	_arena = world.current_arena()
	if not _calm:
		_section = int(world.screen.right(1)) - 1
	var vertices: Array = world.blueprint().vertices
	var colors := vertices.map(func(id): return "С" if StringName(id) in Equipment.BLUE else "Ф")
	var with_cork: bool = not _calm and world.has_fact("step:L2/S1")
	host.snd.enter(world.screen, "violet", "street" if _calm else "arena")
	withdrawn.connect(withdrew.emit)
	begin("sea", {
		"vertex_ids": vertices, "tri": colors, "done": ["float"] if with_cork else [],
		"results": {"song": ("11" if world.has_fact("result:L2:g") else "12") if _calm else "13"},
	})
	if _calm and song == "11":
		# Субтитры идут поверх воды, но микширует голос тот же узел, что
		# и на причале. Повторный диалог не получит второе приглушение.
		_singing = host.get("speech")
		if is_instance_valid(_singing):
			_singing._duck_music(true)
	if world.battle == "defeat":
		# Продолжение после закрытия игры на экране поражения. Не сообщать
		# ещё одно поражение, пока игрок не начал следующую попытку.
		super.fail(GROUNDED)
		player.hit_points = 0
		_tick_hud(0)
	sound.connect(host.snd.cue)


func _create_board() -> Node2D:
	if _calm:
		var crossing := Crossing.new()
		crossing.heading = _place
		return crossing
	var route := Course.new()
	route.section = _section
	route.rules = _arena
	return route


func _start() -> void:
	var retrying := not hud.defeat.is_empty()
	super._start()
	if _calm:
		hud.hide()
		_engage()
		player.set_physics_process(false)
		field.set_process(false)
	if retrying:
		retried.emit()


func menu_action() -> String:
	return "Пропустить" if _calm and not _closed else super.menu_action()


func take_menu_action() -> void:
	if _calm:
		finish()
	else:
		super.take_menu_action()


func _input(event: InputEvent) -> void:
	if not _calm:
		super._input(event)
		return
	if _closed or get_tree().paused or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("toggle_pause_menu"): return
	if event is InputEventKey and event.keycode in [KEY_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		if clock.beat() > 0.35: finish()


# Залпы с борта используют тот же таймер и отпускание кнопки, что и на суше.
func press_signal() -> void:
	_firing = true
	if _volley <= 0.0:
		_fire()


func _fire() -> void:
	_volley += GameplayMetronome.T
	board.emit_wave()


func fail(_reason: String) -> void:
	if _active:
		super.fail(GROUNDED)
		fallen.emit()


func _end_song() -> void:
	if not is_instance_valid(_singing):
		return
	_singing._stop_voice()
	_singing._duck_music(false)
	_singing = null


func finish() -> void:
	if not _active:
		return
	if _calm:
		# В переходе с экипажем нет игрового «выигрыша» и фанфары.
		_end_song()
		_closed = true
		_active = false
		won.emit()
		return
	super.finish()
	_arrival = Feedback.FieldWindow.DURATION


func _process(delta: float) -> void:
	if _arrival > 0.0:
		board.fade_effects(delta)
		board.queue_redraw()
		_arrival -= delta
		if _arrival <= 0.0:
			won.emit()
		return
	super._process(delta)
	if is_instance_valid(_singing) and not board.singing():
		_end_song()
