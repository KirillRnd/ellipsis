extends "res://scripts/chapter/TrialBoard.gd"

const KNIGHT := preload("res://assets/actors/boss_golden_knight_topdown.png")
const VARN := preload("res://assets/actors/chapter/varn_topdown.png")
const CRON := preload("res://assets/actors/chapter/cron_topdown.png")
const RAHN := preload("res://assets/actors/rahn/rahn_anchor.png")
const POSTS := [Vector2(314, 233), Vector2(314, 477)]
const MIRRORS := [Vector2(848, 256), Vector2(427, 473), Vector2(765, 430)]
const SURVIVAL_BEATS := 23.0
const ENEMIES := 6

var boss := Vector2.ZERO
var aim := Vector2.ZERO
var next_attack := 3.0
var warning := false
var last_attack := -10.0
var health := 72
var max_health := 72
var recover_until := -1.0
var marks := {}
var leg := 0
var enemies: Array[Dictionary] = []
var spawned := 0
var breaches := 0
var losses := [0,0]
var fading: Array[Dictionary] = []
var arrival := 0.0
var cover := Vector2(333, 348)
var locked_until := -1.0
var lunge_start := Vector2.ZERO
var lunge_end := Vector2.ZERO
var struck := false
var intercepted := false


func setup() -> void:
	origin = Vector2(424, 350)
	player.set_movement_bounds(Rect2(210, 148, 817, 412))
	match room:
		"varn":
			origin = Vector2(325, 360)
			boss = MIRRORS[0]
			if "light" in flags:
				next_attack += 2
				hud.hint("Свет из колодца задержал Варна")
			if "mirror" in flags:
				max_health = 60
				health = max_health
				hud.hint("В отражении видны места, куда отступит Варн")
			hud.instruction = "Поставьте приборы по обе стороны Варна (%s). Держите %s для залпов и выходите из жёлтых полос." % [hud.bindings.place_resonator, hud.bindings.resonator_volley]
		"battle":
			boss = Vector2(984, 359)
			next_attack = 0.5
			hud.instruction = "Ставьте приборы на пути Красных (%s) и держите %s. Третий прорыв к постам сорвёт оборону." % [hud.bindings.place_resonator, hud.bindings.resonator_volley]
		"fight":
			boss = Vector2(855, 356)
			player.set_movement_bounds(Rect2(213, 154, 814, 387))
			hud.instruction = "Уклоняйтесь от выпадов. За синей заслонкой вы в безопасности. У края заслонки нажмите %s, чтобы её задержать." % hud.bindings.crossbar


func _describe() -> void:
	match room:
		"varn":
			hud.objective = "Одолейте Варна   %d / %d      ·      Зеркало   %d / 3" % [maxi(health, 0), max_health, leg+1]
		"battle":
			hud.objective = "Защитите посты   %d / %d      ·      Прорывы   %d / 3" % [index + breaches, ENEMIES, breaches]
		"fight":
			hud.objective = "Продержитесь до Крона   %.1f с      ·      %s" % [maxf(0, SURVIVAL_BEATS-arrival) * GameplayMetronome.T, "Под защитой" if _safe() else "На виду"]


func pry(contact: Vector2) -> void:
	if room == "fight" and contact.distance_to(cover) < 112:
		locked_until = beat + 3.5
		game.sound.emit("latch")
		hud.hint("Заслонка закреплена")


func update_board(delta: float) -> void:
	match room:
		"varn": _varn()
		"battle": _battle(delta)
		"fight": _fight(delta)


func _varn() -> void:
	var amount := field.impact(boss, 29, marks)
	# Проход сразу нескольких фронтов не должен пропускать смену зеркала.
	# Обычные волны складываются, на сильный резонанс Варн реагирует раз в такт.
	if beat >= recover_until and amount > 0:
		if amount >= 6:
			recover_until = beat + 0.88
			amount = mini(8, amount)
		health -= amount
		flash(boss, RED)
		game.sound.emit("pair" if amount >= 6 else "glass")
		if health <= 0:
			feedback.strike(leg)
			game.finish()
			return
		if leg < 2 and health * 3 <= max_health * (2-leg):
			# Leave the recoil in the broken mirror. The new image must
			# not look wounded before it has been hit in its own place.
			_retire(boss, boss.direction_to(player.position).angle() + PI * .5)
			leg += 1
			boss = MIRRORS[leg]
			flash(boss, GOLD)
			warning = false
			next_attack = beat + 1.8
			hud.hint("Варн сменил зеркало. Перенесите приборы.")
		else:
			feedback.strike(leg)
	elif amount > 0:
		# A front met the mirror during its recovery, without damage.
		feedback.strike(&"glance")
	if beat >= next_attack - 1.3 and not warning:
		aim = player.position
		warning = true
	if beat >= next_attack:
		warning = false
		last_attack = beat
		next_attack += 4 - 0.5 * leg
		var angle := boss.direction_to(aim).angle()
		field.fire_external(4, boss, &"varn", angle, &"enemy")
		game.sound.emit("fire")
		if _in_ray(player.position):
			damage(6)
	if player.position.distance_to(boss) < 43:
		damage(3)


