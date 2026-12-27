extends "res://scripts/chapter/r26/Leviathan.gd"

## Одна попытка. В мире сохраняются только итог и оставшиеся на мостах имена.
const FrontField := preload("res://scripts/chapter/r26/combat/FrontField.gd")
# Грузим живопись только для текущего подземелья.
const BOARDS := {
	"d03": "res://scripts/chapter/r26/combat/Siege.gd",
	"d04": "res://scripts/chapter/r26/combat/Sluice.gd",
	"d04/B8": "res://scripts/chapter/r26/combat/Dredge.gd",
	"d05": "res://scripts/chapter/r26/combat/Wardens.gd",
	"d06": "res://scripts/chapter/r26/combat/Vault.gd",
	"d07": "res://scripts/chapter/r26/combat/Lightwell.gd",
	"d08": "res://scripts/chapter/r26/combat/FrontLine.gd",
	"d09": "res://scripts/chapter/r26/combat/Observatory.gd",
}

var roster: Array
var remaining: Array
var facts: Array
var previous_room := ""
var next_room := ""


func setup(host, world) -> void:
	roster = world.survivors()
	var state: Dictionary = world.save_state()
	facts = state.facts
	previous_room = world.previous_screen
	super.setup(host, world)
	if rules.type == "quiet":
		sound.disconnect(host.snd.cue)
		sound.connect(func(key: String):
			if key != "win":
				host.snd.cue(key))


func _create_board() -> Node2D:
	var key := room if BOARDS.has(room) else room.get_slice("/", 0)
	return load(BOARDS[key]).new()


func _create_field() -> Field:
	return FrontField.new()


func _start() -> void:
	remaining = roster.duplicate()
	next_room = ""
	match room:
		"d04/A7": next_room = "d04/B8"
		"d04/B8": next_room = "d04/machine" if "flag:water" in facts else "d04/plate"
		"d06/A4": next_room = "d06/mould" if "step:L6/S2" in facts else "d06/A5"
		"d06/A5": next_room = "d06/nest"
	hud.can_retreat = rules.retreat_mode != "none"
	super._start()


func menu_action() -> String:
	if not hud.can_retreat:
		return ""
	return super.menu_action()


func _leave() -> void:
	if not menu_action().is_empty():
		super._leave()
