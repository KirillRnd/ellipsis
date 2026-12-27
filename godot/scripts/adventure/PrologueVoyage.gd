extends "res://scripts/adventure/PrologueVoyageBattles.gd"
## The route is saved independently of the numeric indices used by the inherited
## combat scenes. New profiles never enter a colour-specific legacy lesson.
const Places := preload("res://scripts/adventure/PrologueVoyagePlaces.gd")
const Conversation := preload("res://scripts/adventure/PrologueVoyageDialogue.gd")
const Flight := preload("res://scripts/adventure/PrologueFlight.gd")
const Effects := preload("res://scripts/adventure/PrologueVoyageEffects.gd")
const Stage := preload("res://scripts/adventure/VoyageStage.gd")
const SNAP := &"prologue.voyage"
const F_IDS := [&"voyage-f1", &"voyage-f2", &"voyage-f3"]
const TAKES := ["first","second","third"]
const RING_SECONDS := .88
const BATTLES := ["a1","a2","a3","duel"]
const MILESTONES := ["intro","first","left","a1","cargo","a2","sail","a3","test","oath","won","replace","course","fly"]

var at := "home"
var done := {}
var talk := Conversation.new()
var places := Places.new()
var effects := Effects.new()
var stage := Stage.new()
var _flight: Flight
var _segment := 0
var _resume: Dictionary = {}
var _last_line: Dictionary = {}
var _pending := ""
var _demonstrating := false
var _volley := {}
var _fading := 0.0
var _after := ""
var _restore_once := true
var _previous_document_music := false
@onready var _menu := get_node("/root/Settings") as SettingsMenu
@onready var _ui := get_node("/root/SceneUI") as SceneUiRuntime

func _ready() -> void:
	# Documents are part of the current scene, including the empty ground’s silence.
	_previous_document_music = _menu.preserve_document_music
	_menu.preserve_document_music = true
	add_child(talk)
	talk.finished.connect(_said)
	talk.topic_finished.connect(func(i:int): done["topic%d"%i] = true)
	voyage_duel_won.connect(_duel_won)
	voyage_crossbar_found.connect(_on_voyage_crossbar_found)
	voyage_retreat.connect(_go.bind("camp"))
	var field := adventure.resonance_field()
	field.physical_pairs = true
	field.wave_contact.connect(_wave)
	field.resonance_contact.connect(_arc)
	field.volley_fired.connect(_fired)
	effects.host = self
	super._ready()

func _voyage_part_taken() -> bool:
	return done.has("part")

func _voyage_has_crossbar() -> bool:
	return done.has("crossbar")

func _on_voyage_crossbar_found() -> void:
	done.crossbar = true
	done.find_pending = true
	_checkpoint()

func _frame_gameplay() -> void:
	super._frame_gameplay()
	# The inherited scene keeps its original arena and physical Adventure
	# field. Mount that field on the same painted stage as the chapter.
	add_child(stage)
	stage.setup(self)
	move_child($PhaseCursor, -1)

func _build_resonator_sets() -> void:
	super._build_resonator_sets()
	training_resonators.clear()
	for i in F_IDS.size():
		training_resonators.append(ResonatorInstance.new(F_IDS[i],0,ResonatorVisualCatalog.TRAINING_VARIANTS[i],
			ResonatorInstance.OwnershipState.BLUEPRINT,{"training_violet":true}))

func _available_blueprint_resonators() -> Array[ResonatorInstance]:
	if done.has("bundle"): return permanent_resonators
	var list: Array[ResonatorInstance] = []
	for i in 3:
		if done.has(TAKES[i]): list.append(training_resonators[i])
	return list

func _equipped_resonators() -> Array[ResonatorInstance]:
	var equipped: Array[ResonatorInstance] = []
	var owned := _available_blueprint_resonators()
	for slot in _menu.blueprint_vertex_ids():
		for unit in owned:
			if unit.resonator_instance_id == slot and unit not in equipped: equipped.append(unit)
	return equipped

