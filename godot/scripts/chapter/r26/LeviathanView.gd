extends "res://scripts/chapter/r26/LeviathanBoard.gd"

const Lens := preload("res://scripts/ui/HealthLens.gd")

## Одна основа. Корни зубов, сокращения, складки, брызги и сердцебиение
## остаются на игровом слое и живут в координатах самой арены.
const PLATE := preload("res://assets/chapter/r26/leviathan.png")
const ATLAS := preload("res://assets/chapter/r26/leviathan_atlas.png")
const CREATURE := Rect2(100, 57, 448, 511)
const HEART := Rect2(655, 18, 529, 566)
const VESSEL := Rect2(113, 625, 425, 590)
const TOOTH := Rect2(737, 589, 333, 652)
const HOLD := preload("res://assets/chapter/r26/hold.png")
const GAP := preload("res://assets/chapter/r26/membrane_open.png")
const BRINE := Color("b9e8ef")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const ACID := preload("res://assets/chapter/r26/surf/acid.png")


func _draw() -> void:
	draw_texture_rect(PLATE, AREA, false)
	match room:
		"d01/A1":
			_water()
			_teeth()
		"d01/A2", "d01/A3":
			for fold in folds:
				_ridge(fold)
		"d01/A4":
			for pool in pools:
				_pool(pool)
		_: _chamber()
	if game.rules.win == "reach":
		if room == "d01/A3":
			_passage(passage, HOLD, Vector2(0.88, 0.30), Vector2(0.15, 0.29), Color("fed79a"))
		elif room == "d01/A4":
			_passage(passage, GAP, Vector2(0.66, 0.4), Vector2(0.19, 0.34), Color("ff935d"))
		else:
			_passage(passage, HOLD, Vector2(0.16, 0.32), Vector2(0.17, 0.32), BRINE)
	for animal in brood:
		_parasite(animal)
	super._draw()


func _part(region: Rect2, center: Vector2, height: float, angle: float, tone: Color, stretch := 1.0) -> void:
	var size := Vector2(region.size.x / region.size.y * height * stretch, height)
	draw_set_transform(center, angle)
	draw_texture_rect_region(ATLAS, Rect2(Vector2(2, 4) - size / 2.0, size), region, Color("180b12", 0.6 * tone.a))
	draw_texture_rect_region(ATLAS, Rect2(-size / 2.0, size), region, tone)
	draw_set_transform(Vector2.ZERO)


func _water() -> void:
	var time := fposmod(beat, 4.5)
	# Две струи на вдохе расходятся к разным челюстям. Фаза и направление
	# те же, что у сноса в LeviathanBoard._tissue.
	var pull := smoothstep(.25, 1.7, time) * (1.0 - smoothstep(1.7, 2.4, time))
	Surf.glow(self, CENTER, AREA.size*Vector2(1.73,1.39), Color("164361", .13+pull*.26))
	for i in 28:
		var phase := fposmod(i*.618034+time/1.82,1.0)
		var side := 1.0 if i % 2 == 0 else -1.0
		var x := 158+floorf(i*.5)*68.0+sin(i*4.32)*27
		var flow := Vector2(-85+24*sin(i*1.72),186*side)
		var p := Vector2(x,CENTER.y)+flow*phase
		var size := Vector2(124+78*pull,38+20*cos(i*4.3))
		Surf.paint(self,Surf.SPRAY,Surf.JET,p,size,Color(BRINE,pull*.46*sin(PI*phase)),flow.angle())
		if i%2==0:
			Surf.paint(self,Surf.SPRAY,Surf.GLINT,Vector2(p.x,CENTER.y+sin(i*4.2)*94),
				Vector2(51,19),Color(BRINE,.09+.06*sin(i*7+beat*2.7)),.4)