func _in_ray(p: Vector2) -> bool:
	for offset in _angles():
		var direction := boss.direction_to(aim).rotated(offset)
		if (p - boss).dot(direction) >= 0 and absf((p - boss).cross(direction)) < 32:
			return true
	return false


func _angles() -> Array:
	return [-0.39, 0.0, 0.39] if leg == 2 else [0.0]


func _battle(delta: float) -> void:
	if spawned < ENEMIES and beat >= next_attack:
		var lane := spawned % 2
		var target: Vector2 = POSTS[lane]
		var p := Vector2(940, target.y)
		enemies.append({"p": p, "lane": lane, "id": spawned, "hp": 4, "marks": {}, "rate": 47.0 + spawned * 3.0})
		field.fire_external(6, p, StringName("scarlet-%d" % spawned), 0, &"enemy")
		game.sound.emit("fire")
		next_attack += 4
		spawned += 1
	for i in range(enemies.size()-1, -1, -1):
		var enemy := enemies[i]
		var target: Vector2 = POSTS[enemy.lane]
		var p := Vector2(enemy.p).move_toward(target, delta * enemy.rate)
		enemy.p = p
		var amount := field.impact(p, 26, enemy.marks)
		if amount > 0:
			enemy.hp -= amount
			feedback.strike(enemy.id)
			if enemy.hp > 0: game.sound.emit("pin")
		if enemy.hp <= 0:
			_retire(p)
			enemies.remove_at(i)
			index += 1
			success(p, "", "weight")
		elif p.distance_to(target) < 38:
			breaches += 1
			losses[enemy.lane] += 1
			feedback.strike(target)
			enemies.remove_at(i)
			flash(target, RED)
			hud.hint("Красные прорвались! Перенесите приборы к посту.", RED)
			if breaches >= 3:
				game.fail("Оборона постов прорвана")
				return
		elif p.distance_to(player.position) < 50:
			damage(5)
	if spawned == ENEMIES and enemies.is_empty():
		game.finish()


func _safe() -> bool:
	return player.position.x <= cover.x and absf(player.position.y - cover.y) <= 76


func _fight(delta: float) -> void:
	if beat > locked_until:
		cover.y = move_toward(cover.y, 348 + 119 * sin(beat * 0.8), delta * 126)
	arrival += delta / GameplayMetronome.T * (1.45 if _safe() else 1.0)
	if arrival >= SURVIVAL_BEATS:
		game.finish()
		return
	if beat - last_attack < 0.72:
		var t := ease((beat - last_attack) / 0.72, 0.5)
		boss = lunge_start.lerp(lunge_end, t)
		if intercepted and boss.x <= cover.x + 55:
			feedback.strike(&"shield")
			intercepted = false
		if not struck and not _safe() and boss.distance_to(player.position) < 67:
			struck = true
			damage(7)
		return
	if not warning:
		boss = boss.move_toward(Vector2(858, player.position.y), 320 * delta)
		if beat >= next_attack - 1.35:
			aim = player.position
			lunge_start = boss
			lunge_end = boss + boss.direction_to(aim) * (boss.distance_to(aim) + 60)
			lunge_end = lunge_end.clamp(Vector2(230, 160), Vector2(1000, 530))
			warning = true
	elif beat >= next_attack:
		intercepted = _safe()
		if intercepted:
			lunge_end.x = maxf(lunge_end.x, cover.x + 42)
			success(cover, "Щит выдержал выпад", "weight")
		warning = false
		struck = false
		last_attack = beat
		next_attack += 3.5
		game.sound.emit("fire")


func _retire(at: Vector2, angle := 0.0) -> void:
	fading.append({"at": at, "angle": angle, "left": CombatTargetFeedback.DEFEAT_DURATION})


func fade_effects(delta: float) -> void:
	super.fade_effects(delta)
	for i in range(fading.size()-1, -1, -1):
		fading[i].left -= delta
		if fading[i].left <= 0: fading.remove_at(i)


