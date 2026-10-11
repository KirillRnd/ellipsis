class_name RahnCrossing
extends Node2D

signal crossing_event(event_id: StringName, payload: Dictionary)

const SNAPSHOT := &"chapter1.rahn_crossing.world"
const ITEM_SCRIPT := preload("res://scripts/adventure/RahnCrossingItem.gd")
const ART_ROOT := "res://assets/chapter1/rahn_crossing/"
const DIALOGUE_PATH := "res://content/rahn_crossing/dialogue.json"
const MOVING_STAGES := ["golden_moving", "gray_moving", "boarding", "other_moving", "disembarking", "crossing_walk"]

@onready var adventure: Adventure = $Adventure
var stage := "initial"
var route := ""
var outcome := ""
var motion_progress := 0.0
var platform_progress := 0.0
var actors_attached := false
var seen_dialogues: Array = []
var event_log: Array = []
var rahn_gone := false
var _pending_dialogue := ""
var _motion_signal_pending := false
var _deck: Node2D
var _continuation: Callable
var _dialogues: Dictionary = {}
var _music: MusicDirector
var _music_snapshot: Dictionary = {}
var _saved_tick := 0.0
var _near_feet := [Vector2(155, 600), Vector2(290, 605)]
var _far_feet := [Vector2(917, 355), Vector2(1033, 397)]
var _board_feet := [Vector2(380, 454), Vector2(485, 436)]
var _actor_pivots := [Vector2(45.9, 207.06), Vector2(47.38, 221.17)]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	adventure.process_mode = Node.PROCESS_MODE_PAUSABLE
	if FileAccess.file_exists(DIALOGUE_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE_PATH))
		if parsed is Dictionary:
			_dialogues = parsed.get("events", parsed)
	adventure.configure_playable_scene(_scene_config(), _equipment())
	adventure.item_event.connect(_on_item_event)
	adventure.playable_dialogue_finished.connect(_dialogue_finished)
	_deck = Node2D.new()
	_deck.name = "MovingDeck"
	adventure.get_node("LayeredSprites").add_child(_deck)
	adventure.item_by_id(&"deck").reparent(_deck, true)
	var saved := _progress().snapshot(SNAPSHOT)
	_setup_music(saved)
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		settings.preserve_document_music = true
		settings.blueprint_layout_changed.connect(_refresh_equipment)
		settings.map_destination_selected.connect(_map_selected)
	if not saved.is_empty():
		stage = String(saved.get("stage", "initial"))
		route = String(saved.get("route", ""))
		outcome = String(saved.get("outcome", ""))
		motion_progress = float(saved.get("motion_progress", 0.0))
		platform_progress = float(saved.get("platform_progress", 0.0))
		actors_attached = bool(saved.get("actors_attached", false))
		seen_dialogues = saved.get("seen_dialogues", []).duplicate()
		rahn_gone = bool(saved.get("rahn_gone", false))
		_pending_dialogue = String(saved.get("pending_dialogue", ""))
		_motion_signal_pending = bool(saved.get("motion_signal_pending", false))
		if actors_attached:
			_attach_actors()
		_emit(&"crossing.reenter")
		_resume_dialogue()
	else:
		_progress().set_session_location(&"rahn_crossing", &"near_bank", &"rahn_crossing")
		_event(&"crossing.enter", _finish_introduction)
	_update_geometry()
	_store()
	if stage == "departed" and settings != null:
		settings.open_map.call_deferred()


func _exit_tree() -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		settings.preserve_document_music = false


func _refresh_equipment(_vertices: Array[StringName]) -> void:
	adventure.set_equipped_resonators(_equipment())


func _map_selected(destination_id: StringName, _destination: Dictionary) -> void:
	if destination_id == &"violet_arrival":
		_emit(&"crossing.reenter")


func _setup_music(saved: Dictionary) -> void:
	_music = get_node_or_null("/root/Audio/MusicDirector") as MusicDirector
	if _music == null:
		return
	var cue := MusicCue.new()
	cue.cue_id = &"rahn_i.continuous"
	cue.stream = load("res://assets/audio/music/rahn_crossing/murex_and_cedar.wav")
	cue.volume_db = -6.6
	cue.fade_seconds = 1.5
	cue.loop_enabled = false
	_music.register_runtime_cue(cue)
	_music_snapshot = saved.get("music", {}).duplicate()
	if saved.is_empty():
		_music.play_cue(cue.cue_id)
	elif String(saved.get("stage", "")) == "departed":
		_music.stop_music(0.0)
	elif not _music_snapshot.is_empty():
		_music.restore_playback(_music_snapshot)
	else:
		_music.stop_music(0.0)


