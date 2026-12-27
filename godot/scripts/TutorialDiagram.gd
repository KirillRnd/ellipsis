class_name TutorialDiagram
extends Control

const PLAYER_TEXTURE := preload("res://assets/actors/colorless/colorless_idle_sheet.png")
const MOVE_TEXTURE := preload("res://assets/actors/colorless/colorless_move_sheet.png")
# Same six-step cycle as Player.tscn and PlayerController.ANIMATION_BEATS.
const MOVE_FRAMES := [0,1,0,2,3,2]
const RESONATOR_TEXTURE := preload("res://assets/actors/resonator_crystal_base.png")
const CROSSBAR_TEXTURE := preload("res://assets/items/kovyryalka_driven.png")
const PICKUP_CRYSTAL_TEXTURE := preload("res://assets/items/pickup_white_glow.png")
const KEY_W := preload("res://assets/ui/input_prompts/keyboard_w.png")
const KEY_A := preload("res://assets/ui/input_prompts/keyboard_a.png")
const KEY_S := preload("res://assets/ui/input_prompts/keyboard_s.png")
const KEY_D := preload("res://assets/ui/input_prompts/keyboard_d.png")
const KEY_SPACE := preload("res://assets/ui/input_prompts/keyboard_space.png")
const KEY_E := preload("res://assets/ui/input_prompts/keyboard_e.png")
const MOUSE_LEFT := preload("res://assets/ui/input_prompts/mouse_left.png")
const MOUSE_RIGHT := preload("res://assets/ui/input_prompts/mouse_right.png")
const INPUT_PROMPTS := preload("res://scripts/ui/InputPromptCatalog.gd")
const VoyagePlaces := preload("res://scripts/adventure/PrologueVoyagePlaces.gd")
const RangeArt := preload("res://scripts/adventure/VoyageRange.gd")
const Focus := preload("res://scripts/adventure/AdventureFocus.gd")
const Contact := preload("res://scripts/resonance/ResonanceContact.gd")
const SKIN := preload("res://scripts/ui/MenuSkin.gd")

const RED := Color(1.0, 0.06, 0.13)
const BLUE := Color(0.24, 0.72, 1.0)
const VIOLET := Color(0.44, 0.19, 1.0)
const SAFE := Color(0.91, 0.90, 0.87, 0.88)
const CROSSBAR_GREY := Color(0.56, 0.57, 0.58)
const CREST_WIDTH := 14.0
const SAFE_GAP_CLEAR_WIDTH := 32.0
const SAFE_GAP_CORE_WIDTH := 13.333333
const SAFE_GAP_JAMB_DEPTH := 28.0

const Debris := preload("res://scripts/adventure/VoyageDebris.gd")
const DEMO_SCALE := .45
const DEMO_SIZE := SceneUiContract.VIEW_RECT.size * DEMO_SCALE
const PRACTICE_CENTER := Vector2(448, 172)
const LIVE_TARGET := Vector2(464, 165)

var english := false
var diagram_kind := ""
var _clock := 0.0
var uses_runtime_geometry := false
var uses_resonator_visual_catalog := false
var _demo: Control
var _wide: Node2D
var _detail: Node2D
var _pointer: Node2D
var _hoist := VoyagePlaces.Crane.new()
var _ground: Node2D
var _bag_part := ""
var _glass := Rect2()


func set_diagram_kind(kind: String, part := "") -> void:
	diagram_kind = kind
	_bag_part = part if part in VoyagePlaces.PARTS else "handle"
	_clock = 0.0
	set_process(kind in ["voyage_movement", "voyage_inspect", "voyage_ring", "voyage_hook"])
	if is_instance_valid(_demo):
		_demo.hide()
		_demo.queue_free()
		_demo = null
	if kind in ["voyage_inspect", "voyage_ring", "voyage_receiver", "voyage_hook", "voyage_bag"]:
		_build_demo()
	elif kind in ["voyage_targets", "voyage_crossbar"]:
		_build_targets()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if kind.begins_with("voyage_") else TEXTURE_FILTER_PARENT_NODE
	uses_runtime_geometry = false
	uses_resonator_visual_catalog = false
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if is_instance_valid(_demo):
		_clock = fmod(_clock + delta, 4.8 if diagram_kind == "voyage_inspect" else 3.6)
		_pose_demo()
	elif diagram_kind == "voyage_movement":
		_clock = fmod(_clock + delta, 3.6)
		queue_redraw()


func _draw() -> void:
	if diagram_kind.begins_with("voyage_"): _draw_voyage_controls()
	match diagram_kind:
		"voyage_movement":
			_draw_debris_run()
		"voyage_pry":
			_draw_lever()
		"voyage_bag":
			_draw_voyage_bag()
		"voyage_resonator":
			_draw_voyage_resonator()
		"voyage_targets":
			_draw_voyage_targets()
		"voyage_crossbar":
			_draw_voyage_crossbar()
		"voyage_arc":
			_draw_voyage_arc()
		"voyage_trio":
			_draw_voyage_trio()
		"movement":
			_draw_movement()
		"safe_gap":
			_draw_safe_gap()
		"resonator":
			_draw_resonator()
		"blue_violet":
			_draw_blue_violet()
		"violet_pair":
			_draw_violet_pair()
		"crossbar":
			_draw_crossbar()
		"cyan_front":
			_draw_cyan_front()
		"zg_resonance":
			_draw_zg_resonance()
		"trio_fifo":
			_draw_trio_fifo()
		"edge_amplifier":
			_draw_edge_amplifier()


