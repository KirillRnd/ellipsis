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


func _rims() -> void:
	# Наложение нескольких пробоин, выход из уже скрытой дуги, короткие
	# и длинные хорды, пересечение на стыке сегментов.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9452
	var zones := []
	for i in 48:
		var center := Vector2(rng.randf_range(-220,220), rng.randf_range(-220,220))
		zones.append(SafeZoneGeometry.make_zone(str(i), center, rng.randf_range(6,47),
				Color.RED if i%2 else Color.BLUE, "test"))
	var prepared := SafeZoneGeometry.prepare_zones(zones)
	for turn in 48:
		var path := PackedVector2Array()
		if turn % 2:
			for i in 20:
				path.append(Vector2(rng.randf_range(-229,229), rng.randf_range(-229,229)))
		else:
			path = DeveloperWaveGeometry.front_points({"geometry":"circle","origin":Vector2.ZERO,
					"extent":float(turn+1)*5., "angle":.67, "gap_half_angle":.31})
		var cut := SafeZoneGeometry.clip_polyline(path,prepared,Color.WHITE)
		var rim := SafeZoneGeometry.clip_polyline(path,prepared,Color.WHITE,-1,true,false)
		_check(rim.visible_segments.is_empty() and cut.boundaries == rim.boundaries,
				"Контур у той же пробоины %d" % turn)


func _field() -> Field:
	var field := Field.new()
	root.add_child(field)
	field.set_process(false)
	field.setup(["Ф", "Ф", "Ф"], ["", "", "", ""])
	field.physical_pairs = true
	field._audio = null
	return field


func _same_hits(field: Field, target: Vector2, radius: float, where: String) -> int:
	var original := {}
	var cached := {}
	field.cache_fronts = false
	var old := field.wave_hits(target, radius, original)
	field.cache_fronts = true
	var count := field.wave_hits(target, radius, cached)
	_check(old == count and original == cached, "Те же фронты и попадания " + where)
	_check(field.wave_hits(target, radius, cached) == 0, "Нет повторного урона " + where)
	return count


func _front_cache() -> void:
	var field := _field()
	var center := Vector2(557, 343)
	field.launch(0, center, &"slot", .0, &"player", .61)
	_check(_same_hits(field, center, 7, "новый залп") == 1, "Залп виден до следующего снимка")
	field._process(T)
	var ring: Dictionary = field._runtime.waves[0]
	var extent: float = ring.extent
	var cut := center + Vector2.RIGHT * extent
	var solid := center + Vector2.LEFT * extent
	_check(_same_hits(field, cut, 7, "разрыв") == 0, "Дуга действительно открыта")
	_check(_same_hits(field, solid, 7, "дуга") == 1, "Есть урон на противоположном краю")
	field.launch(1, solid, &"cron", .0, &"ally")
	_check(_same_hits(field, solid, 7, "союзник") == 2, "Старый снимок и свежий залп Крона")
	field.deploy_prying_tool(solid, true)
	field._process(T/60)
	_check(_same_hits(field, solid, 7, "просвет") == 0, "Подавление важнее обоих фронтов")
	field.clear_waves()
	field.launch(6, center, &"foe", .0, &"enemy")
	field._process(T)
	_check(_same_hits(field, solid, 7, "враг") == 0, "Красный не поражает своих")
	field.clear_waves()
	for color in [0, 3, 5]:
		field.launch(color, center, StringName(str(color)), .39, &"ally")
	for step in 4:
		field._process(T * .47)
		var cache: Dictionary = field._snapshot.front_points
		for wave in field._runtime.waves:
			var path: PackedVector2Array = cache[wave.id]
			for i in range(1, path.size(), 7):
				var midpoint := path[i-1].lerp(path[i], .5)
				var normal := path[i-1].direction_to(path[i]).orthogonal()
				for d in [0., 7., 7.001, -6.999, -7.001, 28., 29.]:
					var target := midpoint + normal * float(d)
					var old := DeveloperWaveGeometry.front_intersects_circle(wave, target, 7.)
					var hit := DeveloperWaveGeometry.cached_front_intersects_circle(wave, target, 7., cache)
					_check(old == hit, "Касание, %s сегмент %d отступ %.3f" % [wave.geometry, i, d])
	field.free()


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


func _barrage() -> void:
	# В трёх парах приборов получается девять Ф/С. Сравниваем
	# касания при общем буфере с прежними раздельными следами.
	var old := _field()
	var current := _field()
	old.pixel_mask = false
	for field in [old,current]:
		for i in 3:
			field.launch(0,Vector2(504,300+40*i),StringName("v%d"%i),0.,&"ally")
			field.launch(1,Vector2(668,300+40*i),StringName("b%d"%i),0.,&"ally")
		field._process(T*1.6)
		field.deploy_prying_tool(Vector2(587,232),false)
		field._process(T/60.)
	_check(current.streaks.visible and not old.streaks.visible, "На поле девять дружественных прострелов")
	var visible := false
	for x in range(411,768,19):
		for y in range(212,476,21):
			var p := Vector2(x,y)
			var a := {}
			var b := {}
			var original := old.impact(p,11.,a)
			var packed := current.impact(p,11.,b)
			visible = visible or packed>0
			_check(original==packed and a==b, "След не меняет попадание в %s" % p)
	_check(visible, "На поле прошёл урон")
	current.clear_waves()
	_check(not current.streaks.visible, "Очистка следов")
	current.free()
	old.free()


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
	_rims()
	_front_cache()
	_beacon(0)
	_beacon(1)
	_barrage()
	_fracture()
	_mosaic()
	print("Front contact: %d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
