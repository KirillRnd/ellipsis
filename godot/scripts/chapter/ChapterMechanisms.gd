extends RefCounted
## Physical changes on painted close-ups. The save holds the result, never the
## position of an animation. Changing rooms or loading a save settles every part.
const PARTS := "res://chapter/props/"
const PLATES := {
	"zoom-04": Vector2(756,504), "zoom-05": Vector2(756,504),
	"zoom-06": Vector2(756,504), "zoom-07": Vector2(756,504),
	"zoom-08": Vector2(756,504), "zoom-09": Vector2(756,504),
	"zoom-10": Vector2(756,504), "gates": Vector2(756,504),
	"town": Vector2(960,505), "district": Vector2(960,506),
	"river": Vector2(960,640), "camp": Vector2(672,378),
}
const BRASS := Color("bd874b")
const DARK := Color("342219")
const EDGE := Color("ffe4a0")
const LIGHT := Color("adf4ff")

var c
var m
var _size := Vector2.ZERO
var _scale := Vector2.ONE
var _known := {}
var _motion := {}
var _events := {}
var _masks := preload("res://scripts/chapter/ChapterDetailMasks.gd").new()


func bind(canvas) -> void:
	c = canvas
	m = c.host.model


func reset() -> void:
	_motion.clear()
	_events.clear()
	_known.clear()
	_size = PLATES.get(c.rm.id, Vector2.ZERO)
	_masks.reset(c, _size if _size != Vector2.ZERO else Vector2(1076,717))
	if _size == Vector2.ZERO: return
	_scale = c.rect.size / _size
	for flag in m.s.done: _known[flag] = true


func react(id: String, verb: String, item: String) -> void:
	if _size == Vector2.ZERO or verb in ["look","again"]: return
	if id.get_slice(".",0) != c.rm.id: return
	# A second click can shake a linkage without resetting an already installed part.
	for flag in m.s.done:
		if not _known.has(flag):
			_motion[flag] = 0.0
			_known[flag] = true
	_events[id] = {"age":0.0, "item":item, "verb":verb}


func tick(delta: float) -> bool:
	if _events.is_empty() and _motion.is_empty(): return false
	for id in _events.keys():
		_events[id].age += delta
		if _events[id].age >= 1.4: _events.erase(id)
	for flag in _motion.keys():
		_motion[flag] += delta
		if _motion[flag] >= 1.4: _motion.erase(flag)
	return true


func handles_wave(id: String) -> bool:
	return id in ["town.01","town.02","town.05","district.01","zoom-04.05",
		"zoom-06.04","zoom-10.04","gates.03"]


func target_at(p: Vector2) -> String:
	return _masks.target_at(p)


func _travel(flag: String, duration := .48) -> float:
	if not m.did(flag): return 0.0
	return smoothstep(0, duration, float(_motion.get(flag, duration)))


func _age(id: String) -> float:
	return float(_events.get(id, {}).get("age", 1.4))


func _stroke(id: String, duration := .78) -> float:
	return sin(PI * minf(1, _age(id) / duration)) if id in _events else 0.0


func _wave(id: String) -> float:
	return clampf(c.host.waves.feedback.get(id,0.0),0,1)


func _lit(id: String) -> bool:
	return id in m.s.get("lit_points", [])


func _light(p: Vector2, radius: float, color: Color, strength: float) -> void:
	if strength <= 0.0: return
	for i in range(7, 0, -1):
		c.draw_circle(p,radius*(.5+.32*i),Color(color,strength*.06))
	c.draw_circle(p, radius*.86, Color(color, strength*.6))
	c.draw_circle(p-Vector2.ONE*radius*.2,radius*.42,Color(Color.WHITE,strength*.89))


func _line(a: Vector2, b: Vector2, color: Color, width := 1.5) -> void:
	c.draw_line(a,b,color,width,true)


func _poly(points: PackedVector2Array, tint: Color) -> void:
	c.draw_colored_polygon(points,tint)


func _orient(p := Vector2.ZERO, angle := 0.0, stretch := Vector2.ONE) -> void:
	c.draw_set_transform(c.rect.position - c.position + p * _scale, angle, _scale*stretch)