func _build_demo() -> void:
	# Stage a tiny, non-interactive copy using the very same painted pieces.
	# No game state, input handlers or second adventure field are mounted here.
	_demo = Control.new()
	_demo.mouse_filter = MOUSE_FILTER_IGNORE
	_demo.size = DEMO_SIZE
	_demo.position = (size - DEMO_SIZE) * .5
	_demo.clip_contents = true
	add_child(_demo)
	if diagram_kind == "voyage_bag":
		# A crop of the actual drum, pawl and empty socket on the ship.
		_demo.position = Vector2(525, 69)
		_demo.size = Vector2(171, 124)
		_wide = _miniature("ship", {"a2":true})
		_wide.position = _demo.size * .5 - Vector2(473,395) * DEMO_SCALE
		return
	var table := diagram_kind == "voyage_inspect"
	var place := "home" if table else "camp"
	var sky := preload("res://scripts/adventure/PrologueSky.gd").new()
	sky.scale = Vector2.ONE * DEMO_SCALE
	_demo.add_child(sky)
	sky.look_from(place)
	var ready := {"first":true, "glass":true, "briefed":true}
	if diagram_kind == "voyage_hook":
		ready.a1 = true
		ready.second = true
		_wide = _miniature(place, ready)
		ready.hung = true
		_detail = _miniature(place, ready)
		# Keep the crane and the bundle in the frame throughout the drop.
		for view in [_wide, _detail]:
			view.scale = Vector2.ONE * 1.8
			view.position = -Vector2(566, 0) * DEMO_SCALE * 1.8
	elif diagram_kind == "voyage_receiver":
		_wide = _miniature(place, {"first":true})
		_wide.scale = Vector2.ONE * 1.75
		_wide.position = -Vector2(0, 83) * DEMO_SCALE * 1.75
	elif table:
		_wide = _miniature("home", {})
		_detail = _miniature("table", {})
		# The close-up must cover all the props in the wide shot as it fades in.
		_detail.z_index = 10
	else:
		_wide = _miniature(place, ready)
	_pointer = Node2D.new()
	_pointer.z_index = 24
	_pointer.draw.connect(_draw_voyage_receiver if diagram_kind == "voyage_receiver" else _draw_pointer)
	_demo.add_child(_pointer)
	_pose_demo()


func _miniature(place: String, done: Dictionary) -> Node2D:
	var scene := VoyagePlaces.new().make(place, done, english)
	var layer := Node2D.new()
	_demo.add_child(layer)
	if place == "camp":
		var ground := Node2D.new()
		ground.scale = Vector2.ONE * DEMO_SCALE
		if not done.has("hung"): _ground = ground
		ground.draw.connect(_draw_camp.bind(ground, done.has("hung")))
		layer.add_child(ground)
	else:
		var plate := Sprite2D.new()
		plate.centered = false
		plate.texture = scene.background
		plate.scale = DEMO_SIZE / plate.texture.get_size()
		layer.add_child(plate)
	var props := Node2D.new()
	props.scale = Vector2.ONE * DEMO_SCALE
	layer.add_child(props)
	for prop in scene.items:
		if not prop.get("visible", true): continue
		if prop.id == "glass": _glass = prop.rect
		if not prop.texture and prop.id not in ["cloth", "down", "winch"]: continue
		var item := VoyagePlaces.Spot.new()
		item.configure(AdventureItemDefinition.from_dict(prop), &"default", false)
		item.set_process(false)
		props.add_child(item)
	return layer


func _draw_camp(ground: Node2D, caught: bool) -> void:
	var drop := smoothstep(1.55, 1.55 + VoyagePlaces.Crane.CATCH_TIME, _clock)
	_hoist.idle(1.0 if caught else (drop if diagram_kind == "voyage_hook" else 0.0))
	_hoist.paint(ground, VoyagePlaces.Camp, SceneUiContract.VIEW_RECT.size)
	var pose := RangeArt.Pose.READY if diagram_kind == "voyage_ring" else RangeArt.Pose.DOWN
	RangeArt.paint(ground, false, pose, pose)


func _pose_demo() -> void:
	if diagram_kind == "voyage_inspect":
		var zoom := smoothstep(2.12,2.77,_clock) * (1.0 - smoothstep(4.44,4.8,_clock))
		var dissolve := smoothstep(.3,.9,zoom)
		_wide.scale = Vector2.ONE * (1.0 + zoom * .6)
		_wide.position = Vector2(490,570) * DEMO_SCALE * (-.6 * zoom)
		_wide.visible = dissolve < 1.0
		_detail.modulate.a = dissolve
		_detail.visible = dissolve > 0.0
	elif diagram_kind == "voyage_hook":
		_detail.visible = _clock >= 1.55 + VoyagePlaces.Crane.CATCH_TIME
		_wide.visible = not _detail.visible
		if _wide.visible: _ground.queue_redraw()
	_pointer.queue_redraw()


