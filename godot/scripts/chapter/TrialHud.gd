extends Control

const DOCK := SceneUiContract.ACTION_DOCK_RECT
const EXIT := Rect2(1096, 16, 168, 48)
const RETRY := Rect2(396, 392, 178, 46)
const BACK := Rect2(600, 392, 178, 46)
const INK := Color("121924")
const GOLD := Color("f4d395")
const PAPER := Color("f4eddd")
const ICE := Color("97d7f0")
const HURT := Color("ff987d")
const RULE := Color("786956")

var queue := ResonatorQueueStrip.new()
var slots: Array[AbilitySlot] = []
var title := ""
var objective := ""
var instruction := ""
var feedback := ""
var feedback_left := 0.0
var feedback_color := PAPER
var defeat := ""
var health := 30
var hurt_left := 0.0
var pulse := 0.0
var show_devices := true
var waiting := false
var sea_cue := ""
var sea_drift := ""
var sea_gear := ""
var controls := ""
var bindings := {
	"move_up": "W", "move_left": "A", "move_down": "S", "move_right": "D",
	"dash": "Пробел", "crossbar": "E", "resonator_volley": "ЛКМ", "place_resonator": "ПКМ"
}
var movement := "WASD"


func _ready() -> void:
	size = SceneUiContract.VIEW_RECT.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(queue)
	queue.position = DOCK.position + SceneUiContract.ACTION_QUEUE_RECT.position
	_add_slot(SceneUiContract.ACTION_CROSSBAR_RECT, AbilityHud.E_TEXTURE, AbilityHud.CROSSBAR_TEXTURE, "crossbar", "КОВЫРЯЛКА")
	_add_slot(SceneUiContract.ACTION_VOLLEY_RECT, AbilityHud.LMB_TEXTURE, null, "wave", "ВОЛНА")
	_add_slot(SceneUiContract.ACTION_PLACE_RECT, AbilityHud.RMB_TEXTURE, AbilityHud.RESONATOR_TEXTURE, "resonator", "РЕЗОНАТОР")
	var options := get_node_or_null("/root/Settings")
	if options != null:
		for action in bindings:
			var display: String = options.get_action_short_text(action)
			bindings[action] = {"LMB": "ЛКМ", "RMB": "ПКМ", "SPACE": "Пробел"}.get(display, display)
		var keys := [bindings.move_up, bindings.move_left, bindings.move_down, bindings.move_right]
		if "".join(keys) != "WASD":
			movement = " / ".join(keys)
		for i in 3:
			var key: StringName = [&"crossbar", &"resonator_volley", &"place_resonator"][i]
			var defaults := ["E", "ЛКМ", "ПКМ"]
			var binding: String = bindings[key]
			if binding != defaults[i]:
				slots[i].set_prompt_text(binding)


func _add_slot(rect: Rect2, icon: Texture2D, art: Texture2D, kind: String, caption: String) -> void:
	var slot := AbilitySlot.new()
	slot.position = DOCK.position + rect.position
	slot.size = rect.size
	add_child(slot)
	slot.configure(icon, art, kind, caption)
	slots.append(slot)


func update_queue(field) -> void:
	var entries: Array[Dictionary] = []
	for item in field.queue_entries():
		entries.append({"source_id": item.source_id, "resonator_instance_id": item.instance.resonator_instance_id})
	queue.set_cycle(field.cycle, field.cursor, entries, entries.front().source_id if entries.size() >= 3 else -1)
	queue.visible = show_devices
	for slot in slots:
		slot.visible = show_devices


func tick(delta: float, beat: float, hp: int, pry: float, volley: float, put: float, count: int) -> void:
	feedback_left = maxf(0, feedback_left - delta)
	hurt_left = 0.35 if hp < health else maxf(0, hurt_left - delta)
	health = hp
	pulse = 1.0 - fposmod(beat, 1.0)
	if show_devices:
		slots[0].set_state(pry, true)
		slots[1].set_state(1.0 - volley / GameplayMetronome.T, count > 0, "%d/3" % count)
		slots[2].set_state(1.0 - put / ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN, true)
	queue_redraw()


func hint(message: String, color := GOLD) -> void:
	feedback = message
	feedback_left = 2.2
	feedback_color = color


