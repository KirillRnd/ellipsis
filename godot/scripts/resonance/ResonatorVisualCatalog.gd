class_name ResonatorVisualCatalog
extends RefCounted

const BLUE_TEXTURE := preload("res://chapter/goods/camp-blue.png")
const YELLOW_TEXTURE := preload("res://assets/prologue/resonators/resonator_yellow_helios_alpha_cropped.png")
const GREEN_TEXTURE := preload("res://assets/prologue/resonators/resonator_green_celtic_alpha_cropped.png")
const CYAN_TEXTURE := preload("res://assets/prologue/resonators/resonator_cyan_babylon_alpha_cropped.png")
const VIOLET_HOMEMADE_TEXTURE := preload("res://assets/prologue/standing/a1/first.png")
const VIOLET_CORAL_TEXTURE := preload("res://assets/prologue/standing/b2/second.png")
const VIOLET_PLATFORM_TEXTURE := preload("res://assets/prologue/standing/b2/third.png")
const VIOLET_TYRIAN_TEXTURE := preload("res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png")
const VIOLET_LISSAJOUS_TEXTURE := preload("res://assets/prologue/resonators/resonator_purple_lissajous_alpha_cropped.png")
const VIOLET_THIRD_TEXTURE := preload("res://assets/actors/resonator_crystal_base.png")
const RED_TEXTURE := preload("res://assets/actors/resonator_red_base.png")

# Hide the broken ends and the nails while the supports are still on the platform.
const FASTENED_PLATFORM_REGION := Rect2(190,0,970,922)
const TRAINING_VARIANTS := [&"homemade", &"coral", &"platform"]
const TRAINING_TEXTURES := [VIOLET_HOMEMADE_TEXTURE, VIOLET_CORAL_TEXTURE, VIOLET_PLATFORM_TEXTURE]

const WORLD_KEYPOINT_SPAN := 84.0

# Each profile is measured from the source artwork, before import scaling.
# `anchor_px` is the crystal centre and `span_px` is the distance between the
# upper and lower housing/support key points.  Rendering from those landmarks
# keeps unlike silhouettes aligned without ever stretching a texture.
const KEYPOINT_PROFILES := {
	"res://assets/prologue/standing/b2/second.png": {"anchor_px": Vector2(554, 621), "span_px": 1270.0},
	"res://assets/prologue/standing/b2/third.png": {"anchor_px": Vector2(683, 416), "span_px": 994.0},
	"res://assets/prologue/standing/a1/first.png": {"anchor_px": Vector2(554.0, 633.0), "span_px": 1280.0},
	"res://assets/prologue/resonators/resonator_yellow_helios_alpha_cropped.png": {"anchor_px": Vector2(353.0, 420.0), "span_px": 890.0},
	"res://assets/prologue/resonators/resonator_green_celtic_alpha_cropped.png": {"anchor_px": Vector2(371.0, 450.0), "span_px": 900.0},
	"res://assets/prologue/resonators/resonator_cyan_babylon_alpha_cropped.png": {"anchor_px": Vector2(425.0, 480.0), "span_px": 910.0},
	"res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png": {"anchor_px": Vector2(333.0, 440.0), "span_px": 840.0},
	"res://assets/prologue/resonators/resonator_purple_lissajous_alpha_cropped.png": {"anchor_px": Vector2(364.0, 525.0), "span_px": 1000.0},
	"res://assets/actors/resonator_crystal_base.png": {"anchor_px": Vector2(350.0, 465.0), "span_px": 890.0},
	"res://assets/actors/resonator_red_base.png": {"anchor_px": Vector2(512.0, 512.0), "span_px": 1024.0},
}


static func texture_for(color_index: int, visual_variant_id: StringName = &"standard") -> Texture2D:
	match color_index:
		0:
			match visual_variant_id:
				&"homemade":
					return VIOLET_HOMEMADE_TEXTURE
				&"coral":
					return VIOLET_CORAL_TEXTURE
				&"platform":
					return VIOLET_PLATFORM_TEXTURE
				&"tyrian":
					return VIOLET_TYRIAN_TEXTURE
				&"lissajous":
					return VIOLET_LISSAJOUS_TEXTURE
				_:
					return VIOLET_THIRD_TEXTURE
		1:
			return BLUE_TEXTURE
		2:
			return CYAN_TEXTURE
		3:
			return GREEN_TEXTURE
		4:
			return YELLOW_TEXTURE
		6:
			return RED_TEXTURE
	return null


static func texture_for_instance(instance: ResonatorInstance) -> Texture2D:
	if instance == null:
		return null
	return texture_for(instance.color_index, instance.visual_variant_id)


static func short_label(color_index: int, visual_variant_id: StringName = &"standard") -> String:
	if color_index == 0:
		match visual_variant_id:
			&"homemade", &"coral", &"platform":
				return "Ф"
			&"tyrian":
				return "Ф1"
			&"lissajous":
				return "Ф2"
			_:
				return "Ф3"
	match color_index:
		1:
			return "С"
		2:
			return "Г"
		3:
			return "З"
		4:
			return "Ж"
	return String(ResonanceCatalog.color_spec(color_index)["symbol"])


static func world_scale(texture: Texture2D) -> Vector2:
	return Vector2.ONE * scale_for_keypoint_span(texture, WORLD_KEYPOINT_SPAN)


static func world_offset(texture: Texture2D) -> Vector2:
	if texture == null:
		return Vector2.ZERO
	var scale := scale_for_keypoint_span(texture, WORLD_KEYPOINT_SPAN)
	return -(anchor_px(texture) - texture.get_size() * 0.5) * scale


static func rect_for_keypoint_span(texture: Texture2D, anchor_target: Vector2, target_span: float) -> Rect2:
	if texture == null:
		return Rect2(anchor_target, Vector2.ZERO)
	var scale := scale_for_keypoint_span(texture, target_span)
	return Rect2(anchor_target - anchor_px(texture) * scale, texture.get_size() * scale)


static func scale_for_keypoint_span(texture: Texture2D, target_span: float) -> float:
	if texture == null:
		return 1.0
	var profile := _profile(texture)
	var span := float(profile.get("span_px", maxf(texture.get_width(), texture.get_height())))
	return target_span / maxf(span, 1.0)


static func anchor_px(texture: Texture2D) -> Vector2:
	if texture == null:
		return Vector2.ZERO
	return Vector2(_profile(texture).get("anchor_px", texture.get_size() * 0.5))


static func has_keypoint_profile(texture: Texture2D) -> bool:
	return texture != null and KEYPOINT_PROFILES.has(texture.resource_path)


static func _profile(texture: Texture2D) -> Dictionary:
	return KEYPOINT_PROFILES.get(texture.resource_path, {})
