extends TextureRect
## Виды с поверхности. Панорама остаётся общей при смене погоды, паруса и команды.
## Передний план и курсор по-прежнему живут в координатах исходной картины.
const Orbit := preload("res://scripts/adventure/OrbitProjection.gd")
const PANORAMA := "res://assets/chapter/r26/violet_orbit.png"
const MASKS := "res://assets/chapter/r26/skyline.png"

# Азимут и угол подъёма в градусах. В конце перелёта виден тот же берег.
const VIEWS := {
	"bay": Vector2(35, -11.8), "crash": Vector2(35, -11.8),
	"bank": Vector2(43, -5), "empty": Vector2(39, -3),
	"shore": Vector2(-32, -2), "street": Vector2(-90, -4),
	"quay": Vector2(-95, -5), "shell": Vector2(-72, -7),
	"song": Vector2(-103, -4), "stern": Vector2(-6, -7.2),
	"breakwater": Vector2(-86, -10.4),
}
# Меняется просвет под парусом, но не направление взгляда.
const PLACE := {
	"ready":"stern", "cast_off":"song", "chorus":"song", "sights":"song",
	"fleet":"song", "shell_clear":"shell", "shell_trade":"shell",
}
# Прямоугольник просвета на холсте 1280 × 720, сдвиг до него в атласе L8,
# высота воздушной дымки. Для снятого швартова контур остаётся прежним.
const WINDOWS := {
	"bay": [Vector4(0,0,1280,257), Vector3(0,0,278)],
	"breakwater": [Vector4(0,0,1280,242), Vector3(0,259,242)],
	"stern": [Vector4(0,0,1280,279), Vector3(0,503,279)],
	"song": [Vector4(54,0,1226,293), Vector3(-54,784,293)],
	"chorus": [Vector4(54,0,1226,293), Vector3(-54,1079,293)],
	"sights": [Vector4(54,0,1226,293), Vector3(-54,1374,293)],
	"fleet": [Vector4(83,0,1197,292), Vector3(-83,1669,292)],
	"crash": [Vector4(0,0,1180,226), Vector3(0,1963,226)],
	"empty": [Vector4(202,0,1078,270), Vector3(-202,2191,357)],
	"shell": [Vector4(64,50,1072,168), Vector3(-64,2413,218)],
	"shell_clear": [Vector4(64,50,1072,176), Vector3(-64,2583,226)],
	"shell_trade": [Vector4(64,50,1072,168), Vector3(-64,2761,218)],
	"bank": [Vector4(453,0,827,233), Vector3(-453,2981,337)],
	"shore": [Vector4(0,0,619,223), Vector3(0,3216,372)],
	"street": [Vector4(685,0,595,286), Vector3(-64,3216,286)],
	"quay": [Vector4(387,103,474,142), Vector3(-387,3338,253)],
}
const COMPOSE := Orbit.PROJECT + """
uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform sampler2D masks : filter_linear, repeat_disable;
uniform vec4 aperture;
uniform vec3 offset;
uniform bool dusk;
uniform vec2 sunset;

void fragment() {
	vec2 xy = UV * vec2(1280.0,720.0);
	vec2 local = xy - aperture.xy;
	if (all(greaterThanEqual(local,vec2(0.0))) && all(lessThan(local,aperture.zw))) {
		vec2 uv = (xy + offset.xy) / vec2(textureSize(masks,0));
		float mask = texture(masks,uv).r;
		if (mask > 0.0) {
			// В просвете оставляем собственные облака, тонкую оснастку и кроны.
			vec3 f = COLOR.rgb * 255.0;
			float h = xy.y / offset.z;
			float fade = (1.0 - smoothstep(.86,1.0,h)) * exp(-.86*(.18*h+1.6*h*h*h*h));
			float edge = smoothstep(148.,198.,f.b)*smoothstep(105.,138.,f.g)
				*smoothstep(-21.,9.,f.b-f.g)*smoothstep(-38.,24.,f.b-f.r);
			float clouds = smoothstep(125.+70.*h,238.,f.r);
			vec3 sky = texture(panorama,orbit_uv(UV)).rgb;
			float hot = smoothstep(0.,60./255.,sky.r-sky.b);
			vec3 air = vec3(27.,61.,128.)/255. + sky*vec3(.904,.785,.49)
				+ hot*vec3(14.,0.,-30.)/255.;
			if (dusk) {
				edge = smoothstep(65.,120.,f.b);
				air = vec3(.23,.135,.38) + sky*vec3(.76,.67,.55);
			}
			// В двух исходах в самой картине было солнце. Продолжаем полосу
			// облаков с той же высоты, сохраняя свет на воде ниже горизонта.
			if (sunset.x > 0.0 && distance(xy,sunset)<19.0) {
				vec2 delta = xy - sunset;
				float blend = 1.0 - smoothstep(10.,19.,length(delta));
				// В узком окне лавки за этими точками уже начинаются колонна и кран.
				float span = dusk ? 20.0 : 14.0;
				vec2 edge_uv = vec2(sunset.x/1280.,UV.y);
				vec2 shift = vec2(span/1280.,0.);
				vec3 haze = mix(texture(TEXTURE,edge_uv-shift).rgb,
					texture(TEXTURE,edge_uv+shift).rgb,smoothstep(-span,span,delta.x));
				COLOR.rgb = mix(COLOR.rgb,haze,blend*mask);
			}
			COLOR.rgb = mix(COLOR.rgb,air,mask*.84*fade*edge*(1.-.46*clouds));
		}
	}
}
"""

