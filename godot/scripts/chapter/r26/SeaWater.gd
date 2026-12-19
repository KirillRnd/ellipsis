extends "res://scripts/chapter/TrialSea.gd"

## Один и тот же лист моря для всех пяти состояний. Небо отражается в
## гребнях, а у берега в кадр входит свет будущего Плавучего маяка.
var water_tint := Color.WHITE
var sunset := 0.0
var beacon := 0.0


func _draw() -> void:
	draw_texture_rect(WATER, AREA, false, water_tint)
	if sunset > 0.0:
		_draw_sunset()
	if beacon > 0.0:
		_draw_beacon()
	super._draw()


func _draw_sunset() -> void:
	for i in 114:
		var y := fposmod(i * 83.3 + beat * 42.0, AREA.size.y)
		var pulse := sin(i * 4.3 + beat * 2.7)
		var x := 836.0 - 0.26 * y + sin(i * 8.6) * (32.0 + y * 0.18) + pulse * 11.0
		var p := Vector2(x, y + AREA.position.y)
		var shine := sunset * (0.74 - y * 0.001) * (0.6 + 0.4 * pulse)
		var ray := Vector2(6.0 + 34.0 * shine, -1.5)
		draw_line(p - 1.8 * ray, p + 1.8 * ray, Color("ffa14e", shine * 0.23), 5, true)
		draw_line(p - ray, p + ray, Color("ffdfa0", shine), 1.6, true)


func _glow(p: Vector2, color: Color, strength: float, radius: float) -> void:
	for i in range(7, 0, -1):
		draw_circle(p, radius * float(i) / 7.0, Color(color, strength * 0.13), true, -1, true)
	draw_circle(p, 4.0, Color(WHITE, strength), true, -1, true)


func _draw_beacon() -> void:
	var p := Vector2(925, 36 + 141 * beacon)
	var bearing := p.angle_to_point(player.position) + 0.3 * sin(beat * 1.7)
	var light := Color("a5eaff")
	for i in 7:
		var spread := 0.025 + 0.03 * i
		var beam := PackedVector2Array([p, p + Vector2.from_angle(bearing - spread) * 950,
				p + Vector2.from_angle(bearing + spread) * 950])
		draw_colored_polygon(beam, Color(light, beacon * 0.047))
	for i in 4:
		var phase := fposmod(beat * 0.6 + i * 0.25, 1.0)
		draw_arc(p, 32 + phase * 100, 0, TAU, 56, Color(light, 0.76 * (1.0 - phase)), 2, true)
	sprite(BEACON, p, 67)
	_glow(p, light, 0.89 + 0.11 * sin(beat * PI), 75)
