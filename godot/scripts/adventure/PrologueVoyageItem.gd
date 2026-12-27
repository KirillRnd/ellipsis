extends AdventureItem
## The field handles waves. ChapterFocus reads the painted geometry for hit tests.

const DECK_SHADOW := preload("res://assets/prologue/standing/b3/shadow.png")
const TWIN := preload("res://assets/prologue/standing/twin_receiver.png")
const BONNET := preload("res://assets/prologue/standing/b2/bonnet.png")
const WINCH := "res://assets/prologue/standing/winch/"
const COG := preload(WINCH + "cog.png")
const HALYARD := preload("res://assets/prologue/standing/b3/hook.png")
var drop := 0.0

func _ready() -> void:
	if definition.item_id in [&"chart", &"stones"]:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if definition.texture in ResonatorVisualCatalog.TRAINING_TEXTURES or definition.texture == TWIN or definition.item_id in [&"third",&"fixed_violet"]:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	elif definition.item_id in [&"winch", &"case", &"crank", &"empty_crane", &"distant_case"]:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func interact() -> Dictionary:
	return _result("", false, &"use")

func apply_prying_tool() -> Dictionary:
	return _result("", definition.pry_action != &"", &"tool")

func _sync_hover_outline() -> void:
	if definition.kind == &"npc":
		super._sync_hover_outline()

func painted_shape() -> PackedVector2Array:
	return definition.effects.get("outline", PackedVector2Array())

static func draw_device_shadow(layer: CanvasItem, rect: Rect2) -> void:
	# The wedge and the bent iron foot rest on the same board. Anchor the
	# darkest part of the painted contact shadow at each foot, outside the mask.
	for x in [0.16, 0.82]:
		var origin := rect.position + rect.size * Vector2(x, 0.958)
		var extent := rect.size * Vector2(0.82 if x < 0.5 else 0.58, 0.124)
		layer.draw_texture_rect(DECK_SHADOW, Rect2(origin - extent * Vector2(0.30, 0.47), extent), false)

func _folded_bonnet(alpha: float) -> void:
	var fabric := preload("res://assets/prologue/standing/b2/down.png")
	var uv := PackedVector2Array([Vector2(55,186),Vector2(281,186),Vector2(280,240),Vector2(55,244)])
	var shape := PackedVector2Array([Vector2.ZERO,Vector2(207,0),Vector2(207,36),Vector2(0,39)])
	for i in uv.size(): uv[i] /= fabric.get_size()
	var tint := Color(1,1,1,alpha)
	draw_texture_rect(DECK_SHADOW,Rect2(-6,25,215,19),false,tint)
	draw_colored_polygon(shape,tint,uv,fabric)

func _draw() -> void:
	if definition.item_id == &"down":
		_folded_bonnet(1.0)
		return
	if definition.item_id == &"cloth":
		# The top edge falls. The bottom gathers behind the folds at the foot of the arches.
		var fabric := preload("res://assets/prologue/standing/b2/cloth.png")
		var uv := PackedVector2Array([Vector2(53,39),Vector2(280,55),Vector2(280,207),Vector2(55,234)])
		var shape := painted_shape()
		for i in 2:
			var edge := 3-i
			shape[i] = shape[i].lerp(shape[edge],.78*drop)
			uv[edge] = uv[edge].lerp(uv[i],.78*drop)
		for i in uv.size(): uv[i] /= fabric.get_size()
		draw_colored_polygon(shape,Color(1,1,1,1-smoothstep(.86,1,drop)),uv,fabric)
		if drop > 0:
			draw_set_transform(Vector2(2,103),0)
			_folded_bonnet(smoothstep(0,.82,drop))
			draw_set_transform(Vector2.ZERO)
		return
	if definition.item_id == &"winch":
		_draw_winch(definition.effects.rig)
		return
	if definition.item_id == &"crank" and definition.effects.has("angle"):
		_draw_crank(definition.effects.angle)
		return
	if definition.item_id == &"chart":
		preload("res://scripts/documents/AstarimNotes.gd").on_desk(self,painted_shape(),definition.texture,Color("ffdbb0"))
		return
	if definition.item_id == &"stones":
		var extent := current_rect().size
		draw_texture_rect(DECK_SHADOW, Rect2(extent * Vector2(-.12, .57), extent * Vector2(1.28, .55)), false)
		draw_texture_rect(definition.texture, Rect2(Vector2(-1, 4), extent), false, Color("30180ab0"))
		draw_texture_rect(definition.texture, Rect2(Vector2.ZERO, extent), false, Color("ffebce"))
		return
	if definition.effects.has("shadow"):
		draw_texture_rect(definition.effects.shadow, Rect2(25,311,349,90), false)
	elif definition.texture in ResonatorVisualCatalog.TRAINING_TEXTURES:
		draw_device_shadow(self, painted_rect(definition.texture))
	elif definition.texture == BONNET:
		var rect := painted_rect(BONNET)
		draw_set_transform(rect.position + rect.size * Vector2(0.10, 0.88), -0.14)
		draw_texture_rect(DECK_SHADOW, Rect2(rect.size * Vector2(-0.15, -0.20),
				rect.size * Vector2(1.30, 0.34)), false)
		draw_set_transform(Vector2.ZERO)
	if definition.texture != null:
		if definition.item_id == &"latch":
			draw_texture_rect(definition.texture,Rect2(Vector2.ZERO,current_rect().size),false,Color("968d94"))
			return
		super._draw()
		if definition.effects.has("gift"):
			draw_texture_rect(ResonatorVisualCatalog.VIOLET_CORAL_TEXTURE,Rect2(54,101,39,45),false)

