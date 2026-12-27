extends SceneTree
## Explicit --script development entry; never loaded by the ordinary game.
const VERSION := "qa-entry-3"
const CAPTURE_JPEG_QUALITY := 0.85
const CAPTURE_TIMEOUT_MSEC := 2000
const PrologueEntry := preload("res://scripts/developer/ProloguePresets.gd")
const Voyage := preload("res://scripts/developer/VoyagePresets.gd")
const VoyageDialogue := preload("res://scripts/adventure/PrologueVoyageDialogue.gd")
const VOYAGE_ENTRY := "voyage_direct_entry:"
const IDS := PrologueEntry.IDS
const SCENE := preload("res://scenes/PrologueFourRooms.tscn")
var directory := ""
var config: Dictionary = {}
var game: PrologueFourRooms
var settings: SettingsMenu
var progress: ProgressState
var busy := true
var frame_path := ""
var preparation := ""
var held_keys: Dictionary = {}
var held_actions: Dictionary = {}
var active_request := ""
var active_stage := "boot"
var draw_count := 0
var capture_info: Dictionary = {}
var _measuring := false
var _measurement_last_usec := 0
var _measurement_rows: Array[Dictionary] = []
var _clip_started := 0
var _clip_length := 0
var _clip_times: Array[int] = []
var _clip_error := ""

func _on_draw() -> void:
	draw_count += 1
	if _measuring and is_instance_valid(game):
		var now := Time.get_ticks_usec()
		if _measurement_last_usec > 0:
			_measurement_rows.append({"wall_frame_usec":now-_measurement_last_usec,"process_usec":Performance.get_monitor(Performance.TIME_PROCESS)*1000000.0,"field_usec":game.resonance_field.last_timings_usec.duplicate(),"render_profile":DeveloperResonanceGeometry.last_profile.duplicate(),"waves":game.resonance_field._runtime.waves.size()})
			var hit_motion: Array = []
			for state in game._enemy_source_states:
				var target = state.get("node")
				if target is PrologueTrainingTarget and target._flash_left > 0.0 and is_instance_valid(target._sprite):
					var base: Vector2 = ResonatorVisualCatalog.world_offset(target._sprite.texture).rotated(target._sprite.rotation) * (1.0 + target.pulse * 0.12)
					hit_motion.append({"hp":target.hit_points,"active":target.active,"position":[target.position.x,target.position.y],"art_shift_x":target._sprite.position.x-base.x})
			if not hit_motion.is_empty(): _measurement_rows[-1]["hit_motion"] = hit_motion
		_measurement_last_usec = now

func _trace(stage: String, extra: Dictionary = {}) -> void:
	active_stage = stage
	var data := {"stage":stage,"request":active_request,"ticks_msec":Time.get_ticks_msec(),"utc_unix":Time.get_unix_time_from_system(),"process_frames":Engine.get_process_frames(),"draw_count":draw_count,"window_mode":DisplayServer.window_get_mode()}
	data.merge(extra)
	_write("diagnostic.json",data)
	var file := FileAccess.open(directory.path_join("trace.jsonl"),FileAccess.READ_WRITE)
	if file == null: file = FileAccess.open(directory.path_join("trace.jsonl"),FileAccess.WRITE)
	if file != null:
		file.seek_end()
		file.store_line(JSON.stringify(data))

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] != "--qa-session":
		push_error("DirectSceneEntry requires -- --qa-session <session directory>")
		quit(2)
		return
	directory = args[1].simplify_path()
	RenderingServer.frame_post_draw.connect(_on_draw)
	# QA only: processing continues while the native window is not drawable.
	OS.low_processor_usage_mode = false
	_boot.call_deferred()

