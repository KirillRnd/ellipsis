extends Control

const Surface := preload("res://scripts/ui/HudSurface.gd")
const Lens := preload("res://scripts/ui/HealthLens.gd")
const Plate := preload("res://scripts/ui/MenuPlate.gd")
const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const Surf := preload("res://scripts/chapter/r26/SeaSprites.gd")
const HULL := preload("res://assets/ui/hull.png")
const NEEDLE := preload("res://assets/ui/compass_spire.png")
const LAMP := Rect2(205, 48, 108, 108)
const BRIEFING_SECONDS := 3.8
const FADE := 0.45

const DOCK := SceneUiContract.ACTION_DOCK_RECT
const RETRY := Rect2(378, 378, 194, 46)
const BACK := Rect2(600, 378, 194, 46)
const GOLD := Color("f4d395")
const PAPER := Color("f4eddd")
const HURT := Color("ff987d")
const RULE := Color("786956")

var queue := ResonatorQueueStrip.new()
var slots: Array[AbilitySlot] = []
var title := ""
var objective := ""
var instruction := ""
var briefing_left := 0.0
var feedback := ""
var feedback_left := 0.0
var feedback_color := PAPER
var defeat := ""
var health := 30
var health_limit := 30:
	set(value):
		health_limit = value
		if waiting:
			health = value
			hurt_left = 0.0
var can_retreat := true
var hurt_left := 0.0
var show_devices := true
var waiting := false
var sea_cue := ""
var reefs := 0
var passed := 0
var current := 0.0
var helm := 0.0
var first_gate := 0
var race_time_cs := 0
var skiff: Texture2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Surface.watch(self, queue_redraw)
	size = SceneUiContract.VIEW_RECT.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(queue)
	queue.position = DOCK.position + SceneUiContract.ACTION_QUEUE_RECT.position
	_add_slot(SceneUiContract.ACTION_CROSSBAR_RECT, AbilityHud.CROSSBAR_TEXTURE, "crossbar", "КОВЫРЯЛКА")
	_add_slot(SceneUiContract.ACTION_VOLLEY_RECT, null, "wave", "ЗАЛП")
	queue.next_caption = "ДАЛЕЕ"
	_add_slot(SceneUiContract.ACTION_PLACE_RECT, AbilityHud.RESONATOR_TEXTURE, "resonator", "РЕЗОНАТОР")
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	if settings:
		settings.bindings_changed.connect(_refresh_prompts.bind(settings))
	_refresh_prompts(settings)


func _refresh_prompts(settings: SettingsMenu) -> void:
	AbilityHud.refresh_slot_prompt(slots[0], &"crossbar", AbilityHud.E_TEXTURE, settings)
	AbilityHud.refresh_slot_prompt(slots[1], &"resonator_volley", AbilityHud.LMB_TEXTURE, settings)
	AbilityHud.refresh_slot_prompt(slots[2], &"place_resonator", AbilityHud.RMB_TEXTURE, settings)


func _add_slot(rect: Rect2, art: Texture2D, kind: String, caption: String) -> void:
	var slot := AbilitySlot.new()
	slot.position = DOCK.position + rect.position
	slot.size = rect.size
	add_child(slot)
	slot.configure(null, art, kind, caption)
	slots.append(slot)


func update_queue(field) -> void:
	var entries: Array[Dictionary] = []
	for item in field.queue_entries():
		entries.append({"source_id": item.source_id, "resonator_instance_id": item.instance.resonator_instance_id})
	queue.set_cycle(field.cycle, field.cursor, entries, entries.front().source_id if entries.size() >= 3 else -1)
	queue.visible = show_devices
	for slot in slots:
		slot.visible = show_devices
	slots[1].visible = first_gate == 0


func reset_attempt() -> void:
	waiting = true
	defeat = ""
	health = health_limit
	hurt_left = 0.0
	feedback = ""
	feedback_left = 0.0
	briefing_left = BRIEFING_SECONDS
	objective = ""
	instruction = ""
	sea_cue = ""
	reefs = 0
	passed = 0
	current = 0.0
	helm = 0.0


func tick(delta: float, hp: int, pry: float, volley: float, put: float, count: int) -> void:
	feedback_left = maxf(0, feedback_left - delta)
	if not waiting:
		briefing_left = maxf(0, briefing_left - delta)
	hurt_left = 0.35 if hp < health else maxf(0, hurt_left - delta)
	health = hp
	if show_devices:
		slots[0].set_state(pry, true)
		slots[1].set_state(1.0 - volley / GameplayMetronome.T, count > 0, count)
		slots[2].set_state(1.0 - put / ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN, true)
	else:
		slots[1].set_state(1.0 - volley / GameplayMetronome.T, not waiting)
	queue_redraw()


func hint(message: String, color := GOLD) -> void:
	feedback = message
	feedback_left = 2.2
	feedback_color = color


