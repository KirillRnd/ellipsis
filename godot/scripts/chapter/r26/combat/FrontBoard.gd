extends "res://scripts/chapter/TrialBoard.gd"

const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const Lens := preload("res://scripts/ui/HealthLens.gd")
const T := GameplayMetronome.T
const CENTER := Vector2(586, 367)
const TROOPS := preload("res://assets/chapter/r26/combat/troops.png")
const EMBER := preload("res://assets/actors/resonator_red_base.png")
const COBALT := preload("res://assets/actors/beacon_blue_base.png")

var floor_parts: Array[Rect2] = []
var previous: Vector2
var passage: Vector2
var plate: Texture2D
var opened := true
var finished := 0.0
var entrance_marked := false


func walkable_surface() -> Rect2:
	return SceneUiContract.VIEW_RECT


func start(trial) -> void:
	super.start(trial)
	previous = origin
	field.ground = self
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func layout(background: Texture2D, start_point: Vector2, end_point: Vector2, paths: Array[Rect2]) -> void:
	plate = background
	origin = start_point
	passage = end_point
	floor_parts = paths
	player.set_movement_bounds(AREA)
	hud.title = game.rules.title


func on_ground(point: Vector2) -> bool:
	for path in floor_parts:
		if path.has_point(point):
			return true
	return false


func can_place(point: Vector2) -> bool:
	return on_ground(point)


func walk() -> void:
	# Проверяем и промежуточные точки рывка. У поворота остаётся
	# скольжение вдоль стены, за узкую щель перескочить нельзя.
	var travel := player.position - previous
	var count := maxi(1, ceili(travel.length() / 8.0))
	var stride := travel / count
	var next := previous
	for i in count:
		if on_ground(next + stride):
			next += stride
		elif on_ground(next + Vector2(stride.x, 0)):
			next.x += stride.x
		elif on_ground(next + Vector2(0, stride.y)):
			next.y += stride.y
	player.position = next
	previous = next


func leave_through_exit(radius := 45.0) -> void:
	if opened and player.position.distance_to(passage) < radius:
		game.finish()


func fade_effects(delta: float) -> void:
	super.fade_effects(delta)
	if game._won:
		finished += delta


func light_exit(at: Vector2, normal: Vector2, strength := 1.0) -> void:
	var pulse := .72 + .28 * cos(beat * 2.4)
	var color := Color("ffdb88")
	Surf.glow(self, at, Vector2(200, 125), Color(color, strength * .7), normal.angle())
	var flow := .5 - .5 * cos(beat * 2.4)
	Surf.glow(self, at + normal * (16 * flow - 8), Vector2(102, 62),
			Color(Color("fff3c9"), strength * pulse), normal.angle() + PI * .5)
	for i in 3:
		var t := fposmod(beat * .33 + i * .33, 1)
		var p := at + normal * (61 * t - 36) + normal.orthogonal() * (i - 1) * 28
		Surf.paint(self, Surf.SPRAY, Surf.GLINT, p, Vector2(47, 21),
				Color(Color("ffecb3"), sin(t * PI) * strength * .77), normal.angle() + PI * .5)


func person(id: String, p: Vector2, hp: int) -> Dictionary:
	return {"id": id, "p": p, "hp": hp, "max_hp": hp, "marks": {}, "down": -10.0,
			"strike": -1, "power": 0, "last": -3.0, "next": 1.0, "shots": 0}


func strike(unit: Dictionary, amount: int) -> int:
	# При каскаде в одну долю остаётся сильнейший удар.
	if unit.hp <= 0 or amount <= 0:
		return 0
	if unit.strike != floori(beat):
		unit.power = 0
		unit.strike = floori(beat)
	var damage_now := maxi(0, amount - int(unit.power))
	if damage_now == 0:
		return 0
	unit.power = amount
	unit.hp = maxi(0, unit.hp - damage_now)
	feedback.strike(unit.id)
	if unit.hp <= 0:
		unit.down = beat
		game.sound.emit("release")
	else:
		game.sound.emit("pair" if amount >= 6 else "stone")
	return damage_now


func touch_target(unit: Dictionary, radius: float, armor := false) -> int:
	if unit.hp <= 0:
		return 0
	var amount: int = field.impact(unit.p, radius, unit.marks)
	if armor and amount < ArenaResonanceField.MIXED_RESONANCE_DAMAGE:
		return 0
	return strike(unit, amount)


func bar(unit: Dictionary, offset := 43.0, always := false) -> void:
	if unit.hp <= 0 or (not always and unit.hp >= unit.max_hp):
		return
	var at := Vector2(unit.p) + Vector2(0, offset)
	var width := clampf(unit.max_hp * 3.0, 60, 161)
	Lens.draw(self, Rect2(at.x - width * .5, at.y, width, 11), unit.hp, unit.max_hp, true)


func paint(tex: Texture2D, at: Vector2, extent: Vector2, angle := 0.0,
		tone := Color.WHITE, part := Rect2(), shadow := 4.0) -> void:
	if not part.has_area():
		part = Rect2(Vector2.ZERO, tex.get_size())
	if shadow > 0.0:
		Surf.paint(self, tex, part, at + Vector2(-shadow * .63, shadow), extent,
				Color("170d16", tone.a * .57), angle)
	Surf.paint(self, tex, part, at, extent, tone, angle)


func troop(unit: Dictionary, facing: Vector2, blue := false, moving := false,
		open := false, scale_factor := 1.0) -> void:
	var frame := 3 if open else (1 + floori(beat * 4) % 2 if moving else 0)
	var cell := TROOPS.get_size() / Vector2(4, 2)
	var rect := Rect2(cell * Vector2(frame, 1 if blue else 0) + Vector2(2, 2), cell - Vector2(4, 4))
	var at := Vector2(unit.p) + feedback.kick(unit.id)
	var tone := feedback.tint(unit.id)
	var angle := facing.angle() + PI * .5
	if unit.hp == 0:
		var phase := smoothstep(0, .45, beat - float(unit.down))
		tone = tone.lerp(Color("726775bd"), phase)
		angle += .52 * phase
		at += facing * (-11 * phase)
	paint(TROOPS, at, Vector2(92, 92) * scale_factor, angle, tone, rect)


func lens(tex: Texture2D, p: Vector2, size: float, tint: Color, strength: float, angle := 0.0) -> void:
	var extent := tex.get_size()
	extent *= size / maxf(extent.x, extent.y)
	paint(tex, p, extent, angle)
	if strength > 0.0:
		Surf.glow(self, p, Vector2.ONE * size * 2.25, Color(tint, strength * .88))
		Surf.glow(self, p, Vector2.ONE * size * .82, Color(Color.WHITE, strength))