func _draw_pointer() -> void:
	if diagram_kind == "voyage_hook":
		if _clock > 1.55: return
		var hook := _wide.transform * (VoyagePlaces.Crane.HIGH * DEMO_SCALE)
		var hand := Vector2(90, 225).lerp(hook, smoothstep(.25, 1.1, _clock))
		if _clock < .95: Focus.draw_hint_point(_pointer, hook, 1)
		PhaseCursor.draw_example(_pointer, hand, &"open" if _clock >= .95 else &"", (_clock - .95) / .16)
		return
	var table := diagram_kind == "voyage_inspect"
	var destination := Vector2(480,570) if table else VoyagePlaces.RING.get_center()
	var origin := Vector2(870,360) if table else Vector2(955,570)
	var path := origin.lerp(destination, smoothstep(.35,1.58,_clock)) * DEMO_SCALE
	var angle := deg_to_rad(VoyagePlaces.TABLE_BEARING if table else VoyagePlaces.RING_BEARING)
	if _clock < 1.2:
		# The highlight key reveals the exit before the live cursor arrives.
		var pin := VoyagePlaces.TABLE_PIN if table else destination
		PhaseCursor.draw_marker(_pointer, pin * DEMO_SCALE, angle, not table, .8)
		PhaseCursor.draw_example(_pointer, path, &"", 0.0)
	elif not table or _clock < 2.12:
		var progress := clampf((_clock - 1.2) / PhaseCursor.FOLD_TIME, 0.0, 1.0)
		PhaseCursor.draw_transition(_pointer, path, angle, not table, 1.0, progress)
	elif _clock >= 2.77 and _clock < 4.44:
		var pick := Vector2(750,340)
		var near := Vector2(480,500).lerp(pick, smoothstep(2.8,3.55,_clock))
		if _clock < 3.34:
			Focus.draw_hint_point(_pointer, pick * DEMO_SCALE, 1)
			Focus.draw_hint_point(_pointer, Vector2(1002,348) * DEMO_SCALE, 1)
			PhaseCursor.draw_example(_pointer, near * DEMO_SCALE, &"", 0.0)
		else:
			PhaseCursor.draw_example(_pointer, near * DEMO_SCALE, &"open", (_clock - 3.34) / .16)


func _draw_voyage_bag() -> void:
	var hud: GlobalNavigationHud = get_node("/root/Settings")._navigation_hud
	var face := SKIN.Type.face()
	_draw_prompt(hud.bag_button.icon, Rect2(6, 74, 164, 120))
	draw_string(face, Vector2(0, 226), "BAG" if english else "СУМКА", HORIZONTAL_ALIGNMENT_CENTER, 176, 21, SKIN.GOLD)
	_draw_arrow(Vector2(182, 136), Vector2(232, 136), SKIN.GOLD)
	_draw_prompt(VoyagePlaces.prop(_bag_part), Rect2(258, 69, 184, 124))
	draw_string(face, Vector2(224, 226), VoyagePlaces.PARTS[_bag_part][int(english)], HORIZONTAL_ALIGNMENT_CENTER, 252, 21, SKIN.GOLD)
	SKIN.Plate.paint(self, Rect2(245, 241, 210, 45))
	draw_string(SKIN.Type.face(700), Vector2(245, 271), "Take in hand" if english else "Взять в руку", HORIZONTAL_ALIGNMENT_CENTER, 210, 20, SKIN.PAPER)
	_draw_arrow(Vector2(465, 136), Vector2(515, 136), SKIN.GOLD)
	draw_string(face, Vector2(516, 226), "Winch" if english else "Лебёдка", HORIZONTAL_ALIGNMENT_CENTER, 188, 21, SKIN.GOLD)


func _draw_voyage_controls() -> void:
	# A fixed UI click stays on the left button. Combat actions follow bindings.
	match diagram_kind:
		"voyage_inspect", "voyage_ring", "voyage_hook":
			_command(148, &"show_hotspots", null, "Подсветить", "Highlight")
			if diagram_kind == "voyage_ring": _command(547, &"", MOUSE_LEFT, "Войти в круг", "Enter ring")
			elif diagram_kind == "voyage_hook": _command(547, &"", MOUSE_LEFT, "Опустить крюк", "Lower hook")
			else: _command(547, &"", MOUSE_LEFT, "Подойти", "Step closer")
		"voyage_bag":
			_command(148, &"open_bag", null, "Открыть Сумку", "Open bag")
			_command(547, &"", MOUSE_LEFT, "Применить", "Use item")
		"voyage_movement":
			_command(160, &"dash", KEY_SPACE, "Рывок", "Dash")
			_movement_keys(Vector2(402, 392), 40)
			_caption(538, "Движение", "Move")
		"voyage_pry":
			_command(148, &"crossbar", KEY_E, "Взять в руку", "Equip")
			_command(547, &"", MOUSE_LEFT, "Поддеть", "Pry")
		_:
			_command(148, &"place_resonator", MOUSE_RIGHT,
				"Переставить" if diagram_kind == "voyage_trio" else "Поставить",
				"Reposition" if diagram_kind == "voyage_trio" else "Place")
			_command(547, &"resonator_volley", MOUSE_LEFT, "Залп", "Volley")


