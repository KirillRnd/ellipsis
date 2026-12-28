shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// Геометрия шлейфа приходит со ступенями яркости от той же ломаной.
// Положения пробоин локальны для поля, как в FrontMask.gdshader.
uniform vec3 circles[256];
uniform int count = 0;
uniform float pulse;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

void overlay(inout vec4 result, vec3 tint, float opacity) {
	result = vec4(tint * opacity, opacity) + (1.0 - opacity) * result;
}

float stroke(float width, float x) {
	return 1.0 - smoothstep(width - 0.72, width + 0.72, abs(x));
}

float glow(float distance_to_center, float radius) {
	if (radius <= 1.0) { return 0.0; }
	float t = distance_to_center / radius;
	if (t < 0.13) { return mix(1.0, 0.8, t / 0.13); }
	if (t < 0.33) { return mix(0.8, 0.36, (t - 0.13) / 0.20); }
	if (t < 0.60) { return mix(0.36, 0.1, (t - 0.33) / 0.27); }
	return max(0.0, 0.1 * (1.0 - t) / 0.4);
}

void fragment() {
	for(int i=0; i<count; ++i) {
		vec2 offset = point - circles[i].xy;
		if (dot(offset, offset) <= circles[i].z) { discard; }
	}
	vec4 result = vec4(0.0);
	if (UV.x < 16.0) {
		// Независимые цветные кромки, тёмный ореол и белая нить.
		float width = (6.0 + pulse) * (COLOR.r * 2.0 - 1.0) * COLOR.g;
		float fade = COLOR.b;
		overlay(result, vec3(57.,16.,230.) / 255., 0.58 * fade * stroke(10.5, UV.x));
		overlay(result, vec3(204.,82.,255.) / 255., fade * stroke(3., UV.x + width));
		overlay(result, vec3(38.,202.,255.) / 255., fade * stroke(3., UV.x - width));
		overlay(result, vec3(222.,249.,255.) / 255., fade * stroke(2., UV.x));
	} else if (UV.x < 48.0) {
		float along = abs(UV.y);
		float intensity = along < 0.45 ? 1.0 - along / 0.9 : (1.0 - along) / 1.1;
		overlay(result, vec3(188.,250.,255.) / 255., intensity * stroke(0.7, UV.x - 32.0));
	} else if (UV.x < 205.0) {
		float d = length(UV - vec2(128.0, 0.0));
		float space = COLOR.r * 64.;
		overlay(result, vec3(70.,33.,248.) / 255., glow(d, min(space, 49. + 3. * pulse)));
		overlay(result, vec3(37.,216.,255.) / 255., glow(d, min(space, 31.)));
		overlay(result, vec3(220.,255.,255.) / 255., glow(d, min(space, 18.)));
		overlay(result, vec3(245.,255.,255.) / 255., stroke(COLOR.g * 32., d));
	} else if (UV.x < 325.0) {
		float d = length(UV - vec2(260., 0.));
		overlay(result, vec3(245.,237.,255.) / 255., glow(d, COLOR.r * 64.));
	} else {
		float d = length(UV - vec2(390., 0.));
		overlay(result, vec3(154.,221.,255.) / 255., 0.55 * stroke(COLOR.g * 32., d));
	}
	COLOR = result;
}
