extends "res://scripts/chapter/r26/combat/FrontBoard.gd"

## У Рыцаря обе лампы принадлежат одной стороне, но каждая имеет
## собственную точку и сохраняет имя при повороте. На мосту и в зале
## сведение огней — одно движение.
const PRINCE := preload("res://assets/chapter/r26/combat/golden.png")
const CRON := preload("res://assets/actors/chapter/cron_topdown.png")
const LANTERN := Color("ffbf30")
var knight: Dictionary


func arrive(pos: Vector2, facing: Vector2) -> void:
	knight = person("knight", pos, 1)
	knight.facing = facing
	knight.moving = false
	knight.charge = 0.0
	knight.side = &"ally"
	knight.angle = .195


func advance_to(goal: Vector2, mark: Vector2, speed: float, delta: float) -> void:
	var p := Vector2(knight.p)
	knight.moving = p.distance_to(goal) > 8.0
	if knight.moving:
		knight.p = p.move_toward(goal, speed * delta)
	var direction := rotate_toward(Vector2(knight.facing).angle(), p.angle_to_point(mark), delta * 2.25)
	knight.facing = Vector2.from_angle(direction)
	knight.charge = 1.0 - smoothstep(.0, .74, knight.next - beat)


func _lantern_point(side: int) -> Vector2:
	var facing := Vector2(knight.facing)
	return Vector2(knight.p) + facing.orthogonal() * side * 33.0 + facing * 22.0


func cross_lamps(interval: float) -> void:
	var angle := Vector2(knight.facing).angle()
	for side in [-1, 1]:
		var origin := _lantern_point(side)
		var key := &"left_lamp" if side < 0 else &"right_lamp"
		field.launch(5, origin, key, angle + side * float(knight.angle), knight.side)
	knight.next = beat + interval
	knight.last = beat
	knight.shots += 1


func paint_knight() -> void:
	var frame := 0
	if knight.next - beat < .38 or beat - knight.last < .39:
		frame = 3
	elif knight.moving:
		frame = 1 + floori(beat * 4) % 2
	var angle := Vector2(knight.facing).angle() + PI * .5
	_golden(knight.p, angle, frame, true)
	for side in [-1, 1]:
		var origin := _lantern_point(side)
		var pulse := maxf(knight.charge, 1 - smoothstep(.0, .53, beat - knight.last))
		var direction: float = angle - PI * .5 + side * float(knight.angle)
		Surf.glow(self, origin, Vector2.ONE * (58 + 76 * pulse), Color(LANTERN, .47 + pulse * .53))
		Surf.glow(self, origin + Vector2.from_angle(direction) * pulse * 34,
				Vector2(41 + 129 * pulse, 28), Color(Color("fffbcb"), .4 + pulse * .54), direction)


func _golden(p: Vector2, angle: float, frame: int, commander := false) -> void:
	var cell := PRINCE.get_size() / Vector2(4, 2)
	var rect := Rect2(cell * Vector2(frame, 1 if commander else 0), cell)
	paint(PRINCE, p, Vector2.ONE * (139 if commander else 98), angle, Color.WHITE, rect)


func paint_cron(pos: Vector2, facing: Vector2, moving: bool, facing_shot: bool) -> void:
	var leg := 1 if moving and floori(beat * 4) % 2 else 0
	var cell := CRON.get_size() / Vector2(2, 1)
	var angle := facing.angle() + PI * .5
	paint(CRON, pos, Vector2.ONE * 119, angle, Color.WHITE, Rect2(cell * Vector2(leg, 0), cell))
	if facing_shot:
		Surf.glow(self, pos + Vector2(27, -42).rotated(angle), Vector2.ONE * 94, Color(ICE, .88))