func _piece(id: String, p: Vector2, dims: Vector2, angle := 0.0, tint := Color.WHITE) -> void:
	var image: Texture2D = c.texture(PARTS + id + ".png")
	_orient(p,angle)
	var dst := Rect2(-dims*.5, dims)
	c.draw_texture_rect(image,Rect2(dst.position+Vector2(1,2),dims),false,Color("190f0c",.38*tint.a))
	c.draw_texture_rect(image,dst,false,tint)
	_orient()


# Copy a cut of the actual background with its perspective and surface texture.
func _cut(source: Rect2, dest: Rect2, tint := Color.WHITE) -> void:
	var k: Vector2 = c.base.get_size() / _size
	c.draw_texture_rect_region(c.base, dest, Rect2(source.position*k,source.size*k),tint)


func _panel(points: PackedVector2Array, samples: PackedVector2Array, tint := Color.WHITE) -> void:
	var uv := PackedVector2Array()
	for v in samples: uv.append(v / _size)
	c.draw_polygon(points, PackedColorArray([tint]),uv,c.base)


func draw() -> void:
	_masks.draw()
	if _size == Vector2.ZERO: return
	_orient()
	match c.rm.id:
		"zoom-04": _capstan()
		"zoom-05": _writ()
		"zoom-06": _bench()
		"zoom-07": _sluice()
		"zoom-08": _plank()
		"zoom-09": _arch()
		"zoom-10": _mirror()
		"gates": _gates()
		"town": _town()
		"district": _meter()
		"river": _gauge()
		"camp":
			if m.did("watch_fire") or _lit("gates.03"):
				_light(Vector2(366,222),4,EDGE,1)
	c.draw_set_transform(-c.position)


func _capstan() -> void:
	# The gear turns in its own elliptical plane. Its axle stays in the socket.
	var tension := _travel("drum")
	var turn := tension if m.did("drum") else _stroke("zoom-04.03")
	if turn > 0:
		var wheel := PackedVector2Array()
		var uv := PackedVector2Array()
		var axle := Vector2(150,249)
		var radii := Vector2(67,99)
		for i in 48:
			var a := i*TAU/48
			wheel.append(axle+Vector2.from_angle(a)*radii)
			uv.append(axle+Vector2.from_angle(a+.47*turn)*radii)
		_panel(wheel,uv)
		# Let a few links move with the pulling side of the windlass.
		var path := PackedVector2Array([Vector2(355,133),Vector2(416,151),
			Vector2(436,203),Vector2(435,279),Vector2(416,309),Vector2(358,321),
			Vector2(372,260),Vector2(368,186)])
		var links := PackedVector2Array()
		for q in path: links.append(q-Vector2(2,14)*turn)
		_panel(path,links)
	if m.did("drum_pin"):
		var travel := _travel("drum_pin",.31)
		_piece("zoom-04.01",Vector2(111+22*travel,251),Vector2(96-34*travel,38),-.08)
	var lower := _travel("bridge",.83)
	var bracket := PackedVector2Array([Vector2(601,234),Vector2(606,232),Vector2(606,196),
		Vector2(610,183),Vector2(617,174),Vector2(627,169),Vector2(642,167),Vector2(651,170),
		Vector2(660,177),Vector2(664,189),Vector2(664,213),Vector2(679,217),Vector2(662,225),
		Vector2(647,222),Vector2(648,190),Vector2(643,183),Vector2(636,182),Vector2(628,185),
		Vector2(623,193),Vector2(622,228),Vector2(633,232),Vector2(614,240)])
	for i in bracket.size():
		bracket[i].y += lower*62*(756-bracket[i].x)/183
	_masks.moving("zoom-04.04", bracket)
	if lower > 0:
		var deck := PackedVector2Array([Vector2(573,236),Vector2(602,224),Vector2(602,179),
			Vector2(626,162),Vector2(667,168),Vector2(671,200),Vector2(756,171),
			Vector2(756,380),Vector2(584,286)])
		var descended := PackedVector2Array()
		for v in deck: descended.append(v + Vector2(0,lower*62*(756-v.x)/183))
		_panel(deck, [Vector2(0,165),Vector2(10,151),Vector2(10,120),Vector2(20,103),
			Vector2(51,110),Vector2(54,130),Vector2(83,116),Vector2(83,258),Vector2(0,207)],Color("b3a19b"))
		_panel(descended,deck)
	if m.did("bridge_loop"):
		_piece("zoom-04.02",Vector2(638,199+lower*40),Vector2(66,39),-.27)
	var pulse := maxf(_stroke("zoom-04.05",1.17), _wave("zoom-04.05"))
	if pulse > 0.0:
		var bg: Texture2D = c.texture(PARTS+"clear4.png")
		# Only the area behind the moving bell is clear. Keep the bracket in place.
		var cut := Rect2(621,17,68,64)
		var k := bg.get_size() / (_size * Vector2(.24,.34))
		c.draw_texture_rect_region(bg,cut,Rect2((cut.position-Vector2(_size.x*.76,0))*k,cut.size*k))
		var phase := _age("zoom-04.05") if _events.has("zoom-04.05") else 1.2-pulse
		var swing := sin(23*phase)*pulse*.34
		var bell: Texture2D = c.texture(PARTS+"bell.png")
		_orient(Vector2(657,16),swing)
		c.draw_texture_rect(bell,Rect2(-34,0,68,64),false)
		var center: Vector2 = c.rect.position + (Vector2(657,16) + Vector2(0,32).rotated(swing)) * _scale
		var span := Vector2(68,64) * _scale
		c.focus.offer("zoom-04.05",bell,Rect2(center - span*.5,span),swing)
		_orient()
	else:
		_masks.moving("zoom-04.05",[Vector2(624,74),Vector2(631,60),Vector2(636,35),
			Vector2(644,27),Vector2(649,27),Vector2(648,19),Vector2(662,20),Vector2(662,26),
			Vector2(672,29),Vector2(677,42),Vector2(678,57),Vector2(687,72),Vector2(685,77),
			Vector2(657,78),Vector2(652,85),Vector2(647,78),Vector2(625,79)])


