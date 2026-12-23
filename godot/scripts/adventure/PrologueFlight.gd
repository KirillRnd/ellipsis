extends Node2D

## 5.2. Одна камера и один корабль от настила до мелководья.
## Фаза задаёт только точку продолжения. В полёте руль не сбрасывается.
signal phase_changed(phase: int)
signal landed

const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const PrologueSky := preload("res://scripts/adventure/PrologueSky.gd")
const VioletHorizon := preload("res://scripts/adventure/VioletHorizon.gd")
const WORDMARKS := preload("res://assets/prologue/flight/wordmarks.png")
const BAY := preload("res://assets/prologue/flight/bay.png")
const SKY := preload("res://assets/prologue/flight/sky.png")
const SHIP := preload("res://assets/prologue/flight/helmsman.png")
const HULL_SIZE := Vector2(326, 526)
const SAIL := Rect2(524, 72, 479, 393)
const STREET := Rect2(1048, 3, 453, 520)
const CAMP := Rect2(1, 528, 511, 484)
const HOME := Rect2(530, 513, 491, 507)
const ROCKS := Rect2(1045, 599, 480, 312)
const STARTS := [0.0, 8.0, 18.5]
const BAY_IN := 19.9
const BAY_FULL := 21.35
const TEAR := 21.4
const WATER := 23.25
const END := 26.5
const GATES := [3.6, 6.2, 8.75, 12.7, 16.8]

const CLOTH_SHADER := """
shader_type canvas_item;
uniform bool loose;
uniform float tear;
void fragment() {
	vec2 p = (UV/ TEXTURE_PIXEL_SIZE - vec2(524.0,72.0))/vec2(479.0,393.0);
	// The same ragged seam on both pieces. The yard stays on the mast.
	float seam = .59-.28*p.y+.032*sin(13.0*p.y)+.015*sin(59.0*p.y)+.008*cos(191.0*p.y);
	bool torn = p.x>seam && p.y>.091 && p.y>1.0-tear;
	if (torn != loose) { COLOR.a=0.0; }
}
"""

var phase := 0
var elapsed := 0.0
var ship_x := 640.0
var _speed := 0.0
var _back := VioletHorizon.new()
var _horizon := PrologueSky.new()
var _front := Node2D.new()
var _sail := Sprite2D.new()
var _loose := Sprite2D.new()
var _audio: AudioRuntime


func _init() -> void:
	set_process(false)
	var frame := Control.new()
	frame.size = SceneUiContract.VIEW_RECT.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_contents = true
	add_child(frame)
	frame.add_child(_horizon)
	frame.add_child(_back)
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.add_child(_front)
	_front.draw.connect(_paint_flight)
	var fabric := _material(CLOTH_SHADER)
	for sprite: Sprite2D in [_sail, _loose]:
		frame.add_child(sprite)
		sprite.region_enabled = true
		sprite.region_rect = SAIL
		sprite.texture = SKY
		sprite.material = fabric if sprite==_sail else fabric.duplicate()
		sprite.material.set_shader_parameter("loose",sprite==_loose)


static func _material(source: String) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = Shader.new()
	result.shader.code = source
	return result


func _ready() -> void:
	_audio = get_node_or_null("/root/Audio") as AudioRuntime


func start(from_phase: int = 0) -> void:
	_horizon.look_from("flight")
	_back.show_plate(BAY)
	phase = clampi(from_phase, 0, 2)
	elapsed = STARTS[phase]
	ship_x = _channel(elapsed)
	_speed = 0.0
	set_process(true)
	_pose()


func _process(delta: float) -> void:
	var previous := elapsed
	elapsed = minf(elapsed + delta, END)
	while phase < 2 and elapsed >= STARTS[phase+1]:
		phase += 1
		phase_changed.emit(phase)
	var steer := Input.get_axis("move_left","move_right")
	var rudder := 1.0 - smoothstep(TEAR, WATER, elapsed)
	var target := _channel(elapsed) + steer*rudder*198.0
	# Inertia is independent of framerate. Letting go brings the ship
	# gently back into the passage, including in a bend between reefs.
	_speed = lerpf(_speed,clampf((target-ship_x)*2.75,-344,344),1.0-exp(-delta*5.2))
	ship_x = clampf(ship_x+_speed*delta,170,1110)
	if _audio:
		if previous < TEAR and elapsed >= TEAR: _audio.play_material("cloth")
		if previous < WATER and elapsed >= WATER: _audio.play_material("wood")
		if previous < 25.7 and elapsed >= 25.7: _audio.play_material("stone")
	_pose()
	if elapsed >= END:
		set_process(false)
		landed.emit()


func _channel(t: float) -> float:
	var wind := 640.0+123.0*sin(t*1.09)+42.0*sin(t*.58)
	return lerpf(wind,854.0,smoothstep(20.7,25.4,t))


func _zoom() -> float:
	return .44 + .09*(1.0-smoothstep(0,5,elapsed)) - .125*smoothstep(7,11,elapsed) + .13*smoothstep(18,24,elapsed)


func _heel() -> float:
	return .027*sin(elapsed*2.4) + _speed*.0005 - .57*smoothstep(24.8,26.4,elapsed)


