shader_type canvas_item;

uniform float pieces = 0.0;

// Atlas coordinates of the Fresnel glass. Only the outer groove carries
// the light, so that its engraved texture remains visible under the colour.
void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE - vec2(242., 585.);
	p.x *= 1.095;
	float distance_to_center = length(p);
	float a = atan(p.x, -p.y + 0.00001);
	float quadrant = smoothstep(0.097,0.12,a) * (1.-smoothstep(1.52,1.56,a));
	float fraction = (a - 0.1) / 1.45;
	float band = (1.-smoothstep(18.,24.,abs(distance_to_center-468.))) * quadrant;
	float seam = smoothstep(.003,.017,abs(fract(fraction * 3. + .5) - .5));
	float charge = 1.-smoothstep(pieces - .02, pieces, fraction * 3.);
	vec3 glow = vec3(.24,.83,1.) * (0.72 + .045*sin(TIME*2.));
	COLOR.rgb = mix(COLOR.rgb, COLOR.rgb * (.44 + .55 * seam) + (glow * charge - .17) * seam, band);
}
