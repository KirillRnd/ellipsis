extends Control

const Surface := preload("res://scripts/ui/HudSurface.gd")
const Lens := preload("res://scripts/ui/HealthLens.gd")
const Plate := preload("res://scripts/ui/MenuPlate.gd")
const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")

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
var allow_exit := true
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
	Surface.watch(self, queue_redraw)
	size = SceneUiContract.VIEW_RECT.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(queue)
	queue.position = DOCK.position + SceneUiContract.ACTION_QUEUE_RECT.position
	_add_slot(SceneUiContract.ACTION_CROSSBAR_RECT, AbilityHud.E_TEXTURE, AbilityHud.CROSSBAR_TEXTURE, "crossbar", "КОВЫРЯЛКА")
	_add_slot(SceneUiContract.ACTION_VOLLEY_RECT, AbilityHud.LMB_TEXTURE, null, "wave", "ЗАЛП")
	slots[1].set_counter_caption("УСТАНОВЛЕНО")
	queue.next_caption = "ДАЛЕЕ"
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
	var id := Surface.current(self)
	var text := Surface.ink(id)
	var hint := Color("233845") if id == "coral" else Color("def2ff")
	MenuSkin.paint(self, SceneUiContract.CONTEXT_RECT, id, 5)
	draw_rect(field, RULE, false, 2)
	if hurt_left > 0:
		draw_rect(field.grow(-5), Color(HURT, hurt_left * 2.4), false, 10)
	_line(title, 24, 30, 20, text, 514)
	if show_devices:
		var critical := Color("951a0a") if id == "coral" else Color("ffb298")
		_line("%d / 30" % health, 22, 60, 18, critical if health > 0 and health <= 3 else text, 74)
		Lens.draw(self, SceneUiContract.PLAYER_LENS_RECT, health, 30)
	else:
		_line("Корпус", 24, 60, 16, text, 80)
		for i in 3:
			draw_rect(Rect2(106 + 130*i, 46, 123, 12), GOLD if i*10 < health else Color("5f4144"))
			draw_rect(Rect2(106 + 130*i, 46, 123, 12), INK, false, 1.5)
	draw_circle(Vector2(536, 40), 10, Color("365972"))
	draw_circle(Vector2(536, 40), 5 + 6 * pulse, Color(ICE, 0.16 + 0.48 * pulse))
	draw_circle(Vector2(536, 40), 4, ICE)
	_line(objective, 566, 31, 19, text, 510)
	if waiting:
		var cue := "%s  Движение    ·    %s  Установить резонатор" % [movement, bindings.place_resonator]
		if not show_devices:
			cue = "%s или %s  ·  отчалить" % [bindings.move_left, bindings.move_right]
		_line(cue, 566, 60, 16, hint, 510)
	else:
		_line(controls, 566, 60, 15, hint, 510)
	if allow_exit or not defeat.is_empty():
		_button(EXIT, "Esc   Отступить")
	_line(instruction, 36, 691, 17, MenuSkin.PAPER, 1208)
	if show_devices:
		Surface.divider(self, Vector2(1186, 261), id)
	else:
		var heading := Color("5e3616") if id == "coral" else GOLD
		Surface.divider(self, Vector2(1186, 271), id)
		_line("Румпель", 1112, 145, 17, heading, 148, true)
		_line("%s   ←       →   %s" % [bindings.move_left, bindings.move_right], 1112, 180, 18, text, 148, true)
		_line("%s · рывок" % bindings.dash, 1112, 214, 15, hint, 148, true)
		_line("%s · залп" % bindings.resonator_volley, 1112, 246, 15, hint, 148, true)
		_line("Течение", 1112, 312, 17, heading, 148, true)
		_line(sea_drift, 1112, 350, 20, hint, 148, true)
		_line(sea_cue, 1112, 432, 17, text, 148, true)
		_line(sea_gear, 1112, 580, 15, heading, 148, true)
	if feedback_left > 0 and defeat.is_empty():
		var width := minf(920, MenuSkin.Type.face().get_string_size(feedback, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 42)
		var x := 586 - width * 0.5
		MenuSkin.paint(self, Rect2(x, 88, width, 42), id, 5)
		_line(feedback, x+17, 115, 17, feedback_color, width-34, true)
	if not defeat.is_empty():
		draw_rect(field, MenuSkin.SHADE)
		MenuSkin.paint(self, Rect2(304, 266, 564, 204), id)
		_line(defeat, 334, 325, 24, HURT, 504, true)

		_button(RETRY, "R   Повторить арену" if show_devices else "R   Повторить участок")
		_button(BACK, "Отступить")


func _button(rect: Rect2, caption: String) -> void:
	var hovered := rect.has_point(get_local_mouse_position())
	Plate.paint(self, rect, hovered)
	_line(caption, rect.position.x + 3, rect.get_center().y + 6, 17, GOLD, rect.size.x - 6, true)


func _line(value: String, x: float, y: float, px: int, tint: Color, width: float, centered := false) -> void:
	var font := MenuSkin.Type.face()
	while px > 12 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	var align := HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	if y <= 64 or x >= DOCK.position.x:
		var outline := Surface.PALE_EDGE if tint.get_luminance() < 0.3 else Surface.DARK_EDGE
		draw_string_outline(font, Vector2(x, y), value, align, width, px, 2, outline)
	draw_string(font, Vector2(x, y), value, align, width, px, tint)
