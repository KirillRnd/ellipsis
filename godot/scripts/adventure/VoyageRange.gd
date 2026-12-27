extends RefCounted
## The same hinged targets stay on the deck in Adventure and all three trials.
enum Pose { READY, DOWN, LIVE }
const B2 := "res://assets/prologue/standing/b2/"
const SHIELDS := [preload(B2+"target_ready.png"), preload(B2+"target_folded.png"), preload(B2+"target_live.png")]
const SHADOW := preload("res://assets/prologue/standing/b3/shadow.png")
const LENSES := preload("res://assets/prologue/standing/winch/crane_lenses.png")
const EMPTY := preload("res://assets/prologue/standing/winch/crane_empty.png")
const CHIP := preload(B2+"tear.png")
const Glow := preload("res://scripts/chapter/r26/SeaSprites.gd")
const FEET := [Vector2(493,320),Vector2(801,318)]
const ARENA_FEET := [Vector2(480,327),Vector2(800,327)]
const FIXED := Rect2(616,216,56,53)

static func bounds(right: bool, mode: int) -> Rect2:
	var foot: Vector2 = FEET[int(right)]
	if mode == Pose.DOWN:
		return Rect2(foot + Vector2(-27 if right else -68,-62),Vector2(95,63))
	return Rect2(foot - Vector2(37,113), Vector2(74,114))

static func target(layer: CanvasItem, top: bool, right: bool, mode: int) -> void:
	var foot: Vector2 = (ARENA_FEET if top else FEET)[int(right)]
	var width := 82.0 if top else 73.0
	var art: Texture2D = SHIELDS[mode]
	var size := art.get_size() * (width / art.get_width())
	var offset := Vector2(-width*.5,-size.y)
	if mode == Pose.DOWN:
		# Register the brass pin, not the centre of the much wider folded pose.
		var k := width / 419.0
		size = art.get_size() * (.435 * k)
		offset = (Vector2(4.5,-126) - Vector2(975,651)*.435) * k
		var shade := foot + Vector2(151 if right else -151,-163) * k
		layer.draw_texture_rect(SHADOW, Rect2(shade-Vector2(44,14),Vector2(88,28)),false)
	layer.draw_texture_rect(SHADOW, Rect2(foot-Vector2(43,14),Vector2(90,20)),false)
	if right:
		offset.x = -offset.x - size.x
		size.x = -size.x
	layer.draw_texture_rect(art, Rect2(foot+offset,size), false)
	if mode == Pose.LIVE:
		Glow.glow(layer,foot-Vector2(0,size.y*.6),Vector2(width,width*.86),Color(.86,.43,1,.44))

static func _wire(layer: CanvasItem, a: Vector2, b: Vector2, live: bool, top: bool, reach := 1.0) -> void:
	var width := 1.0 if top else .68
	var bend := PackedVector2Array([a,a.lerp(b,.5)+Vector2(0,2),b])
	layer.draw_polyline(bend, Color("291724b2"), 5.4*width,true)
	layer.draw_polyline(bend, Color("986242"), 3.4*width,true)
	for j in bend.size(): bend[j].y -= .8
	layer.draw_polyline(bend, Color("e0ab72"),1.35*width,true)
	if not live or reach <= 0.0: return
	# Power travels outwards from the fixed Violet before the hinges lift.
	if reach < .5:
		bend[1] = bend[0].lerp(bend[1],reach*2)
		bend.resize(2)
	elif reach < 1:
		bend[2] = bend[1].lerp(bend[2],reach*2-1)
	layer.draw_polyline(bend,Color("be59ff82"),6*width,true)
	layer.draw_polyline(bend,Color("efb4ff"),2.1*width,true)

static func paint(layer: CanvasItem, top: bool, left: int, right: int, removed := false, part_taken := false, draw_targets := true, reach := 1.0) -> void:
	if top:
		layer.draw_texture_rect(EMPTY if part_taken else LENSES, Rect2(1181,110,58,32), false)
		_wire(layer,Vector2(634,164),Vector2(481,321),left==Pose.LIVE,true)
		_wire(layer,Vector2(646,164),Vector2(799,321),right==Pose.LIVE,true)
	else:
		_wire(layer,Vector2(615,275) if removed else Vector2(630,263),Vector2(497,311),left==Pose.LIVE,false,reach)
		_wire(layer,Vector2(698,280) if removed else Vector2(658,263),Vector2(798,310),right==Pose.LIVE,false,reach)
	if removed:
		layer.draw_texture_rect(CHIP, Rect2(601,263,86,8),false)
	else:
		var live := reach > 0 and (left==Pose.LIVE or right==Pose.LIVE)
		var rect := Rect2(602,91,76,72) if top else FIXED
		layer.draw_texture_rect(SHADOW,Rect2(rect.position+rect.size*Vector2(-.2,.83),rect.size*Vector2(1.4,.31)),false)
		layer.draw_texture_rect_region(ResonatorVisualCatalog.VIOLET_PLATFORM_TEXTURE,rect,
			ResonatorVisualCatalog.FASTENED_PLATFORM_REGION,Color.WHITE if live else Color("b0a7af"))
		if live: Glow.glow(layer,rect.get_center(),rect.size*1.25,Color(.86,.43,1,.55))
	if draw_targets:
		target(layer,top,false,left)
		target(layer,top,true,right)


# The upper part swings around the brass pin. The foot stays bolted to the deck.
# The two views share the same hinge in the 419 × 647 source.
static func tip(layer: CanvasItem, top: bool, right: bool, amount: float, hit := false) -> void:
	if amount >= 1.0:
		target(layer,top,right,Pose.DOWN)
		return
	var foot: Vector2 = (ARENA_FEET if top else FEET)[int(right)]
	var k := (82.0 if top else 73.0) / 419.0
	var side := -1.0 if right else 1.0
	var pin := foot + Vector2(4.5 * side,-126) * k
	var angle := amount * PI * .5
	var back := sin(angle)
	var up := cos(angle)
	var art: Texture2D = SHIELDS[Pose.READY]
	var tint := Color(1,.55,.45).lerp(Color.WHITE,amount) if hit else Color.WHITE
	layer.draw_texture_rect(SHADOW, Rect2(foot-Vector2(43,14),Vector2(90,20)),false)
	var shade := foot + Vector2(-151 * side,-163) * k * back
	layer.draw_texture_rect(SHADOW, Rect2(shade-Vector2(44,14),Vector2(88,28)),false,Color(1,1,1,back))
	var across := Vector2(side,0) * k
	layer.draw_set_transform_matrix(Transform2D(across,Vector2.DOWN * k,pin))
	layer.draw_texture_rect_region(art,Rect2(-214,0,419,126),Rect2(0,521,419,126))
	var vertical := Vector2(.59 * side * back, up + .43 * back) * k
	layer.draw_set_transform_matrix(Transform2D(across,vertical,pin))
	layer.draw_texture_rect_region(art,Rect2(-214,-521,419,521),Rect2(0,0,419,521),tint)
	layer.draw_set_transform(Vector2.ZERO)