func _teeth() -> void:
	for fold in folds:
		var x := float(fold.p.x)
		var tone := Color.WHITE.lerp(Color(1.5, 1.35, 1.3), fold.warning)
		var top := Vector2(x, float(fold.lo) - 87)
		var bottom := Vector2(x, float(fold.hi) + 87)
		_muscle(Vector2(x, AREA.position.y - 115), top, 123, tone)
		_muscle(Vector2(x, AREA.end.y + 115), bottom, 123, tone)
		_part(TOOTH, top, 180, PI - 0.27, tone, 0.88)
		_part(TOOTH, bottom, 180, -0.27, tone, 0.88)


func _ridge(fold: Dictionary) -> void:
	var x := float(fold.p.x)
	var top := Vector2(x, AREA.position.y - 20)
	var bottom := Vector2(x, AREA.end.y + 20)
	var tone := Color.WHITE.lerp(Color(2.15, 2.05, 2.0), fold.warning)
	if fold.lo > AREA.position.y:
		_muscle(top, Vector2(x, fold.lo), fold.half*2.15, tone)
	if fold.hi < AREA.end.y:
		_muscle(bottom, Vector2(x, fold.hi), fold.half*2.15, tone)


func _muscle(a: Vector2, b: Vector2, span: float, tone: Color) -> void:
	var length := a.distance_to(b)
	if length <= 1.0:
		return
	draw_set_transform(a, a.direction_to(b).angle())
	# Поверхность края мягко уходит в основание, оба конца и ширина
	# складки заданы теми же размерами, что и у прохода между ними.
	var width := span * 0.83
	var strip := clampf(length / 610.0, 0.26, 0.95)
	var lip := minf(38.0, length*0.25)
	var u := 0.02 + (0.96 - strip) * (0.5 + 0.5 * sin(a.x + a.y))
	for row in 9:
		var v := float(row) / 9.0
		var w := float(row + 1) / 9.0
		var y0 := width * (2.0 * v - 1.0)
		var y1 := width * (2.0 * w - 1.0)
		var x0 := length + lip * (sin(v * PI) - 0.67)
		var x1 := length + lip * (sin(w * PI) - 0.67)
		var c0 := Color(tone, smoothstep(0.0, 0.72, sin(v * PI)))
		var c1 := Color(tone, smoothstep(0.0, 0.72, sin(w * PI)))
		draw_polygon(PackedVector2Array([Vector2(-lip, y0), Vector2(x0 - lip, y0),
			Vector2(x1 - lip, y1), Vector2(-lip, y1)]),
			PackedColorArray([c0, c0, c1, c1]), PackedVector2Array([Vector2(u, v*0.092),
			Vector2(u+strip, v*0.092), Vector2(u+strip, w*0.092), Vector2(u, w*0.092)]), PLATE)
		draw_polygon(PackedVector2Array([Vector2(x0 - lip, y0), Vector2(x0+lip, y0),
			Vector2(x1+lip, y1), Vector2(x1 - lip, y1)]),
			PackedColorArray([c0, Color(tone, 0), Color(tone, 0), c1]),
			PackedVector2Array([Vector2(u+strip, v*0.092), Vector2(1, v*0.092),
			Vector2(1, w*0.092), Vector2(u+strip, w*0.092)]), PLATE)
	draw_set_transform(Vector2.ZERO)


func _pool(pool: Dictionary) -> void:
	var point: Vector2 = pool.p
	var radius := float(pool.size)
	var strength := float(pool.strength)
	if radius<=0: return
	# На листе 384×384 вода занимает 374×369. Совмещаем её светлую
	# кромку с зоной действия и показываем кипение активной лужи.
	var tint := Color(.87,1.13,1.08,.72+.18*strength) if pool.active else Color(.77,.85,.82,.39+.34*strength)
	Surf.paint(self,ACID,Rect2(0,0,384,384),point,Vector2(2.054,2.081)*radius,tint,point.x*.051)
	if not pool.active: return
	for i in 8:
		var t := fposmod(beat*.78+i*.663,1.0)
		var center := point+Vector2.from_angle(point.y+i*2.39)*radius*(.21+.53*fposmod(i*.43,1.0))
		var size := Vector2(35,32)*(.64+.55*t)
		Surf.paint(self,Surf.SPRAY,Surf.BUBBLES,center,size,Color("f4ffa2",sin(t*PI)*strength),i*1.72)


