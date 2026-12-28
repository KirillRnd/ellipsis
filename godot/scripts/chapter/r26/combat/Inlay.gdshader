shader_type canvas_item;

// Те же мировые координаты и просветы, что и у ResonanceContact.
uniform vec3 gaps[256];
uniform int gap_count = 0;
uniform sampler2D floor_image : hint_screen_texture, filter_linear, repeat_disable;
varying vec2 world_point;

void vertex() {
	world_point = VERTEX;
}

void fragment() {
	bool glass = UV.x > 1.5;
	bool hostile = UV.y > 1.5;
	vec2 v = UV - vec2(2., hostile ? 2. : 0.);
	vec3 barycentric = vec3(v, 1. - v.x - v.y);
	vec3 dx = dFdx(barycentric);
	vec3 dy = dFdy(barycentric);
	vec3 dist = barycentric * inversesqrt(dx * dx + dy * dy + 1e-10);
	for(int i=0; i<gap_count; ++i) {
		vec2 offset = world_point - gaps[i].xy;
		if (dot(offset, offset) < gaps[i].z) { discard; }
	}
	float opacity = COLOR.a;
	if (glass) { COLOR.a *= .58; }
	if (COLOR.b > COLOR.r + 0.21 && COLOR.a < 0.7) {
		vec2 refract = vec2(COLOR.b - 0.8, COLOR.g - 0.6) * SCREEN_PIXEL_SIZE * 24.0;
		COLOR.rgb = mix(texture(floor_image, SCREEN_UV + refract).rgb, COLOR.rgb, 0.6);
	}
	if (glass) {
		float edge = min(dist.x, min(dist.y, dist.z));
		float dark = (1. - smoothstep(-.7, .7, edge - (hostile ? 1.8 : 1.1))) * .68 * opacity;
		// Внутренние грани раньше накладывались от обеих плиток.
		float light = (1. - smoothstep(-.7, .7, edge - .84)) * .93 * opacity;
		float fill = COLOR.a * (1.-dark) * (1.-light);
		dark *= 1.-light;
		float alpha = fill + dark + light;
		vec3 rgb = COLOR.rgb * fill + vec3(16.,38.,100.)/255. * dark + vec3(153.,248.,255.)/255. * light;
		COLOR = vec4(rgb/max(alpha,.001),alpha);
	}
}