func _command(x: int, action: StringName, icon: Texture2D, ru: String, en: String) -> void:
	var box := Rect2(x - 118, 402, 64, 64)
	if action.is_empty(): _draw_prompt(icon, box)
	else: _draw_action_prompt(action, icon, box)
	_caption(x - 38, ru, en)


func _caption(x: int, ru: String, en: String) -> void:
	draw_string(SKIN.Type.face(), Vector2(x, 443), en if english else ru, HORIZONTAL_ALIGNMENT_LEFT, 240, 26, SKIN.GOLD)


func _movement_keys(at: Vector2, width: int) -> void:
	for i in 4:
		var step := Vector2(1,0) if i == 0 else Vector2(i-1,1)
		_draw_action_prompt([&"move_up",&"move_left",&"move_down",&"move_right"][i],
			[KEY_W,KEY_A,KEY_S,KEY_D][i], Rect2(at + step * width, Vector2.ONE * (width-2)))


func _draw_debris_run() -> void:
	var t := minf(1.0, _clock / 3.1)
	var path := Vector2(96, 234).lerp(Vector2(537, 114), t)
	path.y -= 73 * sin(PI * t)
	for i in 3:
		# Each rock clears the player's illustrated path before they cross.
		var f := fposmod(t * 1.65 + float([0.58, 0.94, 0.49][i]), 1.0)
		var rock := Vector2(229 + i*111 - 54*f, 26 + f*278)
		var uv: Rect2 = [Debris.ROCK, Debris.CHIP, Debris.STONE][i]
		var extent := uv.size * (59.0 / uv.size.x)
		var alpha := smoothstep(0,0.12,f) * (1.0 - smoothstep(0.88,1.0,f))
		draw_texture_rect_region(Debris.SKY, Rect2(rock - extent * 0.5, extent), uv, Color(Color.WHITE, alpha))
	if t > 0.60 and t < 0.95:
		_draw_crossbar_sprite(Vector2(537, lerpf(20,114,smoothstep(0.6,0.82,t))), 67)
	# Follow the tangent of the dodge, just as the actor faces the movement
	# vector in the Arena. Come to a stop beside the recovered tool.
	var facing := Vector2(441, -120 - 73 * PI * cos(PI*t))
	draw_set_transform(path, facing.angle() + PI * .5)
	if t < 1.0:
		var frame: int = MOVE_FRAMES[int(_clock * MOVE_FRAMES.size() / ResonatorGameplayRules.T) % MOVE_FRAMES.size()]
		draw_texture_rect_region(MOVE_TEXTURE, Rect2(-52,-52,104,104), Rect2(256*frame,0,256,256))
	else: _draw_player(Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)


func _draw_lever() -> void:
	var texture := ResonatorVisualCatalog.VIOLET_PLATFORM_TEXTURE
	draw_texture_rect_region(texture, Rect2(117,90,132,128), ResonatorVisualCatalog.FASTENED_PLATFORM_REGION)
	_draw_crossbar_sprite(Vector2(250,193), 144)
	_draw_arrow(Vector2(308, 165), Vector2(398, 165), SKIN.GOLD)
	_draw_resonator_sprite(Vector2(495,165), 0, ResonatorVisualCatalog.TRAINING_VARIANTS[2])


# A still of an actual volley. Set the observation time by the desired radius,
# leaving the speed, collision envelope and allegiance rules in the runtime.
func _draw_voyage_wave(origins: Array[Vector2], radius: float, opposed := false, layer: CanvasItem = null) -> void:
	var sources: Array[Dictionary] = []
	for i in origins.size():
		var source := _runtime_source(i + 1, 0, origins[i])
		if opposed and i == 1:
			source.owner = &"enemy"
		else:
			source.effect_radius = ResonatorGameplayRules.TRAINING_VIOLET_RADIUS
		sources.append(source)
	var bounds := Rect2(Vector2.ZERO, size if layer == null else _demo.size)
	_draw_runtime_resonance(sources, radius / ResonanceCatalog.CIRCLE_FRONT_SPEED, bounds, layer)


func _draw_voyage_resonator() -> void:
	var placed := Vector2(173, 203)
	var firing := Vector2(517, 203)
	_draw_resonator_sprite(placed, 0, &"homemade")
	_draw_arrow(Vector2(248, 203), Vector2(365, 203), SKIN.GOLD)
	_draw_voyage_wave([firing], 103.0)
	_draw_resonator_sprite(firing, 0, &"homemade")


func _draw_voyage_receiver() -> void:
	var lens := _wide.transform * (_glass.get_center() * DEMO_SCALE)
	# One homemade wave reaches the lens from the open deck below the arch.
	var source := _wide.transform * (Vector2(336, 288) * DEMO_SCALE)
	_draw_voyage_wave([source], source.distance_to(lens), false, _pointer)
	_draw_resonator_sprite(source, 0, &"homemade", _pointer)
	RangeArt.Glow.glow(_pointer, lens, Vector2(54, 54), Color(.91,.67,1,.92))
	var direction := source.direction_to(lens)
	_draw_arrow(source + direction * 45, lens - direction * 22, SKIN.GOLD, _pointer)