func _process(delta: float) -> void:
	_saved_tick += delta
	if adventure._input_suspended or get_tree().paused:
		if _saved_tick >= 0.25:
			_saved_tick = 0.0
			_store(false)
		return
	if stage in MOVING_STAGES:
		if _motion_signal_pending:
			_motion_signal_pending = false
			_emit(&"crossing.motion_started")
		motion_progress = minf(1.0, motion_progress + delta / _duration())
		if stage in ["golden_moving", "gray_moving"]:
			platform_progress = motion_progress * 0.5
		elif stage == "other_moving":
			platform_progress = motion_progress
		_update_geometry()
		if motion_progress >= 1.0:
			_motion_finished()
	if _saved_tick >= 0.25:
		_saved_tick = 0.0
		_store(false)


func _scene_config() -> Dictionary:
	# ART01 coordinates are provisional until ART03's production package lands.
	var items: Array = []
	items.append(_item("guides", Rect2(531, 365, 380, 70), "guides", 1, false))
	items.append(_item("stops", Rect2(427, 437, 220, 85), "brace", 2))
	items.append(_item("deck", Rect2(230, 367, 430, 144), "platform", 3))
	items.append(_item("drive", Rect2(405, 278, 155, 124), "drive", 4))
	items.append(_item("clutch", Rect2(486, 357, 96, 68), "clamp_base", 5))
	items.append(_item("haul", Rect2(260, 259, 95, 63), "", 6))
	items.append(_item("far_landing", Rect2(780, 384, 158, 133), "", 0))
	items.append(_item("road", Rect2(937, 452, 142, 114), "", 0))
	items.append(_item("colorless", Rect2(109.1, 392.94, 90, 210), "colorless", 7, false))
	items.append(_item("rahn", Rect2(242.62, 383.83, 103, 225), "rahn", 8))
	return {"id": "rahn_crossing", "ui_id": "Переправа", "title": "Переправа", "background": load(ART_ROOT + "environment_1280x720.png"), "items": items}


func _item(id: String, rect: Rect2, texture_name: String, depth: int, enabled: bool = true) -> Dictionary:
	var labels := {"guides": "Направляющие", "stops": "Упоры", "deck": "Настил", "drive": "Привод", "clutch": "Муфта", "haul": "Ручная тяга", "far_landing": "Дальний берег", "road": "Дорога", "colorless": "Бесцветный", "rahn": "Рахн"}
	if id == "rahn": labels[id] = "Незнакомец"
	return {"id": id, "label": labels.get(id, id), "rect": rect, "z": depth, "runtime_script": ITEM_SCRIPT,
		"texture": load(ART_ROOT + texture_name + ".png") if not texture_name.is_empty() else null,
		"enabled": enabled, "persistent": false, "kind": "door" if texture_name.is_empty() else "object",
		"dialogue_actor_id": id if id in ["colorless", "rahn"] else ""}


func _on_item_event(event_id: StringName, item_id: StringName, payload: Dictionary) -> void:
	if event_id != &"crossing.object" or stage in MOVING_STAGES:
		return
	var action := String(payload.get("action", "inspect"))
	if not outcome.is_empty():
		if item_id == &"road":
			_depart()
		else:
			_inspect_resolved(item_id)
		return
	if item_id == &"drive" and action == "resonance" and stage in ["initial", "manual_ready"]:
		route = "golden"
		_start_motion("golden_moving", &"golden.drive_restored")
	elif item_id == &"clutch" and action == "pry" and stage in ["initial", "manual_ready"]:
		route = "gray"
		_start_motion("gray_moving", &"gray.clutch_released")
	elif item_id == &"stops" and action == "inspect" and stage == "gray_fixing":
		_start_motion("crossing_walk", &"gray.stops_fixed")
	elif item_id == &"haul" and action == "inspect":
		if stage == "initial":
			route = "other"
			stage = "manual_ready"
			_event(&"other.drive_disengaged")
		elif stage == "boarded":
			_start_motion("other_moving", &"crossing.motion_started")
	elif item_id == &"deck" and action == "inspect" and stage == "manual_ready":
		_start_motion("boarding", &"other.boarding")
	elif item_id == &"far_landing" and action == "inspect" and stage == "landed":
		_start_motion("disembarking", &"other.disembarking")
	else:
		_inspect(item_id)
	_store()