func _writ() -> void:
	var t := _stroke("zoom-05.03",1.2)
	var item: String = _events.get("zoom-05.03",{}).get("item","")
	var press := _travel("proof_stamp")
	var center := Vector2(688,245)
	var stroke := -12*t if item not in ["Дело","Печать"] else 0.0
	_masks.moving("zoom-05.03",[Vector2(644,209+stroke),Vector2(709,209+stroke),
		Vector2(735,276+stroke),Vector2(731,281+stroke),Vector2(665,280+stroke)])
	if press > 0.0 or t > 0.0:
		_orient(center,0,Vector2(1,.75))
		var ink := Color("88372a") if press > .6 else Color("8c6440")
		c.draw_circle(Vector2.ZERO,18,Color(ink,maxf(t,press)*.95))
		c.draw_arc(Vector2.ZERO,14,-.27,5.67,48,Color(EDGE,maxf(t,press)*.8),1.5,true)
		for i in 6:
			_line(Vector2.ZERO,Vector2.from_angle(i*PI/3)*10,Color(EDGE,maxf(t,press)*.7))
		_orient()
	if t <= 0.0: return
	if item == "Дело":
		_piece("zoom-05.01",Vector2(519+50*t,249),Vector2(187,84),-.12,Color(1,1,1,t))
	elif item == "Печать":
		_piece("zoom-05.02",center-Vector2(0,109-60*t),Vector2(47,108),0,Color(1,1,1,minf(1,t*3)))
	else:
		_cut(Rect2(644,209,94,71),Rect2(644,209-12*t,94,71),Color(1,1,1,t))