func _build_targets() -> void:
	_demo = Control.new()
	_demo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_demo)
	var live := diagram_kind == "voyage_crossbar"
	for side in [-1, 1]:
		if live and side < 0: continue
		var right: bool = side > 0
		var center := LIVE_TARGET if live else PRACTICE_CENTER + Vector2(148 * side, -26)
		var target := Node2D.new()
		# Position the whole drawing, including the glow, by its hinge.
		target.position = center + Vector2(0, 71) - RangeArt.ARENA_FEET[int(right)]
		var pose := RangeArt.Pose.LIVE if live else RangeArt.Pose.READY
		target.draw.connect(RangeArt.target.bind(target, true, right, pose))
		_demo.add_child(target)


func _draw_voyage_targets() -> void:
	_movement_keys(Vector2(23,102),55)
	_draw_voyage_wave([PRACTICE_CENTER], 136.0)
	_draw_resonator_sprite(PRACTICE_CENTER, 0, &"homemade")
	_draw_player(PRACTICE_CENTER + Vector2(0, 94))


func _draw_voyage_crossbar() -> void:
	var source := Vector2(236, 165)
	_draw_voyage_wave([source, LIVE_TARGET], 151.0, true)
	_draw_resonator_sprite(source, 0, &"homemade")


func _draw_voyage_arc() -> void:
	# Match the working shot on deck. The discharge spans the two lenses horizontally.
	var below := Vector2(350, 237)
	var above := Vector2(350, 93)
	draw_texture_rect(VoyagePlaces.CraneLenses, Rect2(291, 133, 118, 64), false)
	_draw_voyage_wave([below, above], 89.0)
	_draw_resonator_sprite(below, 0, &"homemade")
	_draw_resonator_sprite(above, 0, &"coral")


func _draw_voyage_trio() -> void:
	for i in 3:
		var p := Vector2(142 + i * 208, 190)
		if i == 0:
			draw_arc(p, 54, 0.0, TAU, 64, SKIN.GOLD, 3.0, true)
		_draw_resonator_sprite(p, 0, ResonatorVisualCatalog.TRAINING_VARIANTS[i])
		draw_string(get_theme_default_font(), p + Vector2(-32, 90), str(i + 1),
			HORIZONTAL_ALIGNMENT_CENTER, 64, 26, SKIN.GOLD if i == 0 else SKIN.PAPER)
	_draw_arrow(Vector2(192, 151), Vector2(502, 69), SKIN.GOLD)
	_draw_resonator_sprite(Vector2(554, 72), 0, &"homemade")


func _draw_cyan_front() -> void:
	var center := Vector2(350, 180)
	_draw_runtime_resonance([_runtime_source(1, 2, center)], 1.25)
	_draw_resonator_sprite(center, 2, &"babylon")
	_draw_action_prompt(&"resonator_volley", MOUSE_LEFT, Rect2(52, 145, 64, 64))


func _draw_zg_resonance() -> void:
	var cyan := Vector2(250, 180)
	var green := Vector2(450, 180)
	_draw_runtime_resonance([
		_runtime_source(1, 2, cyan),
		_runtime_source(2, 3, green, PI),
	], 1.35)
	_draw_resonator_sprite(cyan, 2, &"babylon")
	_draw_resonator_sprite(green, 3, &"celtic")


func _draw_trio_fifo() -> void:
	var vertices := [Vector2(350, 80), Vector2(235, 250), Vector2(465, 250)]
	_draw_runtime_resonance([
		_runtime_source(1, 2, vertices[0]),
		_runtime_source(2, 3, vertices[1]),
		_runtime_source(3, 4, vertices[2], -PI * 0.5),
	], 0.78)
	_draw_resonator_sprite(vertices[0], 2, &"babylon")
	_draw_resonator_sprite(vertices[1], 3, &"celtic")
	_draw_resonator_sprite(vertices[2], 4, &"helios")
	draw_arc(vertices[0], 44.0, 0.0, TAU, 48, Color(1.0, 0.56, 0.15, 0.94), 5.0, true)
	_draw_action_prompt(&"place_resonator", MOUSE_RIGHT, Rect2(52, 145, 64, 64))


func _draw_edge_amplifier() -> void:
	var vertices := [Vector2(350, 65), Vector2(220, 270), Vector2(480, 270)]
	for index in range(3):
		draw_line(vertices[index], vertices[(index + 1) % 3], Color(0.55, 0.62, 0.70, 0.78), 7.0, true)
	for vertex in vertices:
		draw_circle(vertex, 30.0, Color(0.04, 0.05, 0.07, 0.98))
		draw_arc(vertex, 30.0, 0.0, TAU, 36, Color(0.72, 0.82, 0.90, 0.88), 3.0, true)
	var edge_center: Vector2 = (vertices[0] + vertices[2]) * 0.5
	draw_circle(edge_center, 31.0, Color(0.96, 0.58, 0.18, 0.18))
	draw_arc(edge_center, 31.0, 0.0, TAU, 32, Color(1.0, 0.70, 0.22, 0.90), 4.0, true)
	draw_texture_rect(PICKUP_CRYSTAL_TEXTURE, Rect2(edge_center - Vector2(27, 31), Vector2(54, 62)), false)


