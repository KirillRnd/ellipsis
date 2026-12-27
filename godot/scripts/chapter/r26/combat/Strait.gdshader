shader_type canvas_item;

// У затвора, паузы и повторной попытки есть собственное время.
// Вода и кильватер не сдвигаются, пока замерло поле.
uniform sampler2D convoy : source_color, filter_linear_mipmap, repeat_disable;
uniform float beat = 0.0;

void fragment() {
	vec2 frame = UV * 2.0 - 1.0;
	float rim = length(frame);
	float brightness = 1.0 - smoothstep(0.78, 1.0, rim);
	vec3 plate = texture(TEXTURE, UV).rgb;
	float depth = smoothstep(0.04, 0.29, plate.b - plate.r);
	vec2 wave = vec2(sin(beat*2.7 + 61.0*UV.y), sin(beat*1.41 + 42.0*UV.x));
	wave += vec2(sin(beat*3.1 + 199.0*UV.y), cos(beat*1.9 - 173.0*UV.x)) * 0.4;
	vec2 drift = wave * vec2(0.0015, 0.003) * depth;
	vec3 sea = texture(TEXTURE, UV + drift).rgb;
	for (int i = 0; i < 3; ++i) {
		float offset = float(i) / 3.0;
		float t = fract(0.134 + beat * 0.031 + offset);
		float angle = 11.0 * t + beat * 0.84 + offset;
		vec2 center = vec2(0.48 + 0.048 * sin(7.7 * t - 0.87), 1.0 - t);
		vec2 p = (UV - center + drift * 0.51) / vec2(0.109, 0.179);
		float tilt = sin(angle) * 0.08 - cos(7.7 * t - 0.87) * 0.33;
		p = mat2(vec2(cos(tilt), -sin(tilt)), vec2(sin(tilt), cos(tilt))) * p;
		float wake = 1.0 - smoothstep(0.1, 0.77, abs(p.y-0.44));
		float foam = 1.0 - smoothstep(0.0, 0.063, abs(abs(p.x) - (p.y+0.93)*0.178));
		sea = mix(sea, vec3(0.69, 0.96, 1.0), foam * wake * (0.50 + 0.22 * wave.x));
		if (max(abs(p.x), abs(p.y)) < 0.5) {
			vec4 sail = texture(convoy, vec2(offset + (p.x + 0.5) / 3.0, p.y + 0.5));
			sea = mix(sea, sail.rgb, sail.a);
		}
	}
	float flicker = 0.04 * cos(beat * 1.21 - rim * 11.0);
	COLOR = vec4(sea + vec3(0.03,0.07,0.1) + flicker, (0.84 + flicker) * brightness);
}
