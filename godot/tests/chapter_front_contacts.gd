extends SceneTree

const Field := preload("res://scripts/chapter/r26/combat/FrontField.gd")
const T := GameplayMetronome.T
var checks := 0
var failed := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _initialize() -> void:
	_run.call_deferred()


func _short_chord() -> bool:
	# Луч едва задел просвет. Обе кромки разделены менее чем 0,05 px.
	var near := SafeZoneGeometry.make_zone("near", Vector2.ZERO, 1, Color.RED, "prying_tool")
	var far := SafeZoneGeometry.make_zone("far", Vector2(8, 8), 1, Color.BLUE, "prying_tool")
	var path := PackedVector2Array([Vector2(-1, .99985), Vector2(1, .99985)])
	for clip in [SafeZoneGeometry.clip_polyline, SafeZoneGeometry.clip_multiline]:
		var pieces: Dictionary = clip.call(path, [far, near], Color.WHITE)
		_check(pieces.boundaries.size() == 2, "Обе кромки короткой хорды")
		_check(pieces.visible_segments.size() == 2, "Две видимые части")
		for side in pieces.boundaries:
			_check(side.safe_zone_center == Vector2.ZERO and side.safe_zone_color == Color.RED, "Кромка нужной зоны")
	return true


func _field() -> Field:
	var field := Field.new()
	root.add_child(field)
	field.set_process(false)
	field.setup(["Ф", "Ф", "Ф"], ["", "", "", ""])
	field.physical_pairs = true
	field._audio = null
	return field


func _beacon(color: int) -> void:
	var field := _field()
	# Шлюз А4 на первом такте. Положение маяка задают ось и плечо.
	var device := Vector2(556, 310) + Vector2.from_angle(.63) * 96
	var trigger := field.snap_placement_position(Vector2(754, 480))
	var target := Vector2(839, 272)
	field.launch(1, device, &"pivot", 0.0, &"environment")
	field.launch(color, trigger, &"player", 0.0, &"player")
	var damage := 0
	var marks := {}
	var formed := false
	for tick in 102:
		field._process(T / 30)
		formed = formed or field._snapshot.groups_by_type.has("ss" if color else "fs")
		damage = maxi(damage, field.impact(target, 30, marks))
	_check(formed, "Синий маяк дал пару с игроком")
	_check(damage >= 6, "На верхней тяге А4 есть резонанс, цвет %d, урон %d" % [color, damage])
	field.free()


func _fracture() -> void:
	var field := _field()
	var center := Vector2(557, 343)
	field.launch(6, center - Vector2(48, 0), &"red_left")
	field.launch(6, center + Vector2(48, 0), &"red_right")
	var seen := false
	var active := false
	var strikes := 0
	for tick in 200:
		field._process(T / 60)
		var current: bool = field._snapshot.groups_by_type.has("kk")
		if not active and current:
			_check(seen, "Сначала трещина")
			strikes += 1
		active = current
		if not field.inlay._shapes.is_empty(): seen = true
	_check(strikes == 1, "Одна вспышка, пока та же пара ещё расходится")
	field.free()


func _mosaic() -> void:
	var field := _field()
	var center := Vector2(586, 340)
	var first := PackedVector2Array()
	var warning := false
	var danger := false
	var safe := false
	var filled := false
	var relit := false
	for tick in 230:
		if tick == 0 or tick == 95:
			field.launch(5, Vector2(430, 307), &"lamp1", .195, &"ally")
			field.launch(5, Vector2(430, 373), &"lamp2", -.195, &"ally")
		field._process(T / 30)
		for tile in field.inlay._gold.values():
			if not Geometry2D.is_point_in_polygon(center, tile.poly): continue
			if first.is_empty():
				first = tile.poly.duplicate()
				warning = not tile.active
			if not tile.active and tile.age > 1.33: filled = true
			if tile.active:
				if not danger:
					danger = field.impact(center, 3, {}) >= 6
					field.deploy_prying_tool(center, false)
				elif field.protected_at(center):
					safe = field.impact(center, 3, {}) == 0
				elif filled:
					relit = first == tile.poly and field.impact(center, 3, {}) >= 6
	_check(warning and danger and filled, "Проявление, удар и закрепление")
	_check(safe, "Ковырялка оставляет просвет в плитке")
	_check(relit, "Второй залп зажигает ту же неподвижную плитку")
	field.clear_waves()
	_check(field.inlay._gold.is_empty(), "Последний свет погас")
	field.free()


func _run() -> void:
	_check(_short_chord(), "Проверка касательного пересечения")
	_beacon(0)
	_beacon(1)
	_fracture()
	_mosaic()
	print("Front contact: %d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
