extends SceneTree

## Проверяем прохождение от собранного Чертежа через FrontTrial
## до фронта и касания на настоящей арене. По обе стороны ребра
## могут стоять два прибора одного цвета.
const Game := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Fight := preload("res://scripts/chapter/r26/combat/FrontTrial.gd")
const T := GameplayMetronome.T
const FF := ["player-violet-tyrian", "player-violet-lissajous", "player-violet-third"]
const FS := ["player-violet-tyrian", "player-blue-first", "player-violet-third"]
const SS := ["player-blue-second", "player-blue-first", "player-violet-lissajous"]
const EMPTY := ["", "", ""]
var world := Game.new()
var snd := preload("res://scripts/chapter/ChapterSound.gd").new()
var trial: Fight
var checks := 0
var failed := 0


func _initialize() -> void:
	var progress := root.get_node_or_null("Progress")
	if progress: progress.persistence_enabled = false
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _start(vertices: Array, edges: Array, center := ""):
	if trial: trial.free()
	world.new_game()
	for id in ["Первый Синий", "Второй Синий", "Ребро · полоса", "Ребро · отражение",
			"Ребро · повтор", "Центр · возврат волн", "Путевой усилитель"]:
		world._s.facts["item:" + id] = true
	for side in ["s", "o", "g"]:
		if side in edges: world._s.facts["reward:5:" + side] = true
	_check(world.set_blueprint(vertices, edges, center), "Сборка " + str(edges) + " " + center)
	world._enter("d03/A1")
	trial = Fight.new()
	root.add_child(trial)
	trial.setup(self, world)
	trial.field._audio = null
	_check(trial.field.devices[0].resonator_instance_id == StringName(vertices[0]), "Сохранён номер прибора")
	return trial.field


func _widen(vertices: Array, edges: Array) -> int:
	var f = _start(vertices, edges)
	_check(f.put(Vector2(442, 348)) and f.put(Vector2(730, 348)), "Приборы первого ребра")
	_check(f.fire_volley(), "Выстрел пары")
	for i in 75: f._process(T / 30)
	# Между приборами 288. Два фронта радиуса 180 пересекаются
	# на 108 выше и ниже середины. Касание девятью пикселями дальше
	# отличает обычную дугу от усиленной и для Ф/Ф, и для Ф/С.
	_check(f.impact(Vector2(586, 456), 1.0, {}) >= 6, "Достижение пересечения")
	return f.impact(Vector2(586, 465), 1.0, {})


func _width() -> void:
	for vertices in [FF, FS]:
		var before := _widen(vertices, EMPTY)
		var changed := _widen(vertices, ["cron", "", ""])
		var other := _widen(vertices, ["", "", "cron"])
		print("Cron ", vertices[1], " control ", before, " equipped ", changed, " other ", other)
		_check(before < 6 and changed >= 6 and other == before, "Только пара Крона поражает край")


func _reflection(edges: Array, returning := false) -> int:
	var f = _start(SS, edges, "varn" if returning else "")
	_check(f.put(Vector2(202, 348)) and f.fire_volley(), "Левая сторона")
	var marks := {}
	var hits := 0
	for i in 212:
		f._process(T / 30)
		hits += f.wave_hits(Vector2(142, 348), 1.0, marks)
	print("Reflection ", edges, " return ", returning, " hits ", hits)
	return hits


func _garden(edges: Array) -> void:
	var f = _start(FS, edges)
	var points := [Vector2(226, 348), Vector2(514, 348), Vector2(706, 348), Vector2(898, 348)]
	for p in points: _check(f.put(p), "Установка и перенос " + str(p))
	var moved: bool = "garden" in [edges[0], edges[2]]
	_check(moved == (not f.previous.is_empty()), "След после переноса")
	for i in 2:
		_check(f.fire_volley(), "Залп после переноса")
		var doubled := i == 0 and moved
		_check(f._runtime.waves.size() == (4 if doubled else 3), "Дополнительная волна только в первом залпе")
		var marks := {}
		var hits := 0
		for k in 98:
			f._process(T / 30)
			hits += f.wave_hits(Vector2(202, 348), 1.0, marks)
		_check(hits == (1 if doubled else 0), "Поражение от прежнего места")
		_check(f.previous.is_empty(), "След снят")


func _varn(vertices: Array) -> void:
	var f = _start(vertices, EMPTY, "varn")
	_check(f.put(Vector2(442, 348)) and f.put(Vector2(586, 348)) and f.put(Vector2(730, 348)), "Собраны все три")
	_check(f.fire_volley(), "Выстрел с центром")
	f.fire_external(6, Vector2(810, 373), &"red", .0, &"enemy")
	for i in 120: f._process(T / 30)
	var ordinary := true
	for wave in f._runtime.waves:
		ordinary = ordinary and wave.owner == &"player" and wave.extent < wave.previous_extent
	_check(f._runtime.waves.size() == 3 and ordinary, "Обратно идут только три личные волны")
	for i in 78: f._process(T / 30)
	_check(f._runtime.waves.is_empty(), "Возврат заканчивается у начала")