func _restore_progress() -> void:
	var saved := _progress().snapshot(SNAP)
	at = saved.get("at","home")
	done = saved.get("done",{}).duplicate()
	stage.board.devices = saved.get("devices",{}).duplicate(true)
	# Older saves used a close-up. Its field has different coordinates.
	stage.board.devices.erase("voyage_boom")
	stage.board.devices.erase("voyage_winch")
	if at=="winch": at = "ship"
	# Pre-windlass saves with a raised sail have already taken up the slack.
	if done.has("sail"): done.taut = true
	if done.has("rip"):
		# Retire the brake without sending an old save back for a crank.
		done.erase("rip")
		done.handle = true
		done.turn = true
	if at=="boom": at = "camp"
	if done.has("cargo") or (saved.get("at")=="boom" and done.has("a1")):
		done.hung = true
	# A carried net in an older save is now waiting on the deck below the hook.
	done.erase("bundle_sail")
	_resume = saved.get("dialogue",{})
	_pending = saved.get("fitting","")
	_segment = saved.get("segment",0)
	_legacy_death_position = saved.get("death", Vector2(640,240))
	_legacy_player_position = saved.get("player", Vector2(640,560))
	for i in 3:
		if at == BATTLES[i] and _progress().story_flag(StringName("voyage.cleared.%d"%(i+1))):
			_finish_trial(at)
			at = "camp"
	if done.has("a1") and not done.has("second"):
		done.second = true
		done.gift_pending = true
	if _resume.get("kind")=="crane": done.gift_pending = true
	if _resume.get("kind","") in ["talk","crane","exam"]: _resume.advice = _lesson()
	if done.has("second") and not done.has("cargo") and not done.has("gift_pending") and _pending.is_empty():
		var slots: Array = _menu.blueprint_vertex_ids()
		if F_IDS[1] not in slots and at=="camp": _pending = "second"
	if _progress().is_tutorial_completed(&"prologue.voyage.bag"): done.erase("bag_lesson")
	# Saves made before the debris lesson may already have the tool and the third instrument.
	if done.has("third") or done.has("a3"): done.crossbar = true
	if at=="a3" and done.has("crossbar") and not done.has("third"): done.find_pending = true
	violet_legacy_acquired = done.has("bundle")
	legacy_acquired = done.has("course")
	if done.has("first"): _progress().unlock_blueprint()
	# Saves from before course selection moved to the filled sail.
	if at == "duel" and done.has("replace"):
		at = "solo"
		_resume.clear()
	if at == "duel" and _resume.get("kind") == "legacy": _resume.clear()
	if done.has("course") or done.has("map_prompted"): _progress().unlock_map()
	if done.has("course"):
		_first_map_phase = &"selection_accepted"
		_first_map_destination = &"rahn_crossing"

func _save_progress() -> void:
	var p := _progress()
	p.set_snapshot(SNAP,{"at":at, "done":done, "devices":stage.board.devices, "fitting":_pending, "segment":_segment,
		"dialogue":talk.snapshot(), "death":_legacy_death_position, "player":_legacy_player_position})
	p.set_snapshot(&"blueprint.resonators", _resonator_snapshot(_available_blueprint_resonators()))
	p.set_progress_value(&"prologue.room", current_room)
	p.set_progress_value(&"prologue.layout_version", 4)
	if not completed:
		p.set_session_location(&"prologue", StringName(at), StringName(at))
		p.set_completion_units(mini(13,MILESTONES.filter(func(id):return done.has(id)).size()))

func _checkpoint() -> Error:
	_save_progress()
	return _progress().commit_scene()

func _show_room(_index: int, _save: bool = true) -> void:
	if _restore_once:
		_restore_once = false
		_go(at)
		return
	if at in ["a1","a2","a3"] and _arena_exit_open:
		_finish_trial(at)
		_go("camp")

# Victory is saved before the last shield finishes falling. A reload during
# that animation must give the same welcome as walking back to the platform.
func _finish_trial(trial: String) -> void:
	done[trial] = true
	match trial:
		"a1":
			done.second = true
			done.gift_pending = true
		"a2": done.winch_pending = true
		"a3": done.find_pending = true

func _go(next: String) -> void:
	var from := at
	at = next
	_volley.clear()
	_demonstrating = false
	_fading = 0.0
	_after = ""
	stage.deactivate(next in ["camp","table","ship","home"] and from in ["camp","table","ship","home"])
	player.controls_enabled = false
	_arena_active = false
	_arena_exit_open = false
	_exit_gate.set_passage_active(false)
	_arena_hud_layer.hide()
	_ui.clear_boss_health()
	_ui.clear_focus_context()
	_legacy_phase = &""
	_clear_arena_entities()
	resonance_field.clear_field()
	adventure.leave_playable_scene()
	adventure.hide()
	arena.hide()
	_menu.set_chapter_navigation(false)
	if at in BATTLES:
		_menu.set_chapter_navigation(true,false,false,false)
		var number := BATTLES.find(at)+1
		current_room = BATTLE_ROOMS[number-1]
		if done.has("won"): _aftermath()
		else: voyage_begin_battle(number)
	elif at == "flight":
		_launch()
	else:
		_show_place()
		if not _resume.is_empty(): _speak(_resume.kind,_resume)
		elif at == "solo" and done.has("solo") and not done.has("course"):
			if done.has("map_prompted"): _open_first_map.call_deferred()
			else: _speak("map")
		elif not done.has("intro"): _speak("intro")
		elif done.has("oath") and at == "ship": _speak("oath")
		elif _pending != "": _fit.call_deferred(_pending)
		elif at=="camp" and done.has("gift_pending"):
			_delay("gift",.73)
		elif at=="camp" and Places.released(done) and not done.has("a1") and not done.has("briefed"):
			_speak("exam",{"broken":done.has("break"),"advice":_lesson()})
		elif at=="camp" and done.has("delivery_pending"):
			_speak("delivery")
		elif at=="camp" and done.has("winch_pending"):
			_speak("winch")
		elif at=="ship" and done.has("search_pending"):
			_speak("scavenge")
		elif at=="camp" and done.has("a3") and done.has("find_pending"):
			_speak("found")
		elif at=="camp" and done.has("a3") and not done.has("third"):
			_say("Где там мой Фиолетовый? Ага, у перил.","Where’s my Violet? Ah, by the rail.")
		elif at=="camp" and done.has("sail") and not done.has("a3"):
			_say("Вон сколько всего летит! Из круга получше видно.","Look at all that! I’ll get a better view from the ring.")
		elif at=="ship" and done.has("a3") and not done.has("third"):
			_say("Чуть не забыл! Фиолетовый у перил так и остался на площадке.","Nearly forgot! I left the Violet by the far rail on the training ground.")
		elif at=="ship" and done.has("a3") and not done.has("test"): _demonstrate()
		elif at=="ship" and done.has("sail") and not done.has("a3"):
			_say("Схожу на площадку, пока всё мимо не пролетело.","I’d better get to the training ground before it all flies past.")
		elif at=="ship" and done.has("departure_pending"):
			done.erase("departure_pending")
			_speak("talk", {"depart":true, "page":"ready"})
		elif at=="solo" and from=="duel":
			_speak("legacy")
		elif at=="camp" and not Places.released(done) and not done.has("camp_hint"):
			done.camp_hint = true
			if done.has("first"):
				_say("Вот оно, на левой арке. Поставлю Фиолетовый поближе к стеклу и дам залп.","There it is, on the left arch. I’ll place my Violet nearby and fire.")
			else:
				_say("А свой Фиолетовый я так и оставил на столе у учителя.","And I left my Violet on the teacher’s table.")
	_resume = {}
	_offer_lesson()
	_checkpoint()
	room_changed.emit(current_room)

