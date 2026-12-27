extends SceneTree
## tools/godot.cmd --headless --path godot --fixed-fps 30 --script res://tests/sea_r26_mix.gd
## Проверяем переходы в настоящей сцене. Шина музыки принадлежит игре,
## пользовательские настройки громкости и сохранения не затрагиваются.

const Presets := preload("res://scripts/developer/VioletPresets.gd")
const Sound := preload("res://scripts/chapter/r26/VioletSound.gd")
const Sea := preload("res://scripts/chapter/r26/SeaCrossing.gd")
const THEME := preload("res://audio/music/rahn_dialogue.tres")
var audio: AudioRuntime
var music: MusicDirector
var checks := 0
var failures := 0


func _initialize() -> void:
	root.get_node("Progress").persistence_enabled = false
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1
	return ok


func _open(id: String, route: int) -> void:
	Presets.prepare(root.get_node("Progress"), Presets.snapshot(id,route))
	change_scene_to_file(Presets.SCENE)
	await scene_changed
	for i in 4: await process_frame
	_check(current_scene.active_id == id, id)


func _close() -> void:
	unload_current_scene()
	await create_timer(.61).timeout
	_check(audio.current_music_cue_id() == &"" and music._decks.all(func(p): return not p.playing and p.stream == null),
		"все дорожки освобождены")
	_check(AudioServer.get_bus_effect_count(AudioServer.get_bus_index("Music")) == 0, "громкость восстановлена")


func _line(speech, speaker: String, voice: StringName) -> void:
	_check(speech._speaker == speaker and speech._overlay._voice_event == InterludeOverlay.VOICE_PROFILES[voice].event,
		"голос " + speaker)
	if speech._overlay.is_typing(): speech.advance()
	speech.advance()


func _rahn(quick: bool) -> void:
	await _open("ferry",1)
	var bed := music._active_player
	var speech = current_scene.voice
	if not _check(speech.start("o001"), "разговор с Незнакомцем"): return
	_check(audio.current_music_cue_id() == &"violet.ferry", "тема переправы")
	var phrase := music._motif
	if not _check(phrase != null and phrase.stream == THEME.stream, "Рахн слышен с первой реплики"): return
	for i in 5:
		_check(music._motif == phrase, "одна тема до имени")
		if i in [1,4]: _line(speech, "Бесцветный", &"colorless")
		else: _line(speech, "Незнакомец", &"rahn")
	if not _check(music._motif == phrase, "имя не перезапускает тему"):
		return
	await create_timer(.54).timeout
	_check(music._motif.playing and music._motif.bus == &"Music" and bed.playing and bed.volume_db < -50,
		"тема Рахна слышна, часы переправы идут")
	_line(speech,"Незнакомец",&"rahn")
	_line(speech,"Рахн",&"rahn")
	if not quick:
		speech.set_panel_open(true)
		phrase.seek(55.57)
		await create_timer(.76).timeout
		_check(music._motif != null and music._motif != phrase and music._motif.stream == THEME.stream
			and music._motif.get_playback_position() >= 37.0 and bed.volume_db < -50, "зацикливание при открытой Карте")
		speech.set_panel_open(false)
	speech.skip()
	await create_timer(.63).timeout
	_check(music._motif == null and music._active_player == bed and bed.playing and absf(bed.volume_db + 6.6) < .02,
		"та же дорожка после окончания диалога")
	if speech.visible: speech.skip()
	speech.start("o001")
	_check(music._motif_id == &"violet.rahn" and music._ends[music._motif] == 56.0, "продолжение беседы, без боевой части")
	await _close()