func _reach(returning: bool) -> void:
	var f = _start(FS, ["s", "", ""], "varn" if returning else "")
	for p in [Vector2(322, 348), Vector2(586, 468), Vector2(730, 348)]:
		_check(f.put(p), "Три разных прибора")
	_check(f.fire_volley(), "Дальность и скорость")
	for wave in f._runtime.waves:
		var paired: bool = wave.resonator_instance_id in FS.slice(0, 2)
		var radius := 306.0 if paired else 234.0
		_check(wave.get("effect_radius", 234.0) == radius, "Шаг волны только на своём ребре")
	for tick in 60:
		f._process(T / 30)
	for wave in f._runtime.waves: _check(is_equal_approx(wave.extent, 144), "Одинаковая скорость")
	for tick in 60: f._process(T / 30)
	_check(f._runtime.waves.size() == (3 if returning else 2), "Третий прибор дошёл раньше")
	for wave in f._runtime.waves:
		if wave.resonator_instance_id == FF[2]:
			_check(wave.extent < wave.previous_extent, "Непарный уже вернулся")
		else:
			_check(is_equal_approx(wave.extent, 288), "Четыре шага от источника")
	if returning:
		for tick in 90: f._process(T / 30)
		_check(f._runtime.waves.size() == 2, "Две усиленные волны ещё в пути")
		for wave in f._runtime.waves:
			_check(is_equal_approx(wave.extent, 108), "Обратный ход от нового предела")


func _weave() -> void:
	var wider := _widen(FF, ["niche", "cron", "g"])
	var plain := _widen(FF, ["g", "cron", "niche"])
	_check(wider >= 6 and plain < 6, "З1 переносит полосу только на два других ребра")
	var f = _start(FS, ["niche", "cron", "g"])
	for p in [Vector2(202, 348), Vector2(586, 348), Vector2(946, 348)]:
		_check(f.put(p), "Край для отражения")
	_check(f.fire_volley(), "З1 с отражением")
	var reflected := 0
	for wave in f._runtime.waves:
		if wave.origin.x > SceneUiContract.ARENA_RECT.end.x: reflected += 1
	_check(reflected == 1, "Ниша отражает у другой стены на втором ребре")


func _swap() -> void:
	var f = _start(FS, ["o", "", ""])
	var a := Vector2(202, 348)
	var b := Vector2(586, 348)
	var c := Vector2(946, 348)
	_check(f.put(a) and f.fire_volley(), "Один остаётся")
	_check(f.queue_entries()[0].position == a, "Без второго обмена нет")
	_check(f.put(b) and f.put(c), "Все три стоят")
	for i in 2:
		_check(f.fire_volley(), "Д5")
		var volley: Array = f._runtime.waves.slice(-3)
		var old := [a, b, c] if i == 0 else [b, a, c]
		var next := [b, a, c] if i == 0 else [a, b, c]
		for j in 3:
			_check(volley[j].origin == old[j], "Волна стартовала из старой точки")
			_check(f.queue_entries()[j].position == next[j] and f._sources[j].position == next[j], "Прибор и очередь обменялись синхронно")
	_check(f.put(Vector2(442, 348)), "Ручной перенос после двойного обмена")


func _sides() -> void:
	for side in [&"enemy", &"ally", &"environment"]:
		var f = _start(FS, ["cron", "", ""], "varn")
		_check(f.put(Vector2(442, 348)) and f.fire_volley(), "Первая сторона")
		f.launch(1, Vector2(730, 348), &"beacon", 0.0, side)
		for i in 75: f._process(T / 30)
		var pair_exists: bool = f._snapshot.groups_by_type.has("fs")
		_check(pair_exists == (side != &"enemy"), "Совместимость " + str(side))
		if pair_exists:
			var group: Dictionary = f._snapshot.groups_by_type.fs[0]
			_check(f._group_can_damage_targets(group) and not f._group_is_enemy(group), "Совместное поражение не задевает владельца")
			_check(not group.has("extra_width"), "Маяк без ребра")
		else:
			_check(not f._snapshot.safe_zones.is_empty(), "Столкновение с противником оставило просвет")
		for i in 30: f._process(T / 30)
		_check(f._runtime.waves.size() == 1 and f._runtime.waves[0].owner == &"player", "Возврат только личного прибора")


func _run() -> void:
	root.get_node("SceneUI").hide()
	root.add_child(snd)
	_check(world.load_data(), "Загрузка данных")
	_width()
	_check(_reflection(EMPTY) == 1, "Обычная волна")
	_check(_reflection(["niche", "", ""]) == 2, "Отражение от стены")
	_check(_reflection(["", "niche", ""]) == 1, "Чужое ребро не отражает")
	_check(_reflection(["niche", "", ""], true) == 4, "Возврат прямой и отражённой волн")
	_garden(["garden", "", ""])
	_garden(["", "garden", ""])
	for vertices in [FF, FS, SS]: _varn(vertices)
	_reach(false)
	_reach(true)
	_weave()
	_swap()
	_sides()
	if trial: trial.free()
	snd.stop_all()
	root.get_node("Audio").stop_all_sfx()
	for i in 10: await process_frame
	snd.free()
	print("Front gear: %d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
