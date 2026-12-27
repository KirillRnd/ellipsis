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
const M35 := "res://audio/music/blue_cathedral_of_rain.tres"
const M36 := "res://audio/music/blue_shadows_of_stained_glass.tres"
const M44 := "res://assets/audio/music/The Idle Mechanism.mp3"
const M45 := "res://chapter/music/Watchful Silence.ogg"
const M42 := "res://chapter/music/Idling the War Machine.ogg"
const M40 := "res://assets/audio/music/Gears of the Gilded Age.mp3"

# Источник, вход, конец с учётом наложения, дБ, возврат, наложение.
# Вступления с тишиной в начале звучат полностью только в первый раз.
const BEDS := {
	&"river.halls": [M44,16.9,73.75,-6.8,27.0,1.3],
	&"river.sluice": [M40,20.05,126.0,-7.2,20.25,1.35],
	&"river.dredge": [M40,132.45,229.24,-6,149.5,1.1],
	&"houses.table": [M42,0.2,85.9,-6.8,21.5,1.45],
	&"houses.armour": [M44,211.35,272.6,-6.2,217.25,1.16],
	&"houses.light": [M42,85.93,170.25,-6.5,86.5,1.46],
	&"houses.burial": [M42,170.5,230,-6,171.25,1.5],
	&"roof.glass": [M36,66.1,129.56,-6.65,67.1,1.29],
	&"roof.rose": [M44,126,210.85,-6,162,1.3],
	&"blue.bell": [M36,0,66.65,-7.2,1.15,1.15],
	&"blue.coast": [M36,130.3,192.85,-7,130.3,1.4],
	&"blue.camp": [M39,7.4,55.8,-7,7.4,1.25],
	&"blue.well": [M45,0,123.75,-5,89.1,1.25],
	&"blue.glass": [M45,124.1,164.75,-5.7,124.1,1.15],
	&"blue.rifle": ["res://chapter/music/Stone and Bronze.ogg",0.9,114.1,-6,16.0,1.1],
	&"blue.legion": ["res://chapter/music/Legionary March.ogg",.12,82.4,-5.9,18.1,1.25],
	&"blue.oars": [M35,55.86,140.8,-6.5,56.15,1.2],
	&"blue.front": [M35,0,55.9,-6.0,.38,1.12],
	&"blue.return": [M36,193.12,225.65,-6.0,193.12,1.0],
	&"blue.shadow": [M44,73.75,126.0,-6.2,74.0,1.2],
	&"blue.prince": [M39,115.9,177.4,-6.4,116.25,1.3],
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
	if id.begins_with("d04/"):
		if id=="d04/B8": return &"river.dredge"
		return &"river.sluice" if kind=="arena" else &"river.halls"
	if id.begins_with("d05/"):
		if id=="d05/remains": return &"houses.burial"
		if id in ["d05/entry","d05/helm","d05/light"] or kind=="arena": return &"houses.armour"
		return &"houses.light"
	if id.begins_with("d06/"):
		return &"blue.front" if kind=="arena" else &"roof.rose"
	if id.begins_with("d07/"):
		match id:
			"d07/B6": return &"blue.rifle"
			"d07/pane","d07/talk": return &"blue.glass"
			"d07/still": return &""
		return &"blue.well"
	if id.begins_with("d08/"):
		if id in ["d08/A9","d08/A10","d08/A11"]: return &"blue.oars"
		if id=="d08/B8": return &"blue.prince"
		return &"blue.front"
	match id:
		"war","z34": return &"houses.table"
		"z08": return &"houses.light"
		"z35","z36": return &"houses.armour"
		"cat","glass","z09","z37","z38": return &"roof.glass"
		"z39": return &"roof.rose"
		"river","z31","z32": return &"blue.bell"
		"z07": return &"river.halls"
		"z33": return &"blue.camp"
		"z10": return &"blue.glass"
		"z40": return &""
		"hub","z25","z06","z41","district": return &"blue.bell"
		"red","roads","strait": return &"blue.camp"
		"line","z30","bridge","d09/entry": return &"blue.shadow"
		"d09/B1": return &"blue.legion"
		"turn","return": return &"blue.return"
		"quay","wharf","pilots","harbor","z26","z27","z28","z29","start","road": return &"blue.coast"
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
	if str(_score).begins_with("houses.") or _score in [&"roof.rose",&"river.halls"]: return
	if _score in [&"blue.well",&"blue.glass",&"blue.return",&"blue.shadow"] or _score==&"": return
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