func _boot() -> void:
	config = _read(directory.path_join("config.json"))
	if config.get("version", "") != VERSION:
		_write("ready.json", {"ok":false,"error":"invalid session config"})
		quit(2)
		return
	# A title bar can take pixels away from a native-size QA window.
	# Resize only this test run, without changing the saved display settings.
	var dimensions := String(config.get("resolution", "1280x720")).split_floats("x")
	if dimensions.size() == 2:
		var target := Vector2i(int(dimensions[0]), int(dimensions[1]))
		var screen := DisplayServer.screen_get_size(root.current_screen)
		if target != root.size and target.x <= screen.x and target.y <= screen.y:
			root.borderless = true
			root.position = DisplayServer.screen_get_position(root.current_screen)
			root.size = target
			await _frames(3)
	settings = root.get_node("Settings") as SettingsMenu
	progress = root.get_node("Progress") as ProgressState
	progress.save_directory = directory.path_join("saves")
	DirAccess.make_dir_recursive_absolute(progress.save_directory)
	progress.create_slot(1)
	settings.set_language(String(config.get("language","ru")))
	var error := await _goto(String(config.get("scene","")),String(config.get("preset","entry")))
	if not error.is_empty():
		_write("ready.json", {"ok":false,"error":error})
		quit(2)
		return
	var capture_ready := bool(config.get("capture_ready",true))
	if capture_ready: error = await _capture("ready")
	_write("ready.json", _reply("start",error,"not_applicable",capture_ready))
	busy = false
	if not error.is_empty(): quit(2)

func _process(_delta: float) -> bool:
	if not directory.is_empty() and is_instance_valid(progress):
		var names := DirAccess.get_files_at(directory.path_join("requests"))
		names.sort()
		for name in names:
			if not name.ends_with(".json"): continue
			var id := name.trim_suffix(".json")
			if FileAccess.file_exists(directory.path_join("responses").path_join(name)): continue
			# A receipt is created BEFORE dispatch. An interrupted request is never replayed.
			if FileAccess.file_exists(directory.path_join("receipts").path_join(name)): continue
			var request := _read(directory.path_join("requests").path_join(name))
			if request.is_empty(): continue # No receipt/action until a complete request can be read.
			var command := String(request.get("command",""))
			if command in ["status","stop"]:
				# Diagnostics/termination are out of band; gameplay actions stay serialized.
				_write("receipts/"+name,{"id":id,"state":"diagnostic_dispatch","pid":OS.get_process_id()})
				var error := ""
				if request.get("id","") != id: error = "request ID mismatch"
				elif float(request.get("expires_unix",0)) < Time.get_unix_time_from_system(): error = "request expired; no action dispatched"
				_write("responses/"+name,_reply(id,error,"not_applicable",false))
				if command == "stop" and error.is_empty():
					_release_inputs()
					if not active_request.is_empty():
						_write("receipts/"+active_request+".json",{"id":active_request,"state":"interrupted_by_stop_do_not_repeat","stage":active_stage})
					quit()
				return false
				continue
			if busy: continue
			busy = true
			_write("receipts/"+name,{"id":id,"state":"dispatched","pid":OS.get_process_id()})
			_dispatch.call_deferred(id,request)
			break
	return false

