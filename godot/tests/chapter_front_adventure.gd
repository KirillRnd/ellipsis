extends SceneTree

const Game := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Waves := preload("res://scripts/chapter/r26/VioletWaves.gd")
const Kit := preload("res://scripts/chapter/ChapterEquipment.gd")
const SCENE := preload("res://scenes/Adventure.tscn")
const T := GameplayMetronome.T
var stage: Adventure
var logic := Waves.new()
var world := Game.new()
var model := {}
var field: AdventureResonanceField
var checks := 0
var failed := 0


func _initialize() -> void:
	root.get_node("Progress").persistence_enabled = false
	_run.call_deferred()


func _check(ok: bool, key: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(key)


func _start(colors: String, amps: Array) -> void:
	var symbols := Array(colors.split(""))
	model = {"world": world, "s": {"tri":symbols, "amp":amps, "bag":Kit.BLUE_ITEMS,
			"results":{}, "room":"vh", "devices":{}}}
	logic.restore({"id":"vh", "disc":1, "name":"Верстак"}, model.s, SceneUiContract.STAGE_RECT)
	logic.targets = {}


func _place(p: Vector2) -> void:
	_check(logic.place(p, model.s) == "", "Постановка в " + str(p))
	stage._process(.6)


func _swap() -> void:
	_start("ФСФ", ["Перекрестие", "", "", ""])
	var l := Vector2(250, 319)
	var r := Vector2(700, 350)
	_place(l)
	_place(r)
	field.fire_volley()
	_check(field._runtime.waves[0].origin == l, "Волна началась до обмена")
	_check(logic.balls[0].p == r and logic.balls[1].p == l, "Логика и физика поменялись местами")
	_check(model.s.devices.vh.balls[0].p == r, "Позиции запомнены")
	_place(Vector2(577, 203))
	field.fire_volley()
	_check(logic.balls[0].p == l and logic.balls[1].p == r, "Второй залп")


func _expand() -> void:
	_start("ФСФ", ["Плотная спираль", "", "", "Вставка Варна"])
	_place(Vector2(442, 348))
	logic.targets = {"deep":[721, 348, "f"]}
	field.fire_volley()
	var sensed := false
	for i in 245:
		field._process(T / 30)
		var contacts := logic.advance(T / 30)
		if not contacts.is_empty() and contacts[0].verb == "wave": sensed = true
	_check(sensed, "Приёмник за обычным пределом")
	_check(field._runtime.waves.size() == 1 and not logic.rays.is_empty(), "Возврат с дополнительного шага")


func _echo() -> void:
	_start("ФСФ", ["Вставка из ниши", "Вставка из галереи", "Переплетение", ""])
	for p in [Vector2(184, 332), Vector2(523, 326), Vector2(833, 358), Vector2(702, 222)]:
		_place(p)
	_check(not logic.ghost.is_empty(), "Переплетение повторяет третье и первое ребро")
	field.fire_volley()
	var visible := false
	var reflected := false
	for wave in field._runtime.waves:
		if wave.origin == Vector2(184, 332): visible = true
		if wave.origin.x < field.placement_rect.position.x: reflected = true
	_check(visible and reflected, "Старый прибор и его отражение вышли физически")
	_check(logic.ghost.is_empty() and model.s.devices.vh.ghost.is_empty(), "Повтор не остаётся в сохранении")


func _pair(colors: String, gear: Array, at: Vector2, expected: bool) -> void:
	_start(colors, gear)
	_place(Vector2(442, 348))
	_place(Vector2(730, 348))
	var kind := "ff" if colors == "ФФФ" else ("ss" if colors == "ССФ" else "fs")
	logic.targets = {"contact":[at.x, at.y, kind]}
	field.fire_volley()
	var seen := false
	for i in 75:
		field._process(T / 30)
		for contact in logic.advance(T / 30):
			if contact.verb == "pair": seen = true
	_check(seen == expected, "Область " + kind + " " + str(gear))
	if kind == "ss": _check(logic.physics.glass.visible, "Витраж на настоящем поле")


func _run() -> void:
	_check(world.load_data(), "Игровые данные")
	world.new_game()
	stage = SCENE.instantiate()
	root.add_child(stage)
	logic.bind(stage)
	field = stage.resonance_field()
	field.volley_fired.connect(func(fronts): logic.emitted(fronts, model))
	_swap()
	_expand()
	_echo()
	for color in ["ФФФ", "ФСФ"]:
		_pair(color, ["", "", "", ""], Vector2(586, 481), false)
		_pair(color, ["Вставка Крона", "", "", ""], Vector2(586, 481), true)
	_pair("ССФ", ["", "", "", ""], Vector2(586, 397), true)
	stage.free()
	root.get_node("Audio").stop_all_sfx()
	# Mixer drains real audio buffers even in accelerated fixed-fps tests.
	for i in 14:
		OS.delay_msec(10)
		await process_frame
	print("Front adventure: %d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