func _runtime_source(source_id: int, color_index: int, origin: Vector2, angle: float = 0.0) -> Dictionary:
	return {"source_id": source_id, "color_index": color_index, "origin": origin, "angle": angle, "owner": &"player"}


func _draw_runtime_resonance(sources: Array[Dictionary], age: float,
		diagram_arena := Rect2(120.0, 28.0, 460.0, 286.0), layer: CanvasItem = null) -> void:
	var runtime := ResonanceRuntime.new()
	runtime.fire_volley(sources, false, age)
	runtime.rebuild_snapshot(diagram_arena)
	_draw_runtime_snapshot(runtime, diagram_arena, layer)


func _draw_runtime_snapshot(runtime: ResonanceRuntime, diagram_arena: Rect2, layer: CanvasItem = null) -> void:
	uses_runtime_geometry = true
	DeveloperResonanceRenderer.draw(layer if layer != null else self, Contact.build_snapshot(runtime.snapshot(), diagram_arena))
	runtime.finish_async_work()


func _draw_movement() -> void:
	_draw_player(Vector2(520, 205))
	_draw_action_prompt(&"move_up", KEY_W, Rect2(105, 100, 54, 54))
	_draw_action_prompt(&"move_left", KEY_A, Rect2(48, 157, 54, 54))
	_draw_action_prompt(&"move_down", KEY_S, Rect2(105, 157, 54, 54))
	_draw_action_prompt(&"move_right", KEY_D, Rect2(162, 157, 54, 54))
	_draw_action_prompt(&"dash", KEY_SPACE, Rect2(105, 235, 54, 54))
	_draw_wave_arc(Vector2(490, 205), 135.0, -1.18, 1.18, RED)
	_draw_arrow(Vector2(365, 205), Vector2(275, 205), Color.WHITE)


func _draw_safe_gap() -> void:
	var red_center := Vector2(285, 180)
	var blue_center := Vector2(485, 180)
	var red_radius := 150.0
	var blue_radius := 120.0
	_draw_wave_arc(red_center, red_radius, -2.45, 2.45, RED)
	_draw_wave_arc(blue_center, blue_radius, PI - 2.2, PI + 2.2, BLUE)
	var intersections := _circle_intersections(red_center, red_radius, blue_center, blue_radius)
	for point in intersections:
		var red_angle: float = (point - red_center).angle()
		var blue_angle: float = (point - blue_center).angle()
		_draw_safe_gap_arc(red_center, red_radius, red_angle - 0.30, red_angle + 0.30, RED, BLUE)
		_draw_safe_gap_arc(blue_center, blue_radius, blue_angle - 0.30, blue_angle + 0.30, BLUE, RED)
	_draw_player(Vector2(545, 74))
	_draw_arrow(Vector2(512, 96), intersections[0] if not intersections.is_empty() else Vector2(420, 105), Color.WHITE)


func _draw_resonator() -> void:
	_draw_action_prompt(&"place_resonator", MOUSE_RIGHT, Rect2(42, 120, 64, 64))
	_draw_action_prompt(&"resonator_volley", MOUSE_LEFT, Rect2(42, 220, 64, 64))
	_draw_resonator_sprite(Vector2(265, 205))
	_draw_wave_arc(Vector2(265, 205), 145.0, -1.05, 1.05, VIOLET)
	_draw_arrow(Vector2(120, 152), Vector2(212, 190), Color.WHITE)
	_draw_arrow(Vector2(120, 252), Vector2(360, 205), VIOLET)


func _draw_blue_violet() -> void:
	var left := Vector2(235, 180)
	var right := Vector2(465, 180)
	var radius := 155.0
	_draw_wave_arc(left, radius, -1.0, 1.0, BLUE)
	_draw_wave_arc(right, radius, PI - 1.0, PI + 1.0, VIOLET)
	_draw_resonator_sprite(right)
	for point in _circle_intersections(left, radius, right, radius):
		_draw_resonance_node(point, "blue_violet")
	_draw_action_prompt(&"place_resonator", MOUSE_RIGHT, Rect2(44, 120, 56, 56))
	_draw_action_prompt(&"resonator_volley", MOUSE_LEFT, Rect2(44, 215, 56, 56))


func _draw_violet_pair() -> void:
	var left := Vector2(245, 180)
	var right := Vector2(475, 180)
	var radius := 155.0
	_draw_resonator_sprite(left)
	_draw_resonator_sprite(right)
	_draw_wave_arc(left, radius, -1.0, 1.0, VIOLET)
	_draw_wave_arc(right, radius, PI - 1.0, PI + 1.0, VIOLET)
	for point in _circle_intersections(left, radius, right, radius):
		_draw_resonance_node(point, "violet_violet")
	_draw_action_prompt(&"resonator_volley", MOUSE_LEFT, Rect2(50, 185, 64, 64))


