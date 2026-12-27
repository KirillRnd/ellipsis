extends Control

## У испытания нет доступа к сохранению. Из родительской сцены читается только
## начальная раскладка приборов и результаты подготовки на крупных планах.
signal completed
signal withdrawn
signal sound(key: String)

const Field := preload("res://scripts/chapter/TrialField.gd")
const Equipment := preload("res://scripts/chapter/ChapterEquipment.gd")
const Hud := preload("res://scripts/chapter/TrialHud.gd")
const Route := preload("res://scripts/chapter/TrialRoute.gd")
const Sea := preload("res://scripts/chapter/TrialSea.gd")
const Combat := preload("res://scripts/chapter/TrialCombat.gd")
const Feedback := preload("res://scripts/chapter/ChapterTrialFeedback.gd")
const PLAYER := preload("res://scenes/Player.tscn")
const AREA := SceneUiContract.ARENA_RECT
const TITLES := {
	"treasure": "В пасти Левиафана",
	"sea": "Морской путь",
	"siege": "Осаждённый город",
	"sluice": "Старый Шлюз",
	"traces": "Следы старой войны",
	"vault": "Леса и своды собора",
	"varn": "Варн-нежить",
	"battle": "Последняя линия",
	"race": "Отменённая гонка",
	"fight": "Рыцарь Двух Фонарей",
}

var room := ""
var flags: Array = []
var song := ""
var waiting_for_input := false
var player: PlayerController
var field: Field
var hud: Hud
var board
var clock := GameplayMetronome.new()
var _positions := Node2D.new()
var _window := Feedback.FieldWindow.new()
var _tri: Array
var _ids: Array[StringName]
var _amp: Array
var _active := false
var _closed := false
var _won := false
var _volley := 0.0
var _placement := 0.0
var _firing := false
var _previous_hp := 30


func _ready() -> void:
	size = SceneUiContract.VIEW_RECT.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_priority = 10
	var frame := preload("res://scripts/ui/HudSurface.gd").new()
	# Use the same window for the plate, actors, waves and pointer hit tests.
	frame.window = AREA
	frame.margins_only = true
	frame.size = size
	add_child(frame)
	add_child(_window)
	_window.add_child(_positions)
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
	song = str(state.get("results", {}).get("song", ""))
	if "Пробковый поплавок" in state.get("bag", []) and "float" not in flags:
		flags.append("float")
	_tri = state.get("tri", ["Ф", "Ф", "Ф"]).duplicate()
	_ids = Equipment.resolved_ids(_tri, state.get("vertex_ids", []), state.get("bag", []))
	_amp = state.get("amp", ["", "", "", ""]).duplicate()
	_start()


func _create_board() -> Node2D:
	if room in ["varn", "battle", "fight"]:
		return Combat.new()
	if room == "sea":
		return Sea.new()
	return Route.new()


func _create_field() -> Field:
	return Field.new()


func _start() -> void:
	for child in _positions.get_children():
		_positions.remove_child(child)
		child.queue_free()
	clock.reset()
	waiting_for_input = true
	hud.reset_attempt()
	_active = true
	_closed = false
	_won = false
	_firing = false
	_previous_hp = 30
	_volley = 0.0
	_placement = 0.0
	field = _create_field()
	player = PLAYER.instantiate()
	board = _create_board()
	_positions.add_child(board)
	_positions.add_child(field)
	_positions.add_child(player)
	field.setup(_tri, _amp, _ids)
	field.player = player
	player.crossbar_drive_impact.connect(_pry)
	player.hit_points_changed.connect(_health)
	player.crossbar_enabled = room != "sea"
	player.visible = room != "sea"
	hud.title = TITLES.get(room, "")
	hud.show_devices = room != "sea"
	hud.update_queue(field)
	board.start(self)
	# Нельзя случайно пустить часы удерживаемой с предыдущего экрана
	# клавишей. Все участники уже видны в своих исходных позициях.
	player.set_physics_process(false)
	field.set_process(false)
	_tick_hud(0)


func _engage() -> void:
	if not waiting_for_input:
		return
	waiting_for_input = false
	hud.waiting = false
	player.set_physics_process(true)
	field.set_process(true)


func _process(delta: float) -> void:
	if not _active:
		if not hud.defeat.is_empty():
			board.fade_effects(delta)
			board.queue_redraw()
			hud.queue_redraw()
		return
	if waiting_for_input:
		_tick_hud(delta)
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
	hud.tick(delta, player.hit_points, player.get_crossbar_readiness(), _volley, _placement, field.placed_count())


func _health(value: int) -> void:
	if value < _previous_hp:
		board.feedback.strike(&"player")
		sound.emit("hit")
	_previous_hp = value
	if value <= 0:
		# Поражение останавливает следующий такт HUD. Последний удар
		# должен погасить линзу уже под окном повтора.
		hud.health = 0
		fail("Судно село на мель" if room == "sea" else "Силы иссякли")


func set_menu_open(open: bool) -> void:
	# Don't change which nodes process the first move, a live fight or defeat.
	# Stop the entire subtree and discard holds released over the menu.
	if open:
		_firing = false
		player._cancel_crossbar_aim()
	process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT


func menu_action() -> String:
	return "" if _closed else "Отступить"


func take_menu_action() -> void:
	if not menu_action().is_empty(): _leave()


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
	# The chapter owns the menu, including while the defeat panel is open.
	if event.is_action_pressed("toggle_pause_menu") or (key and key.keycode == KEY_ESCAPE):
		return
	if mouse and not AREA.has_point(at):
		return
	if not _active:
		if left and hud.can_retreat and Hud.BACK.has_point(at):
			_leave()
		elif (left and hud.retry_button().has_point(at)) or (key and key.keycode in [KEY_R, KEY_ENTER]):
			_start()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
		_engage()
	if room != "sea" and (event.is_action_pressed("move_up") or event.is_action_pressed("move_down")
			or event.is_action_pressed("crossbar") or event.is_action_pressed("dash")):
		_engage()
	if event.is_action_pressed("dash") and not waiting_for_input:
		sound.emit("jump")
	if room == "sea":
		if not waiting_for_input and event.is_action_pressed("resonator_volley"):
			get_viewport().set_input_as_handled()
			board.signal_buoy()
		return
	if event.is_action_pressed("place_resonator"):
		get_viewport().set_input_as_handled()
		if _placement > 0:
			return
		if field.put(at):
			_engage()
			player.play_action(&"place_resonator")
			sound.emit("place")
			_placement = ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN
			hud.update_queue(field)
		else:
			board.rejected(field.snap_placement_position(at))
			hud.hint("Здесь прибор не встанет.")
	elif event.is_action_pressed("resonator_volley"):
		get_viewport().set_input_as_handled()
		if field.placed_count() == 0:
			hud.hint("Сначала установите резонатор.")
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
		_won = true
		_active = false
		player.controls_enabled = false
		field.hold_result_presentation()
		sound.emit("win")
		completed.emit()


func release_field(host) -> void:
	if _won and _window.get_parent() == self:
		_window.fade(host, board)


func _leave() -> void:
	_active = false
	_closed = true
	player.controls_enabled = false
	field.hold_result_presentation()
	withdrawn.emit()