func _offer_lesson() -> void:
	if talk.active() or _fading>0 or _pending != "" or _menu.is_open() or _tutorial_overlay.is_active(): return
	var card := PrologueTutorialCatalog.for_voyage(at,done)
	if card.is_empty() or _progress().is_tutorial_completed(StringName(card.id)): return
	if card.diagram=="voyage_bag" and stage.bag_pickup and stage.bag_pickup.is_running():
		stage.bag_lesson_pending = true
		return
	_tutorial_overlay.show_card(card,_language())

func _on_tutorial_finished(tutorial_id: String) -> void:
	super._on_tutorial_finished(tutorial_id)
	if tutorial_id == &"prologue.voyage.bag":
		done.erase("bag_lesson")
		_offer_lesson.call_deferred()
	# The arena polls the held button even when the overlay consumed the press.
	_volley_was_down = false
	_volley_requires_release = Input.is_action_pressed(&"resonator_volley")
	_checkpoint()

func _show_place() -> void:
	current_room = ROOM_EPILOGUE if at == "solo" else ROOM_ASTARIM
	var config := places.make(at,done,_language()=="en")
	config.ui_id = "Море обломков" if _language()=="ru" else "Sea of Debris"
	config.tools_available = done.has("first")
	config.crossbar_available = _voyage_has_crossbar()
	stage.enter(config,_equipped_resonators())
	if _audio:
		var cue := &"prologue.sea_of_debris.salt_whitened_memory"
		if at in ["home","table"]:
			cue = &"prologue.mood.evening_blue"
			if done.has("a3"):
				cue = &"voyage.empty_house"
				_quiet_house(cue)
		elif at=="camp" and done.has("a3"):
			_audio.stop_music(1.4)
			return
		elif at=="ship": cue = &"prologue.mood.salt_and_stone"
		elif at=="solo": cue = _last_tide(true)
		_audio.play_music(cue,1.0)

# The two sections belong to different actions. Waiting on the Blueprint
# must never start the departure rhythm, even after several minutes.
func _last_tide(departing: bool) -> StringName:
	var cue := &"voyage.setting_sail" if departing else &"voyage.loss"
	var director := _audio.get_node("MusicDirector") as MusicDirector
	if not director.has_cue(cue):
		var part := preload("res://audio/music/prologue/mood_last_tide.tres").duplicate() as MusicCue
		part.cue_id = cue
		part.start_position_seconds = 222.0 if departing else 0.0
		part.end_position_seconds = 286.0 if departing else 47.0
		part.loop_start_seconds = 222.0 if departing else 7.0
		part.loop_crossfade_seconds = 2.0
		director.register_runtime_cue(part)
	return cue

func _quiet_house(cue:StringName) -> void:
	var director := _audio.get_node("MusicDirector") as MusicDirector
	if not director.has_cue(cue):
		var fragment := preload("res://audio/music/prologue/mood_evening_blue.tres").duplicate() as MusicCue
		fragment.cue_id = cue
		fragment.volume_db = -13.0
		fragment.start_position_seconds = 1.55
		fragment.end_position_seconds = 43.03
		fragment.loop_start_seconds = 1.55
		fragment.loop_crossfade_seconds = 1.3
		director.register_runtime_cue(fragment)
	if at=="home" and _audio.current_music_cue_id()!=cue: _audio.play_material("wood")

