extends Control

## У испытания нет доступа к сохранению. Из родительской сцены читается только
## начальная раскладка приборов и результаты подготовки на крупных планах.
signal completed
signal withdrawn
signal sound(key: String)

const Field := preload("res://scripts/chapter/TrialField.gd")
const Hud := preload("res://scripts/chapter/TrialHud.gd")
const Route := preload("res://scripts/chapter/TrialRoute.gd")
const Combat := preload("res://scripts/chapter/TrialCombat.gd")
const PLAYER := preload("res://scenes/Player.tscn")
const AREA := SceneUiContract.ARENA_RECT
const TITLES := {
	"treasure": "V-D1   ·   В пасти Левиафана",
	"sea": "V-D2   ·   Морской путь",
	"siege": "BV-D1   ·   Осаждённый город",
	"sluice": "B-D1   ·   Старый Шлюз",
	"traces": "B-D2   ·   Следы старой войны",
	"vault": "B-D3   ·   Леса и своды собора",
	"varn": "B-D4   ·   Варн-нежить",
	"battle": "B-D5   ·   Последняя линия",
	"race": "B-D5   ·   Отменённая гонка",
	"fight": "B-D6   ·   Рыцарь Двух Фонарей",
}

var room := ""
var flags: Array = []
var player: PlayerController
var field: Field
var hud: Hud
var board
var clock := GameplayMetronome.new()
var _positions := Node2D.new()
var _tri: Array
var _amp: Array
var _active := false
var _closed := false
var _volley := 0.0
var _placement := 0.0
var _firing := false
var _previous_hp := 30


func _ready() -> void:
	size = SceneUiContract.VIEW_RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_priority = 10
	var window := Control.new()
	window.position = AREA.position
	window.size = AREA.size
	window.clip_contents = true
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(window)
	window.add_child(_positions)
	_positions.position = -AREA.position
	hud = Hud.new()
	add_child(hud)
	hud.z_index = 5


func begin(room_id: String, state: Dictionary) -> void:
	if not TITLES.has(room_id):
		push_error("Неизвестная арена " + room_id)
		withdrawn.emit()
		return
	room = room_id
	flags = state.get("done", []).duplicate()
	_tri = state.get("tri", ["Ф", "Ф", "Ф"]).duplicate()
	_amp = state.get("amp", ["", "", "", ""]).duplicate()
	_start()


func _start() -> void:
	for child in _positions.get_children():
		_positions.remove_child(child)
		child.queue_free()
	clock.reset()
	_active = true
	_closed = false
	_firing = false
	_previous_hp = 30
	_volley = 0.0
	_placement = 0.0
	field = Field.new()
	player = PLAYER.instantiate()
	if room in ["varn", "battle", "fight"]:
		board = Combat.new()
	else:
		board = Route.new()
	_positions.add_child(board)
	_positions.add_child(field)
	_positions.add_child(player)
	field.setup(_tri, _amp)
	field.player = player
	player.crossbar_drive_impact.connect(_pry)
	player.hit_points_changed.connect(_health)
	player.crossbar_enabled = room != "sea"
	player.visible = room != "sea"
	hud.title = TITLES[room]
	hud.show_devices = room != "sea"
	hud.defeat = ""
	hud.feedback_left = 0
	hud.controls = "A / D   Румпель      Пробел   Рывок" if room == "sea" else "WASD   Ходьба      Пробел   Рывок"
	hud.update_queue(field)
	board.start(self)
	_tick_hud(0)


func _process(delta: float) -> void:
	if not _active:
		if not hud.defeat.is_empty():
			hud.queue_redraw()
		return
	clock.advance(delta)
	# Сохраняем долю такта, на которую кадр опоздал за метрономом.
	_volley = maxf(-GameplayMetronome.T, _volley - delta) if _firing else maxf(0, _volley - delta)
	_placement = maxf(0, _placement - delta)
	if _firing and _volley <= 0.00001:
		_fire()
	board.step(clock.beat(), delta)
	board.queue_redraw()
	_tick_hud(delta)


func _tick_hud(delta: float) -> void:
	hud.tick(delta, clock.beat(), player.hit_points, player.get_crossbar_readiness(), _volley, _placement, field.placed_count())


func _health(value: int) -> void:
	if value < _previous_hp:
		sound.emit("hit")
	_previous_hp = value
	if value <= 0:
		fail("Силы иссякли")


func _input(event: InputEvent) -> void:
	if room.is_empty() or _closed or get_tree().paused:
		return
	if event is InputEventKey and event.echo:
		return
	if event.is_action_released("resonator_volley"):
		_firing = false
	if not event.is_pressed():
		return
	var mouse := event as InputEventMouseButton
	var at := get_local_mouse_position()
	if mouse:
		at = get_global_transform_with_canvas().affine_inverse() * mouse.position
	var left := mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT
	var key := event as InputEventKey
	if event.is_action_pressed("toggle_pause_menu") or (key and key.keycode == KEY_ESCAPE) or (left and Hud.EXIT.has_point(at)):
		get_viewport().set_input_as_handled()
		_leave()
		return
	if not _active:
		if left and Hud.BACK.has_point(at):
			_leave()
		elif (left and Hud.RETRY.has_point(at)) or (key and key.keycode in [KEY_R, KEY_ENTER]):
			_start()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("dash"):
		sound.emit("jump")
	if room == "sea" or (mouse and not AREA.has_point(at)):
		return
	if event.is_action_pressed("place_resonator"):
		get_viewport().set_input_as_handled()
		if _placement > 0:
			hud.hint("Ещё мгновение до установки")
		elif field.put(at):
			player.play_action(&"place_resonator")
			sound.emit("place")
			_placement = ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN
			hud.update_queue(field)
		else:
			hud.hint("Выберите соседнюю клетку. Здесь уже есть прибор.")
	elif event.is_action_pressed("resonator_volley"):
		get_viewport().set_input_as_handled()
		if field.placed_count() == 0:
			hud.hint("Поставьте прибор правой кнопкой мыши")
		else:
			_firing = true
			if _volley <= 0:
				_fire()


func _fire() -> void:
	if field.fire_volley():
		_volley += GameplayMetronome.T


func _pry(origin: Vector2, _direction: Vector2, oriented: bool) -> void:
	if _active:
		field.deploy_prying_tool(origin, oriented)
		sound.emit("pry")
		board.pry(origin)


func fail(reason: String) -> void:
	if not _active:
		return
	_active = false
	_firing = false
	field.hold_result_presentation()
	player.controls_enabled = false
	hud.defeat = reason
	hud.queue_redraw()
	sound.emit("lose")


func finish() -> void:
	if _active:
		_closed = true
		_active = false
		player.controls_enabled = false
		field.hold_result_presentation()
		sound.emit("win")
		completed.emit()


func _leave() -> void:
	_active = false
	_closed = true
	player.controls_enabled = false
	field.hold_result_presentation()
	withdrawn.emit()