func _draw_crossbar() -> void:
	var short_center := Vector2(175, 205)
	var short_radius := 100.0
	var long_center := Vector2(450, 205)
	var long_radius := 135.0
	_draw_action_prompt(&"crossbar", KEY_E, Rect2(45, 52, 60, 60))
	_draw_action_prompt(&"crossbar", KEY_E, Rect2(370, 52, 60, 60))
	draw_arc(Vector2(400, 82), 38.0, -PI * 0.5, PI * 1.35, 32, Color.WHITE, 3.0, true)
	_draw_wave_arc(short_center, short_radius, -1.0, 1.0, RED)
	_draw_safe_gap_arc(
		short_center,
		short_radius,
		-acos(clampf(1.0 - SteelCrossbarDriven.CONTACT_RADIUS * SteelCrossbarDriven.CONTACT_RADIUS / (2.0 * short_radius * short_radius), -1.0, 1.0)),
		acos(clampf(1.0 - SteelCrossbarDriven.CONTACT_RADIUS * SteelCrossbarDriven.CONTACT_RADIUS / (2.0 * short_radius * short_radius), -1.0, 1.0)),
		RED,
		CROSSBAR_GREY
	)
	_draw_crossbar_sprite(short_center + Vector2(short_radius, 0.0), 72.0)
	_draw_wave_arc(long_center, long_radius, -1.0, 1.0, RED)
	_draw_safe_gap_arc(
		long_center,
		long_radius,
		-acos(clampf(1.0 - SteelCrossbarDriven.CONTACT_RADIUS * SteelCrossbarDriven.CONTACT_RADIUS / (2.0 * long_radius * long_radius), -1.0, 1.0)),
		acos(clampf(1.0 - SteelCrossbarDriven.CONTACT_RADIUS * SteelCrossbarDriven.CONTACT_RADIUS / (2.0 * long_radius * long_radius), -1.0, 1.0)),
		RED,
		CROSSBAR_GREY
	)
	_draw_crossbar_sprite(long_center + Vector2(long_radius, 0.0), 72.0)


func _draw_player(center: Vector2) -> void:
	draw_texture_rect_region(
		PLAYER_TEXTURE,
		Rect2(center - Vector2(52, 52), Vector2(104, 104)),
		Rect2(0, 0, 256, 256)
	)


func _draw_resonator_sprite(center: Vector2, color_index: int = 0, variant: StringName = &"standard", layer: CanvasItem = null) -> void:
	uses_resonator_visual_catalog = true
	var instance := ResonatorInstance.new(&"tutorial-resonator", color_index, variant, ResonatorInstance.OwnershipState.PLACED)
	var texture := ResonatorVisualCatalog.texture_for_instance(instance)
	if texture != null:
		var canvas: CanvasItem = self if layer == null else layer
		canvas.draw_texture_rect(texture, ResonatorVisualCatalog.rect_for_keypoint_span(texture, center, 68.0), false)


func _draw_crossbar_sprite(center: Vector2, height: float) -> void:
	var source_size := CROSSBAR_TEXTURE.get_size()
	var draw_size := Vector2(height * source_size.x / source_size.y, height)
	draw_texture_rect(CROSSBAR_TEXTURE, Rect2(center - draw_size * 0.5, draw_size), false)


func _draw_prompt(texture: Texture2D, rect: Rect2) -> void:
	if texture == null: return
	var source_size := texture.get_size()
	if source_size.x <= 0.0 or source_size.y <= 0.0:
		return
	var scale_factor := minf(rect.size.x / source_size.x, rect.size.y / source_size.y)
	var draw_size := source_size * scale_factor
	draw_texture_rect(texture, Rect2(rect.get_center() - draw_size * 0.5, draw_size), false)