func _draw() -> void:
	for image in fading:
		var left := float(image.left)
		var hit := maxf(0, left-CombatTargetFeedback.DEFEAT_DURATION+CombatTargetFeedback.HIT_DURATION)
		var at: Vector2 = image.at + CombatTargetFeedback.offset(hit)
		var color := CombatTargetFeedback.tint(hit, true, left)
		if room == "varn":
			_actor_frame(VARN, at, 130, 0, image.angle, color)
		else:
			sprite(EMITTER, at, 81, color)
	match room:
		"varn":
			for i in MIRRORS.size():
				var p: Vector2 = MIRRORS[i]
				if i == leg or "mirror" in flags:
					ring(p, 44, GOLD if i == leg else ICE, i == leg)
			if warning or beat - last_attack < 0.25:
				for offset in _angles():
					var end := boss + boss.direction_to(aim).rotated(offset) * 1120
					draw_line(boss, end, Color(GOLD, 0.25 if warning else 0.84), 64, true)
					draw_dashed_line(boss, end, INK, 3, 18)
			var ready := warning or beat - last_attack < 0.25
			var direction := boss.direction_to(aim if ready else player.position)
			var shifted := boss + feedback.kick(leg)
			_actor_frame(VARN, shifted, 130, 1 if ready else 0, direction.angle() + PI * 0.5, feedback.tint(leg))
			if feedback.left(&"glance") > 0:
				var phase := feedback.left(&"glance") / CombatTargetFeedback.HIT_DURATION
				draw_arc(boss, 42, -PI * phase, PI * phase, 48, Color(ICE, phase), 6, true)
			tag(boss - Vector2(0, 53), "Варн  ·  %d" % maxi(0, health), GOLD)
		"battle":
			for i in POSTS.size():
				var p: Vector2 = POSTS[i]
				route(Vector2(948, p.y), p, Color(RED, 0.8))
				ring(p, 39, ICE, false)
				sprite(BEACON, p + feedback.kick(p), 62, feedback.tint(p))
				for n in losses[i]:
					var scar := p + Vector2(-14+14*n, 31)
					draw_line(scar, scar+Vector2(6,-14), INK, 7, true)
					draw_line(scar, scar+Vector2(6,-14), RED, 4, true)
				tag(p - Vector2(0, 46), "Пост %d" % (i+1), ICE)
			for enemy in enemies:
				var p := Vector2(enemy.p)
				ring(p, 27, RED, false)
				sprite(EMITTER, p + feedback.kick(enemy.id), 81, feedback.tint(enemy.id))
				for n in 4:
					draw_rect(Rect2(p.x-21+n*11, p.y-41, 10, 7), RED if n < enemy.hp else INK)
			sprite(RAHN, boss, 105)
			tag(boss - Vector2(0, 56), "Рахн", RED)
		"fight":
			var refuge := Rect2(205, cover.y-76, cover.x-205, 152)
			for band in 8:
				var part := Rect2(refuge.position, refuge.size)
				part.size.x *= (band + 1) / 8.0
				part.position.x = refuge.end.x - part.size.x
				draw_rect(part, Color(ICE, .036))
			draw_rect(refuge, Color(ICE, .8), false, 1.5)
			var shield := cover + feedback.kick(&"shield")
			draw_bar(shield.x, shield.y - 82, shield.y + 82, WHITE if feedback.left(&"shield") > 0 else ICE, true, 24.0)
			if beat <= locked_until:
				for side in [-1, 1]:
					var pin := shield + Vector2(0,side*61)
					draw_line(pin - Vector2(16,0), pin + Vector2(16,0), INK, 10)
					draw_line(pin - Vector2(16,0), pin + Vector2(16,0), GOLD, 6)
			tag(cover - Vector2(54, 91), "Укрытие", ICE)
			var cron := Vector2(157, 563 - 345 * arrival/SURVIVAL_BEATS)
			_actor_frame(CRON, cron, 115, floori(beat * 2) % 2, 0)
			tag(cron - Vector2(0, 46), "Крон", ICE)
			if warning:
				draw_line(lunge_start, lunge_end, Color(RED, 0.31), 128, true)
				draw_dashed_line(lunge_start, lunge_end, RED, 4, 17)
			ring(boss, 51, RED, warning)
			sprite(KNIGHT, boss, 111)
			for side in [-1,1]:
				var p := boss + Vector2(side*47, 21*sin(beat*2))
				draw_circle(p, 17, Color(GOLD, 0.37))
				draw_circle(p, 9, GOLD)
				draw_circle(p, 5, WHITE)
			tag(boss - Vector2(0, 55), "Рыцарь Двух Фонарей", GOLD)
	super._draw()


func _actor_frame(atlas: Texture2D, at: Vector2, span: float, frame: int, angle: float, tint := Color.WHITE) -> void:
	var side := atlas.get_height()
	var region := Rect2(frame * side, 0, side, side)
	draw_set_transform(at, angle)
	draw_texture_rect_region(atlas, Rect2(-span / 2, -span / 2, span, span), region, tint)
	draw_set_transform(Vector2.ZERO, 0)
