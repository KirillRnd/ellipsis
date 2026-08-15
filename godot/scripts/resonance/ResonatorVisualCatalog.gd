class_name ResonatorVisualCatalog
extends RefCounted

const YELLOW_TEXTURE := preload("res://assets/prologue/resonators/resonator_yellow_helios_alpha_cropped.png")
const GREEN_TEXTURE := preload("res://assets/prologue/resonators/resonator_green_celtic_alpha_cropped.png")
const CYAN_TEXTURE := preload("res://assets/prologue/resonators/resonator_cyan_babylon_alpha_cropped.png")
const VIOLET_TYRIAN_TEXTURE := preload("res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png")
const VIOLET_LISSAJOUS_TEXTURE := preload("res://assets/prologue/resonators/resonator_purple_lissajous_alpha_cropped.png")
const VIOLET_THIRD_TEXTURE := preload("res://assets/actors/resonator_crystal_base.png")

const WORLD_LONG_SIDE := 84.0


static func texture_for(color_index: int, visual_variant_id: StringName = &"standard") -> Texture2D:
	match color_index:
		0:
			match visual_variant_id:
				&"tyrian":
					return VIOLET_TYRIAN_TEXTURE
				&"lissajous":
					return VIOLET_LISSAJOUS_TEXTURE
				_:
					return VIOLET_THIRD_TEXTURE
		2:
			return CYAN_TEXTURE
		3:
			return GREEN_TEXTURE
		4:
			return YELLOW_TEXTURE
	return null


static func texture_for_instance(instance: ResonatorInstance) -> Texture2D:
	if instance == null:
		return null
	return texture_for(instance.color_index, instance.visual_variant_id)


static func short_label(color_index: int, visual_variant_id: StringName = &"standard") -> String:
	if color_index == 0:
		match visual_variant_id:
			&"tyrian":
				return "Ф1"
			&"lissajous":
				return "Ф2"
			_:
				return "Ф3"
	match color_index:
		2:
			return "Г"
		3:
			return "З"
		4:
			return "Ж"
	return String(ResonanceCatalog.color_spec(color_index)["symbol"])


static func world_scale(texture: Texture2D) -> Vector2:
	if texture == null:
		return Vector2.ONE
	var texture_size := texture.get_size()
	var long_side := maxf(texture_size.x, texture_size.y)
	if long_side <= 0.0:
		return Vector2.ONE
	return Vector2.ONE * (WORLD_LONG_SIDE / long_side)
