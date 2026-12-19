extends "res://scripts/chapter/TrialBoard.gd"

## Живые препятствия двигаются в долях общего метронома. Рисунок берёт
## положения из этих же структур. На A1–A4 важен выход, убивать всех не нужно.
const STEP := ResonatorGameplayRules.WAVE_STEP_DISTANCE
const T := GameplayMetronome.T
const CENTER := Vector2(586, 367)
const PASSAGE := Rect2(162, 188, 848, 358)
const EXIT_RADIUS := 52.0
const RETURN_TO_GAP := Vector2(296, 367)
const TO_HEART := Vector2(876, 367)
const RINGS := [Vector2(350, 298), Vector2(580, 446), Vector2(810, 294)]
const RIDGES := [Vector2(382, 390), Vector2(607, 319), Vector2(815, 370)]
const SACS := [Vector2(280, 433), Vector2(506, 281), Vector2(716, 438), Vector2(891, 253)]
const VEINS := [Vector2(432, 367), Vector2(740, 367)]
const PLACES := [Vector2(431, 468), Vector2(604, 253), Vector2(800, 438), Vector2(286, 237),
	Vector2(503, 449), Vector2(845, 313)]
const BITE_TIME := 0.32
const HEART_HP := 100

var passage: Vector2
var folds: Array[Dictionary] = []
var pools: Array[Dictionary] = []
var brood: Array[Dictionary] = []
var spawned := 0
var vessels: Array[Dictionary] = []
var heart: Dictionary
var opening := -1.0
var bounds := PASSAGE
var finishing := 0.0
var previous_x := 0.0
var player_radius := 0.0


func walkable_surface() -> Rect2:
	return SceneUiContract.VIEW_RECT.grow(-18.0)


func setup() -> void:
	hud.title = game.rules.title if room == "d01/B6" else "Левиафан   ·   " + str(game.rules.title)
	origin = Vector2(194, 368)
	passage = Vector2(1002, 365)
	match room:
		"d01/A1":
			for i in 8:
				var p := Vector2(313 + 82 * i, CENTER.y + 48.0 * sin(i * 1.15))
				_add_fold(p, 34.0)
			hud.instruction = "На вдохе вода тянет к зубам. Смыкаясь, они отсекают путь."
			_tissue(0.0)
		"d01/A2":
			passage.y = 276
			player.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
			player_radius = ceilf((player.get_node("CollisionShape2D").shape as CircleShape2D).radius)
			var wall := StaticBody2D.new()
			add_child(wall)
			for p in RINGS:
				_add_fold(p, 45.0)
				var ring := folds.back() as Dictionary
				ring.upper = _valve(wall, ring.half)
				ring.lower = _valve(wall, ring.half)
			_tissue(0.0)
			hud.instruction = "Белая кайма бежит по стенке перед сокращением кольца."
		"d01/A3":
			passage.y = 470
			for i in RIDGES.size():
				var p: Vector2 = RIDGES[i]
				_add_fold(p, 48.0)
				folds[i].lo = p.y if i != 1 else AREA.position.y
				folds[i].hi = p.y if i == 1 else AREA.end.y
			for i in 4:
				_spawn()
			hud.instruction = "Из расщелин выползают паразиты. Среди складок виден вросший в стенку борт."
		"d01/A4":
			passage.y = 458
			for i in 6:
				_spawn(i >= 4)
			for p in SACS:
				pools.append({"p": p, "size": 0.0, "active": false, "strength": 0.0})
			_acid()
			hud.instruction = "Желудочный сок заливает низины. Между ними остаются островки сухой ткани."
		"d01/A5", "d01/B6":
			var boss := room == "d01/B6"
			origin = Vector2(571, 499)
			# Вся комната сосудов находится в пределах досягаемости хотя
			# бы одного фронта. Большой залп не меняет скорости отдельной волны.
			bounds = Rect2(292, 217, 588, 300)
			for i in VEINS.size():
				var emitter := _organ(i, VEINS[i], 42 if boss else 28)
				emitter.next = 1.5 + (0.25 if boss else 1.0) * i
				if game.crossroads:
					emitter.hp = 0
				vessels.append(emitter)
			heart = _organ(2, CENTER, HEART_HP)
			if game.crossroads:
				origin = CENTER
				hud.instruction = "Слева за проломом виден трюм. Справа бьётся сердце."
			elif boss:
				hud.instruction = "Перед сердцем два боковых сосуда. Токи перебегают с одного на другой."
			else:
				hud.instruction = "В стенках пробегают разряды. Перед каждым импульсом сосуд набухает."
	previous_x = origin.x
	player.set_movement_bounds(bounds)