func _bench() -> void:
	var probe := _travel("tongue")
	var calibrated := _travel("calibrated")
	var origin := Vector2(665,202)
	if probe > 0.0:
		# The rod rises with the first stroke, then drops under its own weight.
		# A narrow indication remains at the highest notch after removing the tongue.
		var lift := maxf(_stroke("zoom-06.04"),_wave("zoom-06.04"))
		var y := 196 - 84*lift if m.did("calibrated") else 196.0
		if y < 191:
			_masks.moving("zoom-06.04",[Vector2(656,y),Vector2(674,y),Vector2(674,201),Vector2(656,201)])
		_line(Vector2(665,201),Vector2(665,y),DARK,18)
		_line(Vector2(665,201),Vector2(665,y),BRASS,13)
		_line(Vector2(662,201),Vector2(662,y),EDGE,2)
		if calibrated < .98:
			_piece("zoom-06.01",Vector2(663,y-35*(1-probe)),Vector2(76,12),.20)
		if calibrated > 0:
			_line(Vector2(624,184),Vector2(637,184),EDGE,2.4)
			_light(Vector2(621,196),6,LIGHT,.6+lift*.4)
		# The front wall of the socket occludes the foot of the rod.
		var lip := PackedVector2Array([Vector2(600,214),Vector2(633,220),Vector2(687,222),
			Vector2(729,208),Vector2(729,266),Vector2(601,258)])
		_panel(lip,lip)
	elif _wave("zoom-06.04") > 0:
		_light(origin,11,LIGHT,_wave("zoom-06.04"))
	var squeeze := _stroke("zoom-06.05",1.17)
	var turn := squeeze if m.did("straight") else -squeeze
	var front := PackedVector2Array([Vector2(12,219),Vector2(41,210),Vector2(90,234),
		Vector2(90,258),Vector2(61,273),Vector2(60,347),Vector2(20,351),Vector2(20,260),Vector2(12,250)])
	var shifted := PackedVector2Array()
	for q in front: shifted.append(q + Vector2(15,-9)*turn)
	# Stop at the lip of the moving jaw, above the transverse handle.
	var jaw := shifted.slice(0,5)
	jaw.append(shifted[7])
	jaw.append(shifted[8])
	_masks.moving("zoom-06.05",jaw)
	if squeeze > 0.0:
		# Fixed jaw at the back. The nearer jaw slides along the table screw.
		if m.did("straight"):
			_piece("zoom-07.01",Vector2(69,208-33*(1-squeeze)),Vector2(82,64),.33,Color(1,1,1,squeeze))
		_panel(shifted, front)
		var pin := Vector2(69,317)
		var axis := Vector2(63,23).rotated(turn*.68)
		_line(pin-axis,pin+axis,DARK,17)
		_line(pin-axis,pin+axis,BRASS,13)
		_line(pin-axis-Vector2(0,4),pin+axis-Vector2(0,4),EDGE,2)
		for p in [pin-axis,pin+axis]:
			c.draw_circle(p,14,DARK)
			c.draw_circle(p,12,BRASS)
			c.draw_circle(p-Vector2(3,4),4,EDGE)
		_cut(Rect2(15,211,45,165),Rect2(15,211,45,165))


func _sluice() -> void:
	var pressure := _stroke("zoom-07.03")
	# The two repairs are independent. Changing the packing does not install a gear.
	if m.did("gland_packing"):
		var tight := _travel("gland_packing")
		for i in 5:
			var p := Vector2(291-i*4,211)
			c.draw_arc(p,25+9*(1-tight),-1.6,1.56,26,DARK,6,true)
			c.draw_arc(p,25+9*(1-tight),-1.6,1.56,26,Color("d9b677"),3.4,true)
			c.draw_arc(p,25+9*(1-tight),-1.6,-.52,10,EDGE,1.7,true)
	if m.did("gland_sector"):
		var seated := _travel("gland_sector")
		_piece("zoom-07.01",Vector2(484,177-41*(1-seated)),Vector2(192,147),-.29*(1-seated))
	if pressure > 0:
		# Rock the bearing flange under the wrench. The shaft stays on axis.
		var pin := Vector2(286,211)
		for a in [PI*.25,PI*.75,PI*1.25,PI*1.75]:
			var p := pin + Vector2.from_angle(a+pressure*.16)*72
			c.draw_circle(p,10,DARK)
			c.draw_circle(p,8,Color("95724e"))
			_line(p-Vector2(4,4),p+Vector2(3,-4),EDGE,1.4)


