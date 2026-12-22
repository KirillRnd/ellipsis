extends AdventureItem
## The field handles waves. ChapterFocus reads the painted geometry for hit tests.

const DECK_SHADOW := preload("res://assets/prologue/standing/b3/shadow.png")
const TWIN := preload("res://assets/prologue/standing/twin_receiver.png")
const BONNET := preload("res://assets/prologue/standing/b2/bonnet.png")

func _ready() -> void:
	if definition.texture in ResonatorVisualCatalog.TRAINING_TEXTURES or definition.texture == TWIN or definition.item_id in [&"third",&"fixed_violet"]:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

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

func _draw() -> void:
	if definition.effects.has("shadow"):
		draw_texture_rect(definition.effects.shadow, Rect2(25,311,349,90), false)
	elif definition.item_id in [&"third",&"fixed_violet"]:
		var size := current_rect().size
		draw_texture_rect(DECK_SHADOW,Rect2(size * Vector2(-0.09,0.87), size * Vector2(1.2,0.18)),false)
	elif definition.texture in ResonatorVisualCatalog.TRAINING_TEXTURES:
		draw_device_shadow(self, painted_rect(definition.texture))
	elif definition.item_id in [&"sentinel_l", &"sentinel_r"]:
		draw_texture_rect(DECK_SHADOW, Rect2(-4,39,52,10), false)
	elif definition.texture == BONNET:
		var rect := painted_rect(BONNET)
		draw_set_transform(rect.position + rect.size * Vector2(0.10, 0.88), -0.14)
		draw_texture_rect(DECK_SHADOW, Rect2(rect.size * Vector2(-0.15, -0.20),
				rect.size * Vector2(1.30, 0.34)), false)
		draw_set_transform(Vector2.ZERO)
	if definition.texture != null:
		super._draw()
