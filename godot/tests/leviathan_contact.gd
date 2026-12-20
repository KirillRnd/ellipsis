extends SceneTree
## Проверка единых игровых фигур r26 в настоящем поле. Замеряем попадание
## в видимую дугу, просвет петли, два ядра Ф/С и обе причины разрыва.
const Field := preload("res://scripts/chapter/TrialField.gd")
const Contact := preload("res://scripts/resonance/ResonanceContact.gd")
const P := Vector2(586, 372)
const T := GameplayMetronome.T
var checks := 0
var failed := 0

class Victim extends Node2D:
	var hits := []
	func take_hit(n: int) -> void:
		hits.append(n)


func _initialize() -> void:
	_run.call_deferred()


func _check(test: bool, label: String) -> void:
	checks += 1
	if not test:
		failed += 1
		push_error(label)


func _run() -> void:
	var field := Field.new()
	root.add_child(field)
	field.set_process(false)
	field.physical_pairs = true
	var player := Victim.new()
	root.add_child(player)
	field.player = player
	player.position = P
	field.setup(["Ф", "Ф", "Ф"], ["", "", "", ""])
	var l := P - Vector2(72, 0)
	var r := P + Vector2(72, 0)
	field.fire_external(0, l, &"vein1", 0, &"enemy")
	field.fire_external(0, r, &"vein2", 0, &"enemy")
	field._process(T)
	_check(player.hits == [3], "При совпадении двух фронтов и Ф/Ф применяется только сильнейшее попадание")
	field._process(T)
	var snap := field.runtime_snapshot()
	var pair: Dictionary = snap.groups_by_type.ff[0]
	var path: PackedVector2Array = pair.contact_path
	_check(path.size() > 2 and Contact.pair_hits(pair, path[5], 0, 0), "Нить совмещена с нарисованной кривой")
	_check(Contact.pair_hits(pair, P, 0, 0), "Узел восьмёрки на середине хорды")
	for tip in pair.points:
		_check(Contact.pair_hits(pair, tip, 0, 0), "Концы дуги на фронтах")
		_check(not Contact.pair_hits(pair, P.lerp(tip, .66), 4, 0), "Петля оставляет свободную середину")
	var between := path[9].lerp(path[39], 0.5)
	_check(not Contact.pair_hits(pair, between, 0.01, 0) or between.distance_to(path[9]) < 4.0, "Просвет петли безопасен")
	_check(field.impact(path[5], 1, {}) == 0, "Сосуды не бьют сами себя")
	field.clear_field()
	field.fire_external(0, l, &"player", 0, &"player")
	field.fire_external(1, r, &"beacon", 0, &"environment")
	field._process(T * 1.75)
	pair = field.runtime_snapshot().groups_by_type.fs[0]
	_check(pair.points.size() == 2, "Оба ядра прострела видны")
	_check(field.impact(pair.points[0], 1, {}) == 6 and field.impact(pair.points[1], 1, {}) == 6,
			"Совместный Ф/С прибора и маяка поражает обе цели без вставки")
	_check(field.impact(P, 1, {}) == 0, "Ядра уже разошлись")
	var marks := {}
	_check(field.impact(pair.points[0], 1, marks) == 6 and field.impact(pair.points[0], 1, marks) == 0,
			"Одно ядро не наносит повторный урон одной цели")
	field._process(T * .4)
	_check(field.impact(field.runtime_snapshot().groups_by_type.fs[0].points[0], 1, {}) == 6,
			"Прострел продолжается за первой целью")
	field.clear_field()
	# Небольшой сдвиг приборов. За один кадр фронты прошли всего 2,88,
	# но ядра успели уйти от точки встречи дальше радиуса цели.
	field.fire_external(0, P - Vector2(144.25, 0), &"player", 0, &"player")
	field.fire_external(1, P + Vector2(144.25, 0), &"beacon", 0, &"environment")
	field._process(2.0 * T)
	_check(field.impact(P, 0, {}) == 0, "До встречи фронтов прострела нет")
	field._process(1.0 / 30)
	var first_frame := field.runtime_snapshot().groups_by_type.fs[0] as Dictionary
	_check(P.distance_to(first_frame.points[0]) > 25 and field.impact(P, 0, {}) == 6,
			"Точка рождения прострела не теряется между кадрами")
	field._process(1.0 / 30)
	_check(field.impact(P, 0, {}) == 0, "Шлейф не бьёт после пролёта ядра")
	field.clear_field()
	field.fire_external(0, l, &"player", 0, &"player")
	field.deploy_prying_tool(P, true)
	field._process(T)
	_check(field.impact(P, 2, {}) == 0 and field.wave_hits(P, 2, {}) == 0, "Ковырялка разрывает свой фронт")
	field.clear_field()
	player.hits.clear()
	field.fire_external(0, l, &"vein1", 0, &"enemy")
	field.fire_external(0, r, &"vein2", 0, &"enemy")
	field.deploy_prying_tool(P, true)
	field._process(T)
	_check(player.hits.is_empty(), "Под Ковырялкой гаснут круги и дуга")
	field.clear_field()
	field.fire_external(0, l, &"beacon", 0, &"environment")
	field.fire_external(6, r, &"scarlet", 0, &"enemy")
	field._process(T)
	_check(Contact.suppressed(field.runtime_snapshot(), P), "На стыке несовместимых цветов виден разрыв")
	_check(player.hits.is_empty() and field.impact(P, 10, {}) == 0, "Несовместимые фронты в разрыве не наносят урон")
	field.free()
	player.free()
	print("r26 contacts: %d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