func _process(delta: float) -> void:
	if stage.overlay=="menu": return
	if talk.active():
		var snap := talk.snapshot()
		if snap != _last_line:
			_last_line = snap
			_checkpoint()
		return
	if _fading > 0:
		_fading -= delta
		if _after == "pry":
			stage.plate.pry(1.0-_fading/.87)
			if _fading<=0: _take("third")
			return
		if _after=="catch":
			stage.plate.catch_net(1.0-_fading/Places.Crane.CATCH_TIME)
			if _fading<=0.0:
				if _audio: _audio.play_material("latch")
				_go("camp")
			return
		if _after=="lower":
			var cloth := adventure.item_by_id(&"cloth") as Places.Spot
			if is_instance_valid(cloth):
				cloth.drop = smoothstep(.08,.51,.56-_fading)
				cloth.queue_redraw()
			if _fading<=0: _go("camp")
			return
		if _after=="gift":
			if _fading<=0:
				_after = ""
				_speak("crane",{"advice":_lesson()})
			return
		if _after == "ring":
			stage.plate.raise_targets(1.0 - _fading / RING_SECONDS)
			if _fading <= 0.0:
				_after = ""
				stage._update_modal()
				_offer_lesson()
			return
		if _fading <= 0:
			if _after=="winch":
				_after = ""
				_finish_crank()
			elif _after=="demo":
				adventure.resonance_field().fire_volley(false,0,true)
				_delay("together",0.8)
			elif _after=="together":
				done.helm_demo = true
				_checkpoint()
				_demonstrating = false
				adventure.set_input_suspended(false)
				_say("Его Фиолетовый у штурвала. Поставлю два у носа и выстрелим вместе.","His Violet’s at the helm. I’ll place two at the bow and we’ll fire together.")
			elif _after=="map":
				_after = ""
				_speak("map")
			else: _go(_after)
		return
	if _arena_active or _legacy_phase == &"pickup_pending": super._process(delta)

func _delay(next:String, seconds:float) -> void:
	_after = next
	_fading = seconds
	adventure.set_input_suspended(true)
	stage._update_modal()

func _say(ru:String, en:String) -> void:
	var line := en if _language()=="en" else ru
	if stage.hud_active(): stage.tell(line)
	else: _ui.show_feedback(line, 4.8)

func _speak(kind:String, context:Dictionary={}) -> void:
	if stage.overlay!="": stage.close_page()
	player.controls_enabled = false
	adventure.set_input_suspended(true)
	var teacher := adventure.item_by_id(&"astarim")
	if is_instance_valid(teacher): teacher.hide()
	if kind in ["exam","delivery"]: stage.plate.raise_targets(0.0)
	if kind=="oath" and _audio: _audio.play_music(&"prologue.mood.salt_and_still_water", 1.4)
	talk.begin(kind,context)
	stage._update_modal()
	_checkpoint()

func _said(result:String) -> void:
	match result:
		"crane":
			done.erase("gift_pending")
			_pending = "second"
			if _audio: _audio.play_material("pin")
			# The Blueprint covers the change of station to the ship.
			_go("camp")
			return
		"found":
			done.erase("find_pending")
			_go("camp")
			return
		"intro","talk","exam","delivery","scavenge","winch":
			if result=="winch": done.erase("winch_pending")
			if result=="scavenge": done.erase("search_pending")
			if result=="delivery": done.erase("delivery_pending")
			done.intro = true
			if result=="exam": done.briefed = true
			adventure.set_input_suspended(false)
			var actor := adventure.item_by_id(&"astarim")
			if is_instance_valid(actor): actor.show()
			if result in ["exam","delivery"]: _delay("ring", RING_SECONDS)
			if at=="ship" and done.has("a3") and done.has("third") and not done.has("test") and not is_instance_valid(adventure.resonance_field()._ally):
				_demonstrate()
		"depart":
			done.oath = true
			_speak("oath")
		"oath": _go("duel")
		"loss":
			done.loss = true
			_enable_pickup()
		"legacy": adventure.set_input_suspended(false)
		"map":
			done.map_prompted = true
			_open_first_map.call_deferred()
	if result=="intro": _offer_lesson()
	_checkpoint()

func _play_defeat_music() -> void:
	if _audio: _audio.play_music(_last_tide(false), 1.2)

func _duel_won() -> void:
	done.won = true
	_progress().set_story_flag(&"prologue.astarim_dead")
	_show_pickup_hud()
	_legacy_phase = &"loss"
	_speak("loss")

func _aftermath() -> void:
	_play_defeat_music()
	_legacy_phase = &"pickup_pending"
	_show_legacy_pickup_arena()
	player.controls_enabled = false
	if done.has("bundle"):
		_ui.configure(SceneUiContract.SceneType.ADVENTURE,"П–03","Корабль" if _language()=="ru" else "Ship")
		_legacy_phase = &"received"
		if is_instance_valid(_legacy_pickup): _legacy_pickup.hide()
	else:
		_show_pickup_hud()
	if not _resume.is_empty(): _speak(_resume.kind,_resume)
	elif done.has("bundle"): _fit.call_deferred("bundle")
	elif done.has("loss"): _enable_pickup()
	else: _speak("loss")

func _enable_pickup() -> void:
	_legacy_phase = &"pickup_pending"
	_legacy_pickup_armed = false
	player.controls_enabled = true
	player.crossbar_enabled = false
	_spawn_legacy_pickup()

func _update_legacy_pickup() -> void:
	if not player.controls_enabled or _legacy_pickup_collected or _menu._document_open: return
	var close := _legacy_player_position.distance_to(_legacy_death_position) < 44.0
	var near := player.global_position.distance_to(_legacy_death_position) < 44.0
	if not near:
		_legacy_pickup_armed = true
		return
	if close and not _legacy_pickup_armed and player.global_position.distance_to(_legacy_player_position) < 1.0: return
	_legacy_pickup_collected = true
	_legacy_pickup.hide()
	_arena_hud_layer.hide()
	_ui.configure(SceneUiContract.SceneType.ADVENTURE,"П–03","Корабль" if _language()=="ru" else "Ship")
	_receive_violet_legacy()
	done.bundle = true
	_legacy_phase = &"received"
	_fit("bundle")

