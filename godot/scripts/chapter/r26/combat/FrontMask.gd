extends Node2D

## Все поверхности поля обрезает один материал. Два разноцветных
## края пробоины рисуем отдельно, на настоящей номинальной окружности.
const MASK := preload("res://scripts/chapter/r26/combat/FrontMask.gdshader")
const RIM := preload("res://scripts/chapter/r26/combat/Rim.gdshader")
const LIMIT := 256
const WIDTH := SafeZoneGeometry.BOUNDARY_GLOW_WIDTH + 1.0
const HEIGHT := SafeZoneGeometry.BOUNDARY_HALF_LENGTH + 3.0
var _holes := PackedVector3Array()
var _brush := ShaderMaterial.new()
var _boundaries: Array[Dictionary] = []
var _indices := PackedInt32Array()


func _ready() -> void:
	_holes.resize(LIMIT)
	_brush.shader = MASK
	get_parent().material = _brush
	var rim := ShaderMaterial.new()
	rim.shader = RIM
	material = rim
	rim.set_shader_parameter("widths", Vector4(SafeZoneGeometry.BOUNDARY_HALF_LENGTH,
			SafeZoneGeometry.BOUNDARY_GLOW_WIDTH, SafeZoneGeometry.BOUNDARY_LINE_WIDTH,
			SafeZoneGeometry.BOUNDARY_CORE_WIDTH))
	hide()


func prepare(zones:Array) -> bool:
	_boundaries.clear()
	queue_redraw()
	var count := zones.size()
	if count==0 or count>LIMIT:
		_brush.set_shader_parameter("count",0)
		hide()
		return false
	show()
	for i in count:
		var zone:Dictionary = zones[i]
		_holes[i] = Vector3(zone.center.x,zone.center.y,zone.radius*zone.radius)
	material.set_shader_parameter("radius",zones[0].radius)
	_brush.set_shader_parameter("circles",_holes)
	_brush.set_shader_parameter("count",count)
	return true


func mark(cuts:Array) -> void:
	_boundaries.append_array(cuts)


func _draw() -> void:
	if _boundaries.is_empty(): return
	# Два небольших прямоугольника на стык. Все шесть цветовых слоёв
	# собирает шейдер, подаём их на отрисовку одной командой.
	var corners := PackedVector2Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var radius: float = _boundaries[0].safe_zone_radius
	var count := _boundaries.size() * 8
	corners.resize(count)
	colors.resize(count)
	uv.resize(count)
	var i := 0
	for mark_point in _boundaries:
		var center: Vector2 = mark_point.safe_zone_center
		var normal := center.direction_to(mark_point.position)
		var tangent := normal.orthogonal() * HEIGHT
		for side in [1.0, -1.0]:
			var color: Color = mark_point.protected_color if side > 0 else mark_point.safe_zone_color
			var a := radius - (3.0 if side > 0 else WIDTH+2.0)
			var b := radius + (WIDTH if side > 0 else 1.0)
			var lo := center + normal * a
			var hi := center + normal * b
			corners[i] = lo - tangent
			corners[i+1] = lo + tangent
			corners[i+2] = hi + tangent
			corners[i+3] = hi - tangent
			uv[i] = Vector2(side*a,-HEIGHT)
			uv[i+1] = Vector2(side*a,HEIGHT)
			uv[i+2] = Vector2(side*b,HEIGHT)
			uv[i+3] = Vector2(side*b,-HEIGHT)
			for j in 4: colors[i+j] = color
			if _indices.size() <= i * 3 / 2:
				_indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))
			i += 4
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),
			_indices.slice(0, count * 3 / 2), corners, colors, uv)
