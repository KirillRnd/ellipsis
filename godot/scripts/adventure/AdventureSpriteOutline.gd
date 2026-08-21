class_name AdventureSpriteOutline
extends Node2D

const OUTLINE_SHADER_SOURCE := """
shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(1.0, 0.94, 0.65, 0.95);

void fragment() {
	float sprite_alpha = texture(TEXTURE, UV).a;
	COLOR = vec4(outline_color.rgb, outline_color.a * sprite_alpha);
}
"""

var _texture: Texture2D
var _texture_rect := Rect2()
var _thickness := 3.0


func _init() -> void:
	show_behind_parent = true
	var shader := Shader.new()
	shader.code = OUTLINE_SHADER_SOURCE
	var shader_material := ShaderMaterial.new()
	shader_material.shader = shader
	material = shader_material
	visible = false


func configure(texture: Texture2D, texture_rect: Rect2, color: Color, thickness: float = 3.0) -> void:
	_texture = texture
	_texture_rect = texture_rect
	_thickness = thickness
	(material as ShaderMaterial).set_shader_parameter("outline_color", color)
	visible = _texture != null
	queue_redraw()


func clear() -> void:
	_texture = null
	visible = false
	queue_redraw()


func _draw() -> void:
	if _texture == null:
		return
	for index in range(16):
		var angle := TAU * float(index) / 16.0
		var offset := Vector2(cos(angle), sin(angle)) * _thickness
		draw_texture_rect(_texture, Rect2(_texture_rect.position + offset, _texture_rect.size), false)