func _dispatch(id: String, request: Dictionary) -> void:
	var error := ""
	var command := String(request.get("command",""))
	var seconds_to_record := float(request.get("clip_seconds",0))
	var recording := false
	active_request = id
	var action_state := "not_dispatched"
	_trace("dispatch",{"command":command})
	if request.get("id","") != id: error = "request ID mismatch"
	elif float(request.get("expires_unix",0)) < Time.get_unix_time_from_system(): error = "request expired; no action dispatched"
	elif seconds_to_record != 0 and (seconds_to_record < 0.25 or seconds_to_record > 8.0 or command not in ["click","hover","drag","key","action","wait"]):
		error = "invalid QA clip"
	else:
		action_state = "dispatched_no_repeat"
		if seconds_to_record > 0.0:
			recording = true
			_clip_length = roundi(seconds_to_record * 1000)
			_clip_times.clear()
			_clip_error = ""
			_clip_started = Time.get_ticks_msec()
			RenderingServer.frame_post_draw.connect(_clip_draw)
		match command:
			"goto": error = await _goto(String(request.get("scene","")),String(request.get("preset","entry")))
			"click","hover","drag": error = await _pointer(command,request)
			"key","action": error = await _button(command,request)
			"wait":
				var seconds := float(request.get("duration",0.2))
				if seconds < 0 or seconds > 30: error = "duration must be 0..30 seconds"
				else: await create_timer(maxf(0.001,seconds),true).timeout
			"checkpoint": error = _checkpoint(String(request.get("name","")))
			"restore": error = await _restore(String(request.get("name","")))
			"measure": error = await _measure(String(request.get("name","")),float(request.get("duration",20.0)))
			"capture","status","stop": pass
			_: error = "unknown command"
		if error.is_empty(): action_state = "completed" if command != "capture" else "not_applicable"
	_trace("action_finished",{"action_state":action_state,"action_error":error})
	_write("receipts/"+id+".json",{"id":id,"state":action_state,"pid":OS.get_process_id(),"stage":"action_finished"})
	var clip := {}
	if recording:
		while error.is_empty() and _clip_error.is_empty() and Time.get_ticks_msec() - _clip_started < _clip_length:
			await process_frame
		RenderingServer.frame_post_draw.disconnect(_clip_draw)
		clip = {"times_ms":_clip_times.duplicate(),"length_ms":_clip_length}
		if error.is_empty(): error = _clip_error
		if error.is_empty() and _clip_times.size() < 2: error = "too few rendered frames for a clip"
	var attempted_capture := error.is_empty() and bool(request.get("capture_frame",true))
	if attempted_capture: error = await _capture(id)
	var response := _reply(id,error,action_state,attempted_capture)
	if recording: response["clip"] = clip
	_write("responses/"+id+".json",response)
	_trace("response_written",{"error":error,"action_state":action_state})
	active_request = ""
	active_stage = "idle"
	busy = false
	if command == "stop" and error.is_empty():
		_release_inputs()
		settings._dismiss_interface_for_debug_navigation()
		if is_instance_valid(game):
			game.queue_free()
			await _frames(4)
		# The final dialogue can still have a voice in the mixer on shutdown.
		var audio := root.get_node("Audio") as AudioRuntime
		audio.stop_music(0.0)
		audio.stop_all_sfx()
		await create_timer(0.18, true, false, true).timeout
		quit()

func _goto(scene_id: String, preset: String) -> String:
	if not preset in ["entry","interactive"]: return "preset must be entry or interactive"
	if scene_id.begins_with("voyage:"):
		var state := Voyage.snapshot(scene_id, preset)
		if state.is_empty(): return "unknown voyage scene ID: " + scene_id
		_release_inputs()
		await _discard_game()
		Voyage.prepare(progress, state)
		progress.commit_scene()
		preparation = VOYAGE_ENTRY + preset
		await _instantiate_game()
		if not is_instance_valid(game): return "voyage did not initialize"
		if game.get("at") != state.at: return "wrong voyage location: " + str(game.get("at"))
		return ""
	if not scene_id in IDS: return "unknown scene ID: "+scene_id
	_release_inputs()
	await _discard_game()
	var index := IDS.find(scene_id)
	PrologueEntry.prepare(progress, index)
	progress.commit_scene()
	preparation = "ordinary_initial_entry" if index == 0 else "service_prepared_unsolved_entry"
	await _instantiate_game()
	if preset == "interactive":
		# Same Enter events a player uses; no direct completion/overlay methods.
		for attempt in range(120):
			if not _dialogue_active() and not game._tutorial_overlay.is_active(): break
			await _key_event(KEY_ENTER,true)
			await _key_event(KEY_ENTER,false)
		if _dialogue_active() or game._tutorial_overlay.is_active(): return "could not finish introduction through input"
		preparation += ":introduction_dismissed_by_input"
	await _frames(3)
	return ""

func _discard_game() -> void:
	settings._dismiss_interface_for_debug_navigation()
	paused = false
	if is_instance_valid(game):
		game.queue_free()
		await _frames(4)

func _instantiate_game() -> void:
	if preparation.begins_with(VOYAGE_ENTRY):
		var scene := load(Voyage.SCENE) as PackedScene
		if scene == null: return
		game = scene.instantiate() as PrologueFourRooms
		if game == null: return
		root.add_child(game)
		# The live flight hands the scene over to Chapter I.
		current_scene = game
		await _frames(8)
		return
	game = SCENE.instantiate() as PrologueFourRooms
	game.perform_scene_transition = false
	root.add_child(game)
	await _frames(8)

