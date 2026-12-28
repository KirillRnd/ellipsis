shader_type canvas_item;

// Пробоина вырезается сразу из всех трёх штрихов волны. Эти же
// окружности в координатах арены используют проверки урона.
uniform vec3 circles[256];
uniform int count = 0;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	for (int i = 0; i < count; ++i) {
		vec2 d = point - circles[i].xy;
		if (dot(d, d) <= circles[i].z) { discard; }
	}
}
