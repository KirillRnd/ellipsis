extends SceneTree
## --headless --fixed-fps 30 --path godot --script res://tests/chapter_adventure_input.gd
## Emissions are counted on the shared Adventure field, not by inspecting
## receiver predictions. Keep the button down while replacing the first unit.
const CHAPTER := preload("res://scenes/Chapter.tscn")
var host
var checks := 0
var failures := 0
var timestamps := []
var shots := []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func mouse(p: Vector2, key: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = p
	event.global_position = p
	event.pressed = down
	event.button_index = key
	root.push_input(event,true)

func click(p: Vector2, key:=MOUSE_BUTTON_LEFT) -> void:
	mouse(p,key,true)
	mouse(p,key,false)

func key(value: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = value
		event.physical_keycode = value
		event.pressed = down
		root.push_input(event,true)

func emitted(fronts: Array[Dictionary]) -> void:
	timestamps.append(Engine.get_process_frames())
	shots.append(fronts)

func held(central: bool) -> bool:
	var progress := root.get_node("Progress") as ProgressState
	progress.reset_for_new_game(false)
	timestamps.clear()
	shots.clear()
	host = CHAPTER.instantiate()
	root.add_child(host)
	await process_frame
	var field := host.adventure.resonance_field() as AdventureResonanceField
	check(host.adventure is Adventure and field is AdventureResonanceField,"same Adventure field")
	check(host.adventure.presentation_overlay() == host.speech._overlay,"same prologue conversation")
	check(root.get_node("SceneUI").visible,"common HUD")
	if central:
		host.model.s.bag.append_array(["Первый Синий Резонатор","Вставка Варна"])
		host.model.s.amp[3] = "Вставка Варна"
		host.model.s.tri[1] = "С"
		host.sync()
	field.volley_fired.connect(emitted)
	click(Vector2(68,310),MOUSE_BUTTON_RIGHT)
	check(field.placed_count()==0,"no placement on the material beside the image")
	for p in [Vector2(246,284),Vector2(394,304),Vector2(688,422)]:
		click(p,MOUSE_BUTTON_RIGHT)
	check(field.placed_count()==3,"all instruments placed with RMB")
	var entries := field.queue_entries()
	check(host.adventure.to_global(entries[0].position).is_equal_approx(Vector2(246,284)),"free Adventure placement")
	for entry in entries:
		var texture := ResonatorVisualCatalog.texture_for_instance(entry.instance)
		check(texture!=null,"instrument has tangible art")
	var space := Vector2(737,254)
	mouse(space,MOUSE_BUTTON_LEFT,true)
	await create_timer(.25).timeout
	click(Vector2(326,209),MOUSE_BUTTON_RIGHT)
	check(field.placed_count()==3 and field.queue_entries()[2].position!=entries[0].position,"replace during volley")
	await create_timer(2.4).timeout
	mouse(space,MOUSE_BUTTON_LEFT,false)
	check(shots.size()==4,"held left button produces four overlapping volleys")
	if shots.size()<4: return false
	check(shots[0][0].origin!=shots[1][2].origin,"new placement used on next beat")
	check(host.waves.rays.size()>=4,"no serialization of fronts")
	var dt := root.get_process_delta_time()
	for i in range(1,4):
		var interval: float = dt*(timestamps[i]-timestamps[i-1])
		check(absf(interval-ResonatorGameplayRules.METRONOME_PERIOD)<=dt*1.1,"gameplay beat "+str(interval))
	check(absf(dt*(timestamps[3]-timestamps[0])-3.0*ResonatorGameplayRules.METRONOME_PERIOD)<=dt*1.05,"three beats do not drift")
	await create_timer(1.0).timeout
	check(shots.size()==4,"release stops automatic fire")
	key(KEY_E)
	check(host.adventure.is_prying_tool_selected(),"tool mode uses prologue cursor")
	key(KEY_E)
	click(host.art_space.to_global(Vector2(909,496)))
	await create_timer(.16).timeout
	check(shots.size()==4,"inspecting an object never fires")
	if host.aside.is_typing(): key(KEY_ENTER)
	if host.inspecting(): key(KEY_ENTER)
	check(not host.inspecting() and shots.size()==4,"reading the observation never fires")
	mouse(space,MOUSE_BUTTON_LEFT,true)
	key(KEY_B)
	await process_frame
	check(host.overlay=="plan","blueprint during firing")
	var backdrop := host.settings._document_surface as Control
	check(backdrop!=null and backdrop.is_visible_in_tree() and backdrop.mouse_filter==Control.MOUSE_FILTER_IGNORE, "paper shadow passes clicks")
	check(backdrop!=null and backdrop.get_global_rect().is_equal_approx(host.settings._document_root.get_global_rect())
			and host.pages.find_child("DocumentSurface",true,false)==null
			and not host.pages.find_child("MenuSurface",true,false), "paper lies directly on the full material")
	key(KEY_ESCAPE)
	await create_timer(1.1).timeout
	mouse(space,MOUSE_BUTTON_LEFT,false)
	check(shots.size()==5,"no unintentional volley on close")
	if not central:
		await blueprint_sockets()
	print("Held input, central=",central," frames=",timestamps)
	host.queue_free()
	await process_frame
	return true

func drag_item(source: Vector2, dest: Vector2, targets: int) -> void:
	mouse(source,MOUSE_BUTTON_LEFT,true)
	var motion := InputEventMouseMotion.new()
	motion.position = dest
	motion.global_position = dest
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	check(host.settings._blueprint_diagram._targets.size()==targets, "only compatible ink circles light up")
	mouse(dest,MOUSE_BUTTON_LEFT,false)
	await process_frame
	check(host.settings._blueprint_diagram._targets.is_empty(),"no permanent drawing over the paper")

func spare(id: String) -> Vector2:
	for card in host.settings._blueprint_modifier_card_entries:
		if str(card.entry.instance_id)==id:
			return card.rect.get_center()
	check(false, "missing loose insert "+id)
	return Vector2.ZERO

func blueprint_sockets() -> void:
	var inserts := ["Вставка Крона","Вставка из ниши","Вставка из галереи","Вставка Варна"]
	var settings = host.settings
	host.model.s.bag.append_array(inserts)
	host.model.s.bag.append_array(["Первый Синий Резонатор","Второй Синий Резонатор"])
	key(KEY_B)
	await process_frame
	# Centres read from the illustration in the prologue paper area, independent of hit testing.
	var pins := [Vector2(307,289),Vector2(392,443),Vector2(479,289),Vector2(392,346)]
	var vertices := [Vector2(393,146),Vector2(222,442),Vector2(564,442)]
	var original: Array = host.model.gear.vertices()
	check(settings._blueprint_card_entries.size()==2, "only two loose resonators")
	await drag_item(spare(inserts[3]), pins[0], 1)
	await drag_item(spare(inserts[0]), pins[3], 3)
	check(host.model.s.amp==["","","",""] and settings._blueprint_modifier_card_entries.size()==4, "incompatible drops leave the sheet unchanged")
	for i in 4:
		await drag_item(spare(inserts[i]),pins[i],1 if i==3 else 3)
		check(host.model.s.amp[i]==inserts[i],"fit insert into printed circle "+str(i))
		check(settings._blueprint_modifier_card_entries.size()==3-i, "installed amplifier leaves inventory")
	for i in 3:
		var mount = settings._blueprint_edge_controls[i]
		var line: Vector2 = vertices[(i+1)%3] - vertices[i]
		check(absf(Vector2.RIGHT.rotated(mount.rotation).dot(line.normalized())) > 0.999, "insert follows the ink line")
	await drag_item(vertices[0],vertices[1],3)
	check(host.model.gear.vertices()==[original[1],original[0],original[2]], "swap two different violet instruments")
	check(host.model.s.amp==inserts, "swapping vertices leaves all four physical inserts fixed")
	await drag_item(settings._blueprint_card_entries[0].rect.get_center(),vertices[2],3)
	check(host.model.s.tri==["Ф","Ф","С"],"spare resonator replaces the instrument in the vertex")
	await drag_item(pins[0],pins[1],3)
	check(host.model.s.amp==[inserts[1],inserts[0],inserts[2],inserts[3]],"exchange occupied edges")
	key(KEY_ESCAPE)
	await process_frame
	key(KEY_B)
	await process_frame
	check(settings._blueprint_modifier_card_entries.is_empty() and settings._blueprint_card_entries.size()==2, "no second copy on reopening")
	check(settings._blueprint_vertex_ids[0]==original[1] and settings._blueprint_vertex_ids[1]==original[0],"keep instrument identities on reopen")
	for i in 4:
		await drag_item(pins[i],Vector2(965,480),1 if i==3 else 3)
		check(host.model.s.amp[i]=="" and settings._blueprint_modifier_card_entries.size()==i+1, "return insert from paper "+str(i))
	click(settings._document_close_button.get_global_rect().get_center())
	await process_frame
	check(host.overlay=="" and not paused and not settings._document_open,"close blueprint")

func visit_closeups() -> bool:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json"))
	for id in data.rooms:
		if data.rooms[id].kind!="zoom" and id!="secret": continue
		host = CHAPTER.instantiate()
		host.qa_room = id
		host.qa_interactive = true
		root.add_child(host)
		await process_frame
		if id=="secret":
			var seam = host.model._point("secret.02")
			var motion := InputEventMouseMotion.new()
			motion.position = host.art_space.to_global(host.canvas.point(seam.target))
			motion.global_position = motion.position
			root.push_input(motion, true)
			await process_frame
			await process_frame
			check(host.canvas.look_at=="secret.02", "hidden detail remains discoverable on hover")
			check(host.ui.object_label(seam)=="Щель под кромкой", "describe the seam before exposing the reward")
			click(motion.position)
			await process_frame
			check(not host.model.taken(seam.name) and host.overlay=="", "no premature pickup")
			var point := Vector2(554,352)
			click(host.art_space.to_global(point))
			await process_frame
			for c in host.pages.find_children("*","Button",true,false):
				check("Ковырялка" not in c.text and "Резонаторы" not in c.text and "Ф+С" not in c.text and "Ф/С" not in c.text,"no tools in menu")
			key(KEY_ESCAPE)
			await process_frame
		var back: Button
		for child in host.ui.get_children():
			if child is Button and "Отойти" in child.text: back=child
		check(back!=null and back.is_visible_in_tree(),"visible return on "+id)
		if back==null: return false
		check(back.get_global_rect() == Rect2(506, 605, 160, 46), "stable exit area on "+id)
		var shots: int = host.adventure.resonance_field().placed_count()
		click(back.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
		check(host.adventure.resonance_field().placed_count() == shots, "no instrument underneath exit " + id)
		if id == "zoom-02":
			click(host.art_space.to_global(host.canvas.point(host.model._point("zoom-02.03").target)))
			await process_frame
			check(host.overlay=="point", "scale popover is open")
		click(back.get_global_rect().get_center())
		await process_frame
		check(host.active_id==data.rooms[id].routes[0].to,"return by visible button on "+id)
		host.queue_free()
		await process_frame
	return true

func port_hover(at: Vector2, id: String, person := "") -> Vector2:
	var motion := InputEventMouseMotion.new()
	motion.position = host.art_space.to_global(at)
	motion.global_position = motion.position
	root.push_input(motion, true)
	await process_frame
	await process_frame
	var focus = host.canvas.focus
	var subject: String = person if person != "" else host.model._point(id).name
	check(host.canvas.look_at == id and host.canvas.contact == person, subject + " shares the interaction but has its own hover")
	var visible_masks := []
	for slot in focus._nodes:
		var edge = focus._nodes[slot]
		if not edge.is_visible_in_tree(): continue
		visible_masks.append(slot)
		check(edge is TextureRect and edge.get_global_rect().has_point(motion.position), subject + " glow surrounds pointer")
	check(focus.covers(id) and visible_masks.size() == 1, subject + " has exactly one visible mask")
	if person != "":
		check(visible_masks == ["actor/" + person], subject + " lit without adjacent prop")
	elif id == "port.04":
		check(visible_masks == [id], "only cart lit after moving off driver")
	else:
		check("actor/Красильщик" not in visible_masks, "only the purple rolls lit in the window")
	return motion.position

func inspect_port_prop(at: Vector2, id: String) -> void:
	click(await port_hover(at, id))
	await process_frame
	check(not host.speech.visible and host.overlay == "", id + " inspection opens no dialogue or menu")
	check(host.note == host.model._point(id).look and id in host.model.s.saw, id + " inspection reports what was seen")
	if host.aside.is_typing(): key(KEY_ENTER)
	key(KEY_ENTER)
	check(not host.inspecting(),"read the observation before addressing the person")

func conversation_controls() -> void:
	host = CHAPTER.instantiate()
	host.qa_room = "port"
	root.add_child(host)
	await process_frame
	await process_frame
	var speech = host.speech
	var panel = speech._overlay
	check(speech.visible and panel.visible, "harbour conversation appears")
	check(panel._right.texture != null, "harbour speaker has a figure")
	check(host.canvas.in_dialogue("Разносчик") and not host.canvas.in_dialogue("Грузчик"), "dockhands stay in the background without duplicating the speaker")
	check(host.scene_ui.ability_visible() and host.adventure.get_node("PlayableHud").visible, "tools still displayed")
	check(host.scene_ui.visible and host.ui.is_visible_in_tree(), "navigation still displayed")
	check(SceneUiContract.GAMEPLAY_RECT.encloses(panel._panel.get_global_rect()), "dialogue inside the art")
	for actor in speech.VOICES:
		check(speech._face(actor)!=null,"portrait for "+actor)
	var before: Dictionary = host.model.s.speech.duplicate(true)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(283, 514)
	motion.global_position = motion.position
	root.push_input(motion, true)
	await process_frame
	var cursor := get_first_node_in_group("phase_cursor") as PhaseCursor
	check(cursor.get_world_position() == motion.position, "cursor follows movement inside dialogue")
	var hud: GlobalNavigationHud = host.settings._navigation_hud
	var buttons := {"menu":hud.menu_button, "book":hud.journal_button, "map":hud.map_button,
		"bag":hud.bag_button, "plan":hud.blueprint_button}
	for doc in buttons:
		check(buttons[doc].is_visible_in_tree(),doc+" visible over dialogue")
		click(buttons[doc].get_global_rect().get_center())
		await process_frame
		check(host.overlay==doc and not panel.visible and speech.visible,doc+" opens over dialogue")
		key(KEY_ESCAPE)
		await process_frame
		check(host.overlay=="" and panel.visible and speech.visible,doc+" restores dialogue")
		check(host.model.s.get("speech",{})==before,doc+" keeps current line")
	click(Vector2(1185,385))
	await process_frame
	check(host.model.s.get("speech",{})==before and not host.adventure.is_prying_tool_selected(),"tool strip does not choose dialogue or use tool")
	key(KEY_ESCAPE)
	await process_frame
	# Cross directly from a person to the adjacent object without changing
	# the shared point ID. Coordinates come from the scene, not from hit boxes.
	var dyer := Vector2(790, 313)
	await port_hover(dyer, "port.01", "Красильщик")
	await inspect_port_prop(Vector2(841, 292), "port.01")
	click(await port_hover(dyer, "port.01", "Красильщик"))
	await process_frame
	check(speech.visible and speech._partner=="Красильщик", "the dyer answers in person")
	check(host.canvas.in_dialogue("Красильщик") and not host.canvas.in_dialogue("Разносчик"), "driver back at the cart during dyer conversation")
	check(not host.model.has("Выцветшая нить"), "talking does not take the thread")
	key(KEY_ESCAPE)
	await process_frame
	var driver := Vector2(445, 416)
	await port_hover(driver, "port.04", "Разносчик")
	await inspect_port_prop(Vector2(352, 509), "port.04")
	click(await port_hover(driver, "port.04", "Разносчик"))
	await process_frame
	check(speech.visible and speech._partner=="Разносчик", "cart driver keeps his own topics")
	check(not speech._options.is_empty(), "driver offers a choice")
	if speech.visible and not speech._options.is_empty():
		var selection: Dictionary = host.model.s.speech.duplicate(true)
		key(KEY_J)
		await process_frame
		check(host.overlay=="book" and not panel.visible, "journal opens during choice")
		key(KEY_ESCAPE)
		await process_frame
		check(host.model.s.speech==selection and panel.visible, "journal keeps choice pending")
		click(panel.answer_rect(0).get_center())
		await process_frame
		check(speech._current.get("mark")=="port-first/0", "click answer after resuming")
	host.queue_free()
	await process_frame
	host = CHAPTER.instantiate()
	host.qa_room = "zoom-02"
	root.add_child(host)
	await process_frame
	await process_frame
	check(host.speech.visible, "conversation at the scales")
	var back: Button = host.ui.get_node("LeaveDetail")
	check(not host.speech._overlay._panel.get_global_rect().intersects(back.get_global_rect()),"answers clear of return")
	var back_position := back.get_global_rect().get_center()
	click(back_position)
	await process_frame
	check(host.active_id=="zoom-02", "the conversation takes the click over the scales exit")
	if host.speech.visible: key(KEY_ESCAPE)
	await process_frame
	click(back_position)
	await process_frame
	check(host.active_id=="stores", "leave the scales after the conversation")
	host.queue_free()
	await process_frame


func _run() -> void:
	root.get_node("Progress").persistence_enabled = false
	for central in [false,true]:
		check(await held(central)==true,"held test completed")
	check(await visit_closeups()==true,"all return tests completed")
	await conversation_controls()
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for frame in 30:
		OS.delay_msec(10)
		await process_frame
	print("chapter_adventure_input: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