func _plank() -> void:
	var progress := _travel("zoom-08.04",.85)
	# Swing the plank about the seam. The reversed face carries the second mark.
	var top := Vector2(173,291)
	var right := Vector2(544,185)
	var end := Vector2(541,301)
	var foot := Vector2(174,356)
	var board := PackedVector2Array([top,right,end,foot])
	var turn := absf(cos(PI*progress))
	var y := .5 - maxf(.03,turn)*.5
	var face := PackedVector2Array([top.lerp(foot,y),right.lerp(end,y),
		right.lerp(end,1-y),top.lerp(foot,1-y)])
	_masks.moving("zoom-08.04",face)
	if progress > 0:
		_poly(board,Color("382718"))
		if turn > .03:
			var src := board if progress < .5 else PackedVector2Array([foot,end,right,top])
			_panel(face,src,Color.WHITE.darkened((1-turn)*.46))
			if progress > .5:
				# Use another part of the same grain over the old incised chevron.
				var a := Vector2(389,267)
				_orient(a,-.21,Vector2(1,turn))
				_cut(Rect2(288,268,67,62),Rect2(-34,-31,68,62))
				for i in 6:
					var v := Vector2.from_angle(i*PI/3)*14
					c.draw_arc(v,10,0,TAU,24,DARK,3.8,true)
					c.draw_arc(v+Vector2(0,1.7),10,0,TAU,24,Color("d5ab76"),1.1,true)
				_line(Vector2(24,7),Vector2(45,28),DARK,4)
				_line(Vector2(25,6),Vector2(46,27),Color("d5ab76"),1)
				if m.did("wax"): c.draw_arc(Vector2.ZERO,27,.13,4.7,24,Color("d89958bb"),2.5,true)
				_orient()
	if m.did("wax") and _events.get("zoom-08.04",{}).get("item","") == "Восковая лепёшка":
		var press := _stroke("zoom-08.04",.95)
		if press > 0:
			_piece("zoom-08.02",Vector2(389,267+98*(1-press)),Vector2(89,59),0,Color(1,1,1,press))
	if m.did("cleared_groove"):
		var dry := _travel("cleared_groove")
		_poly([Vector2(574,249),Vector2(716,224),Vector2(720,253),Vector2(577,281)],Color("2b1f18",dry*.6))
		c.draw_circle(Vector2(597,261),7,Color(DARK,dry))
		c.draw_circle(Vector2(597,259),4,Color(BRASS,dry))


func _arch() -> void:
	var traced := _travel("arch")
	if traced > 0:
		var rim := PackedVector2Array([Vector2(372,97),Vector2(389,103),Vector2(393,112),
			Vector2(411,110),Vector2(430,89),Vector2(448,61),Vector2(453,40)])
		c.draw_polyline(rim,Color("62361f",traced*.72),2,true)
		if traced < 1:
			_line(Vector2(362,101),Vector2(458,41),DARK,7)
			_line(Vector2(362,101),Vector2(458,41),BRASS,4)
	var wedge := _travel("wedge",.6)
	var adjust := _stroke("zoom-09.05")
	if wedge > 0.0:
		var seat := Vector2(466,283+28*(1-wedge)-4*adjust)
		_piece("zoom-09.02",seat,Vector2(74,38),-PI*.48,Color("d8c8ad"))
		_cut(Rect2(445,315,44,31),Rect2(445,315,44,31))
	if m.did("heel_sample"):
		_cut(Rect2(155,421,120,31),Rect2(241,265,118,27))
		_line(Vector2(304,266),Vector2(304,292),DARK,2)
	var hangs: bool = m.did("plumb")
	var chain: bool = m.did("hanging_chain") or (hangs and m.has("Короткая цепочка"))
	if not (hangs or chain or m.did("loop")): return
	var attach := Vector2(302,273)
	var swing := _age("zoom-09.04")
	var settling := sin(17*swing)*exp(-3.1*swing)*.24
	settling += sin(17*_age("zoom-09.05"))*adjust*.055
	var fall := _travel("plumb",.34) if hangs else 1.0
	# The sample moves under the suspended weight, not the other way round.
	var length := (81 if hangs else 47) * fall
	var delta := Vector2.DOWN.rotated(settling)
	var hook := attach + delta*length
	c.draw_circle(attach,6,DARK)
	c.draw_circle(attach,4,BRASS)
	_line(attach,hook,DARK,3.5)
	if chain:
		for i in range(1,int(length/6)+1):
			var p := attach + delta*i*6
			c.draw_arc(p,3.3,0,TAU,12,Color("dfd0b6"),1.7,true)
	else:
		_line(attach-Vector2(1,0),hook-Vector2(1,0),Color("ce9d5a"))
	if hangs:
		_piece("zoom-09.03",hook+delta*23,Vector2(21,51),settling)
		var center := Vector2(273+29*wedge,420)
		_line(center-Vector2(0,7),center+Vector2(3,9),DARK,3)
		_line(center-Vector2(1,7),center+Vector2(2,9),Color("eee3bf"))


