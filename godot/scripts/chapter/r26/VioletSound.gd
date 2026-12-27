extends "res://scripts/chapter/ChapterSound.gd"
## Монтаж r26. Номера записей совпадают с картотекой. Ресурсы пролога
## используются только как источники звука, их точки входа не меняются.
const M19 := "res://audio/music/prologue/mood_evening_blue.tres"
const M21 := "res://audio/music/prologue/mood_salt_and_stone.tres"
const M22 := "res://audio/music/prologue/mood_salt_wind_resolve.tres"
const M23 := "res://audio/music/prologue/mood_celestial_archipelago.tres"
const M25 := "res://audio/music/prologue/mood_salt_winds_warning.tres"
const M26 := "res://audio/music/prologue/mood_tide_knows_your_name.tres"
const M33 := "res://chapter/music/Glowing Gold Mosaics.ogg"
const M37 := "res://chapter/music/Cedar Hulls.ogg"
const M38 := "res://assets/audio/music/rahn_crossing/murex_and_cedar.wav"
const M39 := "res://audio/music/rahn_dialogue.tres"

# Источник, вход, конец с учётом наложения, дБ, возврат, наложение.
# Вступления с тишиной в начале звучат полностью только в первый раз.
const BEDS := {
	&"lilac.court": [M33,149.5,211.0,-6.7,149.5,1.15],
	&"lilac.garden": [M33,214.5,301.0,-7.2,214.5,1.32],
	&"lilac.wall": [M33, 75.0, 149.4, -6.6, 75.0, 1.15],
	&"lilac.square": [M33, 0.0, 63.0, -6.6, 1.0, 1.15],
	&"lilac.siege": [M25, 16.0, 64.0, -6.0, 16.0, 1.1],
	&"lilac.parade": ["res://chapter/music/Imperial March of the Blue.ogg", 0.0, 89.2, -7.0, 0.0, 1.2],
	&"violet.ferry": [M38, 0, 203.32, -6.6, 20.10, 1.0],
	&"violet.table": [M19, 0, 43.03, -5.0, 1.55, 1.30],
	&"violet.workshop": [M19, 59, 88.64, -5.5, 59.10, 1.30],
	&"violet.harbour": [M38, 20, 203.32, -6.6, 20.10, 1.0],
	&"violet.shoal": [M26, 0, 66.87, -4.4, 3.40, 1.30],
	&"violet.maw": [M37, 14, 59.21, -6.0, 13.80, 1.10],
	&"violet.hold": [M21, 0, 93.74, -6.0, 0.60, 1.30],
	&"violet.breach": [M26, 67, 144.64, -6.5, 66.50, 1.0],
	&"violet.vessels": [M25, 66, 143.24, -6.5, 65.0, 1.0],
	&"violet.heart": [M37, 73, 125.79, -6.0, 73.0, 1.10],
	&"violet.pier": [M19, 17, 88.0, -5.5, 17.0, 1.25],
	# Удар на 118,3 уже относится к следующей торговой фразе.
	&"violet.ship": [M38, 102, 118.20, -3.0, 102.8, 1.30],
	&"violet.singing": [M38, 203, 213, -3.0, 203.0, 1.0],
	OPEN_SEA: [M22, 81, 218.30, -5.6, 81.0, 1.30],
	&"violet.beacon": [M33, 0, 305.16, -7.2, 0.0, 1.30],
}
# Эти фразы звучат поверх идущей фоновой дорожки ровно один раз.
const PHRASES := {
	&"talk.colorless": ["res://audio/music/prologue/sea_salt_whitened_memory.tres", 0.4, 25.0, -6.0],
	&"talk.kron": ["res://audio/music/blue_shadows_of_stained_glass.tres", 67.0, 97.4, -6.0],
	&"talk.irvel": ["res://chapter/music/Moss and Mist.ogg", 2.0, 26.0, -6.0],
	&"talk.varn": ["res://chapter/music/Sunlight on Limestone.ogg", 13.0, 40.1, -8.0],
	&"violet.rahn": [M39, 37, 56, -4.0],
	&"violet.reunion": [M39, 102, 116, -4.0],
	&"violet.astarim": [M19, 88, 142, -5.5],
	&"violet.victory": [M37, 169, 210, -6.0],
	&"violet.trade": [M38, 119, 157, -6.6],
	&"violet.discovery": [M21, 93, 114, -6.0],
	&"violet.answer": [M38, 157, 203, -6.6],
	&"violet.first_blue": [M23, 182, 196, -2.0],
}
const RESULTS := {
	"07": &"violet.victory", "08": &"violet.trade", "09": &"violet.discovery",
	"11": &"violet.answer", "12": &"violet.discovery",
}
const PEOPLE := {
	"Рахн": &"violet.rahn", "Незнакомец": &"violet.rahn", "Крон": &"talk.kron",
	"Варн": &"talk.varn", "Ирвель": &"talk.irvel",
}