func _on_first_map_destination_selected(destination_id: StringName, _destination: Dictionary) -> void:
	if at!="solo" or not done.has("solo") or _first_map_phase!=&"map_open": return
	if done.has("course") or destination_id!=&"rahn_crossing": return
	done.course = true
	_first_map_destination = destination_id
	_first_map_phase = &"selection_accepted"
	_acquire_astarim_legacy(false, false)
	_menu.require_first_map_destination(false)
	_menu.close_document()
	_go("flight")

func _take(which:String) -> void:
	if done.has(which): return
	if which in Places.PARTS and not _progress().is_tutorial_completed(&"prologue.voyage.bag"):
		done.bag_lesson = which
		stage.first_bag_pickup(which)
	done[which] = true
	if _audio: _audio.play_material("weight" if which=="part" else "pin")
	if which in TAKES:
		_menu.unlock_blueprint()
		_pending = which
	_go(at)

func _fit(which:String) -> void:
	if _menu._document_open: return
	var required: Array[StringName] = []
	if which=="bundle":
		for unit in permanent_resonators: required.append(unit.resonator_instance_id)
	else:
		for i in TAKES.size():
			if done.has(TAKES[i]): required.append(F_IDS[i])
	_pending = which
	_checkpoint()
	_menu.require_blueprint_instances(required)
	_menu.open_blueprint()

func _on_interface_document_closed(document_id:StringName) -> void:
	if stage.overlay in ["map","plan"]: stage.close_page()
	if document_id != &"blueprint": return
	var fitting := _pending
	_pending = ""
	if fitting=="bundle" and _equipped_resonators().size()==3:
		done.replace = true
		_go("solo")
	elif at in Places.NAMES and stage.waves.instruments != _equipped_resonators():
		var companion := adventure.resonance_field()._ally
		var active_helm := is_instance_valid(companion)
		var anchor := companion.position if active_helm else Vector2.ZERO
		_show_place()
		if active_helm: adventure.resonance_field().place_ally(permanent_resonators[0],anchor)
	if fitting=="third":
		# The cursor moved during the blueprint drag while the deck was paused.
		stage.pointer = stage.art_space.to_local(adventure.field_cursor().get_world_position())
		_say("Вот и третий. И немножко помоста. Теперь на корабль!","That’s three. And a little bit of the platform. Back aboard!")
	if fitting in ["first","second","third"]: _offer_lesson()
	_checkpoint()

func _on_blueprint_layout_changed(_ids:Array[StringName]) -> void:
	if _arena_active: _selected_slot = 0
	_checkpoint()

func _on_debug_scene_navigation_requested(_direction:int) -> void:
	# Voyage scenes have no linear predecessor. Use the developer room presets.
	pass

func _lesson() -> String:
	if not Places.released(done): return "sail" if done.has("first") else "desk"
	if not done.has("first"): return "forgot"
	if not done.has("a1"): return "trial"
	if not done.has("cargo"): return "crane" if done.has("hung") else "hang"
	# The winch can already be assembled during the second trial's preparation.
	if not done.has("a2"): return "trial2" if done.has("part") else "cargo"
	if not done.has("sail"):
		if not done.has("part"): return "pickup"
		if not done.has("mount"): return "mount"
		if not done.has("fix"): return "fix" if done.has("pin") else "find_pin"
		if not done.has("turn"):
			return "turn" if done.has("handle") else "find_handle"
		if not done.has("taut"): return "wind"
		return "hoist"
	if not done.has("a3"): return "trial3"
	if not done.has("third"): return "third"
	if not done.has("test"): return "pair"
	return ""