func _draw() -> void:
	var field := SceneUiContract.ARENA_RECT
	draw_rect(SceneUiContract.TOP_UI_RECT, INK)
	draw_rect(Rect2(0, field.end.y + 4, 1280, 64), INK)
	draw_rect(field, RULE, false, 2)
	if hurt_left > 0:
		draw_rect(field.grow(-5), Color(HURT, hurt_left * 2.4), false, 10)
	_line(title, 24, 30, 20, GOLD, 514)
	if show_devices:
		_line("%d / 30" % health, 24, 60, 16, PAPER, 80)
		for i in 30:
			draw_rect(Rect2(106 + 13*i, 46, 11, 12), HURT if i < health else Color("42333a"))
	else:
		_line("Корпус", 24, 60, 16, PAPER, 80)
		for i in 3:
			draw_rect(Rect2(106 + 130*i, 46, 123, 12), GOLD if i*10 < health else Color("5f4144"))
	draw_circle(Vector2(536, 40), 5 + 6 * pulse, Color(ICE, 0.16 + 0.48 * pulse))
	draw_circle(Vector2(536, 40), 4, ICE)
	_line(objective, 566, 31, 19, PAPER, 510)
	if waiting:
		var cue := "Начните движение (%s) или поставьте прибор (%s)." % [movement, bindings.place_resonator]
		if not show_devices:
			cue = "Нажмите %s или %s, чтобы отчалить." % [bindings.move_left, bindings.move_right]
		_line(cue, 566, 60, 16, GOLD, 510)
	else:
		_line(controls, 566, 60, 15, ICE, 510)
	_button(EXIT, "Esc   Отступить")
	_line(instruction, 24, 695, 19, PAPER, 1232)
	if show_devices:
		draw_rect(DOCK, INK)
		draw_rect(DOCK, RULE, false, 2)
		_line("Очередь", 1112, 252, 15, GOLD, 148, true)
	else:
		draw_rect(DOCK, INK)
		draw_rect(DOCK, RULE, false, 2)
		_line("Румпель", 1112, 145, 17, GOLD, 148, true)
		_line("%s   ←       →   %s" % [bindings.move_left, bindings.move_right], 1112, 180, 18, PAPER, 148, true)
		_line("%s · рывок" % bindings.dash, 1112, 214, 15, ICE, 148, true)
		_line("%s · волна" % bindings.resonator_volley, 1112, 246, 15, ICE, 148, true)
		_line("Течение", 1112, 312, 17, GOLD, 148, true)
		_line(sea_drift, 1112, 350, 20, ICE, 148, true)
		_line(sea_cue, 1112, 432, 17, PAPER, 148, true)
		_line(sea_gear, 1112, 580, 15, GOLD, 148, true)
	if feedback_left > 0 and defeat.is_empty():
		var width := minf(920, ThemeDB.fallback_font.get_string_size(feedback, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 42)
		var x := 586 - width * 0.5
		draw_rect(Rect2(x, 92, width, 34), Color(INK, 0.94))
		_line(feedback, x+8, 115, 17, feedback_color, width-16, true)
	if not defeat.is_empty():
		draw_rect(field, Color("060b16a4"))
		draw_rect(Rect2(304, 266, 564, 204), INK)
		draw_rect(Rect2(304, 266, 564, 204), RULE, false, 2)
		_line(defeat, 311, 325, 24, HURT, 550, true)
		_line("Можно повторить испытание с начала.", 311, 358, 17, PAPER, 550, true)
		_button(RETRY, "R   Повторить")
		_button(BACK, "Отступить")


func _button(rect: Rect2, caption: String) -> void:
	var hovered := rect.has_point(get_local_mouse_position())
	draw_rect(rect, Color("514433") if hovered else Color("272f39"))
	draw_rect(rect, GOLD if hovered else RULE, false, 1)
	_line(caption, rect.position.x + 3, rect.get_center().y + 6, 17, GOLD, rect.size.x - 6, true)


func _line(value: String, x: float, y: float, px: int, tint: Color, width: float, centered := false) -> void:
	var font := ThemeDB.fallback_font
	while px > 12 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	var align := HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, Vector2(x, y), value, align, width, px, tint)
