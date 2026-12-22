extends "res://tests/prologue_dev01_input_smoke.gd"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await frames()
	settings = root.get_node("Settings") as SettingsMenu
	var progress := root.get_node("Progress") as ProgressState
	check(progress.create_slot(1) == OK, "isolated shared-document profile")
	settings.unlock_map()
	var audio := root.get_node("Audio") as AudioRuntime
	var director := audio._get_music_director()
	var cue := &"prologue.sea_of_debris.salt_whitened_memory"
	check(audio.play_music(cue,0.0), "scene music starts")
	await create_timer(1.4,true).timeout
	var before := audio.music_playback_snapshot()
	settings.open_map()
	check(settings._document_open and audio.current_music_cue_id() == settings.DOCUMENT_MUSIC, "map uses accepted document cue")
	await click(Vector2(1238,40))
	await frames(5)
	var after := audio.music_playback_snapshot()
	check(after.get("cue") == before.get("cue") and absf(float(after.get("cursor_seconds",0))-float(before.get("cursor_seconds",0))) < 0.6, "neighbor map resumes original cursor")
	# Existing Rahn consumer explicitly keeps its scene music in documents.
	settings.preserve_document_music = true
	var player := director._active_player
	settings.open_map()
	check(director._active_player == player and audio.current_music_cue_id() == cue, "preserve-document-music path does not replace track")
	await click(Vector2(1238,40))
	check(director._active_player == player, "preserved track survives close")
	settings.preserve_document_music = false
	before = audio.music_playback_snapshot()
	settings.open_map()
	settings._dismiss_interface_for_debug_navigation()
	await frames(5)
	after = audio.music_playback_snapshot()
	check(after.get("cue") == before.get("cue") and absf(float(after.get("cursor_seconds",0))-float(before.get("cursor_seconds",0))) < 0.6, "debug dismissal restores playback without restart")
	# Completed and absent tracks must not be revived by document close.
	director._active_player.stop()
	await frames()
	check(bool(audio.music_playback_snapshot().get("consumed",false)), "stopped track remains consumed")
	settings.open_map()
	await click(Vector2(1238,40))
	check(audio.current_music_cue_id().is_empty(), "consumed track restores silence")
	audio.stop_music(0.0)
	settings.open_map()
	await click(Vector2(1238,40))
	await create_timer(0.7,true).timeout
	check(audio.current_music_cue_id().is_empty() and director._active_player == null, "absent track restores silence")
	audio.stop_music(0.0)
	audio.stop_all_sfx()
	# The mixer needs real time to release the streams even with --fixed-fps.
	for i in 16:
		OS.delay_msec(10)
		await process_frame
	print("DOCUMENT MUSIC CURSOR checks=",checks," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
