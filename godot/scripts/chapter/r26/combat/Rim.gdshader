shader_type canvas_item;

// UV — вектор от центра пробоины. Знак X различает две стороны шва.
// Радиусы пробоин в одном снимке совпадают (включая Ковырялку).
uniform float radius;
uniform vec4 widths; // half-length, glow, line, core

void fragment() {
	vec2 arc = vec2(abs(UV.x), UV.y);
	float d = (length(arc) - radius) * sign(UV.x);
	float along = abs(atan(arc.y, arc.x)) * radius;
	float coverage = (1.0 - smoothstep(-0.65, 0.65, along - widths.x))
			* smoothstep(-0.65, 0.65, d) * max(COLOR.a, 0.01);
	vec3 alpha = vec3(0.10, 0.78, 0.42) * coverage
			* (1.0 - smoothstep(vec3(-0.65), vec3(0.65), vec3(d) - widths.yzw));
	float base = alpha.y + (1.0 - alpha.y) * alpha.x;
	float total = alpha.z + (1.0 - alpha.z) * base;
	vec3 core = mix(COLOR.rgb, vec3(1.0), 0.68);
	COLOR = vec4(mix(COLOR.rgb, core, alpha.z / max(0.0001, total)), total);
}
