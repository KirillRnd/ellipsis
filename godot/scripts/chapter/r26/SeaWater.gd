extends "res://scripts/chapter/TrialSea.gd"

## Унаследованы движение, таймер гряд, удары и волна с борта. Морская
## сцена №02 целиком рисует свой слой, включая след удара и поплавок.
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
var water_tint := Color.WHITE
var sunset := 0.0
var beacon := 0.0

func _harbour_gate(_row: int) -> bool:
	return false


func _draw() -> void:
	draw_texture_rect(WATER, AREA, false, water_tint)
	_draw_surface()
	if sunset>0: _draw_sunset()
	if beacon>0: _draw_beacon()
	for i in channel.size():
		var y := _foam_y(i)
		if y<AREA.position.y-46 or y>AREA.end.y+125: continue
		_draw_reef(i,y)
	_draw_boat()
	for effect in flashes:
		var left := float(effect.time)/.6
		var extent := Vector2(158,82)*(1.3-left*.66)
		Surf.paint(self,Surf.SPRAY,Surf.RINGS,effect.p,extent,Color(effect.color,left*.9))

func _draw_surface() -> void:
	# Небольшие разрывы белой кромки движутся с водой. На свободных
	# участках различим слабый снос, на гряде его перекрывает прибой.
	for j in 17:
		var v := fposmod(j*129.0+beat*RATE,AREA.size.y)
		var x := fposmod(j*457.0+foam_shift,AREA.size.x)
		var opacity := (.13+.05*sin(j*6.8+beat*3))*sin(PI*v/AREA.size.y)
		var p := AREA.position+Vector2(x,v)
		Surf.paint(self,Surf.SPRAY,Surf.GLINT,p,Vector2(82+27*cos(j*2.7),19),
			Color("deffff",opacity),-.3,j%2==0)

func _draw_sunset() -> void:
	for i in 12:
		var y := fposmod(i*74.0+beat*37.0,AREA.size.y)
		var sun := Vector2(837-.3*y+sin(i*8.6)*(16+y*.14),AREA.position.y+y)
		var bright := sunset*(.83-y*.0009)*(.78+.18*sin(beat*2.7+i))
		Surf.glow(self,sun,Vector2(250,108),Color("ff9f3f",bright*.16))
		Surf.paint(self,Surf.SPRAY,Surf.GLINT,sun,Vector2(108+y*.21,70),
			Color("ffca79",bright),-.16,i%2==0)

func _glow(p: Vector2, color: Color, strength: float, radius: float) -> void:
	Surf.glow(self,p,Vector2.ONE*radius*2.0,Color(color,strength*.89))
	Surf.glow(self,p,Vector2(14,15),Color(WHITE,strength))

func _draw_beacon() -> void:
	# Маяк снесло от левого края последней гряды. Он остался за ней,
	# в стороне от курса, и не дублирует бакен на его прежнем месте.
	var p := Vector2(float(channel.back())-156.0-beacon*68.0,36+141*beacon)
	var bearing := p.angle_to_point(player.position)+.28*sin(beat*1.7)
	var light := Surf.BLUE
	Surf.glow(self,p+Vector2.from_angle(bearing)*152,Vector2(530,111),Color(light,beacon*.21),bearing)
	for i in 2:
		var phase := fposmod(beat*.53+i*.5,1.0)
		var size := Vector2(118,84)*(1+phase)
		Surf.paint(self,Surf.SPRAY,Surf.RINGS,p,size,Color(light,beacon*(1-phase)*.86),.26*i)
	Surf.paint(self,Surf.RIG,Surf.BEACON,p,Vector2(83,83))
	_glow(p+Vector2(0,6),light,.89+.11*sin(beat*PI),73)

func _draw_mole(foot: Vector2) -> void:
	# Изогнутый мол подходит к фиолетовой башне справа по борту.
	for j in range(5, -1, -1):
		var dx := 88.0 + j * 148.0
		if foot.x + dx > AREA.end.x + 98: continue
		var point := foot + Vector2(dx, 0.00052 * dx * dx)
		Surf.paint(self,Surf.SPRAY,Surf.SPLASH,point+Vector2(0,30),Vector2(184,40),Color("e6ffffbd"))
		Surf.paint(self,Surf.SIGNS,Surf.WALL,point,Vector2(172,77),Color.WHITE,atan(dx*.00104))


func _draw_signal(at: Vector2, side: int, tower: bool, power: float) -> void:
	var which := 0 if side < 0 else 1
	var hue := Surf.BLUE if side < 0 else Surf.VIOLET
	var lamp := at - Vector2(0,74 if tower else 18)
	var rect: Rect2 = Surf.TOWERS[which] if tower else Surf.BUOYS[which]
	var size := Vector2(60,111) if tower else Vector2(36,54)
	Surf.paint(self,Surf.SIGNS,rect,at-Vector2(0,34 if tower else 0),size)
	_glow(lamp,hue,.57+.42*power,(34 if tower else 24)+power*31)


