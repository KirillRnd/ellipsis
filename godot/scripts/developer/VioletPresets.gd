extends RefCounted

## Общая точка входа для лаборатории и tools/qa/scene.ps1. Воспроизводим
## предпосылки на отдельном экземпляре мира, без правки фактов в сохранении.
const World := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Places := preload("res://scripts/chapter/r26/VioletLocations.gd")
const SCENE := "res://scenes/Violet.tscn"
const KEY := &"chapter1.r26"
const IDS := [
	"bank", "ferry", "shore", "vh", "z11", "z01", "z12", "port", "lev", "z14",
	"stores", "z02", "z13", "z15", "d01/entry", "d01/A1", "d01/A2", "d01/A3",
	"d01/hold", "d01/gap", "z03", "d01/A4", "d01/A5", "d01/B6",
	"breakwater", "song", "z16", "z17", "d02/entry", "vout", "d02/A1", "d02/A2",
	"d02/A3", "beacon", "z18", "z19", "z12-return",
	"camp","d03/entry","d03/A1","d03/A2","d03/A3","gates","z20",
	"parade","market","z04","town","iout",
	"court","z05","garden","z21","races",
	"hub","z25","z06","district","quay",
	"pilots","z26","harbor","roads","wharf","z27","z28","strait",
	"red","line","z41",
	"river","z31","z32","z33","z07","d04/entry","d04/A1","d04/A2","d04/A3","d04/A4",
	"d04/A5","d04/deck","d04/A6","d04/wall","d04/A7","d04/B8","d04/plate","d04/barge",
	"d04/machine","d04/mill",
	"war","z34","d05/entry","d05/A1","d05/A2","d05/A3","d05/A4",
	"d05/light","z35","d05/dawn","d05/workers","z08","d05/helm","z36","d05/remains",
	"road","start","z29","z30","d08/A9","d08/A10","d08/A11",
	"d08/entry","d08/A1","d08/A2","d08/A3","d08/A4","d08/A5","d08/A6","d08/pause","d08/A7","d08/B8","bridge",
	"d09/entry","d09/B1","turn","return",
	"cat","glass","z09","z37","z38","z39","d06/entry","d06/A1","d06/A2","d06/A3","d06/lift",
	"d06/A4","d06/A5","d06/nest","d06/outside","d06/down","d06/rose","d06/mould",
	"d07/entry","d07/A1","d07/A2","d07/A3","d07/pane","z10","d07/talk","d07/B6","d07/still","z40",
]
const AFTER := ["ferry", "z01", "port", "lev", "stores", "breakwater", "d01/entry", "song", "beacon", "z12-return", "line", "start"]
const FERRY := ["S1.1/G1", "S1.1/G1", "S1.1/S1", "S1.1/O1 S1.1/O2 S1.1/O3", "S1.1/S1"]
const BENCH := "pickup/o015 P1/K1 P1/K2 P1/F1 P1/K3 P1/F2 P1/R1"
const HOLD := ">d01/entry >d01/A1 ! >d01/A2 ! >d01/A3 ! >d01/hold"
const LIT := HOLD + " +mark:boat +mark:old2 +mark:old1 +mark:shell"
const GAP := LIT + " >d01/gap"
const RETURN := LIT + " >z03 L1/K03 >d01/hold >stores"
const HEART := GAP + " L1/G1 >d01/A4 ! >d01/A5"
const PORTER_AT_MOLE := ">z13 L1/K11 >stores >lev L1/P6 >stores >breakwater"
const TOWNS := {
	"stores": "", "breakwater": ">breakwater", "z13": ">z13",
	"z02": RETURN + " L1/P10 >z02", "z15": RETURN + " L1/P10 >z02 L1/K02 >stores >z15",
	"z14": PORTER_AT_MOLE + " L1/P7 >stores >lev >z14",
	"d01/entry": ">d01/entry", "d01/A1": ">d01/entry >d01/A1",
	"d01/A2": ">d01/entry >d01/A1 ! >d01/A2",
	"d01/A3": ">d01/entry >d01/A1 ! >d01/A2 ! >d01/A3",
	"d01/hold": HOLD, "d01/gap": GAP, "z03": LIT + " >z03",
	"d01/A4": GAP + " L1/G1 >d01/A4", "d01/A5": HEART,
	"d01/B6": HEART + " ! >d01/B6",
}
const SONG_G := "L2/G1 >port L2/G2 >song L2/G3 L2/G4"
const SONG_S := "L2/S1 >z16 L2/K1 >song >z17 L2/S2 >song"
const STORM := "L2/O1 >d02/entry >d02/A1"
const BEACON := "0.2/K1 >z18 0.2/K2 >beacon 0.2/B1 0.2/R1 +flag:glass 0.2/P2"
const THREE := " >pilots >z26 S2.2/E2 >pilots >line >pilots >quay >harbor S2.2/W2 >roads >harbor >wharf >z27 S2.2/N2 >wharf >z28 S2.2/N3 >wharf >strait >wharf >z28 S2.2/N4 >wharf >quay"
const NAMES := {
	"0.4.4/P2":"district","0.4.4/P3":"start","0.4.4/P4":"line","0.4.4/K42":"z30",
	"P3/I1":"d07/talk", "P3/R1":"d07/still",
	"blue/guest":"hub", "blue/paths":"hub",
	"silk/camp":"camp", "silk/gate":"gates",
	"table": "vh", "S1.1/P3": "shore", "L2/P1": "song", "0.2/P1": "beacon",
}