static var _shader: Shader
static var _coasts := {}
var _lens := ShaderMaterial.new()

static func _windows() -> Dictionary:
	if not _coasts.is_empty(): return _coasts
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/horizons.json"))
	for disc in atlas:
		var y := 0
		var ids: Array = atlas[disc].keys()
		ids.sort()
		for id in ids:
			var plate: Dictionary = atlas[disc][id]
			var height := int(plate.horizon)
			_coasts[disc+"/"+id] = [Vector2(plate.pose[0],plate.pose[1]),Vector4(0,0,1280,height),Vector3(0,y,height)]
			y += height+2
	return _coasts

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	hide()

func frame(area: Rect2, opacity := 1.0) -> void:
	position = area.position
	size = area.size
	self_modulate.a = opacity

func show_plate(image: Texture2D) -> void:
	var key := image.resource_path.get_file().get_basename()
	var place: String = PLACE.get(key,key)
	var disc := image.resource_path.get_base_dir().get_file()
	if disc=="vaults": disc="azure"
	if key in ["line_clear","line_rahn","line_map"]: key="line"
	if key in ["red_cleared","red_moored","red_flow"]: key="red"
	if key in ["river_g","river_s","river_o"]: key="river"
	if key in ["d08_again_g","d08_again_s"]: key="d08_again"
	if key in ["d08_pause_g","d08_pause_s"]: key="d08_pause"
	var coast: Array = _windows().get(disc+"/"+key,[])
	if not VIEWS.has(place) and coast.is_empty():
		texture = null
		hide()
		return
	if image == texture and visible: return
	if material == null:
		if _shader == null:
			_shader = Shader.new()
			_shader.code = COMPOSE
		_lens.shader = _shader
		material = _lens
	var base := PANORAMA.get_base_dir()+"/"+disc
	_lens.set_shader_parameter("panorama",load(PANORAMA if coast.is_empty() else base+"_orbit.png"))
	_lens.set_shader_parameter("masks",load(MASKS if coast.is_empty() else base+"_skyline.png"))
	var window: Array = WINDOWS.get(key, WINDOWS[place]) if coast.is_empty() else coast.slice(1)
	var pose: Vector2 = VIEWS[place] if coast.is_empty() else coast[0]
	_lens.set_shader_parameter("camera", Orbit.camera(pose.x,pose.y))
	_lens.set_shader_parameter("aperture", window[0])
	_lens.set_shader_parameter("offset", window[1])
	_lens.set_shader_parameter("dusk", key=="fleet")
	var sun: Vector2 = {"fleet":Vector2(1156,280),"shell_clear":Vector2(242,212)}.get(key,Vector2.ZERO)
	_lens.set_shader_parameter("sunset", sun)
	texture = image
	show()