func _parasite(animal: Dictionary) -> void:
	var center := Vector2(animal.p) + feedback.kick(animal.id)
	var tone := feedback.tint(animal.id)
	var angle := Vector2(animal.direction).angle() - 1.72
	var size := 110.0 if animal.large else 70.0
	var stretch := 1.0
	var t := beat - float(animal.start)
	match animal.phase:
		"windup":
			var pressure := smoothstep(0.0, 0.83 if animal.large else 0.45, t)
			stretch += pressure * 0.32
			size *= 1.0 - pressure * 0.23
			tone = tone.lerp(Color(1.6, 1.0, 0.64), pressure)
		"bite":
			size *= 1.3
			stretch = 0.67
		"dead":
			tone.a = 1.0 - clampf(t / 0.44, 0.0, 1.0)
			size *= 0.5 + 0.5 * tone.a
			angle += t * 1.8
		_:
			angle += sin(beat * TAU + animal.id) * 0.14
			stretch += sin(beat * 9.0 + animal.id) * 0.06
	_part(CREATURE, center, size, angle, tone, stretch)
	if animal.phase != "dead":
		_health(animal, 54, center.y - (62 if animal.large else 43))


# Сквозь складки виден фрагмент той же живописи, что в трюме и у пролома.
# Свет ложится на пол со стороны прохода, узкий край уходит под стенку.
func _passage(p: Vector2, plate: Texture2D, uv: Vector2, span: Vector2, light: Color) -> void:
	var side := 1.0 if p.x > CENTER.x else -1.0
	var pulse := sin(beat * 1.8) * 0.5 + 0.5
	var size := Vector2(92, 111) * (1.0 + 0.04 * pulse)
	var glow := Color(light, 0.26 + 0.13*pulse)
	var inner := Color.WHITE.lerp(Color(light, 1.0), 0.14)
	var outer := Color("2c1025", 0.0)
	var tip := p + Vector2(side*10, 0)
	var ray := Vector2(side*56.0, 0)
	for i in 24:
		var a := Vector2.from_angle(TAU * float(i) / 24)
		var b := Vector2.from_angle(TAU * float(i+1) / 24)
		draw_primitive(PackedVector2Array([p, p + size*a*1.5 - ray, p + size*b*1.5 - ray]),
			PackedColorArray([glow, Color(glow, 0), Color(glow, 0)]), PackedVector2Array())
	for i in 32:
		var a := TAU * float(i) / 32
		var b := TAU * float(i + 1) / 32
		var u := Vector2.from_angle(a) * (1.0 + 0.08 * sin(a * 3.0))
		var v := Vector2.from_angle(b) * (1.0 + 0.08 * sin(b * 3.0))
		var first := tip + size*u*0.68
		var last := tip + size*v*0.68
		draw_primitive(PackedVector2Array([tip, first, last]),
			PackedColorArray([Color(Color.WHITE*(1.15 + pulse*0.21), 1.0), inner, inner]),
			PackedVector2Array([uv, uv+span*u*0.68, uv+span*v*0.68]), plate)
		draw_primitive(PackedVector2Array([first, tip+size*u, tip+size*v, last]),
			PackedColorArray([inner, outer, outer, inner]),
			PackedVector2Array([uv+span*u*0.68, uv+span*u, uv+span*v, uv+span*v*0.68]), plate)
	for edge: int in [-1, 1]:
		var start := p + Vector2(side*129, edge*73)
		var end := p + Vector2(-side*59, edge*91)
		_muscle(start, end, 54, Color.WHITE.lerp(light, 0.32))