static func screen(id: String) -> String:
	return id.trim_prefix("r26:").trim_suffix("-return")


static func catalogue() -> Array:
	var result := []
	var world := World.new()
	if not world.load_data():
		return result
	for id in IDS:
		var record: Dictionary = world.data.screens[screen(id)]
		var kind: String = {"arena": "arena", "boss": "battle", "zoom": "zoom", "scene": "story"}.get(record.kind, "place")
		var title: String = record.title
		if id == "z12-return": title = "Возвращение с первым Синим"
		var code: String = record.code if not id.begins_with("d0") else id.left(3).right(2) + "   " + record.code
		result.append({"id": "r26:" + id, "code": code, "name": title, "kind": kind, "disc": "r26"})
	return result


static func thumbnail(id: String, backgrounds: Dictionary) -> Texture2D:
	var page := screen(id)
	# The old ferry sheet now supplies only Rahn and the ropes.
	if page == "ferry": return load("res://chapter/changes/empty.png")
	if page in ["z11","z19"]: return preload("res://scripts/documents/AstarimNotes.gd").sheet()
	if Places.Lands.region(page): return load(Places.Lands.path(page))
	if Places.PLATES.has(page):
		return load(Places.ROOT + Places.PLATES[page] + ".png")
	if page.begins_with("d01/"):
		return load(Places.ROOT + "leviathan.png")
	if page.begins_with("d02/") or page == "vout":
		return load(backgrounds.sea)
	return load(backgrounds[page])


