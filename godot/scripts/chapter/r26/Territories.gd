extends RefCounted
## The next discs use the same presentation, focus pass and input dispatch
## as the harbour. Each place supplies a plate, physical exits and props.
const Lilac := preload("res://scripts/chapter/r26/Lilac.gd")
const Azure := preload("res://scripts/chapter/r26/Azure.gd")
const ROOT := "res://assets/chapter/r26/"
const Crossing := preload("res://scripts/chapter/r26/Crossing.gd")
const Well := preload("res://scripts/chapter/r26/Well.gd")
const Regatta := preload("res://scripts/chapter/r26/RegattaStop.gd")
const War := preload("res://scripts/chapter/r26/War.gd")
const Mill := preload("res://scripts/chapter/r26/Mill.gd")
const Last := preload("res://scripts/chapter/r26/LastRoad.gd")
const Cathedral := preload("res://scripts/chapter/r26/Cathedral.gd")
const REGIONS := [Lilac,Azure,Crossing,Well,Regatta,War,Mill,Last,Cathedral]

static func region(id: String) -> GDScript:
	for area in REGIONS:
		if id in area.PLATES: return area
	return null

static func path(id: String) -> String:
	var area := region(id)
	if not area: return ""
	return ROOT + area.PLATES[id] + ".png"

static func route(id: String, to: String, world) -> Array:
	var area := region(id)
	if not area: return []
	if not region(to) and to not in ["beacon"]: return []
	return area.exit_at(id,to,world)

static func targets(id: String) -> Dictionary:
	var area := region(id)
	return area.TARGETS.get(id,{}) if area else {}

static func portrait(who: String) -> Texture2D:
	for area in REGIONS:
		if area.PORTRAITS.has(who): return load(ROOT+area.PORTRAITS[who]+".png")
	return null
