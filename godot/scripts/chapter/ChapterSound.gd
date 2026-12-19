extends Node

const Materials := preload("res://scripts/audio/MaterialAudio.gd")
# A carried item keeps its sound on the table, in the bag and at its destination.
const ITEMS := {
	"Гирька Ладьи":"weight", "Мерная полоска":"paper", "Расписка":"paper",
	"Шплинт из мягкой меди":"pin", "Костяная чека":"pin", "Латунный язычок":"pin",
	"Свинцовая пломба":"pin", "Серебро":"pin", "Стопорная серьга":"pin",
	"Короткая цепочка":"latch", "Зубчатый сектор":"latch", "Печать":"latch",
	"Петля от щита":"weight", "Бронзовая накладка":"weight", "Отвес без шнура":"weight",
	"Гирька с ладьёй":"weight", "Скоба люка":"weight", "Железный палец":"weight",
	"Деревянная бирка тюка":"wood", "Футляр от стекла":"wood", "Мерка":"wood",
	"Пустая шпуля":"wood", "Щепа с краской":"wood", "Пробковый поплавок":"wood",
	"Деревянная пята":"wood", "Разметочный колышек":"wood",
	"Пучок льна":"cloth", "Выцветшая нить":"cloth", "Лента победителя":"cloth",
	"Ткань с вышитым знаком":"cloth", "Свободный конец стропа":"cloth",
	"Журнал":"paper", "Распоряжение для караула":"paper", "Запечатанное письмо":"paper",
	"Шкальная полоска":"paper", "Дело":"paper", "Расписка на долю":"paper",
	"Слепок второго клейма":"paper", "Восковая лепёшка":"paper",
	"Каменный клин":"stone", "Меловая шайба":"stone",
	"Треснувший отражатель":"glass", "Обломок синей шкалы":"glass",
	"Вставка Варна":"glass", "Вставка Крона":"glass", "Вставка из галереи":"glass",
	"Вставка из ниши":"glass", "Первый Синий Резонатор":"latch", "Второй Синий Резонатор":"latch",
}
# A bare-hand inspection is quiet unless the player actually moves something.
const HAND := {
	"secret.01":"glass", "lev.02":"weight", "lev.03":"cloth", "lev.05":"paper",
	"zoom-02.03":"weight", "zoom-03.04":"wood", "zoom-03.05":"cloth", "sea.01":"wood",
	"camp.04":"pin", "gates.02":"paper", "gates.06":"latch", "zoom-04.03":"latch",
	"town.01":"pin", "court.05":"paper", "zoom-05.03":"wood", "zoom-06.04":"pin",
	"zoom-06.05":"latch", "sluice.01":"weight", "sluice.03":"latch", "zoom-07.03":"latch",
	"war.07":"latch", "zoom-08.04":"wood", "zoom-08.05":"cloth", "cat.02":"stone",
	"vault.02":"cloth", "zoom-09.01":"stone", "zoom-09.04":"wood", "zoom-09.05":"pin",
	"zoom-10.03":"latch", "zoom-10.05":"glass", "line.04":"paper", "line.05":"latch",
	"battle.03":"wood", "battle.04":"latch", "recogn.02":"weight",
	"fight.03":"weight", "fight.04":"latch",
}

# The crossing uses the original uncut, non-looping cue. A change of scenery
# inside a region (including a close-up) must not restart the music.
const CROSSING := &"rahn_i.continuous"
const VIOLET := &"chapter.cedar"
const INDIGO := &"chapter.mosaic"
const MARCH := &"chapter.imperial"
const BLUE := &"blue.ambient.shadows_of_stained_glass"
const COMBAT := &"blue.combat.cathedral_of_rain"
const OPEN_SEA := &"chapter.open_sea"
const STORM := preload("res://audio/music/blue_cathedral_of_rain.tres")
const SCORES := {
	CROSSING: ["res://assets/audio/music/rahn_crossing/murex_and_cedar.wav", -6.6],
	VIOLET: ["res://chapter/music/Cedar Hulls.ogg", -6.0],
	INDIGO: ["res://chapter/music/Glowing Gold Mosaics.ogg", -7.2],
	MARCH: ["res://chapter/music/Imperial March of the Blue.ogg", -4.6]
}
const EVENTS := {
	"pry": &"crossbar.install.quick", "place": &"resonator.place.player",
	"fire": &"wave.launch.purple", "wave": &"wave.launch.blue"
}
# Small acoustic accents. Base frequency, decay, pitch ratio at release,
# amount of filtered noise, gain in dB. The UI has its own mix channel.
const ACCENTS := {
	"button": [620, .048, .63, .22, -21], "look": [725, .102, 1.15, .16, -24],
	"take": [432, .148, 1.5, .15, -17], "use": [380, .097, .7, .23, -18],
	"book": [112, .27, .7, .93, -20], "travel": [165, .20, .63, .76, -21],
	"enter": [262, .22, 1.0, .35, -24], "move": [115, .072, .67, .70, -24],
	"jump": [116, .144, 1.84, .51, -19], "hit": [109, .211, .34, .56, -13],
	"release": [288, .19, .45, .55, -17],
	"goal": [392, .49, 1.0, .06, -16], "win": [523, .74, 1.0, .07, -15],
	"lose": [207, .56, .51, .33, -16]
}
const UI := ["book", "button", "look"]
var _audio: AudioRuntime
var _score: StringName
var _clips := {}
var _players: Array[AudioStreamPlayer] = []
var _last := {}
var _next := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_audio = get_node_or_null("/root/Audio") as AudioRuntime
	for i in range(6):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func enter(room_id: String, disc: String, kind: String) -> void:
	var next := _music_for(room_id, disc, kind)
	if _audio == null or (_score == next and _audio.current_music_cue_id() == next):
		return
	var director := _audio.get_node("MusicDirector") as MusicDirector
	if next == OPEN_SEA and not director.has_cue(next):
		# Ударные вступают на 41-й секунде. Оригинальная точка входа
		# для боссов остаётся в каталоге, аудиопоток общий.
		var storm := STORM.duplicate() as MusicCue
		storm.cue_id = OPEN_SEA
		storm.start_position_seconds = 40.2
		director.register_runtime_cue(storm)
	if not director.has_cue(next) and SCORES.has(next):
		var track := MusicCue.new()
		track.cue_id = next
		track.stream = load(SCORES[next][0])
		track.volume_db = SCORES[next][1]
		track.loop_enabled = next != CROSSING
		director.register_runtime_cue(track)
	if _audio.play_music(next, 1.5 if next == CROSSING else .8):
		_score = next