func _draw_action_prompt(action: StringName, fallback: Texture2D, rect: Rect2) -> void:
	var texture := INPUT_PROMPTS.texture_for_action(action)
	if texture != null:
		_draw_prompt(texture, rect)
		return
	var settings = get_node_or_null("/root/Settings")
	if not is_instance_valid(settings):
		_draw_prompt(fallback, rect)
		return
	var text: String = settings.get_action_short_text(action)
	var card := diagram_kind.begins_with("voyage_")
	if card:
		var cap := StyleBoxFlat.new()
		cap.bg_color = Color.WHITE
		cap.set_corner_radius_all(roundi(rect.size.y * 0.13))
		cap.shadow_color = Color(0,0,0,0.65)
		cap.shadow_size = 3
		cap.shadow_offset = Vector2(0,2)
		draw_style_box(cap, rect.grow(-3))
	else:
		draw_rect(rect, Color(0.025, 0.03, 0.04, 0.96), true)
		draw_rect(rect, Color(0.88, 0.91, 0.96, 0.94), false, 2.0)
	var font_size := 18 if text.length() <= 4 else 10
	var longest := 0.0
	for part in text.split("+"):
		longest = maxf(longest, ThemeDB.fallback_font.get_string_size(part + "+", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	if longest > rect.size.x - 4.0:
		font_size = maxi(8, floori(font_size * (rect.size.x - 4.0) / longest))
	var lines := INPUT_PROMPTS.prompt_lines(text, rect.size.x - 4.0, font_size)
	var line_height := font_size + 2.0
	for i in range(lines.size()):
		draw_string(ThemeDB.fallback_font, Vector2(rect.position.x + 2.0, rect.get_center().y - lines.size() * line_height * 0.5 + (i + 1) * line_height - 2.0), lines[i], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 4.0, font_size, Color.BLACK if card else Color.WHITE)


func _circle_intersections(
	first_center: Vector2,
	first_radius: float,
	second_center: Vector2,
	second_radius: float
) -> Array[Vector2]:
	var delta := second_center - first_center
	var distance := delta.length()
	if (
		distance <= 0.0001
		or distance > first_radius + second_radius
		or distance < absf(first_radius - second_radius)
	):
		return []
	var along := (
		first_radius * first_radius
		- second_radius * second_radius
		+ distance * distance
	) / (2.0 * distance)
	var height := sqrt(maxf(0.0, first_radius * first_radius - along * along))
	var direction := delta / distance
	var midpoint := first_center + direction * along
	var perpendicular := Vector2(-direction.y, direction.x)
	return [
		midpoint - perpendicular * height,
		midpoint + perpendicular * height,
	]


func _draw_wave_arc(
	center: Vector2,
	radius: float,
	start_angle: float,
	end_angle: float,
	color: Color
) -> void:
	var point_count := maxi(8, int(ceil(absf(end_angle - start_angle) / TAU * 160.0)))
	var glow_color := color
	glow_color.a = 0.10
	var line_color := color
	line_color.a = 0.78
	var core_color := color.lerp(Color.WHITE, 0.68)
	core_color.a = 0.42
	draw_arc(center, radius, start_angle, end_angle, point_count, glow_color, CREST_WIDTH * 2.0, true)
	draw_arc(center, radius, start_angle, end_angle, point_count, line_color, CREST_WIDTH * 0.85, true)
	draw_arc(center, radius, start_angle, end_angle, point_count, core_color, 2.0, true)


func _draw_safe_gap_arc(
	center: Vector2,
	radius: float,
	start_angle: float,
	end_angle: float,
	protected_color: Color,
	inner_color: Color
) -> void:
	var point_count := maxi(8, int(ceil(absf(end_angle - start_angle) / TAU * 160.0)))
	var calm := inner_color
	calm.a = 0.10
	draw_arc(center, radius, start_angle, end_angle, point_count, SAFE, SAFE_GAP_CLEAR_WIDTH, true)
	draw_arc(center, radius, start_angle, end_angle, point_count, calm, SAFE_GAP_CORE_WIDTH, true)
	_draw_safe_gap_jamb(center, radius, start_angle, 1.0, protected_color, inner_color)
	_draw_safe_gap_jamb(center, radius, end_angle, -1.0, protected_color, inner_color)


func _draw_safe_gap_jamb(
	center: Vector2,
	radius: float,
	edge_angle: float,
	inner_sign: float,
	protected_color: Color,
	inner_color: Color
) -> void:
	var direction := Vector2.from_angle(edge_angle)
	var tangent := Vector2(-direction.y, direction.x)
	var jamb_center := center + direction * radius
	var from := jamb_center - direction * SAFE_GAP_JAMB_DEPTH
	var to := jamb_center + direction * SAFE_GAP_JAMB_DEPTH
	var normal := (tangent * inner_sign).normalized()
	_draw_safe_gap_boundary_half(from, to, -normal, protected_color)
	_draw_safe_gap_boundary_half(from, to, normal, inner_color)


func _draw_safe_gap_boundary_half(
	from: Vector2,
	to: Vector2,
	side: Vector2,
	base_color: Color
) -> void:
	var glow_color := base_color
	glow_color.a = 0.10
	var line_color := base_color
	line_color.a = 0.78
	var core_color := base_color.lerp(Color.WHITE, 0.68)
	core_color.a = 0.42
	_draw_offset_line(from, to, side, glow_color, CREST_WIDTH)
	_draw_offset_line(from, to, side, line_color, CREST_WIDTH * 0.425)
	_draw_offset_line(from, to, side, core_color, 1.0)


func _draw_offset_line(
	from: Vector2,
	to: Vector2,
	side: Vector2,
	color: Color,
	width: float
) -> void:
	var offset := side * width * 0.5
	draw_line(from + offset, to + offset, color, width, true)


func _draw_resonance_node(center: Vector2, resonance_type: String) -> void:
	var outer := Color(0.10, 0.45, 1.0, 0.22)
	var middle := Color(0.24, 0.72, 1.0, 0.58)
	var line := Color(0.72, 0.94, 1.0, 0.72)
	if resonance_type == "violet_violet":
		outer = Color(0.52, 0.12, 0.86, 0.26)
		middle = Color(0.78, 0.26, 1.0, 0.66)
		line = Color(0.92, 0.68, 1.0, 0.80)
	draw_circle(center, 28.0, outer)
	draw_circle(center, 14.0, middle)
	draw_circle(center, 5.0, Color(0.96, 0.94, 1.0, 0.96))
	draw_line(center + Vector2(-16, 0), center + Vector2(16, 0), line, 2.0, true)
	draw_line(center + Vector2(0, -16), center + Vector2(0, 16), line, 2.0, true)


func _draw_arrow(from: Vector2, to: Vector2, color: Color, layer: CanvasItem = null) -> void:
	var canvas: CanvasItem = self if layer == null else layer
	canvas.draw_line(from, to, color, 3.0, true)
	var direction := (to - from).normalized()
	var tangent := Vector2(-direction.y, direction.x)
	canvas.draw_colored_polygon(
		PackedVector2Array([
			to,
			to - direction * 17.0 + tangent * 8.0,
			to - direction * 17.0 - tangent * 8.0,
		]),
		color
	)
