extends SceneTree

const EXPECTED_TUTORIAL_COUNT := 1
const PHASE_CURSOR_SCRIPT = preload("res://scripts/PhaseCursor.gd")
const OLD_SLUICE_CATALOG := preload("res://scripts/dungeons/OldSluiceCatalog.gd")
const INPUT_PROMPT_CATALOG := preload("res://scripts/ui/InputPromptCatalog.gd")
const EXPECTED_GAMEPLAY_ACTIONS := [
	"move_left",
	"move_right",
	"move_up",
	"move_down",
	"dash",
	"crossbar",
	"place_resonator",
	"resonator_volley",
	"cursor_left",
	"cursor_right",
	"cursor_up",
	"cursor_down",
	"toggle_pause_menu",
]


func _init() -> void:
	for action_name in EXPECTED_GAMEPLAY_ACTIONS:
		if not InputMap.has_action(action_name):
			_fail("missing gameplay input action: %s" % action_name)
			return

	await process_frame
	var progress_state := root.get_node("Progress") as ProgressState
	var saved_progress := progress_state.serialize()
	progress_state.persistence_enabled = false
	progress_state.reset_for_new_game(false)
	var session = load("res://main.tscn").instantiate()
	root.add_child(session)
	await process_frame
	var main = session.active_content
	var settings := root.get_node_or_null("Settings") as SettingsMenu
	if not is_instance_valid(settings) or not is_instance_valid(settings._menu_button):
		_fail("settings autoload or menu button is missing")
		return
	if main._language != settings.current_language:
		_fail(
			"main language must initialize from persisted settings: main=%s settings=%s"
			% [main._language, settings.current_language]
		)
		return
	var initial_language: String = settings.current_language
	var alternate_language := "en" if initial_language == "ru" else "ru"
	settings.set_language(alternate_language)
	if main._language != alternate_language:
		_fail("settings language changes must propagate to main")
		return
	settings.set_language(initial_language)
	var tree_was_paused := paused
	paused = true
	settings.open_settings()
	settings.close_settings()
	paused = tree_was_paused
	if settings._menu_button.has_focus():
		_fail("closing settings must not focus the persistent menu button")
		return
	var music_director: MusicDirector = root.get_node("Audio/MusicDirector") as MusicDirector

	if main.player._body.animation != &"idle":
		_fail("player must start in the idle animation")
		return

	var phase_cursor = main.get_node_or_null("PhaseCursor")
	if not is_instance_valid(phase_cursor):
		_fail("phase cursor is missing from the main scene")
		return
	var cursor_visual := phase_cursor.get_node_or_null("Visual") as TextureRect
	if not is_instance_valid(cursor_visual) or cursor_visual.texture == null:
		_fail("phase cursor visual is missing")
		return
	if not is_equal_approx(cursor_visual.size.x, PHASE_CURSOR_SCRIPT.MOUSE_SIZE):
		_fail("phase cursor must start at the mouse scale")
		return

	var mouse_motion := InputEventMouseMotion.new()
	mouse_motion.position = Vector2(420.0, 250.0)
	phase_cursor._input(mouse_motion)
	if not phase_cursor.get_world_position().is_equal_approx(mouse_motion.position):
		_fail("mouse motion must update the shared cursor hotspot")
		return

	Input.action_press("cursor_right")
	phase_cursor._process(0.1)
	Input.action_release("cursor_right")
	if not is_equal_approx(cursor_visual.size.x, PHASE_CURSOR_SCRIPT.DOCUMENT_SIZE):
		_fail("the cursor must stay compact over the interlude")
		return

	if main._state != "interlude":
		_fail("room 1 must begin with a narrative interlude")
		return
	if music_director.get_current_cue_id() != &"blue.ambient.shadows_of_stained_glass":
		_fail("ordinary Blue Disc interludes must use Shadows of Stained Glass")
		return
	var presentation: InterludeOverlay = main.adventure.presentation_overlay()
	if not presentation._counter.visible or presentation._counter.text != "1 / %d" % presentation._messages.size():
		_fail("interludes show line progress without input prompts")
		return
	if not presentation.is_typing():
		_fail("interlude dialogue must begin with typewriter reveal")
		return
	var audio_runtime: AudioRuntime = root.get_node("Audio") as AudioRuntime
	var visible_before: int = presentation._dialogue.visible_characters
	presentation._process(0.04)
	if presentation._dialogue.visible_characters <= visible_before:
		_fail("typewriter processing must reveal dialogue characters")
		return
	if audio_runtime.get_active_voice_count() <= 0:
		_fail("revealing dialogue characters must play a voice phoneme")
		return
	var first_message_index: int = presentation._message_index
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	presentation._input(click)
	if (
		presentation._message_index != first_message_index
		or presentation.is_typing()
	):
		_fail("first LMB must reveal the current interlude line")
		return
	presentation._input(click)
	if presentation._message_index != first_message_index + 1:
		_fail("second LMB must advance an interlude")
		return
	while presentation.is_active():
		presentation.advance()
	await process_frame
	if music_director.get_current_cue_id() != &"blue.combat.cathedral_of_rain":
		_fail("ordinary Blue Disc battles must use Cathedral of Rain")
		return

	var gamepad_start: Vector2 = phase_cursor.get_world_position()
	Input.action_press("cursor_right")
	phase_cursor._process(0.1)
	Input.action_release("cursor_right")
	if phase_cursor.get_world_position().x <= gamepad_start.x:
		_fail("right stick must move the shared cursor")
		return
	if not is_equal_approx(cursor_visual.size.x, PHASE_CURSOR_SCRIPT.GAMEPAD_SIZE):
		_fail("gamepad cursor must use the readable gamepad scale")
		return

	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(600.0, 360.0)
	touch.pressed = true
	phase_cursor._input(touch)
	if not phase_cursor.get_world_position().is_equal_approx(touch.position):
		_fail("touch input must place the shared cursor hotspot directly under the tap")
		return
	if not is_equal_approx(cursor_visual.size.x, PHASE_CURSOR_SCRIPT.TOUCH_SIZE):
		_fail("touch cursor must use the readable touch scale")
		return

	if main._tutorial_overlay.is_active() or paused:
		_fail("Old Sluice must not repeat old tutorial cards after the prologue")
		return
	if not main._crossbar_available or not main.player.crossbar_enabled:
		_fail("Kovyryalka must be available from the first Old Sluice room")
		return
	var crossbar_room := OLD_SLUICE_CATALOG.get_encounter("old_sluice_room_06_crossbar")
	if crossbar_room.get("pickups", []).any(func(entry): return entry.get("kind", "") == "steel_crossbar"):
		_fail("Old Sluice must not contain a Kovyryalka acquisition pickup")
		return
	if not InterludeCatalog.get_for_room(5).is_empty():
		_fail("Old Sluice must not replay the removed Kovyryalka acquisition interlude")
		return

	for room_index in range(1, 8):
		if not await _expect_room_entry_tutorial(main, room_index, false):
			return
	main._apply_pickup("resonator")
	if main._tutorial_overlay.is_active():
		_fail("old Resonator pickup tutorial must be removed")
		return
	main._apply_pickup("resonator_capacity")
	if main._tutorial_overlay.is_active():
		_fail("old capacity pickup tutorial must be removed")
		return
	if not _expect_pickup_tutorial(main, "edge_amplifier"):
		return
	main._apply_pickup("edge_amplifier")
	if main._tutorial_overlay.is_active():
		_fail("completed amplifier tutorial must not repeat")
		return
	if music_director.get_current_cue_id() != &"rahn_battle":
		_fail("Rahn's room must use the Rahn battle music cue")
		return

	main._load_encounter(7)
	await process_frame
	if music_director.get_current_cue_id() != &"rahn_dialogue":
		_fail("Rahn's interlude must use the Rahn dialogue music cue")
		return
	while presentation.is_active():
		presentation.advance()
	await process_frame
	if music_director.get_current_cue_id() != &"rahn_battle":
		_fail("Rahn's battle cue must resume after his interlude")
		return
	main._on_rahn_defeat_started(main._rahn_boss)
	if not music_director.get_current_cue_id().is_empty():
		_fail("Rahn's defeat animation must start the battle music fade")
		return
	main._set_state("victory")
	if music_director.get_current_cue_id() != &"demo_clear":
		_fail("victory must start the demo clear music cue")
		return

	if main._shown_tutorials.size() != EXPECTED_TUTORIAL_COUNT:
		_fail("tutorials must be one-shot and total exactly six")
		return

	main._load_encounter(5, true)
	await process_frame
	main._place_resonator(Vector2(520.0, 430.0))
	main._place_resonator(Vector2(750.0, 430.0))
	main._resonator_place_cooldown = ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN * 0.5
	main._resonator_volley_cooldown = ResonatorGameplayRules.T * 0.5
	main._update_ability_hud()
	var hud: AbilityHud = main._ability_hud
	if not is_instance_valid(hud):
		_fail("ability HUD is missing")
		return
	if hud._volley_slot._lit_segments != 2:
		_fail("two installed resonators must light exactly two panes even at the two-device limit")
		return
	if hud._queue_strip._cycle_entries.any(func(entry): return entry.get("texture") == null):
		_fail("Old Sluice FIFO must render Resonator miniatures instead of symbol placeholders")
		return
	if (
		not hud._crossbar_slot._prompt_text.is_empty()
		or not hud._volley_slot._prompt_text.is_empty()
		or not hud._place_slot._prompt_text.is_empty()
	):
		_fail("default ability prompts must use the repository icon set instead of handmade text keys")
		return
	if (
		hud._crossbar_slot._prompt != INPUT_PROMPT_CATALOG.KEY_E_TEXTURE
		or hud._volley_slot._prompt != INPUT_PROMPT_CATALOG.MOUSE_LEFT
		or hud._place_slot._prompt != INPUT_PROMPT_CATALOG.MOUSE_RIGHT
	):
		_fail("ability prompts must resolve the E/LMB/RMB assets from the shared input prompt catalog")
		return
	var caption_width := ThemeDB.fallback_font.get_string_size(
		"КОВЫРЯЛКА",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		AbilitySlot.CAPTION_FONT_SIZE
	).x
	if caption_width > AbilitySlot.CAPTION_RECT.size.x:
		_fail("the complete Kovyryalka caption must fit its ability slot")
		return
	if not is_equal_approx(hud._place_slot._readiness, 0.5):
		_fail("placement indicator must use the live cooldown")
		return
	if not is_equal_approx(hud._volley_slot._readiness, 0.5):
		_fail("volley indicator must use the live cooldown")
		return

	var slot: AbilitySlot = hud._place_slot
	var fill_rect: Rect2 = slot.FILL_RECT
	var center := fill_rect.get_center()
	var expected_endpoints := [
		Vector2(fill_rect.end.x, center.y),
		Vector2(center.x, fill_rect.end.y),
		Vector2(fill_rect.position.x, center.y),
		Vector2(center.x, fill_rect.position.y),
	]
	for index in range(expected_endpoints.size()):
		var progress := float(index + 1) * 0.25
		var polygon := slot._clockwise_fill_polygon(progress)
		if polygon.size() < 3 or not polygon[-1].is_equal_approx(expected_endpoints[index]):
			_fail("ability readiness must fill the square clockwise")
			return

	var diagram := TutorialDiagram.new()
	root.add_child(diagram)
	diagram.set_diagram_kind("zg_resonance")
	diagram.size = Vector2(700, 330)
	await process_frame
	if not diagram.uses_runtime_geometry or not diagram.uses_resonator_visual_catalog:
		_fail("prologue tutorial diagrams must reuse runtime wave geometry and Resonator visuals")
		return
	var first_center := Vector2(235.0, 180.0)
	var second_center := Vector2(465.0, 180.0)
	var intersections := diagram._circle_intersections(first_center, 155.0, second_center, 155.0)
	if intersections.size() != 2:
		_fail("tutorial resonance geometry must have two intersections")
		return
	for point in intersections:
		if (
			not is_equal_approx(point.distance_to(first_center), 155.0)
			or not is_equal_approx(point.distance_to(second_center), 155.0)
		):
			_fail("tutorial resonance nodes must lie on both wave crests")
			return
	diagram.queue_free()
	if main._tutorial_overlay._footer_prompt.texture != INPUT_PROMPT_CATALOG.MOUSE_LEFT or main._tutorial_overlay._footer.text.contains("LMB"):
		_fail("tutorial hints must use the mouse icon instead of handmade LMB text")
		return

	for encounter_id in OLD_SLUICE_CATALOG.get_dungeon_sequence("old_sluice"):
		if OLD_SLUICE_CATALOG.get_encounter(encounter_id).has("popup_hint"):
			_fail("Old Sluice encounter retains obsolete popup_hint: %s" % encounter_id)
			return

	print("ONBOARDING_HUD_SMOKE_OK")
	progress_state.restore(saved_progress, false)
	progress_state.persistence_enabled = true
	root.get_node("Audio").stop_music(0.0)
	root.get_node("Audio").stop_all_sfx()
	session.queue_free()
	root.get_node("Settings").queue_free()
	await process_frame
	for i in 30:
		OS.delay_msec(10)
		await process_frame
	quit()


func _expect_room_entry_tutorial(main, room_index: int, expected: bool) -> bool:
	main._load_encounter(room_index, true)
	await process_frame
	if main._tutorial_overlay.is_active() != expected:
		_fail("unexpected tutorial state on room %d" % (room_index + 1))
		return false
	if expected:
		main._tutorial_overlay.close_card()
	return true


func _expect_pickup_tutorial(main, kind: String) -> bool:
	main._apply_pickup(kind)
	if not main._tutorial_overlay.is_active():
		_fail("pickup tutorial missing for %s" % kind)
		return false
	main._tutorial_overlay.close_card()
	return true


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