func _describe() -> void:
	match room:
		"d01/A1": hud.objective = "Доберитесь до глотки"
		"d01/A2": hud.objective = "Пройдите мышечные кольца"
		"d01/A3": hud.objective = "Проберитесь к затонувшему судну"
		"d01/A4": hud.objective = "Выберитесь из желудка"
		_:
			if game.crossroads:
				hud.objective = "Сосуды затихли"
			elif opening >= 0.0:
				hud.objective = "Остановите сердце     %d / %d" % [heart.hp, heart.max_hp]
			else:
				hud.objective = "Остановите сосуды     %d / %d" % [int(vessels[0].hp <= 0) + int(vessels[1].hp <= 0), vessels.size()]


func update_board(delta: float) -> void:
	if game.crossroads:
		if player.position.distance_to(RETURN_TO_GAP) < EXIT_RADIUS:
			game.enter_passage("d01/gap")
		elif player.position.distance_to(TO_HEART) < EXIT_RADIUS:
			game.enter_passage("d01/B6")
		return
	match room:
		"d01/A1", "d01/A2": _tissue(delta)
		"d01/A3", "d01/A4":
			if room == "d01/A3":
				for ridge in folds:
					_block(ridge, false)
			else:
				_acid()
			_hunt(delta)
		_: _circulation()
	previous_x = player.position.x
	if game.rules.win == "reach" and player.position.distance_to(passage) < EXIT_RADIUS:
		flash(passage)
		game.finish()


func fade_effects(delta: float) -> void:
	super.fade_effects(delta)
	if game._won:
		finishing += delta


func _add_fold(p: Vector2, width: float) -> void:
	folds.append({"p": p, "half": width, "lo": 0.0, "hi": 0.0, "closed": false, "warning": 0.0})


func _valve(wall: StaticBody2D, half_width: float) -> CollisionShape2D:
	var block := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(half_width * 2.0, AREA.size.y)
	block.shape = shape
	wall.add_child(block)
	return block


# Обе половины кольца останавливают обычный ход и рывок в move_and_slide.
# Когда края сами идут навстречу, до следующего тика надо освободить тело.
func _contract(fold: Dictionary, impact: bool) -> void:
	var x := float(fold.p.x)
	fold.upper.position = Vector2(x, fold.lo - AREA.size.y * 0.5)
	fold.lower.position = Vector2(x, fold.hi + AREA.size.y * 0.5)
	var p := player.position
	var reach := float(fold.half) + player_radius
	if absf(p.x - x) >= reach:
		return
	if fold.closed:
		if impact and absf(p.x - x) <= float(fold.half):
			player.take_hit(6)
		p.x = x + (-reach if previous_x < x else reach)
	elif absf(p.x - x) <= float(fold.half):
		p.y = clampf(p.y, fold.lo + player_radius, fold.hi - player_radius)
	player.position = p