func _on_adventure_item_event(event_id:StringName, item_id:StringName, _payload:Dictionary) -> void:
	if talk.active() or _fading>0 or not adventure.visible: return
	var id := str(item_id)
	if event_id == &"tool":
		if not _voyage_has_crossbar(): return
		if id=="third" and at=="camp" and done.has("a3"):
			adventure.deselect_prying_tool()
			_delay("pry",.87)
			_say("Ну-ка…","Let’s see…")
			if _audio: _audio.play_material("wood")
		elif id=="fixed_violet":
			_say("Сперва надо сбить обе мишени.","I should knock down both targets first.")
		else: _say("Тут ломать нечего.","Nothing to pry loose.")
		return
	match id:
		"astarim": _speak("talk", {"depart":at=="ship" and done.has("test"),"advice":_lesson()})
		"table","table_plan","table_first","table_handle": _go("table")
		"home","camp","ship":
			if at=="home": done.left = true
			if at=="ship" and done.has("sail") and not done.has("a3"): done.fetching = true
			_go(id)
		"crane_hook":
			if done.has("second") and not done.has("hung") and not done.has("cargo"):
				done.hung = true
				if _audio: _audio.play_material("weight")
				_delay("catch",Places.Crane.CATCH_TIME)
				_checkpoint()
			else: _inspect_crane()
		"crane","netted","empty_crane": _inspect_crane()
		"winch": _inspect_winch()
		"crank": _wind_by_hand()
		"pawl":
			if done.has("fix"):
				_say("Теперь зубья цепляются за стопор. Назад не пойдёт.","The pawl catches the teeth now. It won’t slip back.")
			else: _inspect_mount("pin")
		"axle": _inspect_mount("handle")
		"first","handle","pin": _take(id)
		"fixed_violet":
			_say("В детстве я пытался его отвинтить. До сих пор помню, как меня тряхнуло.","I tried unscrewing it when I was little. I still remember the shock.")
		"third":
			if not done.has("a3"):
				_say("Теперь током не бьёт. А винты всё равно не поддаются.","It doesn’t shock me anymore. Those bolts still won’t budge.")
				return
			_say("Намертво привинчен к доске. Попробую поддеть Ковырялкой.","Bolted tight to the board. I’ll try prying it up with my Crossbar.")
		"plan":
			if not done.has("first"): _take("first")
			else: _menu.open_blueprint()
		"range": _range()
		"target0","target1":
			if done.has("cargo") and not done.has("a2"):
				_say("Ага, теперь они тоже стреляют. Ну, держитесь!","Oh, they shoot back now. Just you wait!")
			elif done.has("a1") or not Places.released(done):
				_say("Хорошо, что они складываются. В прошлый раз я об эту споткнулся.","Good thing they fold down. I tripped over this one last time.")
			else: _say("Отсюда я в неё пальцем попаду. А вот из круга…","I could poke it from here. From the ring, though…")
		"down": _say("Пока учитель сворачивает бинет, я успею сбить обе мишени.","Time to knock down both targets while he rolls up the bonnet.")
		"case":
			if at=="camp":
				if done.has("cargo"):
					_take("part")
					_say("И точно, подойдёт к лебёдке. "+("Пора на корабль." if done.has("a2") else "А пока в круг!"),"It fits the winch. "+("Time to go aboard." if done.has("a2") else "Into the ring first!"))
				else: _inspect_crane()
			else: _inspect_winch()
		"socket": _inspect_mount("part")
		"rope":
			if at=="solo" and not done.has("loose"):
				_commit_action("loose")
				_say("Два на носу, один у штурвала. Один залп.","Two at the bow, one at the helm. A single volley.")
			elif done.has("loose"): _say("Всё. Ничего больше не держит.","There. Nothing holding me back.")
			else: _say("Если сейчас отвяжу, кто из нас поплывёт за кораблём?","If I cast off now, which of us is swimming after the ship?")
		"helm","wheel":
			if at=="solo":
				_say("Учитель ставил здесь один Фиолетовый. Я до стекла от штурвала дотянусь.","He had one Violet here. I can reach the lens from the wheel.")
			elif done.has("test"):
				_say("Хорошо, что мы не отвязали швартов.","Good thing we left the mooring tied.")
			elif done.has("a3"):
				_say("Учитель взял корму. Мне остался нос.","Teacher has the stern. The bow is mine.")
			else: _say("Отсюда видно весь корабль.","You can see the whole ship from here.")
		"bow":
			if done.has("a3"):
				_say("Дуга на носу и волна у штурвала. Одним залпом.","An arc at the bow and a wave at the helm. In one volley.")
			else: _say("Два стекла. Как на кране.","Two glasses. Just like the crane.")
		"load":
			if at=="camp": _inspect_crane()
			else: _say("Долетел! Пока учитель пришнуровывает бинет, собью обе мишени.","It made it! While Teacher laces it on, I’ll knock down both targets.")
		"heavy": _say("Крюк до сих пор болтается у мачты.","The hook is still swaying by the mast.")
		"furled": _say("Бинет подвязан. Теперь бы поднять парус.","The bonnet’s laced on. Now to hoist the sail.")
		"yard":
			if done.has("sail"): _say("Я эту заплатку сам поставил.","I sewed that patch myself.")
			elif done.has("cargo"): _say("Учитель ещё пришнуровывает бинет.","Teacher’s still lacing on the bonnet.")
			else: _say("Без бинета нам этого паруса маловато.","We’ll need the bonnet to catch enough wind.")
		"masks": _say("Почти ко всем он придумал по истории. Которым из них верить?","He had a story for nearly every one of them. Which do I believe?")
		"stones": _say("Вот он где. А я утром весь подоконник обшарил.","There it is. I searched the whole windowsill this morning.")
		"coal": _say("Вот откуда у меня всё утро пальцы чёрные.","So that’s why my fingers have been black all morning.")
		"chart": _say("Пока я спал, тут целый город вырос. Башню ещё не достроили.","A whole city sprang up while I was asleep. They haven’t finished the tower yet.")
		"packs","beds": _say("Одно моё, другое его.","One for him, one for me.")
		"nets": _say("Сколько раз они меня ловили. Первые года два я ещё считал.","I used to count how often these nets caught me. Gave up after two years.")
		"cloth","glass":
			if done.has("first"):
				_say("Волной по стеклу на левой арке. Только бы опять не продырявить парус.","A wave at the glass on the left arch. Let’s not put another hole in the sail.")
			else:
				_say("Для стекла мне нужен Фиолетовый. Он в хижине, на столе.","I need the Violet for that glass. It’s on the table in the hut.")
		"floor": _say("Впервые вижу его целиком.","First time I’ve seen it all at once.")