static func _sequence(id: String, variant: int, after: bool) -> String:
	# The same L1 result must be visible from either side of the harbour.
	if after and id in ["breakwater","d01/entry"]:
		return _sequence("stores",variant,true)+" >"+id
	if after and id in ["port", "stores"]:
		return _sequence("lev", variant, true) + " >" + id
	if id == "bank": return ""
	if id == "ferry" and not after: return ">ferry"
	var path := ">ferry S1.1/J1 " + str(FERRY[variant])
	if id == "ferry": return path
	path += " >shore"
	if id == "shore": return path
	path += " >vh"
	if id == "vh": return path
	if id in ["z11", "z12"]: return path + " >" + id
	if variant != 4 or id in ["z01", "z02", "z15"] or (id == "lev" and after):
		path += " S2.1/V2 S2.1/K1 S2.1/K3 >z01"
		if id == "z01": return path + (" " + BENCH if after else "")
		path += " " + BENCH + " >vh"
	if variant != 4 or id == "z12-return":
		path += " >z12 P2/F1 >vh"
	path += " >port"
	if id == "port": return path
	if id == "lev" or TOWNS.has(id):
		path += " L1/P4 >lev"
		if id == "lev" and not after: return path
		path += " L1/P1 >stores "
		if id == "breakwater" and variant == 3: return path + PORTER_AT_MOLE
		if id != "lev": return path + TOWNS[id]
		match variant:
			2: return path + TOWNS.z15 + " L1/P11 >stores >z02 L1/08 >stores >lev"
			3, 4: return path + TOWNS.z14 + " L1/P8 L1/P9 >lev >stores L1/09 >lev"
		return path + HEART + " ! >d01/B6 ! >d01/entry >port >lev"
	if id=="z41" and variant in [1,2,3]:
		path = _sequence("lev",variant,true)+" >port"
	path += " >song"
	if id == "song" and not after: return path
	if id == "z16": return path + " L2/S1 >z16"
	if id == "z17": return path + " L2/S1 >z16 L2/K1 >song >z17"
	if id == "d02/entry":
		return path + " " + str({1: SONG_G, 2: SONG_S}.get(variant, "L2/O1")) + " >d02/entry"
	if id.begins_with("d02/"):
		path += " " + STORM
		if id == "d02/A1": return path
		path += " ! >d02/A2"
		return path if id == "d02/A2" else path + " ! >d02/A3"
	if variant == 3 and id != "vout":
		path += " " + STORM + " ! >d02/A2 ! >d02/A3 ! >beacon"
	else:
		path += " " + (SONG_S if variant in [2, 4] else SONG_G)
		path += " >d02/entry >vout"
		if id == "vout": return path
		path += " >beacon"
	if id == "song": return path + " @vh >port >song"
	if id == "beacon" and not after: return path
	if id == "z18": return path + " 0.2/K1 >z18"
	path += " " + BEACON
	if id == "beacon": return path
	path += " >z19"
	if id == "z19": return path
	if Places.Lands.region(id):
		path += " 0.2/M1 >beacon >camp"
		if id=="camp": return path + (" S1.2/P1 S1.2/O1" if after else "")
		path += " S1.2/P1 >d03/entry"
		if id=="d03/entry": return path
		for i in range(1,4):
			path += " >d03/A%d"%i
			if id=="d03/A%d"%i: return path
			path += " !"
		path += " >gates"
		if id=="gates": return path
		if id=="z20": return path+" >z20"
		if id=="parade": return path+" S1.2/G1 >camp +flag:invited >gates S1.2/G2 >parade"
		if id=="market": return path+" >market"
		if id=="z04": return path+" >market S1.2/S1 >z04"
		match variant:
			2: path+=" >market S1.2/S1 >z04 S1.2/K04 S1.2/S2 >market +flag:span_down >gates S1.2/S4 >market"
			3: path+=" >camp S1.2/O1 S1.2/O2"
			_: path+=" S1.2/G1 >camp +flag:invited >gates S1.2/G2 >parade S1.2/G3 S1.2/G4"
		path+=" >town"
		if id=="town": return path
		if id=="iout": return path+" >iout"
		if id in ["court","garden","races"]: return path+" >"+id
		if id=="z21": return path+" >garden +flag:branch_left +flag:branch_right P4/W1 P4/W3 >z21"
		if id=="z05": return path+" >races L3/P3 >town >garden L3/P2 >court >z05"
		path += " >iout >hub"
		if id=="war": return path+" >war"
		if id=="z34": return path+" >war >z34"
		if id.begins_with("d05/") or id in ["z35","z08","z36"]:
			var towards := " >war L5/P1 >d05/entry >d05/A1 ! >d05/A2 ! >d05/A3 ! >d05/A4 !"
			if id in ["d05/helm","z36","d05/remains"]: towards+=" >d05/helm >z36 L5/K1 L5/S1 >d05/helm >d05/remains"
			else: towards+=" >d05/light >z35 L5/T1 >d05/light >d05/dawn L5/G1 >d05/workers >z08"
			for hop in towards.split(" ",false):
				path+=" "+hop
				if hop==">"+id: return path
		if id.begins_with("d07/") or id in ["z10","z40"]:
			path += " P3/H1"
			for hop in " >d07/entry >d07/A1 ! >d07/A2 ! >d07/A3 ! >d07/pane >z10 P3/P4 >d07/pane >d07/talk >d07/B6 ! >d07/still >z40".split(" ",false):
				path += " "+hop
				if hop==">"+id: return path
		if id=="hub": return path
		if id=="z25": return path+" >z25"
		path += " >z25 S2.2/P1 >hub >z06"
		if id=="z06": return path
		path += " S2.2/M1 >hub S2.2/J0 >district"
		if id in ["cat","glass","z09","z37","z38","z39"] or id.begins_with("d06/"):
			if id=="d06/rose" or (id=="z38" and variant==2): path+=" >quay"+THREE+" >district"
			if id=="cat": return path+" >cat"
			if id=="glass" or id=="z37": return path+" >cat >glass"+(" >z37" if id=="z37" else "")
			var walk := " >cat >d06/entry >d06/A1 ! >d06/A2 ! >d06/A3 ! >d06/lift L6/P2 >d06/A4 ! >d06/A5 ! >d06/nest >z09 L6/K09"
			if id in ["d06/outside","d06/down"]: walk+=" >d06/nest >d06/outside L6/O1 L6/O2 >d06/down"
			else:
				walk+=" pickup/o250 >d06/nest >d06/A5 >d06/A4 >d06/lift >glass >z37 L6/K1 L6/M1 >glass >z38"
				if id=="d06/rose": walk+=" L6/G1 >glass >d06/lift >d06/A4 >d06/A5 >d06/rose"
				else: walk+=" L6/S1 >glass >z39 L6/S2 >glass >d06/lift >d06/A4 >d06/mould"
			for hop in walk.split(" ",false):
				path+=" "+hop
				if hop==">"+id: return path
		if id=="z31": return path+" >z31"
		if id=="river": return path+" >river"
		if id=="z32": return path+" >river L4/P1 L4/O1 >z32"
		if id.begins_with("d04/") or id in ["z07","z33"]:
			var sluice := " >river L4/P1 pickup/o198 >d04/entry L4/P2 >z07 L4/K07 >d04/entry"
			for i in range(1,6): sluice+=" >d04/A%d !"%i
			sluice+=" >d04/deck"
			if id in ["d04/barge","d04/machine","d04/mill","z33"] or (id=="d04/B8" and variant==1):
				sluice+=" >red L4/G1 >z33 L4/G2 >red >d04/barge >d04/B8 ! >d04/machine pickup/o217 >d04/mill"
			else: sluice+=" >d04/A6 ! >d04/wall L4/S1 >d04/A7 ! >d04/B8 ! >d04/plate"
			for hop in sluice.split(" ",false):
				path+=" "+hop
				if hop==">"+id: return path
		if id=="district": return path
		if id=="quay": return path+" >quay"
		var quay := path+" >quay"
		var last := id in ["d09/entry","d09/B1","turn","return"]
		if id in ["road","start","z29","z30","bridge"] or id.begins_with("d08/") or last or (id=="line" and after):
			var river := quay+THREE+" >red 0.4/P1 0.4/P2 >quay >district >hub >z06 +flag:imprint 0.4/K1 >hub >district >quay 0.4/P3 >district >hub 0.4/P4 0.4.4/P1 >district >road"
			if id=="road": return river
			if id=="start" and not after: return river+" >start"
			if id=="z29": return river+" >start >z29"
			river+=" >start >line >z30"
			if id=="z30": return river
			river+=" 0.4.4/K42 >line"
			if id=="line": return river
			if id=="bridge" or (last and variant!=3) or (id.begins_with("d08/") and id not in ["d08/A9","d08/A10","d08/A11"]):
				var separate := id=="bridge" or variant==2
				var battle := " >d08/entry >d08/A1 ! >d08/A2 ! >d08/A3 ! >d08/entry >line >z30 S1.3/D1 >line >d08/entry"
				battle+=" %s >d08/A5 ! >d08/A6 ! >d08/pause >d08/A7 ! >d08/B8 !" % ("~grey !" if separate else "~gold !")
				battle+=" >bridge S2.3/S1 S2.3/S2" if separate else " >line >z30 S2.3/G1 >line S2.3/G2"
				battle+=" >d09/entry >d09/B1 ! >d09/entry >turn >return"
				for hop in battle.split(" ",false):
					river+=" "+hop
					if hop==">"+id or (hop.begins_with("~") and id=="d08/A4"): return river
				return river
			if last:
				for hop in ">start S1.3/O1 >d08/A9 %1922 >d08/A10 %1826 >d08/A11 %2024 >start S2.3/O1 S2.3/O2 >d09/entry >d09/B1 ! >d09/entry >turn >return".split(" ",false):
					river+=" "+hop
					if hop==">"+id: return river
			river+=" >start"
			if id=="start": return river
			river+=" S1.3/O1 >d08/A9"
			if id=="d08/A9": return river
			river+=" %1922 >d08/A10"
			if id=="d08/A10": return river
			return river+" %1826 >d08/A11"
		match id:
			"line": return quay+" >pilots >z26 S2.2/E2 >pilots >line"
			"red": return quay+THREE+" >red"
			"z41": return (quay+THREE+" >district" if variant in [1,2,3] else path)+" >z41"
			"pilots","harbor","wharf": return quay+" >"+id
			"z26": return quay+" >pilots >z26"
			"roads": return quay+" >harbor S2.2/W2 >roads"
			"z27": return quay+" >wharf >z27"
			"z28","strait":
				var boat := quay+" >wharf >z27 S2.2/N2 >wharf >z28"
				return boat if id=="z28" else boat+" S2.2/N3 >wharf >strait"
	return path + " 0.2/M1 >beacon @vh >z12" + (" P2/K1 P2/B1" if after else "")