func _draw() -> void:
	var field := SceneUiContract.ARENA_RECT
	var id := Surface.current(self)
	var text := Surface.ink(id)
	MenuSkin.paint(self, SceneUiContract.CONTEXT_RECT, id, 5)
	draw_rect(field, RULE, false, 2)
	if hurt_left > 0 and defeat.is_empty():
		draw_rect(field.grow(-5), Color(HURT, hurt_left * 2.4), false, 10)
	_line(title, 24, 30, 20, text, 514)
	if show_devices:
		Lens.draw(self, SceneUiContract.PLAYER_LENS_RECT, health, health_limit)
	elif first_gate > 0:
		var timer := "%d:%02d,%02d" % [floori(race_time_cs / 6000.0), floori(race_time_cs / 100.0) % 60, race_time_cs % 100]
		_line(timer, 24, 63, 24, text, 158)
		_line("Створы   %d / 21" % (first_gate - 1 + passed), 185, 61, 17, text, 233)
	else:
		_line("Корпус", 24, 60, 16, text, 80)
		_hull()
	if defeat.is_empty(): _bottom_line()
	if show_devices:
		Surface.divider(self, Vector2(1186, 261), id)
	else:
		_navigation(id,text)
	if not defeat.is_empty():
		draw_rect(field, MenuSkin.SHADE)
		MenuSkin.paint(self, Rect2(304, 266, 564, 204), id)
		_line(defeat, 334, 337, 24, HURT, 504, true)
		_button(retry_button(), "Повторить арену" if show_devices else "Повторить участок")
		if can_retreat:
			_button(BACK, "Отступить")


func retry_button() -> Rect2:
	if can_retreat:
		return RETRY
	return Rect2(RETRY.position.lerp(BACK.position, .5), RETRY.size)


func _bottom_line() -> void:
	# A new interaction takes precedence without extending the introduction.
	if feedback_left > 0.0:
		_line(feedback, 36, 691, 17, Color(feedback_color, minf(1, feedback_left / FADE)), 1208, true)
	elif briefing_left > 0.0 and not instruction.is_empty():
		_line(instruction, 36, 691, 17, Color(MenuSkin.PAPER, minf(1, briefing_left / FADE)), 1208, true)
	elif not objective.is_empty():
		# Legacy encounters can still have a live counter or a timed objective.
		_line(objective, 36, 691, 17, MenuSkin.PAPER, 1208, true)


func _hull() -> void:
	# All three lenses sit between the straps of one ship's hull.
	draw_texture_rect(HULL, Rect2(91,-23,420,140), false)
	for i in 3:
		var center := Vector2(183 + 111*i, 58)
		var intact := health > 10*i
		Lens.draw(self,Rect2(center-Vector2(49,9),Vector2(98,18)),float(intact),1)
		if hurt_left > 0 and defeat.is_empty() and health == 10*i:
			Surf.glow(self,center,Vector2(124,48),Color(HURT,hurt_left*2.7))


func _navigation(id: String, text: Color) -> void:
	var heading := Color("5e3616") if id == "coral" else GOLD
	if first_gate > 0:
		_line("Курс",1112,115,17,heading,148,true)
		Surf.paint(self,skiff,Rect2(Vector2.ZERO,skiff.get_size()),Vector2(1186,184),Vector2(42,105),Color.WHITE,helm)
		_race_key(&"move_left", Vector2(1138,184))
		_race_key(&"move_right", Vector2(1234,184))
		_race_key(&"move_up", Vector2(1140,447))
		_race_key(&"move_down", Vector2(1140,491))
		_line("Гребок",1160,453,16,text,97)
		_line("Тише",1160,497,16,text,97)
	else:
		_line("Румпель",1112,115,17,heading,148,true)
		Surf.paint(self,Surf.RIG,Rect2(50,6,220,314),Vector2(1186,173),Vector2(68,96),Color.WHITE,helm)
	Surface.divider(self, Vector2(1186, 266), id)
	_line("Снос",1112,303,17,heading,148,true)
	var angle := clampf(current/152.0,-1.0,1.0)*PI*.47
	var origin := Vector2(1186,372)
	var needle_tint := Color.WHITE.lerp(Color("ff7856"),smoothstep(80,165,absf(current)))
	draw_set_transform(origin,angle)
	draw_texture_rect(NEEDLE,Rect2(-15,-50,30,60),false,needle_tint)
	draw_set_transform(Vector2.ZERO)
	if not sea_cue.is_empty(): _line(sea_cue,1112,399,13,text,148,true)
	Surface.divider(self,Vector2(1186,538),id)
	_line("Створы" if first_gate > 0 else "Гряды",1112,575,17,heading,148,true)
	for i in reefs:
		var at := Vector2(1186 + (i-(reefs-1)*.5)*20,607)
		var tint := Color.WHITE if i<passed else Color("403348")
		Surf.paint(self,Surf.SIGNS,LAMP,at,Vector2(19,19),tint)
		if i<passed: Surf.glow(self,at,Vector2(23,23),Color("ceffffa0"))


func _race_key(action: StringName, p: Vector2) -> void:
	var icon := InputPromptCatalog.texture_for_action(action)
	if Input.is_action_pressed(action):
		Surf.glow(self, p, Vector2.ONE * 62, GOLD)
	if icon:
		draw_texture_rect(icon, Rect2(p - Vector2.ONE * 16, Vector2.ONE * 32), false)
	else:
		var bindings := InputMap.action_get_events(action)
		if not bindings.is_empty():
			_line(bindings[0].as_text().get_slice(" (", 0), p.x - 18, p.y + 6, 14, PAPER, 36, true)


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
