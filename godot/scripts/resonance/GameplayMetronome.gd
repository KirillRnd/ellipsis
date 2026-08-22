class_name GameplayMetronome
extends RefCounted

const T := ResonatorGameplayRules.METRONOME_PERIOD
const D := ResonatorGameplayRules.WAVE_STEP_DISTANCE

var elapsed_seconds := 0.0


func reset(initial_beat: float = 0.0) -> void:
	elapsed_seconds = seconds(initial_beat)


func advance(delta: float) -> void:
	elapsed_seconds += maxf(0.0, delta)


func beat() -> float:
	return beats(elapsed_seconds)


func phase() -> float:
	return fposmod(beat(), 1.0)


static func seconds(beat_count: float) -> float:
	return beat_count * T


static func beats(seconds_value: float) -> float:
	return seconds_value / T


static func speed(steps_per_beat: float = 1.0) -> float:
	return steps_per_beat * D / T