static func snapshot(id: String, variant := 0, mode := "entry") -> Dictionary:
	var key := id.trim_prefix("r26:")
	if key not in IDS or variant < 0 or variant >= FERRY.size(): return {}
	var world := World.new()
	if not world.load_data(): return {}
	var heard := {}
	for cmd in _sequence(key, variant, mode == "after").split(" ", false):
		var ok := false
		match cmd.left(1):
			"!": ok = world.win_arena()
			"~": ok = world.go("d08/A4",cmd.substr(1))
			"%": ok = world.win_arena([],int(cmd.substr(1)))
			">": ok = world.go(cmd.substr(1))
			"@": ok = world.travel(cmd.substr(1))
			"+": ok = world.mark(cmd.substr(1))
			_:
				if cmd == "L1/P6": world.remember("o037", {"read": true})
				if cmd == "L2/G1": world.remember("o067", {"heard": true})
				ok = world.resolve(cmd) or world.has_fact("step:" + cmd)
				if ok: heard[cmd] = true
				if cmd == "P1/R1" and ok:
					ok = world.set_blueprint(world.blueprint().vertices, ["cron", "", ""], "")
		if not ok:
			push_error("r26 preset %s: %s at %s" % [key, cmd, world.screen])
			return {}
	if world.screen != screen(key): return {}
	for line in NAMES:
		var location: String = NAMES[line]
		if world.has_fact("visited:" + location) and (world.screen != location or mode != "entry"):
			heard[line] = true
	if world.battle.is_empty() and world.has_fact("item:Первый Синий"):
		var gear := world.blueprint()
		gear.vertices[2] = "player-blue-first"
		if not world.set_blueprint(gear.vertices, gear.edges, gear.center): return {}
	return {"world": world.save_state(), "violet_heard": heard, "devices": {}, "notes": {}}


static func prepare(progress: ProgressState, state: Dictionary) -> void:
	progress.reset_for_new_game(false)
	progress.unlock_blueprint()
	progress.unlock_map()
	progress.set_story_flag(&"prologue.completed")
	progress.set_snapshot(KEY, state)
	var id := StringName(state.world.screen)
	progress.set_session_location(&"chapter_one", id, id)