func _pointer(command: String, request: Dictionary) -> String:
	var point := Vector2(float(request.get("x",-1)),float(request.get("y",-1)))
	var target := Vector2(float(request.get("to_x",-1)),float(request.get("to_y",-1)))
	if not SceneUiContract.VIEW_RECT.has_point(point): return "pointer outside 1280x720 viewport"
	if command == "drag" and not SceneUiContract.VIEW_RECT.has_point(target): return "drag target outside viewport"
	var button := MOUSE_BUTTON_LEFT if request.get("button","left") == "left" else MOUSE_BUTTON_RIGHT
	await _motion(point,0)
	if command == "hover": return ""
	await _mouse(point,button,true)
	if command == "drag":
		var seconds := float(request.get("duration",0.2))
		if seconds < 0 or seconds > 30:
			await _mouse(point,button,false)
			return "duration must be 0..30 seconds"
		var count := maxi(2,int(seconds*30))
		for step in range(1,count+1):
			await _motion(point.lerp(target,float(step)/count),MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT)
		point = target
	await _mouse(point,button,false)
	await _frames(3)
	return ""

func _button(command: String, request: Dictionary) -> String:
	var phase := String(request.get("phase","tap"))
	var seconds := float(request.get("duration",0.1))
	if not phase in ["tap","down","up","hold"]: return "phase must be tap/down/up/hold"
	if seconds < 0 or seconds > 30: return "duration must be 0..30 seconds"
	var name := String(request.get("key" if command == "key" else "action",""))
	var code := _key_code(name) if command == "key" else 0
	if command == "key" and code == 0: return "unknown key: "+name
	if command == "action" and not InputMap.has_action(name): return "unknown action: "+name
	if command == "key":
		await _key_event(code,phase != "up")
	else:
		await _action_event(name,phase != "up")
	if phase in ["tap","hold"]:
		if phase == "hold": await create_timer(maxf(0.001,seconds),true).timeout
		if command == "key": await _key_event(code,false)
		else: await _action_event(name,false)
	await _frames(3)
	return ""

func _motion(point: Vector2, mask: int) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_screen_transform()*point
	event.global_position = event.position
	event.button_mask = mask
	Input.parse_input_event(event)
	await _frames(2)

func _mouse(point: Vector2, button: int, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = root.get_screen_transform()*point
	event.global_position = event.position
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)
	await _frames(2)

func _key_event(code: int, down: bool) -> void:
	var event := _make_key_event(code, down)
	Input.parse_input_event(event)
	if down: held_keys[code] = true
	else: held_keys.erase(code)
	await _frames(2)

func _key_code(name: String) -> int:
	var parts := name.to_upper().split("+")
	var code := int(OS.find_keycode_from_string(parts[-1]))
	if code == 0: return 0
	for i in range(parts.size() - 1):
		match parts[i]:
			"CTRL", "CONTROL": code |= KEY_MASK_CTRL
			"ALT": code |= KEY_MASK_ALT
			"SHIFT": code |= KEY_MASK_SHIFT
			"META", "CMD": code |= KEY_MASK_META
			_: return 0
	return code