func _workshop() -> void:
	await _open("vh",1)
	var speech = current_scene.voice
	_check(audio.current_music_cue_id() == &"violet.table", "четыре вступительные реплики")
	_line(speech,"Ирвель",&"irvel")
	_line(speech,"Варн",&"varn")
	_line(speech,"Крон",&"cron")
	_line(speech,"Бесцветный",&"colorless")
	_check(audio.current_music_cue_id() == &"violet.workshop", "свободный разговор")
	_check(speech.start("o009"),"вопрос Ирвелю")
	var topic: int = speech._options.find_custom(func(row): return row.key == "S2.1/I4")
	if _check(topic >= 0,"спросить об Астариме"):
		speech._select(topic)
		var phrase := music._motif
		_check(music._motif_id == &"talk.irvel", "воспоминание об Астариме на теме Ирвеля")
		_line(speech,"Ирвель",&"irvel")
		_line(speech,"Варн",&"varn")
		_line(speech,"Ирвель",&"irvel")
		_check(speech._partner == "Ирвель", "вставка Варна не меняет собеседника")
		_check(music._motif == phrase, "вставка Варна не прерывает музыку")
		speech.skip()
		_check(music._motif == null, "вернулись к музыке мастерской")
	await _close()


func _quay(route: int) -> void:
	await _open("d02/entry",route)
	var bed := music._active_player
	var h = current_scene
	_check(audio.current_music_cue_id() == &"violet.ship", "на корме слышен тихий фрагмент гавани")
	if route == 3:
		h.move("d02/A1")
		_check(audio.current_music_cue_id() == Sound.OPEN_SEA and music._active_player != bed, "бой при выходе в море")
		var resolve := load(Sound.M22) as MusicCue
		_check(music._active_player.stream == resolve.stream and resolve.start_position_seconds == 0 and
			music._cue_index[Sound.OPEN_SEA].start_position_seconds == 81.0, "Salt Wind Resolve, вход пролога не изменён")
		h.trial._leave()
		for i in 4: await process_frame
		_check(audio.current_music_cue_id() == &"violet.ship", "возврат к кораблю")
	else:
		h.move("vout")
		await create_timer(.6).timeout
		_check(audio.current_music_cue_id() == (&"violet.singing" if route == 1 else &""), "песня или только море")
		var wash: AudioStreamPlayer = h.trial.board._wash
		if route == 2 and _check(is_instance_valid(wash) and wash.playing and wash.bus == &"SFX", "шум воды и ветра"):
			h.document("menu")
			await process_frame
			_check(wash.stream_paused, "пауза моря в меню")
			h.close_page()
			await process_frame
			_check(not wash.stream_paused, "сняли паузу")
		if route == 1: _check(wash == null, "звук Серого пути не дублирует песню")
		_check((route == 1) == (h.voice._music.effect != null), "приглушение только при песне")
		h.trial.finish()
		await create_timer(.88).timeout
		_check(audio.current_music_cue_id() == &"violet.beacon" and h.active_id == "beacon", "высадка на маяке")
		_check(h.voice._current.mark.begins_with("alone/L2/") and music._motif_id == &"talk.colorless" and not is_instance_valid(wash),
			"после высадки сначала слышим только Бесцветного, шум моря отпущен")
		_line(h.voice,"Бесцветный",&"colorless")
		_check(h.voice._current.mark == "0.2/P1" and music._motif_id == &"violet.reunion",
			"тема Рахна вступает при встрече после монолога")
		_check(h.voice.visible and h.voice._music.effect != null and is_equal_approx(h.voice._music.effect.volume_db, -5.0),
			"один разговор на новом диске")
	await _close()


func _run() -> void:
	audio = root.get_node("Audio") as AudioRuntime
	music = audio.get_node("MusicDirector") as MusicDirector
	var voice: Dictionary = InterludeOverlay.VOICE_PROFILES[&"tiu"]
	var phrase := Sea._phrase("А,  Б!",voice)
	_check(phrase.size() == 2 and phrase[1] > 4.0/voice.speed, "пауза и пробелы не озвучиваются")
	for short in [false,true]: await _rahn(short)
	await _workshop()
	for route in [1,2,3]: await _quay(route)
	audio.stop_all_sfx()
	audio.stop_music(0)
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	print("sea_r26_mix: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
