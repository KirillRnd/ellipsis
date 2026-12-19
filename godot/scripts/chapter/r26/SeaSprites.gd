extends RefCounted

## Фрагменты акварелей для гряд и крупного плана у Плавучего маяка.
## Угол и положение задаются в координатах игрового поля.
const SPRAY := preload("res://assets/chapter/r26/surf/spray.png")
const RIG := preload("res://assets/chapter/r26/surf/rig.png")
# Раскладка общая для створа, выхода из гавани и бакенов в море.
const SIGNS := preload("res://assets/chapter/r26/surf/navigation.png")
const BLUE := Color("318dff")
const VIOLET := Color("bd50ff")
const BUOYS := [Rect2(125,43,266,399), Rect2(596,43,266,399)]
const TOWERS := [Rect2(116,498,270,498), Rect2(579,498,270,498)]
const WALL := Rect2(971,643,510,244)
const JET := Rect2(6, 90, 313, 151)
const WAKE := Rect2(322, 6, 314, 310)
const SPLASH := Rect2(642, 72, 317, 177)
const RINGS := Rect2(5, 379, 312, 201)
const BUBBLES := Rect2(350, 334, 262, 284)
const GLINT := Rect2(642, 379, 316, 205)
const BEACON := Rect2(348, 49, 249, 253)
const ROCK := Rect2(642, 114, 317, 107)
const LINK := Rect2(35, 413, 248, 150)
const FLOAT := Rect2(348, 417, 248, 143)
const OAR := Rect2(642, 449, 309, 70)
static var _bloom: GradientTexture2D

static func paint(c: CanvasItem, atlas: Texture2D, region: Rect2, at: Vector2, extent: Vector2,
		tint := Color.WHITE, angle := 0.0, mirror := false) -> void:
	var offset := (c as Control).position if c is Control else Vector2.ZERO
	c.draw_set_transform(at - offset, angle, Vector2(-1, 1) if mirror else Vector2.ONE)
	c.draw_texture_rect_region(atlas, Rect2(-extent * .5, extent), region, tint)
	c.draw_set_transform(-offset)

## Непрерывное рассеяние света. Тот же мягкий градиент можно вытянуть
## вдоль отражения на воде, не закрашивая самый рисунок ровной полосой.
static func glow(c: CanvasItem, at: Vector2, extent: Vector2, tint: Color, angle := 0.0) -> void:
	if _bloom == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0, .09, .24, .45, .70, 1])
		grad.colors = PackedColorArray([Color.WHITE, Color(1,1,1,.85), Color(1,1,1,.5),
			Color(1,1,1,.23), Color(1,1,1,.065), Color(1,1,1,0)])
		_bloom = GradientTexture2D.new()
		_bloom.gradient = grad
		_bloom.fill = GradientTexture2D.FILL_RADIAL
		_bloom.fill_from = Vector2(.5,.5)
		_bloom.fill_to = Vector2(1,.5)
		_bloom.width = 192
		_bloom.height = 192
	paint(c, _bloom, Rect2(0,0,192,192), at, extent, tint, angle)