func _make_key_event(code: int, down: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code & KEY_CODE_MASK
	event.ctrl_pressed = (code & KEY_MASK_CTRL) != 0
	event.alt_pressed = (code & KEY_MASK_ALT) != 0
	event.shift_pressed = (code & KEY_MASK_SHIFT) != 0
	event.meta_pressed = (code & KEY_MASK_META) != 0
	event.pressed = down
	return event

func _action_event(action: String, down: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	Input.parse_input_event(event)
	if down: held_actions[action] = true
	else: held_actions.erase(action)
	await _frames(2)

func _release_inputs() -> void:
	for code in held_keys:
		var event := _make_key_event(int(code), false)
		Input.parse_input_event(event)
	for name in held_actions:
		var event := InputEventAction.new()
		event.action = name
		Input.parse_input_event(event)
	held_keys.clear()
	held_actions.clear()

func _checkpoint(name: String) -> String:
	if not _valid_name(name): return "checkpoint name must contain only letters, digits, _ or - (1..48)"
	var path := directory.path_join("checkpoints").path_join(name+".bin")
	if FileAccess.file_exists(path): return "checkpoint exists; choose a new name"
	game._save_progress()
	progress.commit_scene()
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null: return "cannot write checkpoint"
	file.store_var({"version":VERSION,"progress":progress.serialize(),"language":settings.current_language,"preparation":preparation,"kind":"durable_game_save_resume"})
	file.close()
	return ""

func _restore(name: String) -> String:
	if not _valid_name(name): return "invalid checkpoint name"
	var file := FileAccess.open(directory.path_join("checkpoints").path_join(name+".bin"),FileAccess.READ)
	if file == null: return "checkpoint not found in this session"
	var data = file.get_var(false)
	file.close()
	if not data is Dictionary or data.get("version","") != VERSION: return "invalid checkpoint format"
	_release_inputs()
	await _discard_game()
	progress.restore(data["progress"],true)
	settings.set_language(data["language"])
	preparation = String(data["preparation"])+":checkpoint_resume"
	await _instantiate_game()
	return ""

func _valid_name(name: String) -> bool:
	if name.is_empty() or name.length() > 48: return false
	for character in name:
		if not character in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-": return false
	return true

# Only the QA entry point connects this callback, for one explicit action.
# Time stamps describe real draws, including slow frames. No synthetic input,
# forced redraws or changes to the game clock during recording.
func _clip_draw() -> void:
	var elapsed := Time.get_ticks_msec() - _clip_started
	if elapsed >= _clip_length or not _clip_error.is_empty(): return
	if not _clip_times.is_empty() and elapsed - _clip_times[-1] < 32: return
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != _viewport_size():
		_clip_error = "invalid QA viewport during recording"
		return
	var path := directory.path_join("captures").path_join("%s_%04d.jpg" % [active_request,_clip_times.size()])
	if image.save_jpg(path, CAPTURE_JPEG_QUALITY) != OK:
		_clip_error = "failed to save QA frame"
		return
	_clip_times.append(elapsed)

func _capture(id: String) -> String:
	capture_info = {"attempted":true,"fresh":false,"frame":"","timeout_msec":CAPTURE_TIMEOUT_MSEC}
	var started := Time.get_ticks_msec()
	_trace("capture_settle")
	await _frames(3)
	var before := draw_count
	_trace("capture_draw",{"before_draw_count":before})
	# Test-only sentinel suppresses our explicit draw to exercise a real no-draw timeout.
	if not FileAccess.file_exists(directory.path_join("test_suppress_capture_draw")):
		RenderingServer.force_draw(false)
	while draw_count <= before:
		if Time.get_ticks_msec()-started >= CAPTURE_TIMEOUT_MSEC:
			capture_info["elapsed_msec"] = Time.get_ticks_msec()-started
			_trace("capture_timeout")
			return "capture timed out; action state is separate; do not repeat input"
		await process_frame
	capture_info["draw_count"] = draw_count
	capture_info["process_frames"] = Engine.get_process_frames()
	capture_info["elapsed_msec"] = Time.get_ticks_msec()-started
	var image := root.get_texture().get_image()
	if image == null or image.is_empty(): return "empty viewport capture"
	var requested := String(config.get("resolution", "1280x720"))
	var actual := "%dx%d" % [root.size.x, root.size.y]
	if actual != requested: return "window is %s, expected %s" % [actual, requested]
	# The viewport texture excludes the letterbox bars in Keep mode.
	var expected := _viewport_size()
	if image.get_size() != expected:
		return "rendered viewport is %s, expected %s" % [image.get_size(), expected]
	capture_info["viewport"] = [image.get_width(), image.get_height()]
	if image.get_width() > 1280:
		image.resize(1280, roundi(image.get_height() * 1280.0 / image.get_width()), Image.INTERPOLATE_LANCZOS)
	capture_info["size"] = [image.get_width(), image.get_height()]
	var path := directory.path_join("captures").path_join(id+".jpg")
	var quality := CAPTURE_JPEG_QUALITY
	var jpg := image.save_jpg_to_buffer(quality)
	# Keep old qa-entry-3 reference captures at JPEG85. Resize variants
	# and voyage captures have a byte limit as well.
	if requested != "1280x720" or preparation.begins_with(VOYAGE_ENTRY):
		while jpg.size() > 200 * 1024 and quality > .15:
			quality = snappedf(quality - .10, .01)
			jpg = image.save_jpg_to_buffer(quality)
		if jpg.size() > 200 * 1024: return "JPEG preview exceeds 200 KiB"
	if jpg.is_empty(): return "JPEG encoding failed"
	var output := FileAccess.open(path, FileAccess.WRITE)
	if output == null: return "JPEG open failed: "+str(FileAccess.get_open_error())
	if not output.store_buffer(jpg): return "JPEG write failed: "+str(output.get_error())
	output.close()
	capture_info["quality"] = quality
	capture_info["bytes"] = jpg.size()
	frame_path = path
	capture_info["fresh"] = true
	capture_info["frame"] = path
	_trace("capture_saved",{"frame":path})
	return ""

func _viewport_size() -> Vector2i:
	if root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP:
		var scale := Vector2(root.size) / SceneUiContract.VIEW_RECT.size
		return Vector2i((SceneUiContract.VIEW_RECT.size * minf(scale.x,scale.y)).round())
	return root.size


func _viewport_pixels() -> Array:
	# ViewportTexture.get_size() includes an extra scale on canvas_items.
	# Use the dimensions checked against the actual, unscaled readback.
	var size := _viewport_size()
	return [size.x, size.y]


func _dialogue_active() -> bool:
	if is_instance_valid(game) and preparation.begins_with(VOYAGE_ENTRY):
		var talk := game.get("talk") as VoyageDialogue
		return is_instance_valid(talk) and talk.active()
	return is_instance_valid(game) and (game.adventure.is_playable_dialogue_active() or game._scene_dialogue_overlay.is_active())

func _measure(name: String, seconds: float) -> String:
	if name.is_empty() or seconds < 0.5 or seconds > 30.0: return "Measurement requires name and duration 0.5..30 seconds"
	DirAccess.make_dir_recursive_absolute(directory.path_join("measurements"))
	_measurement_rows.clear()
	_measurement_last_usec = 0
	var initial := _status()
	game.resonance_field.collect_timings = true
	_measuring = true
	await create_timer(seconds).timeout
	_measuring = false
	if is_instance_valid(game): game.resonance_field.collect_timings = false
	var intervals: Array[float] = []
	for row in _measurement_rows: intervals.append(float(row["wall_frame_usec"]))
	var total := 0.0
	var slow := {"over_16_667_ms":0,"over_33_333_ms":0,"over_50_ms":0}
	for interval in intervals:
		total += interval
		if interval > 16667: slow["over_16_667_ms"] += 1
		if interval > 33333: slow["over_33_333_ms"] += 1
		if interval > 50000: slow["over_50_ms"] += 1
	intervals.sort()
	if intervals.is_empty(): return "No rendered frame intervals collected"
	var result := {"cpu":OS.get_processor_name(),"gpu":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"viewport":_viewport_pixels(),"intervals":intervals.size(),"observed_seconds":total/1000000.0,"fps":intervals.size()*1000000.0/total,"p50_ms":intervals[int((intervals.size()-1)*0.5)]/1000.0,"p95_ms":intervals[int((intervals.size()-1)*0.95)]/1000.0,"p99_ms":intervals[int((intervals.size()-1)*0.99)]/1000.0,"max_ms":intervals[-1]/1000.0,"slow_frames":slow,"initial":initial,"final":_status(),"rows":_measurement_rows}
	_write("measurements/"+name+".json",result)
	return ""

func _status() -> Dictionary:
	var data := {"version":VERSION,"session":config.get("session",""),"pid":OS.get_process_id(),"frame":frame_path,"preparation":preparation,"language":settings.current_language,"viewport":_viewport_pixels(),"profile":directory.path_join("profile"),"user_data":OS.get_user_data_dir(),"save_directory":progress.save_directory,"renderer":RenderingServer.get_current_rendering_method(),"checkpoint_kind":"durable_game_save_resume"}
	data["window_size"] = [root.size.x, root.size.y]
	data["capture_format"] = "jpeg"
	data["capture_quality"] = capture_info.get("quality", CAPTURE_JPEG_QUALITY)
	if not is_instance_valid(game): return data
	data["scene"] = SceneUiContract.prologue_scene_id(game.current_room)
	data["room_index"] = game.current_room
	data["dialogue"] = _dialogue_active()
	data["tutorial"] = is_instance_valid(game._tutorial_overlay) and game._tutorial_overlay.is_active()
	data["document"] = String(settings._open_document_id) if settings._document_open else ""
	data["menu"] = settings._is_open
	data["paused"] = paused
	data["qa_busy"] = busy
	data["active_request"] = active_request
	data["active_stage"] = active_stage
	data["window_mode"] = DisplayServer.window_get_mode()
	data["process_frames"] = Engine.get_process_frames()
	data["draw_count"] = draw_count
	var overlay: InterludeOverlay
	if preparation.begins_with(VOYAGE_ENTRY):
		var talk := game.get("talk") as VoyageDialogue
		data["at"] = game.get("at")
		data["done"] = game.get("done").duplicate()
		data["carried"] = Voyage.Places.carried(data.done)
		var stage = game.get("stage")
		data["overlay"] = stage.overlay
		data["menu"] = settings._is_open or stage.overlay == "menu"
		data["hand"] = stage.armed
		data["hover"] = stage.canvas.look_at
		data["inspecting"] = stage.canvas.hint
		data["markers"] = {}
		for id in stage.canvas.hint_points:
			var pin: Vector2 = stage.art_space.to_global(stage.canvas.hint_points[id])
			data.markers[id] = [pin.x,pin.y]
		data["scene"] = "voyage:" + Voyage.screen(data.at, data.done)
		data["room_index"] = Voyage.ENTRIES.keys().find(data.scene.trim_prefix("voyage:"))
		if data.at == "flight":
			var flight = game.get("_flight")
			if is_instance_valid(flight):
				data["flight"] = {"phase": flight.phase, "elapsed": flight.elapsed, "ship_x": flight.ship_x}
		if is_instance_valid(talk):
			data["talk"] = talk.snapshot()
			overlay = talk._overlay
		if is_instance_valid(game._legacy_pickup) and game._legacy_pickup.is_visible_in_tree():
			var pickup := game._legacy_pickup.get_global_transform_with_canvas().origin
			data["legacy_pickup"] = [pickup.x, pickup.y]
	else:
		overlay = game._scene_dialogue_overlay if game._scene_dialogue_overlay.is_active() else game.adventure.presentation_overlay()
	if is_instance_valid(overlay):
		data["dialogue_index"] = overlay._message_index
		data["dialogue_message"] = overlay._messages[overlay._message_index] if overlay.is_active() and overlay._message_index < overlay._messages.size() else {}
	var controls := game.player.controls_enabled if game._arena_active else not game.adventure._input_suspended
	if preparation.begins_with(VOYAGE_ENTRY):
		if data.at == "flight": controls = data.has("flight")
		elif game._legacy_phase == &"pickup_pending": controls = game.player.controls_enabled
	data["controls_available"] = not data.dialogue and not data.tutorial and not settings.is_open() and controls
	data["cyan_outcome"] = String(game._cyan_lesson_outcome)
	data["cyan_phase"] = String(game._cyan_lesson_phase)
	data["player_position"] = [game.player.position.x,game.player.position.y]
	data["player_health"] = game.player.hit_points
	var audio := root.get_node_or_null("Audio") as AudioRuntime
	if audio != null: data["music"] = audio.music_playback_snapshot()
	data["arena_exit_open"] = game._arena_exit_open
	data["pry_bypasses"] = game._pry_bypass_count
	data["pry_selected"] = game.adventure.is_prying_tool_selected()
	data["directional_aim"] = game._directional_aim_active if game._arena_active else game.adventure._directional_aim_active
	var cursor := get_first_node_in_group("phase_cursor") as PhaseCursor
	if cursor != null:
		data["cursor"] = {"compact": cursor._document_cursor_active, "prying": cursor.is_prying_tool_active(), "size": [cursor._visual.size.x, cursor._visual.size.y], "opacity": cursor._visual.modulate.a}
	data["placed_count"] = game.resonance_field.placed_count() if game._arena_active else game.adventure.resonance_field().placed_count()
	if is_instance_valid(game._astarim_boss):
		var boss := game._astarim_boss
		data["boss"] = {"phase":String(boss._pattern_phase), "cycle":boss._pattern_cycle, "beat":boss._combat_metronome.beat(), "position":[boss.position.x,boss.position.y], "health":boss.hit_points, "sources":boss._resonators.size(), "placements":boss._placement_count, "volleys":boss._volleys_fired, "defeated":boss._defeated}
		data["waves"] = game.resonance_field._runtime.waves.size()
	data["items"] = []
	if game.adventure.visible:
		for item in game.adventure.adventure_items():
			var center: Vector2 = item.center_position()
			data["items"].append({"id":String(item.definition.item_id),"state":String(item.state),"center":[center.x,center.y],"visible":item.visible})
	data["equipped"] = []
	for item in game._equipped_resonators(): data["equipped"].append({"id":String(item.resonator_instance_id),"color":item.color_index})
	data["layout"] = progress.snapshot(&"blueprint.layout")
	if game._arena_active:
		data["waves_by_owner"] = {}
		for wave in game.resonance_field._runtime.waves:
			var owner := String(wave.get("owner", "neutral"))
			data["waves_by_owner"][owner] = int(data["waves_by_owner"].get(owner, 0)) + 1
		data["emitter_anchors"] = []
		for source in game.resonance_field._sources:
			if not is_instance_valid(source) or not is_instance_valid(source._sprite): continue
			var anchor: Vector2 = source._sprite.to_global(ResonatorVisualCatalog.anchor_px(source._sprite.texture) - source._sprite.texture.get_size() * 0.5)
			data["emitter_anchors"].append({"id":String(source.resonator_instance.resonator_instance_id),"origin":[source.global_position.x,source.global_position.y],"art_anchor":[anchor.x,anchor.y],"angle":source.front_angle,"error_pixels":anchor.distance_to(source.global_position)})
		data["enemy_targets"] = []
		for state in game._enemy_source_states:
			var target = state.get("node")
			if target is PrologueTrainingTarget:
				data["enemy_targets"].append({"hp":target.hit_points,"active":target.active,"visible":target.visible,"position":[target.position.x,target.position.y]})
	if settings._document_open and settings._open_document_id == &"blueprint":
		data["blueprint_vertices"] = []
		for point in settings._blueprint_vertex_positions(): data["blueprint_vertices"].append([point.x,point.y])
		data["blueprint_cards"] = []
		for card in settings._blueprint_card_entries:
			var center: Vector2 = (card["rect"] as Rect2).get_center()
			data["blueprint_cards"].append({"id":String(card.get("entry",{}).get("instance_id","")),"center":[center.x,center.y]})
	return data

func _reply(id: String, error: String, action_state: String = "not_applicable", attempted_capture: bool = true) -> Dictionary:
	var state := _status()
	var pointer := get_first_node_in_group("phase_cursor") as PhaseCursor
	if pointer != null:
		state["pointer"] = {"focused":pointer._focused,"opened":pointer._opened,
			"side":String(pointer._side),"bearing":pointer._bearing}
	state["last_successful_frame"] = frame_path
	state["frame"] = String(capture_info.get("frame","")) if attempted_capture and error.is_empty() else ""
	return {"id":id,"ok":error.is_empty(),"error":error,"action_state":action_state,"capture":capture_info.duplicate() if attempted_capture else {"attempted":false,"fresh":false,"frame":""},"status":state,"utc_unix":Time.get_unix_time_from_system()}

func _frames(count: int) -> void:
	var deadline := Time.get_ticks_msec()+CAPTURE_TIMEOUT_MSEC
	for index in range(count):
		await process_frame
		if Time.get_ticks_msec() >= deadline: return

func _read(path: String) -> Dictionary:
	var source := FileAccess.get_file_as_string(path)
	if source.is_empty(): return {}
	var parser := JSON.new()
	if parser.parse(source) != OK: return {}
	var data = parser.data
	return data if data is Dictionary else {}

func _write(relative: String, data: Dictionary) -> void:
	var path := directory.path_join(relative)
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null: return
	file.store_string(JSON.stringify(data,"\t"))
	file.close()
	DirAccess.rename_absolute(path+".tmp",path)
