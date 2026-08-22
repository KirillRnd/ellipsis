extends SceneTree

const REQUIRED_EVENTS := [
	&"resonator.place.player",
	&"resonator.place.enemy",
	&"wave.launch.purple",
	&"wave.launch.blue",
	&"wave.launch.red",
	&"crossbar.install.quick",
	&"crossbar.install.charged",
	&"dialogue.voice.colorless",
	&"dialogue.voice.cron",
	&"dialogue.voice.rahn",
	&"dialogue.voice.astarim",
	&"dialogue.voice.violet",
	&"dialogue.voice.irvel",
	&"dialogue.voice.tiu",
	&"dialogue.voice.golden",
	&"dialogue.voice.orum",
	&"dialogue.voice.varn",
	&"dialogue.voice.hollow_armor",
]

const REQUIRED_BUSES := [
	&"Master",
	&"Music",
	&"Ambience",
	&"SFX",
	&"SFX_Player",
	&"SFX_Enemy",
	&"SFX_Waves",
	&"UI",
	&"Dialogue",
]

const REQUIRED_MUSIC_CUES := {
	&"dialogue": 27.0,
	&"rooms": 0.0,
	&"rahn_dialogue": 7.4,
	&"rahn_battle": 56.0,
	&"demo_clear": 176.0,
	&"prologue.mood.evening_blue": 0.0,
	&"prologue.mood.salt_and_still_water": 0.0,
	&"prologue.mood.salt_and_stone": 0.0,
	&"prologue.mood.salt_wind_resolve": 0.0,
	&"prologue.mood.celestial_archipelago": 0.0,
	&"prologue.mood.last_tide": 0.0,
	&"prologue.mood.salt_winds_warning": 0.0,
	&"prologue.mood.tide_knows_your_name": 0.0,
	&"prologue.sea_of_debris.bleached_coral": 0.0,
	&"prologue.sea_of_debris.salt_whitened_memory": 0.0,
	&"blue.combat.cathedral_of_rain": 0.0,
	&"blue.ambient.shadows_of_stained_glass": 0.0,
}

const MUSIC_VOLUME_DB := -5.036
const MUSIC_FADE_SECONDS := 0.4


func _init() -> void:
	await process_frame
	var audio = root.get_node_or_null("Audio")
	if audio == null:
		_fail("Audio autoload is missing")
		return

	var catalog_errors: PackedStringArray = audio.validate_catalogs()
	if not catalog_errors.is_empty():
		_fail("audio catalog validation failed: %s" % ", ".join(catalog_errors))
		return
	var music_director: MusicDirector = audio.get_node("MusicDirector") as MusicDirector
	var music_cues := music_director.catalog.build_index()
	for cue_id in REQUIRED_MUSIC_CUES:
		if not music_cues.has(cue_id):
			_fail("missing music cue: %s" % cue_id)
			return
		var cue: MusicCue = music_cues[cue_id]
		if cue.stream == null:
			_fail("music cue has no stream: %s" % cue_id)
			return
		if not is_equal_approx(cue.start_position_seconds, REQUIRED_MUSIC_CUES[cue_id]):
			_fail("wrong music start position: %s" % cue_id)
			return
		if not is_equal_approx(cue.volume_db, MUSIC_VOLUME_DB):
			_fail("wrong music volume: %s" % cue_id)
			return
		if not is_equal_approx(cue.fade_seconds, MUSIC_FADE_SECONDS):
			_fail("wrong music fade duration: %s" % cue_id)
			return
		if not cue.loop_enabled:
			_fail("music cue must loop: %s" % cue_id)
			return

	for event_id in REQUIRED_EVENTS:
		if not audio.has_event(event_id):
			_fail("missing audio event: %s" % event_id)
			return
		var event: SoundEvent = audio.get_event(event_id)
		if event.layers.is_empty():
			_fail("audio event has no configurable layers: %s" % event_id)
			return

	for bus_name in REQUIRED_BUSES:
		if AudioServer.get_bus_index(bus_name) < 0:
			_fail("missing audio bus: %s" % bus_name)
			return
	if not audio.set_bus_volume_linear(&"SFX", 0.75):
		_fail("SFX bus volume cannot be changed")
		return
	audio.set_bus_volume_linear(&"SFX", 1.0)

	audio.stop_all_sfx()
	audio.stop_music(0.0)
	var settings := root.get_node_or_null("Settings")
	if is_instance_valid(settings):
		settings.queue_free()
	print("AUDIO_RUNTIME_SMOKE_OK")
	await process_frame
	quit()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