# Челюсть и пищевод используют одни физические границы, разный ритм движения.
func _tissue(delta: float) -> void:
	var jaw := room == "d01/A1"
	var cycle := 4.5 if jaw else 5.0
	if jaw:
		var age := fposmod(beat, cycle)
		var pull := smoothstep(0.25, 1.7, age) * (1.0 - smoothstep(1.7, 2.4, age))
		var p := player.position
		var strength := minf(1.0, absf(sin((p.x - 272.0) / 82.0 * PI)) + 0.24)
		p += Vector2(-85, 186 if p.y > CENTER.y else -186) * pull * delta * strength
		player.position = p.clamp(bounds.position, bounds.end)
	for i in folds.size():
		var fold := folds[i]
		var phase := fposmod(beat + (0.0 if jaw else 1.7 * i), cycle)
		var start := 1.7 if jaw else 1.9
		var end := 2.7 if jaw else 3.9
		var close := smoothstep(start, start+0.38, phase) * (1.0 - smoothstep(end, end+0.75, phase))
		var gap := lerpf(130.0 if jaw else 94.0, 0.0, close)
		fold.lo = float(fold.p.y) - gap
		fold.hi = float(fold.p.y) + gap
		fold.warning = smoothstep(start-0.8, start, phase) * (1.0 - smoothstep(start, start+0.4, phase))
		var shut := gap < 28.0
		var impact: bool = shut and not fold.closed
		if impact and (not jaw or i == 0):
			game.sound.emit("stone")
		fold.closed = shut
		if not jaw:
			_contract(fold, impact)
		elif delta > 0.0:
			_block(fold, impact)


func _block(fold: Dictionary, impact: bool) -> void:
	var p := player.position
	var left := float(fold.p.x) - float(fold.half)
	var right := float(fold.p.x) + float(fold.half)
	if maxf(p.x, previous_x) <= left or minf(p.x, previous_x) >= right:
		return
	if p.y > fold.lo + 17 and p.y < fold.hi - 17:
		return
	# Травмирует именно сжатие. О неподвижный край можно упираться.
	if impact and p.x > left and p.x < right:
		player.take_hit(6)
	if room == "d01/A1":
		if fold.closed:
			p.x = left if previous_x < fold.p.x else right
		else:
			p.y = clampf(p.y, fold.lo + 18.0, fold.hi - 18.0)
	elif previous_x <= left or previous_x >= right or fold.closed:
		p.x = left if previous_x < fold.p.x else right
	else:
		p.y = clampf(p.y, fold.lo + 18.0, fold.hi - 18.0)
	player.position = p.clamp(bounds.position, bounds.end)


func _acid() -> void:
	for i in pools.size():
		var pool := pools[i]
		var phase := fposmod(beat + i * 1.9, 4)
		var strength := smoothstep(0.12, 1.7, phase) * (1.0 - smoothstep(2.42, 3.85, phase))
		pool.strength = strength
		pool.size = 37 + 78 * strength
		pool.active = strength > 0.54
		if pool.active and player.position.distance_to(pool.p) <= pool.size:
			player.take_hit(4)


func _spawn(large := false) -> void:
	var p: Vector2 = PLACES[spawned]
	var hp := 11 if large else 4
	brood.append({"p": p, "id": spawned, "large": large, "hp": hp, "max_hp": hp, "marks": {},
			"phase": "hunt", "start": beat, "next": beat + 0.2 * spawned, "direction": p.direction_to(origin),
			"from": p, "to": p, "bitten": false})
	spawned += 1