func _chamber() -> void:
	# Фактические края сдвигаются вместе с нарисованными.
	var floor_edge := bounds.grow(48.0)
	var pulse := maxf(0.0, cos(beat*TAU)) if heart.hp > 0 else 0.0
	var tone := Color(1.05 + pulse*0.15, 0.95, 1.0)
	for side: int in [-1, 1]:
		var inner := floor_edge.get_center() + side * floor_edge.size * 0.5
		var outer := AREA.get_center() + side * AREA.size * 0.5
		var along := (inner + outer) * 0.5
		_muscle(Vector2(AREA.position.x, along.y), Vector2(AREA.end.x+64, along.y), absf(inner.y - outer.y), tone)
		_muscle(Vector2(along.x, AREA.position.y), Vector2(along.x, AREA.end.y+64), absf(inner.x - outer.x), tone)
	for vein in vessels:
		var p: Vector2 = vein.p
		var angle := 0.31 if vein.id == 0 else PI + 0.32
		var strength := _charge(vein)
		var tint := feedback.tint(vein.id)
		if vein.hp == 0:
			tint = Color("695b6ce5")
		_part(VESSEL, p - Vector2.DOWN.rotated(angle) * 15 + feedback.kick(vein.id), 178 + strength * 24, angle, tint)
		if vein.hp > 0:
			_glow(vein, strength)
			_health(vein, 100, p.y - 111)
	if room == "d01/B6":
		var open := 0.0 if opening < 0 else smoothstep(0.0, 0.72, beat - opening)
		var intensity := 1.0 - smoothstep(0.0, 0.76, finishing)
		var span := 167.0 + open * 36.0 + pulse * 17.0
		var tint := Color("75525fed").lerp(feedback.tint(2), open)
		_part(HEART, CENTER + feedback.kick(2), span * (0.83 + intensity * 0.17), 0.0, tint * Color(1, intensity, intensity, 1))
		if open > 0.0 and heart.hp > 0:
			_glow(heart, _charge(heart))
		if open >= 1.0 and heart.hp > 0:
			Lens.draw(self, Rect2(CENTER.x - 212, AREA.end.y - 38, 424, 20), heart.hp, heart.max_hp, true)
		if finishing > 0.0:
			var start := AREA.end.x - finishing * 1100
			Surf.glow(self,Vector2(start+544,CENTER.y),Vector2(2060,2320),Color("bcf3ff",.95))
			for i in 9:
				var p := Vector2(start+92+19*sin(i*8.6), AREA.position.y+23+i*76)
				Surf.paint(self,Surf.SPRAY,Surf.JET,p,Vector2(300,144),Color("e9fffe",.89),PI+.13*cos(i*3.1))


func _glow(organ: Dictionary, strength: float) -> void:
	var elapsed := beat - float(organ.last)
	var flash := 1.0 - smoothstep(0.0, 0.45, elapsed) if organ.last >= 0.0 else 0.0
	var power := maxf(strength, flash)
	Surf.glow(self, organ.p, Vector2.ONE * (112 + 134 * power), Color(ResonanceCatalog.color_spec(0).color, 0.32 + 0.68 * power))
	Surf.glow(self, organ.p, Vector2.ONE * (42 + 62 * power), Color(Color.WHITE, power * power))


func _charge(organ: Dictionary) -> float:
	return smoothstep(0.0, 0.72, 0.72 - (float(organ.next) - beat)) if organ.hp > 0 else 0.0


func _health(organ: Dictionary, span: float, y: float) -> void:
	var bg := Rect2(organ.p.x - span*0.5, y, span, 5)
	var ratio := float(organ.hp) / float(organ.max_hp)
	draw_rect(bg, Color(0.02, 0.015, 0.025, 0.85))
	draw_rect(Rect2(bg.position, Vector2(span * ratio, 5)), Color(0.26, 0.78, 1.0, 0.90))
	draw_rect(bg, Color(0.82, 0.92, 1.0, 0.55), false, 1.0)
