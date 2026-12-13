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
		host.model.s.amp[3] = "Вставка Варна"
		host.model.s.tri[1] = "С"
		host.sync()
	field.volley_fired.connect(emitted)
	for p in [Vector2(246,284),Vector2(394,304),Vector2(688,422)]:
		click(p,MOUSE_BUTTON_RIGHT)
	check(field.placed_count()==3,"all instruments placed with RMB")
	var entries := field.queue_entries()
	check(entries[0].position == ResonatorGameplayRules.snap_position(Vector2(246,284),field.placement_rect),"placement grid")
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
	click(Vector2(909,496))
	await create_timer(.16).timeout
	check(shots.size()==4,"inspecting an object never fires")
	mouse(space,MOUSE_BUTTON_LEFT,true)
	key(KEY_B)
	await process_frame
	check(host.overlay=="plan","blueprint during firing")
	key(KEY_ESCAPE)
	await create_timer(1.1).timeout
	mouse(space,MOUSE_BUTTON_LEFT,false)
	check(shots.size()==5,"no unintentional volley on close")
	print("Held input, central=",central," frames=",timestamps)
	host.queue_free()
	await process_frame
	return true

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
			motion.position = host.canvas.point(seam.target)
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
			click(point)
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
		click(back.get_global_rect().get_center())
		await process_frame
		check(host.active_id==data.rooms[id].routes[0].to,"return by visible button on "+id)
		host.queue_free()
		await process_frame
	return true

func _run() -> void:
	root.get_node("Progress").persistence_enabled = false
	for central in [false,true]:
		check(await held(central)==true,"held test completed")
	check(await visit_closeups()==true,"all return tests completed")
	var audio := root.get_node("Audio") as AudioRuntime
	audio.stop_all_sfx()
	audio.stop_music(0.0)
	for frame in 30:
		OS.delay_msec(10)
		await process_frame
	print("chapter_adventure_input: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
