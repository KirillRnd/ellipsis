extends "res://scripts/chapter/r26/Leviathan.gd"

## Одна попытка. В мире сохраняются только итог и оставшиеся на мостах имена.
signal wardens_changed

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


func lose_warden(id: String) -> void:
	remaining.erase(id)
	roster.erase(id)
	wardens_changed.emit()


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
	var shade := ContactShadow.new()
	shade.body = player.get_node("VisualRoot/Body")
	shade.show_behind_parent = true
	player.add_child(shade)


func menu_action() -> String:
	if not hud.can_retreat:
		return ""
	return super.menu_action()


func _leave() -> void:
	if not menu_action().is_empty():
		super._leave()


## У Бесцветного то же направление света, что у остальных фигур на поле.
## Тень поворачивается с телом, в рывке учитывает смещение кадра у стены.
class ContactShadow extends Node2D:
	const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
	const DROP := Vector2(-.63, 1) * 4.5
	var body: AnimatedSprite2D

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not body.is_visible_in_tree(): return
		var pose: Transform2D = body.get_parent().transform * body.transform
		var sheet := body.sprite_frames.get_frame_texture(body.animation, body.frame)
		var corner := body.offset - sheet.get_size() * .5
		Surf.glow(self, DROP, Vector2(112, 99), Color("171327", .71))
		for offset in [Vector2(-2, -2), Vector2(2, 1), Vector2.ZERO]:
			var shade := Color("170d16", .52 if offset == Vector2.ZERO else .19)
			draw_set_transform_matrix(pose.translated(DROP + offset))
			draw_texture(sheet, corner, shade)