# The drum axle, hub and bracket stay still. Rotate the wheel in its own
# plane first, then project its rim into the perspective of the painted deck.
func _draw_winch(rig: Dictionary) -> void:
	var origin := current_rect().position
	var angle := float(rig.get("angle", 0.0))
	if not rig.raised:
		var take := float(rig.get("take", 1.0 if rig.taut else 0.0))
		_draw_halyard(origin, rig.hooked, take)
	draw_texture_rect(preload(WINCH+"bracket.png"), Rect2(Vector2(392,359)-origin,Vector2(216,128)),false)
	var spin := Transform2D(angle,Vector2.ZERO)
	for i in range(10, -1, -1):
		var face := Transform2D(Vector2(28,0),Vector2(0,55),Vector2(377+i,381-i*.05)-origin)
		draw_set_transform_matrix(face * spin)
		var tint := Color.WHITE if i==0 else Color(.77,.70,.60)
		draw_texture_rect(COG, Rect2(-1,-1,2,2),false,tint)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_texture_rect(preload(WINCH+"hub.png"),Rect2(Vector2(334,351)-origin,Vector2(82,114)),false)
	var lift := 2.0 * absf(sin(angle*6.0)) if rig.fixed else 6.0
	draw_texture_rect(preload(WINCH+"pawl.png"),Rect2(Vector2(398,417+lift)-origin,Vector2(56,38)),false)
	if rig.fixed:
		draw_texture_rect(preload(WINCH+"wedge.png"),Rect2(Vector2(406,441)-origin,Vector2(54,42)),false)

# Pay out the actual braided line of the hook. Its loose bight disappears
# into the drum during the hand stroke, and comes back if the pawl slips.
func _draw_halyard(origin: Vector2, hooked: bool, take: float) -> void:
	var start := Vector2(539,73 if hooked else 142)
	var drum := Vector2(556,344)
	var p := Vector2(537,409).lerp(start.lerp(drum,.33),take)
	var q := Vector2(653,421).lerp(start.lerp(drum,.67),take)
	var a := start
	var strand := 0.0
	for i in range(1,37):
		var b := start.bezier_interpolate(p,q,drum,i/36.0)
		var length := a.distance_to(b)
		draw_set_transform(a-origin,(b-a).angle()-PI*.5)
		var crop := Rect2(13,22+fmod(strand,76),11,length)
		draw_texture_rect_region(HALYARD,Rect2(-4.5,0,9,length+.65),crop)
		a = b
		strand += length
	draw_set_transform(Vector2.ZERO)

# Only the throw of the crank follows the wheel. The handgrip stays
# parallel to the shaft, so it remains graspable throughout the stroke.
func _draw_crank(angle: float) -> void:
	var body := definition.texture
	var pivot := Vector2(51,15)
	var tip := pivot + Vector2(-17*sin(angle)-2*cos(angle),32*cos(angle))
	draw_set_transform(pivot,(tip-pivot).angle()-PI*.5)
	draw_texture_rect_region(body,Rect2(-8,0,16,tip.distance_to(pivot)),Rect2(58,21,24,46))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(body,Rect2(43,3,46,24),Rect2(60,4,64,33))
	draw_texture_rect_region(body,Rect2(tip-Vector2(48,9),Vector2(57,25)),Rect2(0,53,79,34))