func _draw_rocks(i: int, y: float, offset: float, lights: bool) -> void:
	var center := float(channel[i])
	var gate := _harbour_gate(i)
	var power := 1.0 if lights else minf(1, feedback.left(i)*4.0)
	for side in [-1,1]:
		var edge: float = center+side*offset
		if gate and side==1:
			_draw_mole(Vector2(edge,y))
		for j in (0 if gate and side==1 else 11):
			var px: float = edge+side*(52+102*j)
			if px>AREA.end.x+57 or px<AREA.position.x-57: break
			var crest := Vector2(px,y+5*cos(j*2.8+i))
			var angle := .12*sin(j*4.3+i)
			var dim := Vector2(123+8*cos(j*2.8),37+7*sin(j*3.1+i))
			Surf.paint(self,Surf.RIG,Surf.ROCK,crest,dim,Color("d8d1c9").lerp(water_tint,.32),angle,(i+j)%2==1)
			var foam := crest+Vector2(0,12+2*sin(beat*PI+j))
			Surf.paint(self,Surf.SPRAY,Surf.SPLASH,foam,Vector2(114,29),
				Color("ebfbff",.71+.21*sin(j*4+beat*5)),angle,j%2==0)
		if _has_marker(i,side):
			_draw_signal(Vector2(edge,y),side,gate,power)

func _draw_boat() -> void:
	var p := player.position+feedback.kick(&"player")
	# Боковой рывок уже делает PlayerController. Кильватер и всплеск у
	# вёсел следуют за фактической скоростью, без второго таймера ввода.
	var across := player.velocity.x/maxf(1,player.movement_speed())
	var surge := smoothstep(1.03,1.85,absf(across))
	var heel := lean+clampf(across,-1,1)*surge*.11
	var drift_angle := heel+clampf((drift+across*30)*.0015,-.22,.22)
	var wake := p+Vector2(0,59).rotated(drift_angle)
	var tint := feedback.tint(&"player")
	Surf.paint(self,Surf.SPRAY,Surf.WAKE,wake,Vector2(156+45*surge,194+10*sin(beat*4)),
		Color("e1fbff",.73+.22*surge),drift_angle)
	if surge>0:
		var hit := p+Vector2(-signf(across)*55,27)
		Surf.paint(self,Surf.SPRAY,Surf.JET,hit,Vector2(148,63),Color(Color.WHITE,surge*.94),0,across<0)
	if "float" in flags:
		var cork := p+Vector2(_current(beat+.7)*.52,-92)
		var arc := cork-p
		Surf.paint(self,Surf.SPRAY,Surf.RINGS,cork,Vector2(55,28),Color("fbfeffbf"))
		Surf.paint(self,Surf.RIG,Surf.FLOAT,cork,Vector2(31,19),Color("fff4db"),arc.angle()+PI)
	_ship(p,heel,tint)
	var shock := feedback.left(&"player")/CombatTargetFeedback.HIT_DURATION
	if shock>0:
		var crash := p+Vector2(scrape_side*(57-22*shock),-8)
		Surf.paint(self,Surf.SPRAY,Surf.SPLASH,crash,Vector2(123,64),
			Color(Color.WHITE,shock),scrape_side*1.15)

func _ship(p: Vector2, heel: float, tint: Color) -> void:
	# Опоры находятся на корпусе. Вёсла вынесены за срез спрайта и
	# вращаются у уключин с общим для симуляции тактом.
	var stroke := sin(beat*TAU)
	for side in [-1,1]:
		for i in 3:
			var pin := p+Vector2(side*26,18+i*12.7).rotated(heel)
			var angle: float = heel+side*.27*stroke
			var blade := Vector2(side*37,0).rotated(angle)
			Surf.paint(self,Surf.RIG,Surf.OAR,pin+blade*.5,Vector2(42,8),tint,angle,side<0)
			Surf.paint(self,Surf.SPRAY,Surf.SPLASH,pin+blade,Vector2(30,14),
				Color("d3faff",.17+.54*maxf(0,cos(beat*TAU))),angle)
	draw_set_transform(p,heel)
	draw_texture_rect_region(Surf.RIG,Rect2(-55,-78,110,93),Rect2(50,6,220,186),tint)
	draw_texture_rect_region(Surf.RIG,Rect2(-24.5,15,49,64),Rect2(111,192,98,128),tint)
	draw_set_transform(Vector2.ZERO)
