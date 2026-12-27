extends Control
## Одна панорама из второго фокуса. Поворачиваем камеру, а не сам рисунок.
## Ближние рифы плывут независимо от дальних дисков.
const Orbit := preload("res://scripts/adventure/OrbitProjection.gd")
const ORBIT := preload("res://assets/prologue/flight/orbit.png")
const REEFS := preload("res://assets/prologue/flight/reefs.png")
const VIEW := SceneUiContract.VIEW_RECT.size
const BEARINGS := {
	"home": Vector2(-122, 4), "camp": Vector2(133, -1), "ship": Vector2(0, -4),
	"flight": Vector2(-34, -6),
}
const DETAIL := {"table":"home", "solo":"ship"}
const VIOLET_YAW := -81.6583
const DESCENT := "res://assets/prologue/flight/descent.png"
# Кадр атласа, центр, ширина в долях окна и угол в радианах.
const ROCKS := {
	"home": [[2,.819,.195,.072,-.24],[5,.091,.156,.067,-1.3]],
	"camp": [[4,.465,.078,.084,1.85],[3,.67,.102,.048,.1],[1,.88,.256,.086,-.4]],
	"ship": [[2,.124,.131,.12,.23],[0,.348,.32,.095,.5],[4,.042,.868,.108,1.5]],
	"flight": [[3,.065,.75,.265,.62],[2,.23,.107,.17,.19],[0,.73,.74,.087,-.63],
		[5,.91,.63,.216,1.08],[1,.986,.05,.19,-1.88],[4,.398,.61,.054,1.18]],
}
const PROJECTION := Orbit.PROJECT + """
uniform sampler2D descent : source_color, filter_linear_mipmap, repeat_disable;
uniform float descent_u;
void fragment() {
	vec2 sky = orbit_uv(UV);
	COLOR = texture(TEXTURE, sky);
	// Только при снижении фокус больше единицы. Сектор 60° × 35° снят
	// из той же точки в той же развёртке, поэтому зум не сдвигает берег.
	if (camera.w > 1.0) {
		vec2 local = (sky - vec2(descent_u, .5)) * vec2(360.0/60.0, 180.0/35.0);
		float edge = max(abs(local.x), abs(local.y));
		float weight = smoothstep(1.0, 1.65, camera.w) * (1.0 - smoothstep(.39, .49, edge));
		COLOR = mix(COLOR, texture(descent, local + .5), weight);
	}
}
"""

const SHOWER := [[0,.395,.089,.054,1.2],[1,.564,.19,.096,-.53],[5,.609,.058,.072,.94],
	[2,.423,.215,.044,.48],[4,.504,.007,.087,.3],[3,.647,.117,.029,2.4],[2,.377,.16,.018,1]]
var _shower := false
var _lens := ShaderMaterial.new()
var _near := Node2D.new()
var _view := ""
var _clock := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	size = VIEW
	var sky := TextureRect.new()
	sky.mouse_filter = MOUSE_FILTER_IGNORE
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.size = VIEW
	sky.texture = ORBIT
	sky.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_lens.shader = Shader.new()
	_lens.shader.code = PROJECTION
	sky.material = _lens
	add_child(sky)
	add_child(_near)
	_near.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_near.draw.connect(_draw_reefs)
	set_process(false)
	hide()


func look_from(id: String, debris := false) -> void:
	_shower = debris and id=="voyage_camp"
	var place := id.trim_prefix("voyage_")
	_view = DETAIL.get(place, place)
	visible = BEARINGS.has(_view)
	set_process(visible and _view != "flight")
	if _view == "flight":
		# Загружаем до старта, чтобы не прерывать манёвр чтением PNG.
		_lens.set_shader_parameter("descent", load(DESCENT))
		_lens.set_shader_parameter("descent_u", .5 + VIOLET_YAW / 360.0)
	if visible: _pose()


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_clock += delta
	_pose()


# Полёт использует часы самой сцены. При продолжении из фазы 2 или 3
# диск, к которому идёт корабль, остаётся в том же месте.
func fly(seconds: float) -> void:
	_clock = seconds
	_pose()


func _pose() -> void:
	var angles: Vector2 = BEARINGS[_view]
	var yaw := angles.x + 2.8 * sin(_clock * .104)
	var pitch := angles.y
	var focal := 1.0
	if _view == "flight":
		# В начале справа виден Поток. На снижении держим Фиолетовый перед носом.
		var dive := smoothstep(16.9, 20.1, _clock)
		yaw -= 22.0 * (1.0 - cos(_clock * .061))
		yaw = lerpf(yaw, VIOLET_YAW, smoothstep(10.0, 19.4, _clock))
		pitch = lerpf(pitch, 0.0, dive)
		focal += 2.4 * dive * dive
		_near.modulate.a = 1.0 - dive
	_lens.set_shader_parameter("camera", Orbit.camera(yaw, pitch, focal))
	_near.queue_redraw()


func _draw_reefs() -> void:
	if not ROCKS.has(_view): return
	var cell := REEFS.get_size() / Vector2(3, 2)
	var pieces: Array = ROCKS[_view] + SHOWER if _shower else ROCKS[_view]
	for j in pieces.size():
		var data: Array = pieces[j]
		var id: int = data[0]
		var width: float = data[3]
		var pos := Vector2(data[1], data[2])
		pos.x -= sin(_clock * .104) * (.022 + .095 * width)
		pos.y += .012 * sin(_clock * .153 + .97 * j)
		if _view == "flight":
			pos.x -= width * .58 * (1.0 - cos(_clock * .061))
			pos.y += .048 * sin(_clock * .084 + j)
		var angle: float = data[4] + .06 * sin(_clock * .083 + j)
		var source := Rect2(Vector2(id % 3, floori(id / 3.0)) * cell, cell).grow(-2)
		var extent := Vector2.ONE * VIEW.x * width
		_near.draw_set_transform(pos * VIEW, angle)
		_near.draw_texture_rect_region(REEFS, Rect2(-.5 * extent, extent), source,
				Color(Color.WHITE, minf(1.0, .53 + width * 2.2)))
