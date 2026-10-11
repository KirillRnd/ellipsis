extends TextureRect

const GLOW_SHADER_SOURCE := """
shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(0.48, 0.86, 1.0, 0.95);
uniform vec2 sample_uv = vec2(0.006, 0.006);
uniform float pulse_amount = 0.18;
uniform vec2 mask_inset_uv = vec2(0.0);

vec3 mask_coordinate(vec2 uv) {
	vec2 mask_uv = (uv - mask_inset_uv) / (vec2(1.0) - 2.0 * mask_inset_uv);
	if (any(lessThan(mask_uv, vec2(0.0))) || any(greaterThan(mask_uv, vec2(1.0)))) {
		return vec3(mask_uv, 0.0);
	}
	return vec3(mask_uv, 1.0);
}

void fragment() {
	vec2 offsets[9] = vec2[9](vec2(0.0), vec2(sample_uv.x, 0.0), vec2(-sample_uv.x, 0.0), vec2(0.0, sample_uv.y), vec2(0.0, -sample_uv.y), sample_uv, -sample_uv, vec2(-sample_uv.x, sample_uv.y), vec2(sample_uv.x, -sample_uv.y));
	vec3 mapped = mask_coordinate(UV);
	float center = texture(TEXTURE, mapped.xy).a * mapped.z;
	float outer = 0.0;
	float inner = 1.0;
	for (int i = 1; i < 9; i++) {
		mapped = mask_coordinate(UV + offsets[i]);
		float alpha = texture(TEXTURE, mapped.xy).a * mapped.z;
		outer = max(outer, alpha);
		inner = min(inner, alpha);
	}
	float edge = max(outer - center, center - inner);
	float pulse = 1.0 - pulse_amount + pulse_amount * (0.5 + 0.5 * sin(TIME * 3.8));
	COLOR = vec4(glow_color.rgb, glow_color.a * edge * pulse * 0.72);
}
"""

var _radius_pixels := 6.0
var _mask_padding_pixels := 0.0


func _init() -> void:
	name = "AlphaMaskGlow"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var shader := Shader.new()
	shader.code = GLOW_SHADER_SOURCE
	var shader_material := ShaderMaterial.new()
	shader_material.shader = shader
	material = shader_material
	visible = false


func configure(mask: Texture2D, color: Color, radius_pixels: float = 6.0, pulse_amount: float = 0.18) -> void:
	texture = mask
	_radius_pixels = radius_pixels
	(material as ShaderMaterial).set_shader_parameter("glow_color", color)
	(material as ShaderMaterial).set_shader_parameter("pulse_amount", clampf(pulse_amount, 0.0, 1.0))
	_refresh_sample_uv()


func set_glow_active(active: bool) -> void:
	visible = active and texture != null


func set_mask_padding(pixels: float) -> void:
	_mask_padding_pixels = maxf(0.0, pixels)
	stretch_mode = TextureRect.STRETCH_SCALE if pixels > 0.0 else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_refresh_sample_uv()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_refresh_sample_uv()


func _refresh_sample_uv() -> void:
	if not is_instance_valid(material) or size.x <= 0.0 or size.y <= 0.0:
		return
	(material as ShaderMaterial).set_shader_parameter(
		"sample_uv",
		Vector2(_radius_pixels / size.x, _radius_pixels / size.y),
	)
	(material as ShaderMaterial).set_shader_parameter("mask_inset_uv", Vector2(_mask_padding_pixels / size.x, _mask_padding_pixels / size.y))
