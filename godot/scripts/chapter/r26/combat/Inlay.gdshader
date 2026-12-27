shader_type canvas_item;

// Те же мировые координаты и просветы, что и у ResonanceContact.
uniform vec3 gaps[128];
uniform int gap_count = 0;
uniform sampler2D floor_image : hint_screen_texture, filter_linear, repeat_disable;
varying vec2 world_point;

void vertex() {
	world_point = VERTEX;
}

void fragment() {
	for(int i=0; i<gap_count; ++i) {
		vec2 offset = world_point - gaps[i].xy;
		if (dot(offset, offset) < gaps[i].z) { discard; }
	}
	if (COLOR.b > COLOR.r + 0.21 && COLOR.a < 0.7) {
		vec2 refract = vec2(COLOR.b - 0.8, COLOR.g - 0.6) * SCREEN_PIXEL_SIZE * 24.0;
		COLOR.rgb = mix(texture(floor_image, SCREEN_UV + refract).rgb, COLOR.rgb, 0.6);
	}
}