func _deck() -> Vector2:
	var y := 458.0 + 9.0*sin(elapsed*1.9) + 55.0*smoothstep(7,11,elapsed)
	y += 47.0*smoothstep(TEAR,WATER,elapsed) - 98.0*smoothstep(WATER,END,elapsed)
	return Vector2(ship_x,y)


func _pose() -> void:
	_horizon.visible = elapsed < BAY_FULL
	if _horizon.visible: _horizon.fly(elapsed)
	var tear := smoothstep(TEAR,TEAR+.23,elapsed)
	var fall := clampf((elapsed-TEAR-.12)/2.35,0,1)
	var scale_by_ship := _zoom()
	_sail.position = _deck() + Vector2(0,-110*_zoom()).rotated(_heel())
	_sail.rotation = _heel() + .024*sin(elapsed*3.4) - tear*.19
	_sail.scale = Vector2(.91,.61+.022*sin(elapsed*4.2))*scale_by_ship
	_sail.material.set_shader_parameter("tear",tear)
	_loose.visible = tear>0 and fall<1
	_loose.material.set_shader_parameter("tear",tear)
	_loose.position = _sail.position + Vector2(250*fall, 480*fall*fall-73*fall)
	_loose.scale = _sail.scale * (1.0+fall*.48)
	_loose.rotation = _sail.rotation+fall*2.45
	_paint_sky()
	_front.queue_redraw()


func _paint_sky() -> void:
	var approach := smoothstep(BAY_IN,BAY_FULL,elapsed)
	_back.visible = approach > 0
	var center := Vector2(640,360)
	if approach > 0:
		var size_by := 1.05+.32*smoothstep(19,END,elapsed)
		var offset := Vector2(-390,47)*(size_by-1)
		var extent := Vector2(1280,720)*size_by
		_back.frame(Rect2(center+offset-.5*extent,extent), approach)


func _depart() -> void:
	var left := 1.0-smoothstep(3.1,4.9,elapsed)
	var right := smoothstep(.6,2.5,elapsed)*(1.0-smoothstep(5.0,7.1,elapsed))
	if right>0:
		var home := Vector2(901+38*elapsed, 164+16*elapsed)
		Surf.paint(_front,SKY,HOME,home,HOME.size*(.93-.098*elapsed),Color(Color.WHITE,right))
	if left>0:
		var scale_by := 1.12-.108*elapsed
		var dock := Vector2(286-102*elapsed,408+36*elapsed)
		Surf.paint(_front,SKY,CAMP,dock,CAMP.size*scale_by,Color(Color.WHITE,left))


func _reefs() -> void:
	for gate in GATES.size():
		var age: float = (elapsed-GATES[gate])/3.7 + 1.0
		if age <= 0 or age > 1.6: continue
		var depth := age*age
		var gap := 357.0 if gate<3 else 570.0
		var center := lerpf(640,_channel(GATES[gate]),age) - (ship_x-640)*.19
		for side: int in [-1,1]:
			if gate==0 and side<0: continue
			var street := gate==2 and side<0
			var region := STREET if street else ROCKS
			var at := Vector2(center+side*(134+depth*(gap-134)),184+294*depth+side*63*sin(gate*2.0))
			var factor := (.07+depth*(.76 if street else .43))
			var roll := 0.0 if street else side*.47*sin(gate+elapsed*.61)
			var alpha := smoothstep(.03,.48,age)
			Surf.paint(_front,SKY,region,at,region.size*factor,Color(Color.WHITE,alpha),roll,side==1)


func _paint_flight() -> void:
	if elapsed<7.1: _depart()
	if elapsed<19.2: _reefs()
	var at := _deck()
	var heel := _heel()
	var size_by := _zoom()
	var water := smoothstep(WATER-.2,WATER+.24,elapsed)
	var stern := at + Vector2(0,210*size_by).rotated(heel)
	if water>0:
		Surf.paint(_front,Surf.SPRAY,Surf.WAKE,stern+Vector2(0,68),
				Vector2(267,258),Color("efffff",water*.87),heel)
	Surf.paint(_front, SHIP, Rect2(Vector2.ZERO, SHIP.get_size()), at, HULL_SIZE * size_by, Color.WHITE, heel)
	if water>0:
		var impact := 1.0+1.23*exp(-absf(elapsed-WATER)*2.1)
		Surf.paint(_front,Surf.SPRAY,Surf.SPLASH,stern,Vector2(253,61)*impact,
				Color("ffffff",water*(.83+.15*sin(elapsed*15))))
	var alpha := smoothstep(9.3, 10.8, elapsed) * (1.0 - smoothstep(16.2, 18.4, elapsed))
	if alpha > 0:
		# The two hand-lettered versions share the same orbit and a transparent margin.
		var english := TranslationServer.get_locale().begins_with("en")
		var source := Rect2(0,512 if english else 0,1536,512)
		var width := 1120.0 + 34.0 * smoothstep(9.3,18.4,elapsed)
		var target := Rect2(640.0-width*.5, 14.0, width, width/3.0)
		_front.draw_texture_rect_region(WORDMARKS, target, source, Color(Color.WHITE, alpha))