func _inspect_crane() -> void:
	if done.has("part"):
		_say("Без приёмника кран больше никуда не повернётся.","The crane won’t turn without its receiver.")
	elif done.has("cargo"):
		_say("Крюк свободен. Теперь сниму с крана сдвоенный приёмник.","The hook is clear. I can take the receiver off the crane.")
	elif not done.has("a1"):
		_say("Сначала экзамен. Пока и вешать на крюк нечего.","Exam first. There’s nothing to hang on that hook yet.")
	elif not done.has("hung"):
		_say("Крюк прямо над петлёй. Осталось его опустить.","The hook is right above the loop. I just have to lower it.")
	else:
		_say("Два стекла у основания крана. А если пустить дугу через оба?","Two lenses at the foot of the crane. What if I run an arc through both?")

func _range() -> void:
	var n := 3 if done.has("a2") else (2 if done.has("a1") else 1)
	if n==1 and not Places.released(done):
		_say("Сначала спущу бинет с арок.","I’ll lower the bonnet from the arches first.")
	elif n==2 and not done.has("cargo"):
		_inspect_crane()
	elif n==3 and not done.has("sail"):
		_say("Сначала заберу сдвоенный приёмник с крана." if not done.has("part") else "Сперва подниму парус на корабле.",
			"I’ll fetch the crane receiver first." if not done.has("part") else "I’ll hoist the sail aboard the ship first.")
	elif _equipped_resonators().size()<mini(n,2):
		var needed: String = TAKES[mini(n,2)-1]
		if done.has(needed): _fit(needed)
		else: _say("Свой Фиолетовый я оставил на столе.","I left my Violet on the table.")
	else: _go("a%d"%n)

func _wind_by_hand() -> void:
	if done.has("taut"):
		_inspect_winch()
		return
	effects.wind_by_hand(done.has("fix"))
	_delay("winch", Effects.HAND_SECONDS)

func _finish_crank() -> void:
	stage._update_modal()
	if not done.has("fix"):
		_say("Мда. А держать-то его кто будет? Стопор до зубьев не достаёт.","Well. Who’s going to hold it? The pawl doesn’t reach the teeth.")
		return
	done.taut = true
	_checkpoint()
	if not done.has("mount"): _inspect_mount("part")
	elif not done.has("a2"): _inspect_winch()
	else:
		_say("Фал натянулся. Дальше пусть Фиолетовые поработают.","The halyard’s taut. The Violets can do the rest.")

func _inspect_winch() -> void:
	if done.has("sail") or at=="solo":
		_say("Парус держит.","The sail is holding.")
	elif done.has("turn") and not done.has("taut"):
		_say("Поверну-ка рукоять. Вон сколько каната провисло.","Let’s turn the crank. Look at all that slack.")
	elif not done.has("mount"): _inspect_mount("part")
	elif not done.has("turn"): _inspect_mount("handle")
	elif not done.has("a2"):
		_say("Стопор держит. Пока учитель пришнуровывает бинет, схожу на площадку.","The pawl’s holding. I’ll head to the training ground while Teacher laces up the bonnet.")
	else:
		_say("Осталось пустить дугу через стёкла. Как на кране.","Just an arc across the lenses. Same as on the crane.")

func _inspect_mount(id:String) -> void:
	match id:
		"part": _say("Гнездо перед барабаном. По размеру как раз под сдвоенный приёмник с крана.","A socket in front of the drum. Just the right size for the crane receiver.")
		"handle": _say("Чем бы повернуть этот квадрат?","What can I turn this square with?")
		"pin": _say("Если подбить под стопор клин, он упрётся в зубья.","A wedge under the pawl would hold it against the teeth.")

func use_part(id: String, target: String) -> bool:
	if at=="ship" and id in Places.carried(done):
		match id:
			"part":
				if target in ["socket","winch"]:
					_commit_action("mount")
					_inspect_winch()
					return true
			"pin":
				if target in ["winch","pawl"]:
					_commit_action("fix")
					if done.has("turn"):
						_say("Вот теперь покручу.","Now let’s give it a turn.")
					else: _inspect_mount("handle")
					return true
				if target in ["socket","case"]:
					_say("Клин под стопор надо. Вон, слева от гнезда.","The wedge goes under the pawl, just left of this slot.")
					return false
			"handle":
				if target in ["axle","winch"]:
					_commit_action("turn")
					_say("Села! Ну-ка, в какую сторону крутить?","It fits! Now which way does it turn?")
					return true
	if _audio: _audio.play_material("blocked")
	_say("Не подходит.","Doesn't fit.")
	return false

func _clear_placements() -> void:
	# Keep unfinished setups on return visits. A solved mechanism frees its instruments.
	stage.board.devices.erase(stage.waves.device_key(stage.board.room))

func _commit_action(key:String) -> void:
	done[key] = true
	if _audio:
		var sound := "latch"
		if key in ["mount","turn"]: sound = "weight"
		elif key=="fix": sound = "pin"
		elif key=="loose": sound = "cloth"
		_audio.play_material(sound)
	_go(at)

func _demonstrate() -> void:
	var helm := adventure.to_local(adventure.item_by_id(&"helm").center_position())
	adventure.resonance_field().place_ally(permanent_resonators[0],helm+Vector2(-48,74))
	if done.has("helm_demo"): return
	_demonstrating = true
	_delay("demo",0.55)