func _music_for(room_id: String, disc: String, kind: String) -> StringName:
	if room_id.begins_with("d02/A"): return OPEN_SEA
	if room_id == "d01/B6": return COMBAT
	if room_id.begins_with("d01/") or room_id == "z03":
		return &"prologue.mood.salt_winds_warning"
	match room_id:
		"bank", "ferry", "shore": return CROSSING
		"siege", "zoom-04": return MARCH
		"battle", "race", "fight", "varn", "zoom-10": return COMBAT
		"recogn": return &"prologue.mood.salt_winds_warning"
		"return", "exit": return &"prologue.mood.tide_knows_your_name"
	if kind == "zoom" and not _score.is_empty():
		return _score
	match disc:
		"violet": return VIOLET
		"indigo": return INDIGO
	return BLUE


func contact(_id: String, kind: String) -> void:
	# Play on arrival, even when the receiver was lit in a previous volley.
	cue("receiver" if kind == "wave" else kind)


func action(point: Dictionary, verb: String, item: String, accepted: bool) -> void:
	if verb in ["wave", "pair"]:
		return # These are physical contacts, independent of the story outcome.
	if not accepted:
		if verb in ["pry", "use", "take", "do"]: cue("blocked")
		return
	match verb:
		"pry": cue("pry")
		"take": cue(ITEMS.get(point.name, "take"))
		"use": cue(ITEMS.get(item, "use"))
		"look": cue("look")
		"do":
			if point.group == "2.2":
				cue(ITEMS.get(point.name, "take"))
			elif HAND.has(point.id):
				cue(HAND[point.id])


func cue(key: String) -> void:
	if Materials.CUTS.has(key):
		if _audio != null:
			_audio.play_material(key)
		return
	if EVENTS.has(key):
		if _audio != null:
			# В море волна с борта звучит прямо в центре на каждом такте.
			# Оставляем различимыми ответ вех и музыку на удержании.
			var onboard := _score == OPEN_SEA and key in ["fire", "wave"]
			_audio.play_global(EVENTS[key], -8.0 if onboard else 0.0)
		return
	if not ACCENTS.has(key) or _players.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(key, -1000)) < (165 if key == "move" else 60):
		return
	_last[key] = now
	var params: Array = ACCENTS[key]
	if not _clips.has(key):
		_clips[key] = _accent(params, key)
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.bus = &"UI" if key in UI else &"SFX_Player"
	p.stream = _clips[key]
	p.pitch_scale = 1.0 if key in ["goal", "win"] else _rng.randf_range(.966, 1.04)
	p.volume_db = params[4]
	p.play()


func _accent(params: Array, key: String) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var count := roundi(float(params[1]) * stream.mix_rate)
	var samples := PackedByteArray()
	samples.resize(count * 2)
	var phase := 0.0
	var noise := 0.0
	var chord := key in ["goal", "win"]
	for i in range(count):
		var t := float(i) / count
		var envelope := minf(1.0, i / 65.0) * (1.0 - t) * (1.0 - t)
		phase += TAU * float(params[0]) * lerpf(1.0, params[2], t) / stream.mix_rate
		noise = .64 * noise + .36 * _rng.randf_range(-1, 1)
		var note := .72 * sin(phase) + .28 * sin(phase * 2.03)
		if chord:
			note = .55 * note + .28 * sin(phase * 1.5) + .17 * sin(phase * 2)
		var sample := envelope * lerpf(note, noise, params[3])
		samples.encode_s16(i * 2, roundi(32766 * sample))
	stream.data = samples
	return stream


func stop_all() -> void:
	for p in _players:
		p.stop()
	if is_instance_valid(_audio):
		_audio.stop_group(Materials.CONTACT)
		_audio.stop_group(Materials.RECEIVER)
		_audio.stop_group(&"dialogue.voice")
		for id in EVENTS.values():
			var event := _audio.get_event(id)
			if event != null:
				_audio.stop_group(event.get_concurrency_key())
		if not _score.is_empty() and _audio.current_music_cue_id() == _score:
			_audio.stop_music(.45)
	_score = &""