func _mirror() -> void:
	var opening := _travel("panel",.63)
	var slit := PackedVector2Array([Vector2(162,176),Vector2(530,139),Vector2(530,265),Vector2(162,297)])
	var travel := 99.0*opening
	var edge := 530-travel
	var shield := PackedVector2Array([slit[0],Vector2(edge,139+.101*travel),Vector2(edge,265+.087*travel),slit[3]])
	_masks.moving("zoom-10.03",shield)
	if opening > 0:
		_poly(slit,Color("16171c"))
		var room: Texture2D = c.texture(c.art.backgrounds.varn)
		c.draw_texture_rect_region(room,Rect2(431,150,97,113),Rect2(Vector2.ZERO,room.get_size()*Vector2(.23,.41)),Color("635355"))
		_line(Vector2(edge,147),Vector2(edge,272),Color("100909"),9)
		_panel(shield,
			[Vector2(162+travel,176-.10*travel),slit[1],slit[2],Vector2(162+travel,297-.087*travel)])
	var beam := _travel("light",.49)
	var flash := _wave("zoom-10.04")
	_light(Vector2(623,171),28,LIGHT,beam*.65+flash*.35)
	if beam > 0:
		_poly([Vector2(607,193),Vector2(636,191),Vector2(672,303),Vector2(595,304)],Color(EDGE,beam*.18))
		_orient(Vector2(630,293),0,Vector2(1,.46))
		_light(Vector2.ZERO,28,EDGE,beam*.75)
		_orient()
	if not m.did("mirror"): return
	var placed := _travel("mirror")
	var tilt := _stroke("zoom-10.05")
	var center := Vector2(633,291-37*(1-placed))
	_piece("zoom-10.02",center,Vector2(84,58+14*tilt),.12-(1-placed)*.6)
	if not m.did("varnWon") and placed > .78:
		var actor: Dictionary = c.art.actors.warn
		var face: Rect2 = c.box(actor.rect)
		# Crop around the mask, leaving the projecting barrel out of the mirror.
		face.size = Vector2(.47,.43)*face.size.y
		c.draw_texture_rect_region(c.texture(actor.path),Rect2(center-Vector2(22,21),Vector2(44,40)),face,Color("d6e8f4c7"))
	_line(center+Vector2(7,-20),center+Vector2(-6,18),Color("29282d"),1.4)


func _gates() -> void:
	var pulse := _wave("gates.03")
	var on: bool = m.did("watch_fire") or _lit("gates.03")
	var strength := 1.0 if on else pulse*.53
	if on or pulse > 0:
		_line(Vector2(372,296),Vector2(372,205),Color(LIGHT,.65*strength),6)
		_light(Vector2(375,91),16,EDGE if on else LIGHT,strength)
	# The letter is painted by ChapterCanvas. Only the receptacle moves here.
	var extended := _travel("tray_out")*(1.0-_travel("tray"))
	var y := 247.0+25.0*extended
	_masks.moving("gates.06",[Vector2(525,230),Vector2(599,230),
		Vector2(599,maxf(y,257)),Vector2(525,maxf(y,257))])
	if extended > 0:
		_poly([Vector2(534,242),Vector2(590,242),Vector2(594,y),Vector2(525,y)],DARK)
		_cut(Rect2(528,231,69,6),Rect2(523,y-4,73,6))
	if m.did("tray"):
		_cut(Rect2(559,107,13,44),Rect2(559,107,13,44),Color("2e2925"))
		_light(Vector2(565,131),3,EDGE,.86)


