extends SceneTree

const SETTINGS_RUNTIME_SCRIPT := preload("res://scripts/settings/SettingsRuntime.gd")
const DOCUMENT_HOST_SCRIPT := preload("res://scripts/documents/DocumentHost.gd")
const GLOBAL_NAVIGATION_HUD_SCRIPT := preload("res://scripts/ui/GlobalNavigationHud.gd")

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var settings = root.get_node("Settings")
	_expect(settings._settings_runtime.get_script() == SETTINGS_RUNTIME_SCRIPT, "autoload delegates persisted settings state")
	_expect(settings._document_host.get_script() == DOCUMENT_HOST_SCRIPT, "autoload delegates document lifecycle")
	_expect(settings._navigation_hud.get_script() == GLOBAL_NAVIGATION_HUD_SCRIPT, "autoload delegates global navigation HUD")
	_expect(settings._navigation_hud.blueprint_glow.texture == GlobalNavigationHud.BLUEPRINT_SCROLL_TEXTURE, "Blueprint icon reuses its alpha as the hover-glow mask")
	_expect(settings._navigation_hud.map_glow.texture == GlobalNavigationHud.MAP_SCROLL_TEXTURE, "map icon reuses its alpha as the hover-glow mask")
	_expect(settings._main_menu_button is Button and not settings._main_menu_button.text.is_empty(), "in-game menu exposes a localized Main Menu action")
	settings.set_menu_button_visible(false)
	_expect(not settings._main_menu_button.visible, "Main Menu action stays hidden outside gameplay menus")
	settings.set_menu_button_visible(true)
	_expect(settings._main_menu_button.visible, "Main Menu action is visible in the regular in-game menu")
	settings._blueprint_button.mouse_entered.emit()
	_expect(settings._navigation_hud.blueprint_glow.visible, "document icon glow follows button hover")
	settings._blueprint_button.mouse_exited.emit()
	_expect(not settings._navigation_hud.blueprint_glow.visible, "document icon glow clears after hover")

	var host = DOCUMENT_HOST_SCRIPT.new()
	_expect(host.open(&"blueprint"), "document host opens an available document")
	_expect(not host.open(&"map"), "document host rejects nested documents")
	var required_ids: Array[StringName] = [&"cyan_body"]
	host.blueprint.require_instances(required_ids, 1)
	host.blueprint.vertex_instance_ids[1] = &"cyan_body"
	_expect(host.blueprint.layout_complete(), "blueprint controller owns lesson completion")
	_expect(host.close() == &"blueprint" and not host.is_open, "document host closes and returns its identifier")

	host.map.target_required = true
	_expect(host.map.DISC_IDS.size() == 16 and host.map.DISC_GLOW_MASKS.size() == 16, "all sixteen map discs have stable glow-mask slots")
	for mask in host.map.DISC_GLOW_MASKS:
		_expect(mask != null and mask.get_size() == Vector2(1443, 826), "each map disc glow mask matches the authored map sheet")
	var debug_map_rect := Rect2(30, 20, 1154.4, 660.8)
	for disc_id in host.map.DISC_IDS:
		var disc_point: Vector2 = host.map.disc_center(disc_id, debug_map_rect)
		_expect(host.map.disc_at_point(disc_point, debug_map_rect) == disc_id, "alpha hit-test recognizes map disc %s" % disc_id)
	_expect(host.map.target_glow_mask().resource_path.ends_with("11_blue.png"), "the current map lesson selects the Blue disc mask")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(40, 80)
	_expect(host.map.consume_pointer(click, Rect2(0, 0, 100, 100)), "map controller consumes its target interaction")
	_expect(not host.map.target_required, "map controller clears the required target")

	var runtime = SETTINGS_RUNTIME_SCRIPT.new()
	_expect(runtime.normalize_language("EN") == "en", "settings runtime normalizes supported locales")
	_expect(runtime.normalize_language("xx") == "ru", "settings runtime owns locale fallback")

	settings.queue_free()
	await process_frame
	if failures.is_empty():
		print("settings_architecture_smoke: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