func _start_motion(next_stage: String, event_id: StringName) -> void:
	stage = next_stage
	motion_progress = 0.0
	_motion_signal_pending = next_stage in ["golden_moving", "gray_moving", "other_moving"]
	if event_id != &"crossing.motion_started":
		_event(event_id)
	_store()


func _duration() -> float:
	match stage:
		"boarding": return 1.4
		"disembarking": return 1.5
		"crossing_walk": return 3.0
		"other_moving": return 4.0
	return 5.0


func _motion_finished() -> void:
	match stage:
		"golden_moving": _start_motion("crossing_walk", &"golden.bridge_ready")
		"gray_moving":
			stage = "gray_fixing"
			_event(&"stage.gray_fixing")
		"boarding":
			actors_attached = true
			_attach_actors()
			stage = "boarded"
			_event(&"other.boarded")
		"other_moving":
			stage = "landed"
			_event(&"other.landed")
		"disembarking", "crossing_walk": _resolve()
	_update_geometry()
	_store()


func _attach_actors() -> void:
	for id in [&"colorless", &"rahn"]:
		adventure.item_by_id(id).reparent(_deck, true)


func _update_geometry() -> void:
	_deck.position = Vector2(420.0 * platform_progress, 0)
	for index in range(2):
		var actor := adventure.item_by_id(&"colorless" if index == 0 else &"rahn")
		var feet: Vector2 = _near_feet[index]
		if not outcome.is_empty():
			feet = _far_feet[index]
		elif stage == "boarding":
			feet = _near_feet[index].lerp(_board_feet[index], motion_progress)
		elif stage in ["boarded", "other_moving", "landed"]:
			feet = _board_feet[index] + _deck.position
		elif stage == "disembarking":
			feet = (_board_feet[index] + _deck.position).lerp(_far_feet[index], motion_progress)
		elif stage == "crossing_walk":
			feet = _near_feet[index].lerp(_far_feet[index], motion_progress)
		actor.global_position = feet - _actor_pivots[index]
	adventure.item_by_id(&"haul").position = Vector2(260, 259) if not actors_attached else _deck.position + Vector2(340, 410)
	adventure.item_by_id(&"road").set_interaction_enabled(not outcome.is_empty() and rahn_gone)
	if not adventure.is_playable_dialogue_active():
		adventure.item_by_id(&"rahn").visible = not rahn_gone
	adventure.item_by_id(&"drive").set_state(&"restored" if route == "golden" else &"inactive")
	adventure.item_by_id(&"clutch").set_state(&"released" if route == "gray" else &"engaged")
	adventure.item_by_id(&"stops").set_state(&"fixed" if route == "gray" and stage in ["crossing_walk", "resolved", "departed"] else &"idle")
	adventure.item_by_id(&"far_landing").set_interaction_enabled(stage == "landed")


func _resolve() -> void:
	outcome = route
	stage = "resolved"
	actors_attached = false
	for id in [&"colorless", &"rahn"]:
		adventure.item_by_id(id).reparent(adventure.get_node("LayeredSprites"), true)
	ChapterOneJournal.resolve(_progress(), &"rahn_crossing", StringName(route))
	_update_geometry()
	_store()
	_emit(&"crossing.resolved")
	_event(StringName(route + ".after"), _farewell)


func _farewell() -> void:
	_event(&"crossing.farewell", _finish_farewell)


func _finish_farewell() -> void:
	rahn_gone = true
	_update_geometry()
	_store()


func _finish_introduction() -> void:
	adventure.item_by_id(&"rahn").definition.label = "Рахн"
	_store()


func _resume_dialogue() -> void:
	if not _pending_dialogue.is_empty():
		var event_id := StringName(_pending_dialogue)
		var next := Callable()
		if String(event_id).ends_with(".after"): next = _farewell
		elif event_id == &"crossing.farewell": next = _finish_farewell
		elif event_id == &"crossing.enter": next = _finish_introduction
		_event(event_id, next)
	elif not outcome.is_empty() and not rahn_gone:
		_event(StringName(route + ".after"), _farewell)
	elif seen_dialogues.has("crossing.enter"):
		_finish_introduction()


