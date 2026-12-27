extends RefCounted
## B2 is a transparent plate. Its own timbers, drum, block and tackle provide
## all the textures. Coordinates below are pixels of the 1671 × 941 painting.
const DURATION := 3.2
const RELEASE := 2.0
const LANDED := Rect2(1157, 202, 98, 65) # Adventure coordinates. Also used after a reload.
const EYE := Vector2(1209, 159)
const BLOCK := Vector2(1209, 76)
const AXIS := 1393.0
const RECEIVER := Rect2(1040,204,84,46)
const HIGH := Vector2(926,122)
const HOOK := Vector2(926,207)
const DROP := (HOOK.y-HIGH.y)*941.0/720.0
const CATCH_TIME := .96
const SLING := Rect2(848,206,156,139)
const BUNDLE := Rect2(848,239,157,105)
const VANISH := Vector2(960, 254)
const LENS := 1900.0
const PARKED := [
	Rect2(0,0,1671,76), Rect2(0,76,1189,103), Rect2(1227,76,444,103), Rect2(0,179,1671,762)
]
const FIXED := [
	Rect2(0,0,1164,211), Rect2(1418,0,253,108), Rect2(1384,108,287,34),
	Rect2(1383,142,288,78), Rect2(0,211,1334,9), Rect2(0,220,1671,721)
]
const UPPER := [Vector2(1221,37),Vector2(1388,114),Vector2(1388,135),Vector2(1221,66)]
const BRACE := [Vector2(1236,81),Vector2(1270,81),Vector2(1381,214),Vector2(1347,214)]
const HEAD := [Vector2(1190,31),Vector2(1219,28),Vector2(1226,35),Vector2(1229,47),
	Vector2(1227,55),Vector2(1222,61),Vector2(1215,73),Vector2(1214,77),Vector2(1190,76)]

var seconds := 0.0
var eye := EYE
var sway := 0.0
var zoom := 1.0
var _extend := 0.0
var _block := BLOCK
var _sin := 0.0
var _cos := 1.0
var _layer: CanvasItem
var _base: Texture2D

func idle(progress: float) -> void:
	_extend = DROP*clampf(progress,0,1)
	eye = EYE + Vector2.DOWN*_extend

func pose(t: float) -> void:
	seconds = t
	var out := smoothstep(.62, 1.53, t)
	var back := smoothstep(2.12, 3.15, t)
	var angle := PI * (out - back)
	_sin = sin(angle)
	_cos = cos(angle)
	# The sling first trails the boom, then runs ahead as the turn brakes.
	sway = .20 * sin(TAU * out) - .30 * sin(TAU * back)
	# Start at the caught loop. Clear the rail before swinging over the ship.
	_extend = lerpf(DROP,-20.0,smoothstep(.02,.62,t))
	_extend += 49.0 * (smoothstep(1.53,1.99,t)-smoothstep(2.04,2.54,t))
	_extend += 20.0 * smoothstep(2.76,3.18,t)
	_block = _project(BLOCK, -11.5 * _sin)
	zoom = _scale(BLOCK.x, 0)
	eye = _block + Vector2(0, EYE.y - BLOCK.y + _extend).rotated(sway) * zoom

func _scale(x: float, z: float) -> float:
	return LENS / (LENS + (x - AXIS) * _sin - z * _cos)

func _project(p: Vector2, z := 0.0) -> Vector2:
	var x := AXIS + (p.x - AXIS) * _cos + z * _sin
	return VANISH + (Vector2(x, p.y) - VANISH) * _scale(p.x, z)