func _fired(fronts:Array[Dictionary]) -> void:
	if fronts.is_empty(): return
	var v := int(fronts[0].volley_index)
	_volley[v] = {"helm":[], "bow":[], "count":fronts.size()}
	_volley.erase(v-8)

func _wave(item:AdventureItem, wave:Dictionary) -> void:
	if not is_instance_valid(item) or talk.active() or int(wave.color_index)!=0: return
	var id := str(item.definition.item_id)
	if id not in ["glass","case","helm","bow"]: return
	var v := int(wave.volley_index)
	if id=="glass":
		if _fading>0: return
		effects.flash(item)
		if _audio: _audio.play_material("receiver")
		done.glass = true
		_clear_placements()
		_checkpoint()
		_delay("lower",0.56)
		return
	if id=="case":
		effects.flash(item, -1 if wave.origin.x < adventure.to_local(item.center_position()).x else 1)
		if _audio: _audio.play_material("partial")
		if at=="camp" and done.has("hung") and not done.has("cargo") and _volley.get(v,{}).get("count",0)==1:
			_say("Одно стекло вспыхнуло и тут же погасло. А если сразу оба?","One glass lit up, then went dark. What if I hit both at once?")
		return
	if id=="helm":
		effects.flash(item)
		if _audio: _audio.play_material("receiver")
	if id=="bow": effects.flash(item, -1 if wave.origin.x < adventure.to_local(item.center_position()).x else 1)
	if not _volley.has(v) or id!="helm": return
	if at=="ship" and int(wave.source_id)!=-1: return
	_volley[v].helm.append(int(wave.source_id))
	_try_departure(v)

func _arc(item:AdventureItem, resonance_id:StringName, group:Dictionary) -> void:
	if resonance_id!=&"ff" or talk.active() or _fading>0: return
	var id := str(item.definition.item_id)
	if id not in ["case","bow"]: return
	var v := int(group.first.volley_index)
	if v!=int(group.second.volley_index): return
	effects.flash(item,0)
	if id=="bow":
		if not _volley.has(v): return
		_volley[v].bow = [int(group.first.source_id),int(group.second.source_id)]
		_try_departure(v)
	elif at=="camp" and not done.has("cargo"):
		if not done.has("hung") or not done.has("second"):
			_inspect_crane()
			return
		effects.send_load()
		_react("cargo","camp")
	elif at=="ship" and not done.has("sail"):
		if not done.has("turn"):
			_say("Фал провис. Тут нужна рукоять.","The halyard’s slack. I need a crank here.")
		elif not done.has("taut"):
			_say("Пока канат так болтается, толку от дуги мало. Покручу рукоять.","No use firing an arc with the rope this loose. I’ll turn the crank.")
		elif not done.has("a2"):
			_inspect_winch()
		else: _react("sail","ship")

func _try_departure(v:int) -> void:
	if _fading>0 or _demonstrating: return
	var test := at=="ship" and done.has("a3") and done.has("third") and not done.has("test")
	if not test and at!="solo": return
	var hit: Dictionary = _volley[v]
	if hit.bow.size()!=2: return
	if at=="solo" and hit.count<3:
		_say("Носовые стёкла вспыхнули, а у штурвала темно. Туда ещё один Фиолетовый.","The bow lit up, but the helm’s dark. I need one more Violet over there.")
		return
	if hit.count<3: return
	for source in hit.helm:
		if source in hit.bow: continue
		if test:
			_react("test","ship")
		elif done.has("loose"):
			_react("solo", "flight" if done.has("course") else "map")
		else:
			_say("Швартов натянулся как струна!","The mooring is taut as a string!")
		return

func _react(key:String, to:String) -> void:
	done[key] = true
	if key=="test": done.departure_pending = true
	if key=="cargo": done.delivery_pending = true
	if key=="sail": done.search_pending = true
	_clear_placements()
	if _audio: _audio.play_material("pair")
	if key in ["test","solo"]:
		effects.fill_sail()
	elif key=="sail":
		effects.turn_winch()
	_delay(to,Effects.TRANSFER_SECONDS if key=="cargo" else 1.0)
	if key=="solo" and to=="flight": at = "flight"
	_checkpoint()

func _launch() -> void:
	current_room = ROOM_EPILOGUE
	_menu.set_chapter_navigation(true,false,false,false)
	_ui.configure(SceneUiContract.SceneType.ADVENTURE,"Море обломков" if _language()=="ru" else "Sea of Debris","Поток" if _language()=="ru" else "The Stream")
	_flight = Flight.new()
	_arena_window.add_child(_flight)
	_flight.phase_changed.connect(func(index:int):
		_segment = index
		_checkpoint())
	_flight.landed.connect(_land)
	if _audio: _audio.play_music(&"prologue.mood.celestial_archipelago",1.0)
	_flight.start(_segment)

func _land() -> void:
	done.fly = true
	_progress().set_story_flag(&"voyage.crash")
	_finish_prologue()

func _exit_tree() -> void:
	if is_instance_valid(_menu):
		_menu.preserve_document_music = _previous_document_music
		_menu.set_chapter_navigation(false)
		_menu.require_blueprint_placement(false)
		_menu.require_first_map_destination(false)
	super._exit_tree()
