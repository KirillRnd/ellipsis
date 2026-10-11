class_name CombatTargetFeedback
extends RefCounted

const HIT_DURATION := 0.24
const DEFEAT_DURATION := 0.35

# Mix colour rather than multiply: cyan/dark artwork must also flash red.
static func flash_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float hit_strength = 0.0;
varying vec4 item_tint;
void vertex() { item_tint = COLOR; }
void fragment() {
	vec4 art = texture(TEXTURE, UV);
	COLOR = vec4(mix(art.rgb, vec3(1.0, 0.06, 0.025), hit_strength), art.a) * item_tint;
}
"""
	var result := ShaderMaterial.new()
	result.shader = shader
	return result

static func update_flash(material: ShaderMaterial, hit_left: float) -> void:
	material.set_shader_parameter("hit_strength", 0.85 if hit_left > 0.0 else 0.0)

static func offset(hit_left: float) -> Vector2:
	return Vector2(sin((HIT_DURATION - hit_left) * TAU * 18.0) * 4.0 * (hit_left / HIT_DURATION), 0.0) if hit_left > 0.0 else Vector2.ZERO

static func tint(hit_left: float, defeated: bool, defeat_left: float) -> Color:
	if defeated:
		return Color(0.65, 0.55, 0.55, defeat_left / DEFEAT_DURATION)
	return Color.WHITE
