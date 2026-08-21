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

	var host = DOCUMENT_HOST_SCRIPT.new()
	_expect(host.open(&"blueprint"), "document host opens an available document")
	_expect(not host.open(&"map"), "document host rejects nested documents")
	var required_ids: Array[StringName] = [&"cyan_body"]
	host.blueprint.require_instances(required_ids, 1)
	host.blueprint.vertex_instance_ids[1] = &"cyan_body"
	_expect(host.blueprint.layout_complete(), "blueprint controller owns lesson completion")
	_expect(host.close() == &"blueprint" and not host.is_open, "document host closes and returns its identifier")

	host.map.target_required = true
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
