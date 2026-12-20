extends Node2D

## 5.2. Одна камера и один корабль от настила до мелководья.
## Фаза задаёт только точку продолжения. В полёте руль не сбрасывается.
signal phase_changed(phase: int)
signal landed

const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const Crossing := preload("res://scripts/chapter/r26/SeaCrossing.gd")
const Type := preload("res://scripts/ui/UiTypography.gd")
const AIR := preload("res://assets/prologue/flight/air.png")
const BAY := preload("res://assets/prologue/flight/bay.png")
const SKY := preload("res://assets/prologue/flight/sky.png")
const PROPS := preload("res://assets/prologue/voyage/props.png")
const ELLIPSE := preload("res://assets/prologue/items/astarim_map_sheet_alpha.png")
const PILOT := preload("res://assets/actors/colorless/colorless_idle_sheet.png")
const SHIP := Rect2(96, 1, 326, 526)
const SAIL := Rect2(524, 72, 479, 393)
const STREET := Rect2(1048, 3, 453, 520)
const CAMP := Rect2(1, 528, 511, 484)
const HOME := Rect2(530, 513, 491, 507)
const ROCKS := Rect2(1045, 599, 480, 312)
const REMARK := "Как бусы на нитке, только жемчуг разноцветный и крутится. Но Поток глаза слепит, ничего толком не разглядеть."
const REMARK_EN := "Like pearls on a string, only they're all different colors and they spin. But the Stream's so bright I can barely see a thing."
const STARTS := [0.0, 8.0, 18.5]
const TEAR := 21.4
const WATER := 23.25
const END := 26.5
const GATES := [3.6, 6.2, 8.75, 12.7, 16.8]

# Полосы на боковых поверхностях шестнадцати дисков. Все координаты
# в исходнике Карты Астарима. Центр полосы и вектор от него до края.
const RIMS := [
	Vector4(1161,330,53,0), Vector4(1101,225,39,-23),
	Vector4(994,168,21,-36), Vector4(876,131,12,-42),
	Vector4(752,120,0,-43), Vector4(635,136,-11,-41),
	Vector4(519,173,-21,-35), Vector4(411,228,-37,-26),
	Vector4(343,329,-52,-4), Vector4(344,452,-60,10),
	Vector4(407,562,-39,41), Vector4(554,651,-19,55),
	Vector4(747,675,0,59), Vector4(923,651,17,59),
	Vector4(1096,548,44,42), Vector4(1155,446,58,13),
]
const WORLD_SHADER := """
shader_type canvas_item;
uniform vec4 rims[16];
uniform float seconds;

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	vec3 ink = COLOR.rgb;
	// Remove the paper. Leave the position and thickness of the rod,
	// the painted rims, both foci and the debris exactly as in the plate.
	float value = dot(ink, vec3(.30,.59,.11));
	float pigment = max(1.0 - smoothstep(.59,.85,value),
		smoothstep(.17,.34,abs(ink.r - ink.b)));
	vec2 edge = min(UV,1.0-UV);
	float mask = smoothstep(.04,.14,edge.x) * smoothstep(.03,.085,edge.y);
	for (int i=0; i<16; i++) {
		vec2 d = p-rims[i].xy;
		if (dot(d,d)>4900.0) { continue; }
		vec2 v = rims[i].zw;
		vec2 axis = normalize(v);
		float r = dot(d,axis)/length(v);
		float width = abs(dot(d,vec2(-axis.y,axis.x)));
		float spin = (1.0-smoothstep(10.0,18.0,width)) * (1.0-smoothstep(.77,1.0,abs(r)));
		// Advect only the painted rim along a cylinder. Keep the end
		// faces and outlines stationary, including where the rod enters.
		float a = asin(clamp(r,-1.0,1.0));
		float phi = a - seconds*.83 - float(i)*1.72;
		vec2 sample_uv = (p+v*(.82*sin(phi)-r))*TEXTURE_PIXEL_SIZE;
		vec3 grain = texture(TEXTURE,sample_uv).rgb;
		float sheen = pow(max(0.0,cos(3.0*phi)),12.0);
		ink = mix(ink, .65*grain+.35*ink+vec3(.18,.14,.11)*sheen,spin);
		break;
	}
	COLOR = vec4(ink, COLOR.a*pigment*mask);
}
"""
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
var _back := Node2D.new()
var _world := Sprite2D.new()
var _front := Node2D.new()
var _sail := Sprite2D.new()
var _loose := Sprite2D.new()
var _onsets := PackedFloat32Array()
var _voice_at := 0
var _audio: AudioRuntime


func _init() -> void:
	set_process(false)
	var frame := Control.new()
	frame.size = SceneUiContract.VIEW_RECT.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_contents = true
	add_child(frame)
	frame.add_child(_back)
	_back.draw.connect(_paint_sky)
	frame.add_child(_world)
	_world.texture = ELLIPSE
	_world.material = _material(WORLD_SHADER)
	_world.material.set_shader_parameter("rims",PackedVector4Array(RIMS))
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
	phase = clampi(from_phase, 0, 2)
	elapsed = STARTS[phase]
	ship_x = _channel(elapsed)
	_speed = 0.0
	_voice_at = 0
	_onsets.clear()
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
		_speak(previous)
	_pose()
	if elapsed >= END:
		set_process(false)
		landed.emit()


func _channel(t: float) -> float:
	var wind := 640.0+123.0*sin(t*1.09)+42.0*sin(t*.58)
	return lerpf(wind,854.0,smoothstep(20.7,25.4,t))


func _line(t: float) -> int:
	if t >= 9.3 and t < 14.0: return 0
	if t >= 14.0 and t < 18.4: return 1
	return -1


