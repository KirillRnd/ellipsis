extends RefCounted
## Развёртка 360 × 180°. Центр кадра соответствует нулевому азимуту.
## Фокус 1 даёт горизонтальный угол 90° в игровом окне 16:9.
const PROJECT := """
shader_type canvas_item;
uniform vec4 camera;
vec2 orbit_uv(vec2 uv) {
	vec2 p = (uv * 2.0 - 1.0) * vec2(1.0, -9.0 / 16.0) / camera.w;
	float z = camera.z - p.y * camera.y;
	float lon = atan(p.x, z);
	float lat = atan(p.y * camera.z + camera.y, length(vec2(p.x, z)));
	return vec2(camera.x + lon / TAU, 0.5 - lat / PI);
}
"""

static func camera(yaw: float, pitch: float, focal := 1.0) -> Vector4:
	var tilt := deg_to_rad(pitch)
	return Vector4(.5 + yaw / 360.0, sin(tilt), cos(tilt), focal)
