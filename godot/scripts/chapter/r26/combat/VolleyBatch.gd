extends Node2D

## Один буфер на все дружественные прострелы. Физические ядра, их
## предыдущие позиции и линия движения остаются у общего расчёта.
const SHADER := preload("res://scripts/chapter/r26/combat/VolleyBatch.gdshader")
const Mask := preload("res://scripts/chapter/r26/combat/FrontMask.gd")
const Contact := preload("res://scripts/resonance/ResonanceContact.gd")
const Discharge := preload("res://scripts/resonance/ResonanceDischarge.gd")
const R := Contact.CORE_RADIUS
const FLASH := Color("bcfaff", .5)

var _points := PackedVector2Array()
var _coords := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _vertices := 0
var _links := 0
var _cuts: Array[Dictionary] = []
var _prepared: Dictionary
var _pulse := 0.0


func _ready() -> void:
	var brush := ShaderMaterial.new()
	brush.shader = SHADER
	material = brush
	hide()


func bake(shots:Array, phase:float, zones:Array, mask:Mask) -> bool:
	# У вражеского прострела есть тёмная насечка. Её рисует общий путь.
	if shots.size()<4: return false
	for group in shots:
		if ResonanceRuntime.pair_side(group)!=&"player": return false
	var light := Discharge.LightSpace.new(zones)
	_prepared = SafeZoneGeometry.prepare_zones(zones)
	_pulse = sin(TAU*phase/GameplayMetronome.T*2.)
	material.set_shader_parameter("circles",mask._holes)
	material.set_shader_parameter("count",zones.size())
	material.set_shader_parameter("pulse",_pulse)
	# На пару приходятся не более двух следов по 17 поперечных
	# сечений, два блика, два ядра, два усилителя и общая вспышка.
	var capacity := shots.size()*96
	_points.resize(capacity)
	_coords.resize(capacity)
	_colors.resize(capacity)
	_indices.resize(capacity*3)
	_vertices = 0
	_links = 0
	_cuts.clear()
	for group:Dictionary in shots:
		group.previous_cores = Contact._previous_cores(group)
		var extra := float(group.get("extra_width", 0.0))
		if extra>0.:
			for p in group.points:
				_disk(p, 390., 0., R+extra)
		if group.previous_cores.size()==1:
			var first: Vector2 = group.previous_cores[0]
			var flare := minf(24.,light.available(first))
			if flare>1.: _disk(first,260.,flare,0.)
		for p:Vector2 in group.points:
			var trail := Discharge._trail(group,p,light)
			if trail.size()>=2:
				var violet: Vector2 = group.first.origin if group.first.color_index==0 else group.second.origin
				_trace(trail, p, violet)
			_disk(p,128.,clampf(light.available(p),0.,49.+3.*_pulse),R)
	_points.resize(_vertices)
	_colors.resize(_vertices)
	_coords.resize(_vertices)
	_indices.resize(_links)
	mask.mark(_cuts)
	show()
	queue_redraw()
	return true


func _span(a:Vector2, b:Vector2, u:Vector2, v:Vector2, tint:Color, join:bool) -> void:
	var i := _vertices
	_points[i] = a
	_points[i+1] = b
	_coords[i] = u
	_coords[i+1] = v
	_colors[i] = tint
	_colors[i+1] = tint
	_vertices += 2
	if not join: return
	var j := _links
	_indices[j] = i-2
	_indices[j+1] = i-1
	_indices[j+2] = i
	_indices[j+3] = i
	_indices[j+4] = i-1
	_indices[j+5] = i+1
	_links += 6


func _disk(at:Vector2, center:float, space:float, radius:float) -> void:
	var size := maxf(space,radius+1.)
	var tint := Color(space/64.,radius/32.,0.)
	var a := Vector2(-size,-size)
	var b := Vector2(size,-size)
	var uv := Vector2(center,0.)
	_span(at+a,at+b,uv+a,uv+b,tint,false)
	_span(at-b,at-a,uv-b,uv-a,tint,true)


func _trace(path:PackedVector2Array, p:Vector2, violet:Vector2) -> void:
	var lateral := path[-2].direction_to(p).orthogonal()
	if lateral.dot(violet-p)>0.: lateral = -lateral
	var last := path.size()-1
	for i in path.size():
		var a := path[maxi(0,i-1)]
		var b := path[mini(last,i+1)]
		var normal := a.direction_to(b).orthogonal()
		var f := float(i)/last
		var tint := Color(.5+.5*normal.dot(lateral),sin(PI*f),smoothstep(.0,1.,f))
		var offset := normal*12.
		_span(path[i]-offset,path[i]+offset,Vector2(-12.,f),Vector2(12.,f),tint,i>0)
	var glint := lateral*(23.+2.*_pulse)
	var width := lateral.orthogonal()*2.
	_span(p-glint-width,p-glint+width,Vector2(30.,-1.),Vector2(34.,-1.),Color.WHITE,false)
	_span(p+glint-width,p+glint+width,Vector2(30.,1.),Vector2(34.,1.),Color.WHITE,true)
	# Кромки пробоин пересекают короткий поперечный блик, но не
	# декоративную толщину следа. Сохраняем обе исходные хорды.
	for signum in [-1,1]:
		var shift:Vector2 = glint*signum
		var bounds := Rect2(p,shift).abs()
		if SafeZoneGeometry.rect_suppressed(_prepared,bounds): continue
		if not SafeZoneGeometry.overlaps_rect(_prepared,bounds): continue
		var line := PackedVector2Array([p+shift,p+shift*.45,p])
		var clipped := SafeZoneGeometry.clip_polyline(line,_prepared,FLASH,-1,true,false)
		_cuts.append_array(clipped.boundaries)


func _draw() -> void:
	if _links>0:
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),
				_indices,_points,_colors,_coords)
