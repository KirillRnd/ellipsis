extends TextureRect

const GLOW_SHADER_SOURCE := """
shader_type canvas_item;

uniform vec4 glow_color : source_color = vec4(0.48, 0.86, 1.0, 0.95);
uniform vec2 sample_uv = vec2(0.006, 0.006);
uniform float pulse_amount = 0.18;
uniform vec2 mask_inset_uv = vec2(0.0);

float mask_alpha(sampler2D mask_texture, vec2 uv) {
	vec2 mask_uv = (uv - mask_inset_uv) / (vec2(1.0) - 2.0 * mask_inset_uv);
	if (any(lessThan(mask_uv, vec2(0.0))) || any(greaterThan(mask_uv, vec2(1.0)))) {
		return 0.0;
	}
	return texture(mask_texture, mask_uv).a;
}

void fragment() {
	float center = mask_alpha(TEXTURE, UV);
	float right = mask_alpha(TEXTURE, UV + vec2(sample_uv.x, 0.0));
	float left = mask_alpha(TEXTURE, UV + vec2(-sample_uv.x, 0.0));
	float down = mask_alpha(TEXTURE, UV + vec2(0.0, sample_uv.y));
	float up = mask_alpha(TEXTURE, UV + vec2(0.0, -sample_uv.y));
	float down_right = mask_alpha(TEXTURE, UV + sample_uv);
	float up_left = mask_alpha(TEXTURE, UV - sample_uv);
	float down_left = mask_alpha(TEXTURE, UV + vec2(-sample_uv.x, sample_uv.y));
	float up_right = mask_alpha(TEXTURE, UV + vec2(sample_uv.x, -sample_uv.y));
	float outer = max(max(max(right, left), max(down, up)), max(max(down_right, up_left), max(down_left, up_right)));
	float inner = min(min(min(right, left), min(down, up)), min(min(down_right, up_left), min(down_left, up_right)));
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