func _town() -> void:
	var lifted := _travel("latch")
	var tap := _stroke("town.01")
	var y := 250.0-lifted*42-tap*4
	_masks.moving("town.01",[Vector2(589,y-7),Vector2(654,y-7),Vector2(665,242),
		Vector2(672,248),Vector2(672,273),Vector2(654,276),Vector2(589,274)])
	if lifted > 0 or tap > 0:
		c.draw_rect(Rect2(591,y,65,251-y),DARK)
		_cut(Rect2(592,240,64,10),Rect2(590,y-7,66,10))
		if lifted > .6:
			# Engraving under the lid is the same two pairs as on the wall.
			for i in 4:
				var p := Vector2(614+18*(i%2),220+16*(i >> 1))
				c.draw_circle(p,6,Color("d89e52"))
				c.draw_circle(p,4.7,Color("217ed6" if i==3 else "7d4ca3"))
				c.draw_circle(p-Vector2(1,1),1.5,Color("fff0d4"))
	var completed: bool = m.did("cascade_complete") or _lit("town.05")
	for row in 2:
		var id := "town.02" if row == 0 else "town.05"
		var strength := .84 if completed else _wave(id)
		for j in 2:
			if id in c.host.waves.partial and j == 1: continue
			_light(Vector2(716+j*18,180+40*row),5,LIGHT if j == 1 and row == 1 else EDGE,strength)
	var travel := _travel("postern")
	var postern := PackedVector2Array([Vector2(416,199),Vector2(419,177),Vector2(431,164),
		Vector2(444,164),Vector2(454,183),Vector2(454,314),Vector2(416,311)])
	var shifted := PackedVector2Array()
	for q in postern: shifted.append(Vector2(416+(q.x-416)*(1-travel*.7),q.y))
	# The base of the column covers the lower corner of the closed grille.
	var grille := shifted.duplicate()
	if grille[4].x > 447:
		grille[5] = Vector2(grille[4].x,271)
		grille.insert(6,Vector2(447,291))
		grille.insert(7,Vector2(447,314))
	_masks.moving("town.06",grille)
	if m.did("postern"):
		_poly(postern,Color("211b19"))
		_panel(shifted,postern)


func _meter() -> void:
	# The hinged panel used to be missing, leaving the ruler readable before opening.
	var t := _travel("meter")
	var rise := 131.0*t
	var level := 254.0
	if m.s.results.has("river"):
		level = {"24":339.0,"25":307.0,"26":261.0}.get(m.s.results.river,254.0)
	var bounce := _stroke("district.01")*sin(16*_age("district.01"))*10
	var y := level+bounce
	if t > 0:
		_line(Vector2(189,y+3),Vector2(198,y+3),DARK,5)
		_line(Vector2(187,y),Vector2(200,y),LIGHT,3)
		if m.s.results.has("river"):
			_line(Vector2(189,y-9),Vector2(201,y-9),Color("623b2d"),2)
	if t < .999:
		_cut(Rect2(169,252,11,122),Rect2(182,247,20,133-rise))
		_line(Vector2(182,380-rise),Vector2(202,380-rise),DARK,5)
		_line(Vector2(182,378-rise),Vector2(202,378-rise),BRASS,3)
	_light(Vector2(192,216),8,LIGHT,maxf(.7*t,_wave("district.01")))
	if _events.get("district.04",{}).get("item","") == "Обломок синей шкалы":
		var piece := _stroke("district.04",1.3)
		if piece > 0: _piece_fragment(Vector2(238-piece*33,y),piece)


func _piece_fragment(p: Vector2, opacity: float) -> void:
	var fragment: Texture2D = c.texture(c.art.items["Обломок синей шкалы"])
	c.draw_texture_rect(fragment,Rect2(p-Vector2(16,12),Vector2(32,24)),false,Color(1,1,1,opacity))


func _gauge() -> void:
	# In this room the gauge is by the door. The highest reading survives the fall.
	var p := Vector2(52,418)
	var hooked := _travel("gauge")
	if hooked > 0:
		var pointer := p+Vector2(-2,25-33*hooked)
		_piece("zoom-06.01",pointer,Vector2(25,6),.21)
		_line(pointer+Vector2(-8,6),pointer+Vector2(8,6),Color("e5d19b"),2)
	for id in ["river.02","river.06"]:
		var t := _stroke(id,1.12)
		if t <= 0.0: continue
		var point := p if id == "river.06" else Vector2(288,339)
		point += Vector2(40,22)*(1-t)
		match _events[id].item:
			"Обломок синей шкалы": _piece_fragment(point,t)
			"Свинцовая пломба": _piece("zoom-07.02",point,Vector2(45,18),0,Color(1,1,1,t))
