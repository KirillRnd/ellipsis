extends "res://scripts/chapter/r26/SeaWater.gd"

## От берега до маяка. Ось гряд задана в тех же координатах, что на
## рисунке №02. Номера гряд со сносом и число пробоин приходят из r26.
const WATERWAYS := [
	{"name": "День", "xs": [245, 174, 263, 205, 119, 178, 95], "width": 76.0,
		"jets": [1, -1], "strength": 132.0, "sky": Color("fff9ee"),
		"cue": "Пройдите между башнями. Дальше синие бакены слева, фиолетовые справа. Поперечная пена выдаёт снос. После трёх пробоин придётся вернуться к началу участка."},
	{"name": "Сумерки", "xs": [153, 221, 164, 238, 285, 207, 147], "width": 56.0,
		"jets": [-1, 1, 1, -1], "strength": 151.0, "sky": Color("a885bc"),
		"cue": "Волна с борта зажигает бакены. За каждой грядой течение может перемениться."},
	{"name": "Ночь", "xs": [194, 135, 210, 265, 186, 118, 185], "width": 39.0,
		"jets": [1, -1, 1, -1, 1, -1], "strength": 175.0, "sky": Color("334678"),
		"cue": "Ориентируйтесь по огням и светлой пене. У последней гряды синий огонь унесло в море."},
]
const EXTRA := 20.0
const JET_LEAD := 1.65
var section: int
var rules: Dictionary
var _water: Dictionary
var _jets := {}
var _lit := {}


func setup() -> void:
	super.setup()
	_water = WATERWAYS[section]
	water_tint = _water.sky
	channel = _water.xs.map(func(x): return AREA.position.x + float(x) * AREA.size.x / 400.0)
	for n in rules.surge.size():
		_jets[int(rules.surge[n]) - 1] = _water.jets[n]
	hud.title = "%s   ·   %s" % [rules.title, _water.name]
	hud.instruction = _water.cue
	hud.controls = "Волна (%s) расширяет проход. Можно удерживать." % hud.bindings.resonator_volley


func _describe() -> void:
	super._describe()
	hud.objective = "Гряды   %d / %d" % [index, int(rules.gates)]
	if reflector:
		hud.sea_gear = "Проход шире"
		hud.controls = "Ведите судно по светлой воде."
	else:
		hud.sea_gear = "Волна идёт" if next_wave > beat else "Волна готова"
	hud.sea_cue = "Поперёк курса!" if _surge() else "По пене"


func _harbour_gate(row: int) -> bool:
	return section==0 and row==0


func _has_marker(row: int, side: int) -> bool:
	return not (section==2 and row==channel.size()-1 and side < 0)


func _buoy_offset() -> float:
	if _harbour_gate(index): return float(_water.width) + EXTRA + 34.0
	return super._buoy_offset()


func _width() -> float:
	return float(_water.width) + (EXTRA if reflector else 0.0)


func _surge() -> bool:
	return _jets.has(index) and _until(index) <= JET_LEAD


func _current(at: float) -> float:
	var remaining := FIRST + index * INTERVAL - at
	var strength := sin(clampf(remaining / JET_LEAD, 0.0, 1.0) * PI)
	var base := (32.0 + section * 5.0) * sin(at * 1.18)
	return base + strength * float(_jets.get(index, 0)) * float(_water.strength)


func signal_buoy() -> void:
	game.press_signal()


func emit_wave() -> void:
	field.fire_external(field.devices[0].color_index, player.position, &"ship", 0.0, &"player")
	game.sound.emit("fire" if field.devices[0].color_index == 0 else "wave")
	next_wave = game.clock.beat() + 1.0


func _light_channel(buoy: Vector2) -> void:
	reflector = true
	_lit[index] = true
	success(buoy, "Огни вспыхнули. Теперь проход шире." if _lit.size() == 1 else "", "receiver")


func update_board(delta: float) -> void:
	var previous := index
	super.update_board(delta)
	if previous != index:
		# Старые вехи остаются гореть за кормой. Впереди — новая пара.
		reflector = false
		marks.clear()
		hud.controls = "Волна (%s) расширяет проход. Можно удерживать." % hud.bindings.resonator_volley
	var approach := smoothstep(FIRST + (channel.size() - 2) * INTERVAL, FIRST + (channel.size() - 1) * INTERVAL, beat)
	if section == 1:
		water_tint = Color(_water.sky).lerp(WATERWAYS[2].sky, approach)
	elif section == 2:
		beacon = approach


func _draw_reef(i: int, y: float) -> void:
	if _jets.has(i):
		_draw_cross_foam(i, y)
	var lit := _lit.has(i)
	var offset := float(_water.width) + 34.0 + (EXTRA if lit or _harbour_gate(i) else 0.0)
	if i == index and lit:
		# Башни стоят на месте. После волны границы прохода отмечают блики.
		# Середина остаётся чистой даже в узком проходе ночной гряды.
		var span := maxf(0, WATERLINE-y)
		for side in [-1,1]:
			if not _has_marker(i,side): continue
			for j in 4:
				var phase := fposmod(beat*.41+j*.25,1.0)
				var center := Vector2(channel[i]+side*_width(), y+phase*span)
				var light := Color(Surf.BLUE if side < 0 else Surf.VIOLET, .86*sin(phase*PI)*smoothstep(0,36,span))
				Surf.paint(self,Surf.SPRAY,Surf.GLINT,center,Vector2(39,span*.48),light,.08*sin(j*12.7+beat))
	_draw_rocks(i, y, offset, lit)


func _draw_cross_foam(i: int, y: float) -> void:
	# Полоса входит в кадр раньше гряды, чтобы направление было видно
	# до сноса. В отличие от обычного кильватера, она бежит поперёк.
	var direction := float(_jets[i])
	var span := AREA.size.x+184
	for j in 11:
		# Вся полоса идёт в одном направлении. Отдельные гребни
		# поднимаются и опадают вразнобой, как перед настоящей грядой.
		var phase := 2.4*j+1.79*i
		var swell := .5+.5*sin(phase+beat*2.3)
		var travel := beat*175*direction+23*sin(phase+beat*.8)+13*cos(3.21*j+i)
		var x := AREA.position.x-92+fposmod(j*span/11+travel,span)
		var dy := 83+38*sin(phase+.9)+9*cos(beat*1.6+j*3.84)
		var size := Vector2(96+48*cos(phase*1.36)+30*swell,16+18*swell)
		var tilt := .13*cos(phase+beat*.57)-.03
		var light := Color("e2fcff",.28+.47*swell)
		var p := Vector2(x,y+dy)
		Surf.paint(self,Surf.SPRAY,Surf.JET,p,size,light,tilt,direction<0)
		Surf.paint(self,Surf.SPRAY,Surf.GLINT,p+Vector2(direction*size.x*.29,4),
			size*Vector2(.6,1.42),Color(light,.31*swell),tilt)