func paint(layer: CanvasItem, plate: Texture2D, extent: Vector2) -> void:
	_layer = layer
	_base = plate
	var local := Transform2D.IDENTITY.scaled(extent / plate.get_size())
	layer.draw_set_transform_matrix(local)
	# Match the idle painting exactly while taking up the slack. Blend at
	# the two joins while the tip is still within one pixel of its rest.
	var parked := smoothstep(.9992, 1.0, _cos)
	if parked < 1:
		_turn()
	if parked > 0:
		for rect in PARKED:
			layer.draw_texture_rect_region(plate, rect, rect, Color(1,1,1,parked))
	_wheel(Vector2(1436,235), Vector2(19,20), _extend / 20.0)
	_wheel(Vector2(1429,123), Vector2(20,23), -_extend / 17.0)
	var tackle := Transform2D(sway, _block).scaled_local(Vector2.ONE * zoom)
	layer.draw_set_transform_matrix(local * tackle)
	var y := 0.0
	while y < 32 + _extend:
		var span := minf(32.0, 32 + _extend - y)
		layer.draw_texture_rect_region(plate, Rect2(-20,y,38,span), Rect2(1189,76,38,span))
		y += span
	layer.draw_texture_rect_region(plate, Rect2(-20,y,38,71), Rect2(1189,108,38,71))
	layer.draw_set_transform_matrix(Transform2D.IDENTITY)

func _turn() -> void:
	for rect in FIXED:
		_layer.draw_texture_rect_region(_base, rect, rect)
	# Expose the far side of the upright as the diagonal brace clears it.
	_layer.draw_texture_rect_region(_base, Rect2(1362,108,22,35), Rect2(1390,108,18,35))
	_layer.draw_texture_rect_region(_base, Rect2(1365,142,18,79), Rect2(1365,144,18,37))
	_beam([Vector2(1224,59), Vector2(1256,59), Vector2(1390,223), Vector2(1347,223)], BRACE, 24.0)
	_layer.draw_texture_rect_region(_base, Rect2(1345,218,58,8), Rect2(1345,218,58,8))
	_stay()
	_beam([Vector2(1216,35), Vector2(1388,112), Vector2(1388,141), Vector2(1216,72)], UPPER, 23.0)
	# The block swivels at the tip. Its hook never flips with the timber.
	var cap := PackedVector2Array()
	for p in HEAD: cap.append(_block + (p - BLOCK) * zoom)
	_surface(cap, HEAD)

func _surface(points: PackedVector2Array, source: PackedVector2Array, tint := Color.WHITE) -> void:
	var uv := PackedVector2Array()
	for p in source: uv.append(p / _base.get_size())
	_layer.draw_colored_polygon(points, tint, uv, _base)

func _wheel(center: Vector2, radius: Vector2, angle: float) -> void:
	var points := PackedVector2Array()
	var source := PackedVector2Array()
	for i in 32:
		var a := i * TAU / 32
		points.append(center + Vector2.from_angle(a + angle) * radius)
		source.append(center + Vector2.from_angle(a) * radius)
	_surface(points, source)

func _beam(face: Array[Vector2], texture: Array, thickness: float) -> void:
	# Project both broad faces and all four edges of the timber. Where a
	# broad face becomes edge-on the underside still has its full width.
	var corners := PackedVector2Array()
	for z in [0.0, -thickness]:
		for p in face:
			# Unproject the rear face along the original line of sight.
			corners.append(_project(p + (VANISH - p) * float(z) / LENS, z))
	var end := [Vector2(1300,143),Vector2(1317,143),Vector2(1328,158),Vector2(1311,158)]
	_face(corners, [0,1,2,3], texture, 1)
	_face(corners, [5,4,7,6], [texture[1],texture[0],texture[3],texture[2]], .94)
	_face(corners, [0,4,5,1], [texture[0],texture[3],texture[2],texture[1]], 1.12)
	_face(corners, [2,6,7,3], [texture[2],texture[1],texture[0],texture[3]], .78)
	_face(corners, [1,5,6,2], end, .73)
	_face(corners, [3,7,4,0], end, .83)

func _face(corners: PackedVector2Array, indices: Array, texture: Array, shade: float) -> void:
	var points := PackedVector2Array()
	for i in indices: points.append(corners[i])
	if (points[1]-points[0]).cross(points[2]-points[0]) > .01:
		_surface(points, texture, Color(shade,shade,shade))

func _stay() -> void:
	# The brass stay runs from the block to the sheave above the upright.
	var p := _block - Vector2(0,40) * zoom
	var q := Vector2(1429,106)
	var n := (q-p).normalized().orthogonal() * 3.5
	_surface([p+n,q+n,q-n,p-n], [Vector2(1280,57),Vector2(1380,91),Vector2(1380,97),Vector2(1280,63)])