func _hunt(delta: float) -> void:
	for i in range(brood.size()-1, -1, -1):
		var animal := brood[i]
		var p: Vector2 = animal.p
		var large: bool = animal.large
		var elapsed := beat - float(animal.start)
		if animal.phase == "dead":
			if elapsed > 0.44:
				brood.remove_at(i)
			continue
		var hit := field.impact(p, 33.0 if large else 20.0, animal.marks)
		if hit > 0:
			animal.hp -= hit
			feedback.strike(animal.id)
			if animal.hp <= 0:
				animal.phase = "dead"
				animal.start = beat
				flash(p, GOLD)
				game.sound.emit("release")
				continue
			game.sound.emit("pair" if hit >= 6 else "stone")
		var reach := 215.0 if large else 130.0
		match animal.phase:
			"hunt":
				animal.direction = p.direction_to(player.position)
				animal.p = p.move_toward(player.position, delta * (72.0 if large else 114.0))
				if beat >= animal.next and p.distance_to(player.position) < reach:
					animal.phase = "windup"
					animal.start = beat
					animal.from = animal.p
					animal.to = (p + Vector2(animal.direction) * reach).clamp(bounds.position, bounds.end)
			"windup":
				if elapsed >= (0.83 if large else 0.45):
					animal.phase = "bite"
					animal.start = beat
					animal.bitten = false
					game.sound.emit("cloth")
			"bite":
				animal.p = Vector2(animal.from).lerp(animal.to, minf(elapsed / BITE_TIME, 1.0))
				if not animal.bitten and Vector2(animal.p).distance_to(player.position) < (48.0 if large else 35.0):
					animal.bitten = true
					player.take_hit(7 if large else 4)
				if elapsed >= BITE_TIME:
					animal.phase = "recover"
					animal.start = beat
			"recover":
				if elapsed > (1.15 if large else 0.83):
					animal.phase = "hunt"
	if room == "d01/A3" and spawned < 6 and brood.size() < 4:
		_spawn()


func _organ(i: int, p: Vector2, hp: int) -> Dictionary:
	return {"id": i, "p": p, "hp": hp, "max_hp": hp, "next": 0.0, "marks": {},
			"shots": 0, "last": -1.0, "hit_beat": -1, "hit": 0}


func _pulse(organ: Dictionary) -> void:
	if organ.hp <= 0:
		return
	var core: bool = organ.id == 2
	var amount := field.impact(organ.p, 50.0 if core else 31.0, organ.marks)
	# Один спазм за удар сердца. Если в тот же удар дошла сильная дуга,
	# учитываем её целиком, не суммируя десятки касаний каскада.
	if floori(beat) != organ.hit_beat:
		organ.hit = 0
		organ.hit_beat = floori(beat)
	amount -= int(organ.hit)
	if amount > 0:
		organ.hit += amount
		organ.hp = maxi(0, organ.hp - amount)
		feedback.strike(organ.id)
		game.sound.emit("pair" if amount >= 6 else "stone")
		if organ.hp <= 0:
			success(organ.p, "", "release")
			return
	if beat >= organ.next:
		# У каждого живого источника свой постоянный ID. Его фронты не
		# пересекаются друг с другом даже в серии. Шаг всех волн общий.
		field.fire_external(0, organ.p, StringName("%s/%d" % [room, organ.id]), 0, &"enemy")
		organ.last = beat
		organ.shots += 1
		game.sound.emit("fire")
		organ.next += 2.0 if room == "d01/A5" else (2.5 if not core and organ.shots % 3 == 0 else 1.0)


func _circulation() -> void:
	if opening < 0:
		for vessel in vessels:
			_pulse(vessel)
		if vessels[0].hp > 0 or vessels[1].hp > 0:
			return
		if room == "d01/A5":
			_describe()
			game.finish()
			return
		opening = beat
		heart.next = beat + 1.0
		hud.instruction = "Сердце обнажилось. Стенки камеры сходятся."
		hud.hint("Сосуды затихли", LIT)
		game.sound.emit("weight")
	var pressure := smoothstep(0.0, 12.0, beat - opening)
	var half := Vector2(294 - 135 * pressure, 150 - 63 * pressure)
	bounds = Rect2(CENTER - half, 2.0 * half)
	player.set_movement_bounds(bounds)
	if beat - opening >= 0.72:
		_pulse(heart)
	if heart.hp <= 0:
		hud.objective = "Сердце остановилось"
		hud.instruction = "Всё стихло. Из трюма хлынула вода."
		game.finish()