func _inspect(item_id: StringName) -> void:
	var block := "inspect." + String(item_id)
	if item_id == &"rahn":
		if stage in ["manual_ready", "gray_fixing"]:
			block += "." + stage
		elif seen_dialogues.has(block):
			block = "question.ruler" if not seen_dialogues.has("question.ruler") else "question.road"
	elif item_id == &"drive" and seen_dialogues.has(block):
		block += ".repeat"
	_event(StringName(block))


func _inspect_resolved(item_id: StringName) -> void:
	if item_id == &"drive" and route == "golden":
		_event(&"inspect.drive.resolved")
	elif item_id == &"stops" and route == "gray":
		_event(&"inspect.stops.resolved")
	elif item_id == &"deck" and route == "other":
		_event(&"inspect.deck.resolved_other")
	elif item_id == &"drive":
		adventure._set_status("Привод не работает.")
	elif item_id == &"deck":
		adventure._set_status("Переход открыт.")


func _depart() -> void:
	stage = "departed"
	_progress().set_session_location(&"violet_arrival", &"crossing_road", &"rahn_crossing")
	_store()
	_emit(&"crossing.depart")
	if _music != null:
		_music.stop_music(0.8)
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		settings.open_map()


func _event(event_id: StringName, continuation: Callable = Callable()) -> void:
	_emit(event_id)
	var messages: Array = _dialogues.get(String(event_id), [])
	if messages.is_empty() or seen_dialogues.has(String(event_id)):
		if continuation.is_valid():
			continuation.call()
		return
	_pending_dialogue = String(event_id)
	_continuation = continuation
	_store()
	var settings := get_node_or_null("/root/Settings")
	adventure.show_playable_dialogue({"messages": messages, "left": InterludeCatalog.COLORLESS, "right": InterludeCatalog.RAHN, "actors": ["colorless", "rahn"]}, settings.current_language if settings != null else "ru")


func _emit(event_id: StringName) -> void:
	var payload := {"route": route, "stage": stage, "outcome": outcome}
	event_log.append({"event": String(event_id), "payload": payload.duplicate()})
	crossing_event.emit(event_id, payload)


func _dialogue_finished() -> void:
	if not _pending_dialogue.is_empty():
		seen_dialogues.append(_pending_dialogue)
	_pending_dialogue = ""
	var next := _continuation
	_continuation = Callable()
	if next.is_valid():
		next.call()
	_store()


func _store(commit: bool = true) -> void:
	if _music != null:
		var current := _music.playback_snapshot()
		if current.get("cue", "") == "rahn_i.continuous":
			_music_snapshot = current
	_progress().set_snapshot(SNAPSHOT, {"stage": stage, "route": route, "outcome": outcome,
		"motion_progress": motion_progress, "platform_progress": platform_progress,
		"actors_attached": actors_attached, "seen_dialogues": seen_dialogues.duplicate(), "music": _music_snapshot.duplicate(),
		"rahn_gone": rahn_gone, "pending_dialogue": _pending_dialogue, "motion_signal_pending": _motion_signal_pending})
	if commit:
		_progress().commit_scene()


func _equipment() -> Array[ResonatorInstance]:
	var result: Array[ResonatorInstance] = []
	var entries: Array = _progress().snapshot(&"player.resonators").get("equipped", [])
	var vertices: Array = _progress().snapshot(&"blueprint.layout").get("vertex_instance_ids", [])
	var by_id: Dictionary = {}
	for entry in entries:
		var instance := ResonatorInstance.new(StringName(entry.get("resonator_instance_id", entry.get("instance_id", ""))), int(entry.get("color_index", 0)), StringName(entry.get("visual_variant_id", "standard")))
		by_id[String(instance.resonator_instance_id)] = instance
	for id in vertices:
		if by_id.has(String(id)):
			result.append(by_id[String(id)])
	for instance in by_id.values():
		if not result.has(instance):
			result.append(instance)
	return result


func _progress() -> ProgressState:
	return get_node("/root/Progress") as ProgressState