func _words(line: int) -> String:
	var text := REMARK_EN if TranslationServer.get_locale().begins_with("en") else REMARK
	return text.split(". ")[line] + ("." if line==0 else "")


func _speak(previous: float) -> void:
	var line := _line(elapsed)
	if line < 0: return
	var profile: Dictionary = InterludeOverlay.VOICE_PROFILES[&"colorless"]
	if line != _line(previous):
		_onsets = Crossing._phrase(_words(line), profile)
		_voice_at = 0
	var age := elapsed - (9.3 if line==0 else 14.0)
	if _voice_at >= _onsets.size() or age < _onsets[_voice_at]: return
	while _voice_at < _onsets.size() and age >= _onsets[_voice_at]:
		_voice_at += 1
	_audio.play_global(profile.event)


func _zoom() -> float:
	return .44 + .09*(1.0-smoothstep(0,5,elapsed)) - .125*smoothstep(7,11,elapsed) + .13*smoothstep(18,24,elapsed)


func _heel() -> float:
	return .027*sin(elapsed*2.4) + _speed*.0005 - .57*smoothstep(24.8,26.4,elapsed)


func _deck() -> Vector2:
	var y := 458.0 + 9.0*sin(elapsed*1.9) + 55.0*smoothstep(7,11,elapsed)
	y += 47.0*smoothstep(TEAR,WATER,elapsed) - 98.0*smoothstep(WATER,END,elapsed)
	return Vector2(ship_x,y)


func _pose() -> void:
	var reveal := smoothstep(6.7,10.3,elapsed)
	var dive := smoothstep(16.9,20.1,elapsed)
	var scale_by := .32+.252*reveal + .033*smoothstep(11,17,elapsed) + 1.75*dive*dive
	var center := Vector2(639-(ship_x-640)*.058,224.0+4.0*sin(elapsed*.47))
	# Close on the Violet disc at (921,658), keeping it under the bow.
	_world.position = center - Vector2(30,0)*scale_by - Vector2(170,248)*dive*scale_by
	_world.scale = Vector2.ONE*scale_by
	_world.modulate.a = reveal*(1.0-smoothstep(18.65,20.35,elapsed))
	_world.visible = _world.modulate.a>0
	_world.material.set_shader_parameter("seconds",elapsed)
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
	_back.queue_redraw()
	_front.queue_redraw()


func _paint_sky() -> void:
	var approach := smoothstep(18.9,20.8,elapsed)
	var center := Vector2(640,360)
	if approach < 1:
		var wind := Vector2((640-ship_x)*.108,11*sin(elapsed*.76))
		Surf.paint(_back,AIR,Rect2(Vector2.ZERO,AIR.get_size()),center+wind,
				Vector2(1456,819)*(1.0+.05*sin(elapsed*.25)))
	if approach > 0:
		var size_by := 1.05+.32*smoothstep(19,END,elapsed)
		var offset := Vector2(-390,47)*(size_by-1)
		Surf.paint(_back,BAY,Rect2(Vector2.ZERO,BAY.get_size()),center+offset,
				Vector2(1280,720)*size_by, Color(Color.WHITE,approach))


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
		for base: Vector2 in [Vector2(-119,-57),Vector2(-71,-70),Vector2(81,-65)]:
			Surf.paint(_front,PROPS,Rect2(1150,30,252,274),dock+base*scale_by,
					Vector2(26,28)*scale_by,Color("7c7585",left))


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
	if _world.visible:
		var glow := _world.modulate.a * (.65+.16*sin(elapsed*4.3))
		var focus := _world.transform * Vector2(-171,-52)
		Surf.glow(_front,focus,Vector2(165,1220),Color("ffd37c",glow),-.276)
		Surf.glow(_front,focus,Vector2(56,1430),Color("fffbe9",glow),-.276)
		Surf.glow(_front,focus,Vector2.ONE*413,Color("fff5c2",glow))
		var glare := smoothstep(14.1,16.4,elapsed)*(1.0-smoothstep(18.0,20.4,elapsed))
		Surf.glow(_front,focus,Vector2.ONE*1640,Color("fff9df",glare*.86))
	if elapsed<19.2: _reefs()
	var at := _deck()
	var heel := _heel()
	var size_by := _zoom()
	var water := smoothstep(WATER-.2,WATER+.24,elapsed)
	var stern := at + Vector2(0,210*size_by).rotated(heel)
	if water>0:
		Surf.paint(_front,Surf.SPRAY,Surf.WAKE,stern+Vector2(0,68),
				Vector2(267,258),Color("efffff",water*.87),heel)
	Surf.paint(_front,SKY,SHIP,at,SHIP.size*size_by,Color.WHITE,heel)
	Surf.paint(_front,PILOT,Rect2(0,0,256,256),at+Vector2(0,92*size_by).rotated(heel),
			Vector2(93,109)*size_by,Color.WHITE,heel)
	if water>0:
		var impact := 1.0+1.23*exp(-absf(elapsed-WATER)*2.1)
		Surf.paint(_front,Surf.SPRAY,Surf.SPLASH,stern,Vector2(253,61)*impact,
				Color("ffffff",water*(.83+.15*sin(elapsed*15))))
	var line := _line(elapsed)
	if line>=0:
		var words := _words(line)
		var font := Type.face(400,true)
		_front.draw_string_outline(font,Vector2(0,667),words,HORIZONTAL_ALIGNMENT_CENTER,1280,30,7,Color("302636"))
		_front.draw_string(font,Vector2(0,667),words,HORIZONTAL_ALIGNMENT_CENTER,1280,30,Color("fff9d9"))