var _state: Dictionary
var _results: Dictionary
var _director: MusicDirector
var _topic: StringName


func _init(state: Dictionary) -> void:
	_state = state
	# Начинаем с уже полученных исходов, в том числе в комнате разработчика.
	_results = state.results.duplicate()


func _ready() -> void:
	super._ready()
	if _audio != null: _director = _audio.get_node("MusicDirector")


static func section(id: StringName) -> MusicCue:
	var spec: Array = BEDS[id] if BEDS.has(id) else PHRASES[id]
	var source := load(spec[0])
	var track := MusicCue.new()
	track.cue_id = id
	track.stream = source.stream if source is MusicCue else source
	track.start_position_seconds = spec[1]
	track.end_position_seconds = spec[2]
	track.volume_db = spec[3]
	track.loop_enabled = BEDS.has(id)
	if track.loop_enabled:
		track.loop_start_seconds = spec[4]
		track.loop_crossfade_seconds = spec[5]
	track.fade_seconds = .65 if track.loop_enabled else .42
	return track


func _music_for(id: String, disc: String, kind: String) -> StringName:
	match id:
		"camp","d03/entry": return &"lilac.wall"
		"iout": return &"violet.beacon"
		"d03/A1","d03/A2","d03/A3": return &"lilac.siege"
		"gates","z20","town","market","z04","races": return &"lilac.square"
		"court","z05": return &"lilac.court"
		"garden","z21": return &"lilac.garden"
		"parade": return &"lilac.parade"
		"crash", "bank", "ferry", "shore": return &"violet.ferry"
		"vh":
			return &"violet.workshop" if "table" in _state.get("violet_heard", {}) else &"violet.table"
		"z01", "z11", "z12": return &"violet.workshop"
		"port", "lev", "stores", "breakwater", "z02", "z13", "z14", "z15": return &"violet.harbour"
		"d01/entry": return &"violet.harbour" if _state.results.get("lev") == "07" else &"violet.shoal"
		"d01/A1", "d01/A2", "d01/A3": return &"violet.maw"
		"d01/hold", "z03": return &"violet.hold"
		"d01/gap": return &"violet.breach"
		"d01/A4", "d01/A5": return &"violet.vessels"
		"d01/B6": return &"violet.heart"
		"song", "z16", "z17": return &"violet.pier"
		"d02/entry": return &"violet.ship"
		"vout": return &"violet.singing" if _state.results.get("song") == "11" else &""
		"d02/A1", "d02/A2", "d02/A3": return OPEN_SEA
		"beacon", "z18", "z19": return &"violet.beacon"
	return super._music_for(id, disc, kind)


func enter(id: String, disc: String, kind: String) -> void:
	if _director == null: return
	var next := _music_for(id, disc, kind)
	if next == &"":
		_audio.stop_music(.48)
		_score = &""
	elif BEDS.has(next):
		if not _director.has_cue(next): _director.register_runtime_cue(section(next))
		if _audio.play_music(next, 1.5 if next == &"violet.ferry" else -1.0):
			_score = next
	else:
		super.enter(id, disc, kind)


func results_changed() -> void:
	for key in ["lev", "song"]:
		var number: String = _state.results.get(key, "")
		if number == _results.get(key, ""): continue
		_results[key] = number
		if RESULTS.has(number): accent(RESULTS[number])


func accent(id: StringName) -> void:
	if _director == null: return
	if not _director.has_cue(id): _director.register_runtime_cue(section(id))
	_director.play_motif(id)


func dialogue(mark: String, who: String = "") -> void:
	if _director == null: return
	if mark == "table": return
	# When the ship arrives a new encounter follows a soliloquy in the
	# same queue. Other interjections never take the lead from the host.
	if _topic != &"" and mark != "0.2/P1": return
	# Награда сопровождает мысль о находке. Разговор с новым собеседником
	# может начаться ещё до конца фрагмента, особенно у маяка.
	if mark=="0.2/R1" and _director._motif_id==&"violet.first_blue": return
	if _director._motif_id in RESULTS.values() and mark!="0.2/P1": return
	var topic: StringName = PEOPLE.get(who, &"talk.colorless")
	if mark == "0.2/P1": topic = &"violet.reunion"
	if mark.begins_with("alone/"): topic = &"talk.colorless"
	_topic = topic
	if not _director.has_cue(topic): _director.register_runtime_cue(section(topic))
	_director.play_motif(topic, -1.0, true)


func end_dialogue() -> void:
	if _topic != &"" and is_instance_valid(_director): _director.end_motif(_topic)
	_topic = &""
	if _score == &"violet.table" and "table" in _state.get("violet_heard", {}):
		enter("vh", "violet", "street")
