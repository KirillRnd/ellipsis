extends RefCounted
## Short physical sounds cut from the same recordings as the prologue tools.
## Use the imported stream so the exported game never needs raw WAV files.
const LOCK := preload("res://assets/audio/sfx/resonator_player_01_gear_lock.wav")
const SWISH := preload("res://assets/audio/sfx/wave_blue_01_warp_slide.wav")
const RING := preload("res://assets/audio/sfx/crowbar_charged_01_resonant_metal.wav")
const STRIKE := preload("res://assets/audio/sfx/crowbar_charged_02_sword_strike.wav")
const FALL := preload("res://assets/audio/sfx/wave_red_03_horror_impact.wav")
const CONTACT := &"material.contact"
const RECEIVER := &"material.receiver"
# Source, onset, end (seconds), playback pitch, gain (dB).
# The two lock clicks are separate events in the same take.
const CUTS := {
	"pin": [LOCK, .186, .355, 1.24, -10.0],
	"wood": [LOCK, .007, .179, .66, -8.0],
	"latch": [LOCK, .003, .375, .88, -7.0],
	"paper": [SWISH, .140, .267, .90, -3.0],
	"cloth": [SWISH, .166, .302, .48, .0],
	"stone": [FALL, .0, .224, 1.25, -16.0],
	"weight": [RING, .228, .687, .82, -16.5],
	"glass": [STRIKE, .123, .488, 1.37, -14.5],
	"blocked": [LOCK, .189, .278, .58, -13.0],
	"partial": [LOCK, .013, .146, 1.36, -8.0],
	"receiver": [RING, .229, .812, 1.67, -14.0],
	"pair": [RING, .229, 1.18, 2.12, -14.0],
}
const PULSES := ["partial", "receiver", "pair"]
var _cache := {}


func event(key: String) -> SoundEvent:
	if _cache.has(key):
		return _cache[key]
	if not CUTS.has(key):
		return null
	var cut: Array = CUTS[key]
	var pulse := key in PULSES
	var layer := SoundLayer.new()
	layer.stream = _excerpt(cut[0], cut[1], cut[2])
	layer.bus = &"SFX_Waves" if pulse else &"SFX_Player"
	layer.pitch_min = cut[3] * (1.0 if pulse else .98)
	layer.pitch_max = cut[3] * (1.0 if pulse else 1.02)
	layer.volume_db = cut[4]
	var sound := SoundEvent.new()
	sound.event_id = StringName("material." + key)
	sound.concurrency_group = RECEIVER if pulse else CONTACT
	sound.cooldown_ms = 115 if pulse else 70
	sound.max_instances = 2
	sound.priority = 12 if pulse else 10
	sound.steal_oldest = true
	sound.layers.append(layer)
	_cache[key] = sound
	return sound


static func _excerpt(source: AudioStream, start: float, end: float) -> AudioStreamWAV:
	# Imported WAVs may be QOA. Decode a single window at the mixer's rate.
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = roundi(AudioServer.get_mix_rate())
	stream.stereo = true
	var playback := source.instantiate_playback()
	playback.start(start)
	var frames := playback.mix_audio(1.0, roundi((end - start) * stream.mix_rate))
	playback.stop()
	var samples := PackedByteArray()
	samples.resize(frames.size() * 4)
	# Suppress edge clicks but leave the natural attack and centre intact.
	var attack := stream.mix_rate * .002
	# Keep both clicks of the latch. A sustained ring needs a longer decay.
	var release := frames.size() * .74 if source in [RING, FALL] else stream.mix_rate * .032
	for i in frames.size():
		var fade := minf(1, minf(i / attack, (frames.size() - i - 1) / release))
		var sample := frames[i].clampf(-1.0, 1.0) * (32767.0 * fade)
		samples.encode_s16(i * 4, roundi(sample.x))
		samples.encode_s16(i * 4 + 2, roundi(sample.y))
	stream.data = samples
	return stream
