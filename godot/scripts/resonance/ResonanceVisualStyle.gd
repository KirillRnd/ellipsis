class_name ResonanceVisualStyle
extends RefCounted

const WAVE_GLOW_WIDTH := 11.0
const RESONANCE_GLOW_WIDTH := 9.0
const MAIN_WIDTH_RATIO := 0.425
const CORE_WIDTH := 1.0

const GLOW_ALPHA := 0.10
const MAIN_ALPHA := 0.78
const CORE_ALPHA := 0.42
const CORE_LIGHTENING := 0.68


# Цвет задаёт прибор. Принадлежность видна по тёмной подложке и зубцам.
const HOSTILE_RIM := Color("110e1c")


static func hostile_layers(base: Color) -> Array[Dictionary]:
	return [
		{"color": Color(HOSTILE_RIM, 0.96 * base.a), "width": 10.0},
		{"color": base, "width": 5.0},
		{"color": base.lightened(CORE_LIGHTENING), "width": 1.6},
	]


static func wave_layers(base_color: Color, strength: float = 1.0) -> Array[Dictionary]:
	return _layers(base_color, WAVE_GLOW_WIDTH, strength)


static func resonance_layers(base_color: Color, strength: float = 1.0) -> Array[Dictionary]:
	return _layers(base_color, RESONANCE_GLOW_WIDTH, strength)


static func _layers(base_color: Color, glow_width: float, strength: float) -> Array[Dictionary]:
	var opacity := clampf(base_color.a * strength, 0.0, 1.0)
	var opaque_color := Color(base_color.r, base_color.g, base_color.b, 1.0)
	var glow := opaque_color
	glow.a = GLOW_ALPHA * opacity
	var main := opaque_color
	main.a = MAIN_ALPHA * opacity
	var core := opaque_color.lerp(Color.WHITE, CORE_LIGHTENING)
	core.a = CORE_ALPHA * opacity
	return [
		{"color": glow, "width": glow_width},
		{"color": main, "width": glow_width * MAIN_WIDTH_RATIO},
		{"color": core, "width": CORE_WIDTH},
	]
