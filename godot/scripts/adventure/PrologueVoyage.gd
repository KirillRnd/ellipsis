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
@onready var _menu := get_node("/root/Settings") as SettingsMenu
@onready var _ui := get_node("/root/SceneUI") as SceneUiRuntime

func _ready() -> void:
	add_child(talk)
	talk.finished.connect(_said)
	talk.topic_finished.connect(func(i:int): done["topic%d"%i] = true)
	voyage_duel_won.connect(_duel_won)
	voyage_retreat.connect(_go.bind("camp"))
	var field := adventure.resonance_field()
	field.physical_pairs = true
	field.wave_contact.connect(_wave)
	field.resonance_contact.connect(_arc)
	field.volley_fired.connect(_fired)
	effects.host = self
	super._ready()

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
	for id in F_IDS:
		training_resonators.append(ResonatorInstance.new(id,0,&"tyrian",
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
	_resume = saved.get("dialogue",{})
	_pending = saved.get("fitting","")
	_segment = saved.get("segment",0)
	_legacy_death_position = saved.get("death", Vector2(640,240))
	_legacy_player_position = saved.get("player", Vector2(640,560))
	for i in 3:
		if at == BATTLES[i] and _progress().story_flag(StringName("voyage.cleared.%d"%(i+1))):
			done[at] = true
			at = "camp"
	violet_legacy_acquired = done.has("bundle")
	legacy_acquired = done.has("course")
	if done.has("first"): _progress().unlock_blueprint()
	if done.has("replace"): _progress().unlock_map()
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
		done[at] = true
		_go("camp")

func _go(next: String) -> void:
	var from := at
	at = next
	_volley.clear()
	_demonstrating = false
	_fading = 0.0
	_after = ""
	stage.deactivate()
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
		elif not done.has("intro"): _speak("intro")
		elif done.has("oath") and at == "ship": _speak("oath")
		elif _pending != "": _fit.call_deferred(_pending)
		elif at=="camp" and done.has("a3") and not done.has("empty"):
			done.empty = true
			_say("Надо же, какой он большой без всего этого.","Goodness. It’s huge without all that stuff.")
		elif at=="camp" and from=="a1" and done.has("a1"):
			_say("Уже свернул полог! А второй Фиолетовый тоже мне?","The screen’s packed already! Is that second Violet for me too?")
		elif at=="camp" and from=="a2" and done.has("a2"):
			_say("А, вот и парус на рее. Теперь моя очередь.","Ah, there’s our sail on the yard. My turn.")
		elif at=="ship" and done.has("a3") and not done.has("test"): _demonstrate()
		elif at=="camp" and not done.has("glass") and not done.has("break") and not done.has("camp_hint"):
			done.camp_hint = true
			_say("Фиолетовый поближе к стеклу... И залп.","One Violet near the glass... and fire.")
	_resume = {}
	_checkpoint()
	room_changed.emit(current_room)

func _show_place() -> void:
	current_room = ROOM_EPILOGUE if at == "solo" else ROOM_ASTARIM
	var config := places.make(at,done,_language()=="en")
	config.ui_id = "Море обломков" if _language()=="ru" else "Sea of Debris"
	config.tools_available = at not in ["home","table"]
	stage.enter(config,_equipped_resonators())
	if _audio:
		var cue := &"prologue.sea_of_debris.salt_whitened_memory"
		if at in ["home","table"]:
			cue = &"prologue.mood.evening_blue"
			if done.has("a3"):
				cue = &"voyage.empty_house"
				_quiet_house(cue)
		elif at in ["camp","boom"] and done.has("a3"):
			_audio.stop_music(1.4)
			return
		elif at in ["ship","winch"]: cue = &"prologue.mood.salt_and_stone"
		elif at=="solo": cue = &"prologue.mood.last_tide"
		_audio.play_music(cue,1.0)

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
		if _fading <= 0:
			if _after=="demo":
				adventure.resonance_field().fire_volley(false,0,true)
				_delay("together",0.8)
			elif _after=="together":
				_demonstrating = false
				adventure.set_input_suspended(false)
				_say("Учитель у руля. Мне остались два стекла на носу.","Teacher’s at the helm. That leaves me the two glasses at the bow.")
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
	if kind=="oath": _play_room_music(ROOM_LEGACY_BLUEPRINT)
	talk.begin(kind,context)
	stage._update_modal()
	_checkpoint()

func _said(result:String) -> void:
	match result:
		"intro","talk":
			done.intro = true
			adventure.set_input_suspended(false)
			var actor := adventure.item_by_id(&"astarim")
			if is_instance_valid(actor): actor.show()
			if at=="ship" and done.has("a3") and not done.has("test") and not is_instance_valid(adventure.resonance_field()._ally):
				_demonstrate()
		"depart":
			done.oath = true
			_speak("oath")
		"oath": _go("duel")
		"loss":
			done.loss = true
			_enable_pickup()
		"legacy": _fit.call_deferred("bundle")
		"map": _open_first_map.call_deferred()
	_checkpoint()

func _duel_won() -> void:
	done.won = true
	_progress().set_story_flag(&"prologue.astarim_dead")
	_ui.configure(SceneUiContract.SceneType.ADVENTURE,"П–03","На палубе" if _language()=="ru" else "On deck")
	_legacy_phase = &"loss"
	_play_room_music(ROOM_LEGACY_BLUEPRINT)
	_speak("loss")

func _aftermath() -> void:
	_ui.configure(SceneUiContract.SceneType.ADVENTURE,"П–03","На палубе" if _language()=="ru" else "On deck")
	_play_room_music(ROOM_LEGACY_BLUEPRINT)
	_legacy_phase = &"pickup_pending"
	_show_legacy_pickup_arena()
	player.controls_enabled = false
	if done.has("bundle"):
		_legacy_phase = &"received"
		if is_instance_valid(_legacy_pickup): _legacy_pickup.hide()
	if not _resume.is_empty(): _speak(_resume.kind,_resume)
	elif done.has("replace"): _open_first_map.call_deferred()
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
	if close and not _legacy_pickup_armed: return
	_legacy_pickup_collected = true
	_legacy_pickup.hide()
	_receive_violet_legacy()
	done.bundle = true
	_legacy_phase = &"received"
	_speak("legacy")

func _on_first_map_destination_selected(destination_id: StringName, _destination: Dictionary) -> void:
	if not done.has("replace") or done.has("course") or destination_id!=&"rahn_crossing": return
	done.course = true
	_first_map_destination = destination_id
	_first_map_phase = &"selection_accepted"
	_acquire_astarim_legacy(false)
	_menu.require_first_map_destination(false)
	_menu.close_document()
	_go("solo")

func _take(which:String) -> void:
	if done.has(which): return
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
	else: required.append(F_IDS[TAKES.find(which)])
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
		_menu.unlock_map()
		_speak("map")
	elif at in Places.NAMES and stage.waves.instruments != _equipped_resonators():
		var companion := adventure.resonance_field()._ally
		var active_helm := is_instance_valid(companion)
		var anchor := companion.position if active_helm else Vector2.ZERO
		_show_place()
		if active_helm: adventure.resonance_field().place_ally(permanent_resonators[0],anchor)
	_checkpoint()

func _on_blueprint_layout_changed(_ids:Array[StringName]) -> void:
	if _arena_active: _selected_slot = 0
	_checkpoint()

func _on_debug_scene_navigation_requested(_direction:int) -> void:
	# Voyage scenes have no linear predecessor. Use the developer room presets.
	pass

func _on_adventure_item_event(event_id:StringName, item_id:StringName, _payload:Dictionary) -> void:
	if talk.active() or _fading>0 or not adventure.visible: return
	var id := str(item_id)
	if event_id == &"tool":
		if id=="glass" or id=="brake":
			adventure.deselect_prying_tool()
			_pry_bypass_count += 1
			_commit_action("break" if id=="glass" else "rip")
		else: _say("Тут ломать нечего.","Nothing to pry loose.")
		return
	match id:
		"astarim": _speak("talk", {"depart":at=="ship" and done.has("test")})
		"table","table_plan": _go("table")
		"home","camp","ship":
			if at=="home": done.left = true
			_go(id)
		"boom","crane_hook": _go("boom")
		"winch":
			if at=="solo": _say("Парус держит.","The sail is holding.")
			else: _go(id)
		"first","second","third","handle","pin": _take(id)
		"plan":
			if not done.has("first"): _take("first")
			else: _menu.open_blueprint()
		"target0","target1","target2","range","down": _range()
		"case":
			if at=="boom":
				if done.has("cargo"):
					_take("part")
					_say("Так он съёмный!","Oh, it comes off!")
				elif not done.has("a1"): _say("Крюк пуст. Парус пока в лагере.","Empty hook. The sail is still at camp.")
				else: _say("По одной защёлки не поддаются. А если пустить дугу через обе?","The catches won’t budge separately. An arc across both, then?")
			elif done.has("fix"): _say("Теперь можно дать залп.","Ready to fire.")
			else: _inspect_mount("pin")
		"socket":
			if at=="boom": _say("Приёмник у меня.","I have the receiver.")
			else: _inspect_mount("part")
		"slot": _inspect_mount("pin")
		"brake": _inspect_mount("handle")
		"brake_out": _say("Барабан свободен.","The drum turns freely.")
		"rope":
			if at=="solo" and not done.has("loose"): _commit_action("loose")
			elif done.has("loose"): _say("Всё. Ничего больше не держит.","There. Nothing holding me back.")
			else: _say("Если сейчас отвяжу, кто из нас поплывёт за кораблём?","If I cast off now, which of us is swimming after the ship?")
		"helm","wheel": _say("С места учителя видно весь корабль.","You can see the whole ship from his post.")
		"bow": _say("Два стекла. Как на стреле.","Two glasses. Just like the crane.")
		"load":
			if at=="camp": _go("boom")
			else: _say("А я думал, мы его так и оставим здесь.","I thought we’d be leaving it here.")
		"line","heavy": _say("Фал натянут." if done.has("a2") else "Фал болтается. Крючок-то ещё на палубе.","The halyard’s taut." if done.has("a2") else "The hook’s still lying on deck.")
		"furled","yard":
			if done.has("a2"): _say("Я эту заплатку сам поставил.","I sewed that patch myself.")
			else: _say("Голая рея. С таким парусом далеко мы уйдём.","A bare yard. We’ll go far with that sail.")
		"masks": _say("Почти ко всем он придумал по истории. Которым из них верить?","He had a story for nearly every one of them. Which do I believe?")
		"stones","coal": _say("Один город на камне, другой на бумаге. А на месте ни того, ни другого.","One city in stone, another on paper. Neither is there any more.")
		"chart": _say("Учитель и окна у башен пересчитывает. А потом говорит, что я копаюсь.","He counts the windows in every tower, then calls me slow.")
		"packs","beds": _say("Одно моё, другое его.","One for him, one for me.")
		"nets": _say("Сколько раз они меня ловили. Первые года два я ещё считал.","I used to count how often these nets caught me. Gave up after two years.")
		"cloth","glass": _say("Если дать волну по стеклу, стойка отпустит ткань.","A wave against the glass will free the cloth.")
		"hook": _say("Натяжения больше нет. Можно забирать приёмник.","No more tension. I can take the receiver now.")
		"floor": _say("Впервые вижу его целиком.","First time I’ve seen it all at once.")

func _range() -> void:
	var n := 3 if done.has("a2") else (2 if done.has("a1") else 1)
	if n==1 and not (done.has("glass") or done.has("break")):
		_say("Сначала сниму полог.","I’ll lower the screen first.")
	elif n==2 and not done.has("cargo"):
		_say("Учитель ждёт парус. Где у нас стрела?","He’s waiting for the sail. Where’s the crane?")
	elif n==3 and not done.has("sail"):
		_say("Сперва подниму парус.","I’ll hoist the sail first.")
	elif _equipped_resonators().size()<n:
		if done.has(TAKES[n-1]): _fit(TAKES[n-1])
		elif n==1: _say("Свой Фиолетовый я оставил на столе.","I left my Violet on the table.")
		elif n==3: _say("Третий я оставил у мачты.","I left the third one by the mast.")
		else: _say("А где второй?","Where’s the second one?")
	else: _go("a%d"%n)

func _inspect_mount(id:String) -> void:
	match id:
		"part": _say("Два контакта. А самого приёмника нет.","Two contacts. No receiver.")
		"handle": _say("Чем бы повернуть этот квадрат?","What can I turn this square with?")
		"pin": _say("Шатается. Забить бы что-нибудь в паз.","It wobbles. Something should go in the slot.")

func use_part(id: String, target: String) -> void:
	if at=="winch" and id in Places.carried(done):
		match id:
			"part":
				if target=="socket":
					_commit_action("mount")
					return
			"pin":
				if target in ["slot","case"] and done.has("mount"):
					_commit_action("fix")
					return
			"handle":
				if target=="brake":
					_commit_action("turn")
					return
	if _audio: _audio.play_material("blocked")
	_say("Не подходит.","Doesn't fit.")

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
	_demonstrating = true
	var helm := adventure.to_local(adventure.item_by_id(&"helm").center_position())
	adventure.resonance_field().place_ally(permanent_resonators[0],helm+Vector2(-48,74))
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
		_checkpoint()
		_delay("camp",0.56)
		return
	if id=="case":
		effects.flash(item, -1 if wave.origin.x < adventure.to_local(item.center_position()).x else 1)
		if _audio: _audio.play_material("partial")
		if at=="boom" and not done.has("cargo") and _volley.get(v,{}).get("count",0)==1:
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
	elif at=="boom" and not done.has("cargo"):
		if not done.has("a1"):
			_say("Нечего поднимать. Полог ещё на помосте.","Nothing on the hook yet.")
			return
		effects.send_load()
		_react("cargo","boom")
	elif at=="winch" and not done.has("sail"):
		if not done.has("fix"):
			effects.shake(item,Vector2(0,-16))
			_say("Чуть не выскочил! Приёмник надо закрепить.","Nearly jumped out! I need to secure it.")
		elif not (done.has("turn") or done.has("rip")):
			effects.shake(item,Vector2(6,0))
			_say("Дёрнулся и встал. Тормоз держит.","It jerked to a stop. The brake’s on.")
		elif not done.has("a2"):
			effects.turn_winch()
			effects.shake(item,Vector2(0,8))
			_say("Крутится вхолостую. Фал ещё не подцепили.","It spins free. The halyard isn’t hooked on yet.")
		else: _react("sail","ship")

func _try_departure(v:int) -> void:
	if _fading>0 or _demonstrating: return
	var test := at=="ship" and done.has("a3") and not done.has("test")
	if not test and at!="solo": return
	var hit: Dictionary = _volley[v]
	if hit.bow.size()!=2 or hit.count<3: return
	for source in hit.helm:
		if source in hit.bow: continue
		if test:
			_react("test","ship")
		elif done.has("loose"):
			_react("solo","flight")
		else:
			_say("Швартов натянулся как струна!","The mooring is taut as a string!")
		return

func _react(key:String, to:String) -> void:
	done[key] = true
	if _audio: _audio.play_material("pair")
	if key in ["test","solo"]:
		effects.fill_sail()
	elif key=="sail":
		effects.turn_winch()
	_delay(to,1.0)
	if key=="solo":
		at = "flight"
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
	if _segment == 0: _say("А если чуть подать влево? Или вправо...","What if I steer a little to port? Or starboard...")

func _land() -> void:
	done.fly = true
	_progress().set_story_flag(&"voyage.crash")
	_finish_prologue()

func _exit_tree() -> void:
	if is_instance_valid(_menu):
		_menu.set_chapter_navigation(false)
		_menu.require_blueprint_placement(false)
		_menu.require_first_map_destination(false)
	super._exit_tree()
