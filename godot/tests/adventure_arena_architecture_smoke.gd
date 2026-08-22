extends SceneTree

const MAIN_SCENE := preload("res://main.tscn")
const MAIN_MENU_SCENE := preload("res://scenes/MainMenu.tscn")
const EXIT_GATE_SCENE := preload("res://scenes/ExitGate.tscn")
const DRIVEN_CROSSBAR_SCENE := preload("res://scenes/SteelCrossbarDriven.tscn")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var detached_audio := root.get_node_or_null("Audio")
	if detached_audio != null:
		root.remove_child(detached_audio)
	var session = MAIN_SCENE.instantiate()
	root.add_child(session)
	await process_frame
	var main = session.active_content
	var adventure := main.get_node_or_null("Adventure") as Adventure
	var arena := main.get_node_or_null("Arena") as Arena
	_expect(session.get_node_or_null("Adventure") == null and session.get_node_or_null("Arena") == null, "game session owns no concrete gameplay entity")
	_expect(main != null and adventure != null and arena != null, "Old Sluice content owns its Adventure and Arena entities")
	_expect(main.get_node_or_null("WaveManager") == null and main.get_node_or_null("Player") == null, "combat runtime is not owned directly by the dungeon root")
	_expect(arena.get_node_or_null("ResonanceField") is ArenaResonanceField and arena.get_node_or_null("Player") != null, "Arena owns shared resonance runtime and player")
	_expect(arena.get_node_or_null("WaveManager") == null, "Arena no longer mounts the legacy parallel wave runtime")
	_expect(arena.get_node("ResonanceField").get_index() < arena.get_node("Player").get_index(), "wave and Resonance layer renders behind physical Arena sprites")
	var player = arena.get_node("Player")
	var crossbar_pivot := player.get_node("VisualRoot/CrossbarPivot") as Node2D
	var player_body := player.get_node("VisualRoot/Body") as AnimatedSprite2D
	_expect(crossbar_pivot.z_index >= 0, "aiming Kovyryalka renders above the Arena background")
	_expect(player_body.z_index > crossbar_pivot.z_index, "player body renders in front of the held Kovyryalka")
	var exit_gate := EXIT_GATE_SCENE.instantiate() as ExitGate
	var driven_crossbar := DRIVEN_CROSSBAR_SCENE.instantiate() as SteelCrossbarDriven
	_expect(exit_gate.z_index >= 0, "exit gate renders above the Arena background")
	_expect(driven_crossbar.z_index >= 0, "driven Kovyryalka renders above the Arena background")
	exit_gate.free()
	driven_crossbar.free()
	main._load_encounter(0, true)
	await process_frame
	_expect(main._exit_gate.visible, "configured Arena exit gate is visible")
	player.crossbar_enabled = true
	player._start_crossbar_aim()
	_expect(crossbar_pivot.visible, "Kovyryalka appears while the player aims")
	_expect(player_body.animation == &"crossbar_aim", "player uses the Kovyryalka aiming animation")
	player._release_crossbar()
	_expect(crossbar_pivot.visible, "Kovyryalka remains visible during the drive animation")
	_expect(player_body.animation == &"crossbar_drive", "player uses the Kovyryalka drive animation")
	player._emit_pending_crossbar_impact()
	_expect(not crossbar_pivot.visible, "held Kovyryalka hides after the impact frame")
	_expect(
		is_instance_valid(main._driven_crossbar)
		and main._driven_crossbar.visible
		and main._driven_crossbar.get_parent() == arena,
		"driven Kovyryalka appears in Arena after impact"
	)
	_expect(adventure.get_node_or_null("Background") != null and adventure.get_node_or_null("LayeredSprites") != null, "Adventure is built from a background and layered sprites")
	_expect(adventure.get_node_or_null("InterludeOverlay") != null, "former interlude presentation is owned by Adventure")
	var test_texture: GradientTexture2D = GradientTexture2D.new()
	adventure.set_background(test_texture)
	var sprite := adventure.add_layered_sprite(test_texture, Vector2(120, 140), 3, &"blueprint_slot")
	_expect(sprite.get_parent() == adventure.get_node("LayeredSprites") and sprite.z_index == 3, "ordinary, Blueprint and Map content share the Adventure sprite layering model")
	main._show_gameplay_entity(true)
	_expect(adventure.visible and not arena.visible, "Adventure route activates only Adventure")
	main._show_gameplay_entity(false)
	_expect(not adventure.visible and arena.visible, "Arena route activates only Arena")
	var main_menu := MAIN_MENU_SCENE.instantiate()
	_expect(main_menu.get_node_or_null("Adventure") == null and main_menu.get_node_or_null("Arena") == null, "Main Menu is an application shell outside both gameplay entities")
	_expect(root.get_node_or_null("Settings") != null, "ordinary Settings menu is a global overlay outside Adventure and Arena")
	main_menu.free()
	adventure.clear_scene()
	session.free()
	if detached_audio != null:
		root.add_child(detached_audio)
	test_texture = null
	await process_frame
	if _failures.is_empty():
		print("adventure_arena_architecture_smoke: PASS")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
