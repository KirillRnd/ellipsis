class_name SteelCrossbarDriven
extends Node2D

const SHORT_LIFETIME := ResonatorGameplayRules.PRY_SHORT_LIFETIME
const LONG_LIFETIME := ResonatorGameplayRules.PRY_LONG_LIFETIME
const CONTACT_RADIUS := ResonatorGameplayRules.PRY_CONTACT_RADIUS

var long_deployment := false
var lifetime := SHORT_LIFETIME
var age := 0.0


func setup(origin: Vector2, _direction: Vector2, is_long_deployment: bool) -> void:
	global_position = origin
	long_deployment = is_long_deployment
	lifetime = LONG_LIFETIME if long_deployment else SHORT_LIFETIME
	age = 0.0
	rotation = 0.0


func _process(delta: float) -> void:
	age += delta
	if age >= lifetime:
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, CONTACT_RADIUS, Color(0.55, 0.56, 0.58, 0.055))
	draw_arc(
		Vector2.ZERO,
		CONTACT_RADIUS,
		0.0,
		TAU,
		64,
		Color(0.66, 0.67, 0.69, 0.46),
		2.0,
		true
	)


func can_affect_wave(wave) -> bool:
	return is_instance_valid(wave)
