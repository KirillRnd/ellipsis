class_name Adventure
extends Node2D

signal interaction_requested(interaction_id: StringName)
signal presentation_finished
signal item_response(item_id: StringName, text: String)
signal transition_requested(transition_id: StringName)
signal item_event(event_id: StringName, item_id: StringName, payload: Dictionary)
signal playable_dialogue_finished

const VIEW_RECT := SceneUiContract.VIEW_RECT
const DEFAULT_PLACEMENT_RECT := SceneUiContract.ADVENTURE_PLACEMENT_RECT
const INTERLUDE_OVERLAY_SCENE := preload("res://scenes/InterludeOverlay.tscn")

@onready var _background: TextureRect = $Background
@onready var _placeholder_background: AdventurePlaceholderBackground = $PlaceholderBackground
@onready var _resonance_field: AdventureResonanceField = $ResonanceField
@onready var _layered_sprites: Node2D = $LayeredSprites
@onready var _audio := get_node_or_null("/root/Audio") as AudioRuntime

var _interlude_overlay: InterludeOverlay
var _aim_preview: Node2D
var _interactive_sprites: Array[Dictionary] = []
var _items: Array[AdventureItem] = []
var _items_by_id: Dictionary = {}
var _world_state := AdventureWorldState.new()
var _scene_id: StringName = &""
var _equipped_resonators: Array[ResonatorInstance] = []
var _selected_slot := 0
var _prying_mode := false
var _playable := false
var _pointer_position := Vector2(640.0, 360.0)
var _directional_aim_active := false
var _directional_origin := Vector2.ZERO
var _directional_pointer_start := Vector2.ZERO
const DIRECTIONAL_DRAG_MIN := 12.0
var _input_suspended := false
var _field_rect := SceneUiContract.VIEW_RECT
var _tools_available := true
var _overlay_mode: StringName = &""
var _dialogue_hidden_visibility: Dictionary = {}
var _ability_hud: AbilityHud
# A host with layered interactive art can arbitrate clicks before handing
# held input to the same metronome as the standard Adventure scene.
var routed_input := false
var _routed_down := false
var _volley_was_down := false
var _volley_cooldown := 0.0
var _place_cooldown := 0.0
var _volley_input_consumed := false
var _volley_requires_release := false


func _ready() -> void:
	_aim_preview = preload("res://scripts/ui/DirectionAimPreview.gd").new()
	_aim_preview.z_index = 1000
	add_child(_aim_preview)
	_interlude_overlay = INTERLUDE_OVERLAY_SCENE.instantiate()
	_interlude_overlay.finished.connect(_on_overlay_finished)
	add_child(_interlude_overlay)
	_resonance_field.wave_contact.connect(_on_wave_contact)
	_resonance_field.volley_fired.connect(_on_volley_fired)
	_resonance_field.resonance_contact.connect(_on_resonance_contact)
	_resonance_field.queue_changed.connect(_on_queue_changed)
	_build_playable_hud()
	_set_playable_hud_visible(false)
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.contract_visibility_changed.connect(_on_ui_visibility_changed)


func _process(delta: float) -> void:
	_aim_preview.update_aim(_playable and not _input_suspended and _directional_aim_active, _directional_origin, _directional_origin + _pointer_position - _directional_pointer_start, DIRECTIONAL_DRAG_MIN)
	if not _playable or _input_suspended:
		return
	if not routed_input:
		# A menu or conversation can consume the last mouse motion. Restore
		# focus under the real pointer on return, even without another motion.
		var cursor := field_cursor()
		if cursor != null and cursor.get_world_position() != _pointer_position:
			_pointer_position = cursor.get_world_position()
			_update_hover()
	if not _tools_available: return
	var down := _routed_down if routed_input else Input.is_action_pressed("resonator_volley")
	if _volley_requires_release:
		if not down:
			_volley_requires_release = false
		return
	# Preserve fractional beat time while held. Clamping to zero every frame
	# loses up to one frame per shot, noticeably drifting on a long volley.
	_place_cooldown = maxf(0.0, _place_cooldown - delta)
	_volley_cooldown = maxf(-delta if _volley_was_down else 0.0, _volley_cooldown - delta)
	_advance_volley_input(down and not _volley_input_consumed)


func set_volley_down(down: bool) -> void:
	if not routed_input or not _playable:
		return
	if down and (_input_suspended or _routed_down):
		return
	_routed_down = down
	_volley_requires_release = false
	_advance_volley_input(down)


func selected_slot() -> int:
	return _selected_slot


func set_background(texture: Texture2D) -> void:
	_background.texture = texture
	_background.visible = texture != null
	_placeholder_background.visible = texture == null


func clear_scene() -> void:
	_restore_dialogue_hidden_items()
	_set_prying_mode(false)
	var cursor := field_cursor()
	if cursor != null: cursor.set_field_focus()
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.clear_focus_context()
	for child in _layered_sprites.get_children():
		_layered_sprites.remove_child(child)
		child.queue_free()
	_interactive_sprites.clear()
	_items.clear()
	_items_by_id.clear()
	_resonance_field.set_items([])
	_resonance_field.clear_temporary_setup()
	_background.texture = null
	_background.visible = false
	_placeholder_background.visible = true
	_playable = false
	_set_playable_hud_visible(false)


func configure_playable_scene(
	config: Dictionary,
	equipped_resonators: Array[ResonatorInstance],
	world_state: AdventureWorldState = null,
) -> void:
	clear_scene()
	_scene_id = StringName(config.get("id", "adventure"))
	_field_rect = config.get("field_rect", SceneUiContract.VIEW_RECT)
	_tools_available = config.get("tools_available", true)
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.configure(
			SceneUiContract.SceneType.ADVENTURE,
			String(config.get("ui_id", _scene_id)),
			String(config.get("title", "ADVENTURE")),
		)
	_world_state = world_state if world_state != null else AdventureWorldState.new()
	_equipped_resonators = equipped_resonators.duplicate()
	_selected_slot = 0
	_routed_down = false
	_volley_was_down = false
	_volley_cooldown = 0.0
	_place_cooldown = 0.0
	_volley_input_consumed = false
	_playable = true
	visible = true
	var background_texture: Texture2D = config.get("background")
	set_background(background_texture)
	_placeholder_background.visible = background_texture == null and not config.get("external_background", false)
	_placeholder_background.configure(
		String(config.get("title", "ADVENTURE PLACEHOLDER")),
		float(config.get("horizon_y", 390.0))
	)
	# In a mounted painting the coordinates are local to the illustration.
	# Screen-space menu offsets would cut a different strip off every room.
	var margin := 20.0 * _field_rect.size.x / SceneUiContract.STAGE_RECT.size.x
	_resonance_field.configure(_field_rect.grow(-margin) if _resonance_field.physical_pairs else DEFAULT_PLACEMENT_RECT.intersection(_field_rect))
	_restore_blueprint_modifiers()
	for item_data in config.get("items", []):
		var definition := AdventureItemDefinition.from_dict(item_data)
		var item: AdventureItem
		if definition.runtime_scene != null:
			item = definition.runtime_scene.instantiate() as AdventureItem
		else:
			item = AdventureItem.new()
			if definition.runtime_script != null:
				item.set_script(definition.runtime_script)
		assert(item != null, "Custom Adventure item scenes and scripts must extend AdventureItem.")
		var initial_state := _world_state.item_state(_scene_id, definition.item_id, definition.initial_state)
		item.configure(
			definition,
			initial_state,
			_world_state.item_enabled(_scene_id, definition.item_id, definition.initially_enabled),
			_world_state.item_visible(_scene_id, definition.item_id, definition.initially_visible),
		)
		_layered_sprites.add_child(item)
		_items.append(item)
		_items_by_id[definition.item_id] = item
	_resonance_field.set_items(_items)
	_set_playable_hud_visible(true)
	_set_objective(String(config.get("intro_text", "Осмотрите сцену или разместите Резонаторы.")))
	_refresh_selection_hud()
	_update_hover()


func leave_playable_scene() -> void:
	_resonance_field.clear_temporary_setup()
	_set_prying_mode(false)
	var cursor := field_cursor()
	if cursor != null: cursor.set_field_focus()
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.clear_focus_context()
	_playable = false
	_input_suspended = false
	_directional_aim_active = false
	_volley_was_down = false
	_volley_input_consumed = false
	_set_playable_hud_visible(false)


func world_state() -> AdventureWorldState:
	return _world_state


func resonance_field() -> AdventureResonanceField:
	return _resonance_field


func adventure_items() -> Array[AdventureItem]:
	return _items.duplicate()


func item_by_id(item_id: StringName) -> AdventureItem:
	return _items_by_id.get(item_id) as AdventureItem


func set_equipped_resonators(equipped_resonators: Array[ResonatorInstance]) -> void:
	_equipped_resonators = equipped_resonators.duplicate()
	_selected_slot = clampi(_selected_slot, 0, maxi(0, _equipped_resonators.size() - 1))
	_refresh_selection_hud()


func select_resonator_slot(slot_index: int) -> void:
	if _equipped_resonators.is_empty():
		return
	_selected_slot = clampi(slot_index, 0, _equipped_resonators.size() - 1)
	_set_prying_mode(false)


func select_prying_tool() -> void:
	_set_prying_mode(true)


func deselect_prying_tool() -> void:
	_set_prying_mode(false)


func toggle_prying_tool() -> bool:
	_set_prying_mode(not _prying_mode)
	return _prying_mode


func is_prying_tool_selected() -> bool:
	return _prying_mode


func cancel_directional_placement() -> void:
	_directional_aim_active = false
	if is_instance_valid(_aim_preview): _aim_preview.hide()


func place_selected_resonator(position: Vector2, front_angle: float = 0.0) -> bool:
	if _resonance_field.physical_pairs and _place_cooldown > 0.0:
		return false
	if not _tools_available or _equipped_resonators.is_empty() or _prying_mode:
		return false
	var placed := _resonance_field.place(_equipped_resonators[_selected_slot], position, front_angle)
	if placed:
		# Restores use the field directly and never replay placement.
		_place_cooldown = ResonatorGameplayRules.RESONATOR_PLACE_COOLDOWN
		if _audio != null: _audio.play_global(&"resonator.place.player")
		_selected_slot = (_selected_slot + 1) % _equipped_resonators.size()
		var next_instance := _equipped_resonators[_selected_slot]
		var next_label: String = String(ResonanceCatalog.color_spec(next_instance.color_index)["ru"])
		if TranslationServer.get_locale().begins_with("en"):
			_set_status("Instrument placed. Next in the Blueprint: %s." % ResonanceCatalog.color_spec(next_instance.color_index)["en"])
		else:
			_set_status("Резонатор установлен. Следующий по Чертежу: %s." % next_label)
		_refresh_selection_hud()
	return placed


func apply_item_interaction(item_id: StringName, mode: StringName = &"inspect") -> Dictionary:
	var item := item_by_id(item_id)
	if item == null:
		return {}
	var result := item.apply_prying_tool() if mode == &"pry" else item.interact()
	if mode == &"pry":
		_resonance_field.deploy_prying_tool(item.center_position())
		if _audio != null:
			if result.get("changed", false): _audio.play_global(&"crossbar.install.quick")
			else: _audio.play_material("blocked")
	_apply_item_result(item, result)
	return result


func apply_resonance_to_item(item_id: StringName, resonance_id: StringName) -> Dictionary:
	var item := item_by_id(item_id)
	if item == null:
		return {}
	var result := item.apply_resonance(resonance_id)
	_apply_item_result(item, result)
	return result


func add_layered_sprite(
	texture: Texture2D,
	position: Vector2,
	z_layer: int = 0,
	interaction_id: StringName = &"",
	centered: bool = true,
) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = position
	sprite.centered = centered
	sprite.z_index = z_layer
	_layered_sprites.add_child(sprite)
	if not String(interaction_id).is_empty():
		_interactive_sprites.append({"sprite": sprite, "interaction_id": interaction_id})
	return sprite


func show_presentation(config: Dictionary, language: String) -> void:
	_playable = false
	_input_suspended = true
	_overlay_mode = &"presentation"
	_set_playable_hud_visible(false)
	visible = true
	_interlude_overlay.show_interlude(config, language)


func show_playable_dialogue(config: Dictionary, language: String) -> void:
	if not _playable or config.is_empty():
		return
	_hide_dialogue_scene_items(config)
	_input_suspended = true
	_overlay_mode = &"playable_dialogue"
	_resonance_field.process_mode = Node.PROCESS_MODE_DISABLED
	_set_playable_hud_visible(true)
	_interlude_overlay.show_interlude(config.merged({"in_field": true}, true), language)


func is_playable_dialogue_active() -> bool:
	return _overlay_mode == &"playable_dialogue" and _interlude_overlay.is_active()


func set_language(language: String) -> void:
	if is_instance_valid(_interlude_overlay):
		_interlude_overlay.set_language(language)
	if is_instance_valid(_ability_hud):
		_ability_hud.set_language(language)


func set_input_suspended(suspended: bool) -> void:
	_input_suspended = suspended
	if suspended:
		_on_ui_visibility_changed()


func _on_ui_visibility_changed() -> void:
	if not is_inside_tree(): return
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if _input_suspended or (scene_ui != null and not scene_ui.ability_visible()):
		cancel_directional_placement()
		_routed_down = false
		_advance_volley_input(false)
		_volley_requires_release = true


func presentation_overlay() -> InterludeOverlay:
	return _interlude_overlay


func _input(event: InputEvent) -> void:
	# The held action is polled every beat, even if a GUI control takes the
	# original press. A press outside the artwork must never start a series.
	if not _playable or routed_input or not event is InputEventMouseButton: return
	if event.is_action_pressed("resonator_volley") and not _field_rect.has_point(event.position):
		_volley_requires_release = true


func _unhandled_input(event: InputEvent) -> void:
	if routed_input or not visible:
		return
	if _playable:
		_handle_playable_input(event)
		return
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var pointer := get_global_mouse_position()
	for index in range(_interactive_sprites.size() - 1, -1, -1):
		var entry: Dictionary = _interactive_sprites[index]
		var sprite: Sprite2D = entry["sprite"]
		if not is_instance_valid(sprite) or not sprite.visible or sprite.texture == null:
			continue
		var local_pointer := sprite.to_local(pointer)
		var texture_size := sprite.texture.get_size()
		var rect := Rect2(-texture_size * 0.5 if sprite.centered else Vector2.ZERO, texture_size)
		if rect.has_point(local_pointer):
			interaction_requested.emit(entry["interaction_id"])
			get_viewport().set_input_as_handled()
			return


func _handle_playable_input(event: InputEvent) -> void:
	if _input_suspended:
		return
	if event is InputEventMouse:
		_pointer_position = event.position
	if event is InputEventMouseMotion:
		_update_hover()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and _directional_aim_active:
			cancel_directional_placement()
			_set_status("Placement cancelled. The queue is unchanged." if TranslationServer.get_locale().begins_with("en") else "Установка отменена. Очередь не изменена.")
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed and not _field_rect.has_point(event.position):
		return
	if event.is_action_pressed("crossbar"):
		if not _tools_available: return
		if toggle_prying_tool():
			_set_status(("Prying Tool selected. LMB uses it on an object; %s puts it away." if TranslationServer.get_locale().begins_with("en") else "Ковырялка выбрана. ЛКМ — применить к предмету; %s — убрать.") % _action_prompt(&"crossbar"))
		else:
			_set_status(("Prying Tool put away. %s places the next Blueprint instrument." if TranslationServer.get_locale().begins_with("en") else "Ковырялка убрана. %s ставит следующий прибор по Чертежу.") % _action_prompt(&"place_resonator"))
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("place_resonator") or event.is_action_released("place_resonator"):
		_handle_place_button(event)
		return
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var item := _top_item_at(_pointer_position)
			if item != null:
				_volley_input_consumed = true
				apply_item_interaction(item.definition.item_id, &"pry" if _prying_mode else &"inspect")
				get_viewport().set_input_as_handled()
			elif _tools_available and event.is_action_pressed("resonator_volley") and not _volley_requires_release:
				_advance_volley_input(true)
		else:
			if not _volley_input_consumed:
				_advance_volley_input(false)
			_volley_input_consumed = false


func _advance_volley_input(volley_down: bool) -> void:
	if not volley_down:
		if _volley_was_down:
			_resonance_field.remove_persistent_waves()
		_volley_was_down = false
		return
	if not _volley_was_down:
		if (not _resonance_field.physical_pairs or _volley_cooldown <= 0.00001) and _resonance_field.fire_volley(false):
			_volley_cooldown = ResonatorGameplayRules.RESONATOR_VOLLEY_INTERVAL
	elif _volley_cooldown <= 0.00001 and _resonance_field.fire_volley(true):
		_volley_cooldown += ResonatorGameplayRules.RESONATOR_VOLLEY_INTERVAL
	_volley_was_down = true


func _action_prompt(action: StringName) -> String:
	var settings := get_node_or_null("/root/Settings") as SettingsMenu
	var prompt := settings.get_action_short_text(action) if settings != null else "—"
	return prompt.replace("RMB", "ПКМ").replace("LMB", "ЛКМ") if not TranslationServer.get_locale().begins_with("en") else prompt


func _handle_place_button(event: InputEvent) -> void:
	if not _tools_available or _equipped_resonators.is_empty() or _prying_mode:
		return
	var instance := _equipped_resonators[_selected_slot]
	var directional: bool = ResonanceCatalog.color_spec(instance.color_index)["geometry"] == "line"
	if event.is_action_pressed("place_resonator"):
		if not _resonance_field.placement_rect.has_point(_pointer_position):
			return
		if directional:
			_directional_aim_active = true
			_directional_pointer_start = _pointer_position
			_directional_origin = _resonance_field.placement_position(_pointer_position)
		else:
			place_selected_resonator(_pointer_position)
	else:
		if not _directional_aim_active:
			return
		if event is InputEventMouseButton and event.canceled:
			cancel_directional_placement()
			get_viewport().set_input_as_handled()
			return
		var aim := _pointer_position - _directional_pointer_start
		if aim.length() >= DIRECTIONAL_DRAG_MIN:
			place_selected_resonator(_directional_origin, aim.angle())
		else:
			_set_status("Hold the placement button, drag to aim, then release. A click leaves placement unchanged." if TranslationServer.get_locale().begins_with("en") else "Удерживайте кнопку установки, поведите в нужную сторону и отпустите. Клик не меняет расстановку.")
		_directional_aim_active = false
	get_viewport().set_input_as_handled()


func _top_item_at(point: Vector2) -> AdventureItem:
	var top: AdventureItem
	for item in _items:
		if not item.hit_test(point):
			continue
		if top == null or item.z_index > top.z_index or (
			item.z_index == top.z_index and item.get_index() > top.get_index()
		):
			top = item
	return top


func _update_hover() -> void:
	var top := _top_item_at(_pointer_position) if _field_rect.has_point(_pointer_position) else null
	for item in _items:
		item.set_hovered(item == top)
	if not routed_input:
		var cursor := field_cursor()
		if cursor != null:
			var passage := top != null and top.definition.kind == &"door" and top.state == &"open"
			cursor.set_field_focus(top != null, &"T" if passage else &"")
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui == null:
		return
	if top == null:
		scene_ui.clear_focus_context()
	else:
		scene_ui.set_focus_context(top.definition.label.to_upper())


func _on_volley_fired(_fronts: Array[Dictionary]) -> void:
	if _audio != null: _audio.play_global(&"wave.launch.purple")


func _on_wave_contact(item: AdventureItem, wave: Dictionary) -> void:
	_apply_item_result(item, item.apply_wave(wave))


func _on_resonance_contact(item: AdventureItem, resonance_id: StringName, group: Dictionary) -> void:
	if resonance_id == &"yz" and _scene_id == &"prologue_11_blueprint_cause" and item.definition.item_id == &"ordered_target" and not _yellow_precedes_green():
		if _audio != null: _audio.play_material("partial")
		var language := "en" if TranslationServer.get_locale().begins_with("en") else "ru"
		_set_status(String(PrologueFourRoomCatalog.trio_order_story()["order"]["wrong_order"]["text"][language]))
		return
	var edge_index := _resonance_field.edge_index_for_group(group)
	var commands := _resonance_field.consume_adventure_event({
		"type": &"resonance_hit",
		"edge_index": edge_index,
		"item_id": item.definition.item_id,
		"target_id": item.definition.item_id,
		"position": item.center_position(),
	})
	var impact_multiplier := 1.0
	for command in commands:
		if StringName(command.get("type", &"")) == &"impact_multiplier":
			impact_multiplier *= float(command.get("multiplier", 1.0))
	var result := item.apply_resonance(resonance_id, impact_multiplier)
	# This exact hit was already routed through the shared modifier runtime with
	# its physical edge, so the generic result dispatcher must not consume it twice.
	result["modifier_event"] = &""
	_apply_item_result(item, result)


func _restore_blueprint_modifiers() -> void:
	var progress := get_node_or_null("/root/Progress") as ProgressState
	if progress == null:
		_resonance_field.configure_blueprint_modifiers([], [], [])
		return
	var layout := progress.snapshot(&"blueprint.layout")
	var inventory := progress.snapshot(&"modifier.inventory")
	_resonance_field.configure_blueprint_modifiers(
		layout.get("vertex_instance_ids", []),
		inventory.get("items", []),
		layout.get("edge_item_ids", []),
	)


func _yellow_precedes_green() -> bool:
	if _equipped_resonators.size() < 2:
		return false
	for index in range(_equipped_resonators.size()):
		var current: ResonatorInstance = _equipped_resonators[index]
		var following: ResonatorInstance = _equipped_resonators[(index + 1) % _equipped_resonators.size()]
		if current.color_index == 4 and following.color_index == 3:
			return true
	return false


func _apply_item_result(item: AdventureItem, result: Dictionary) -> void:
	if result.is_empty() or not bool(result.get("handled", false)):
		return
	if bool(result.get("changed", false)) and item.definition.persistent:
		_world_state.set_item_state(_scene_id, item.definition.item_id, item.state)
	for target_id in result.get("set_states", {}):
		var target := item_by_id(StringName(target_id))
		if target == null:
			continue
		target.set_state(StringName(result["set_states"][target_id]))
		if target.definition.persistent:
			_world_state.set_item_state(_scene_id, target.definition.item_id, target.state)
	for target_id in result.get("set_enabled", {}):
		var target := item_by_id(StringName(target_id))
		if target == null:
			continue
		var enabled := bool(result["set_enabled"][target_id])
		target.set_interaction_enabled(enabled)
		if target.definition.persistent:
			_world_state.set_item_enabled(_scene_id, target.definition.item_id, enabled)
	for target_id in result.get("set_visible", {}):
		var target := item_by_id(StringName(target_id))
		if target == null:
			continue
		var is_visible := bool(result["set_visible"][target_id])
		target.set_runtime_visible(is_visible)
		if target.definition.persistent:
			_world_state.set_item_visible(_scene_id, target.definition.item_id, is_visible)
	for acquired_id in result.get("acquire_items", []):
		_world_state.acquire_story_item(StringName(acquired_id))
	for secret_id in result.get("discover_secrets", []):
		_world_state.discover_secret(StringName(secret_id))
	_update_hover()
	var text := String(result.get("text", ""))
	if not text.is_empty():
		_set_status(text)
		item_response.emit(item.definition.item_id, text)
	var event_id := StringName(result.get("event", &""))
	if event_id == &"transition_requested":
		transition_requested.emit(item.definition.item_id)
	elif not event_id.is_empty():
		item_event.emit(event_id, item.definition.item_id, result.get("payload", {}).duplicate(true))
	var modifier_event := StringName(result.get("modifier_event", &""))
	if not modifier_event.is_empty():
		_resonance_field.consume_adventure_event({
			"type": modifier_event,
			"item_id": item.definition.item_id,
			"target_id": item.definition.item_id,
			"item_state": item.state,
			"position": item.center_position(),
		})


func _build_playable_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "PlayableHud"
	layer.layer = 100
	add_child(layer)
	_ability_hud = AbilityHud.new()
	_ability_hud.name = "AbilityHud"
	layer.add_child(_ability_hud)


func _set_playable_hud_visible(is_visible: bool) -> void:
	var hud := get_node_or_null("PlayableHud")
	if hud != null:
		hud.visible = is_visible


func _hide_dialogue_scene_items(dialogue: Dictionary) -> void:
	if not _dialogue_hidden_visibility.is_empty():
		return
	var dialogue_actors: Dictionary = {}
	for actor_id in dialogue.get("actors", []):
		var stable_id := StringName(actor_id)
		if not stable_id.is_empty():
			dialogue_actors[stable_id] = true
	for item in _items:
		var actor_id := item.definition.dialogue_actor_id
		if actor_id.is_empty() or not dialogue_actors.has(actor_id):
			continue
		_dialogue_hidden_visibility[item.definition.item_id] = item.visible
		item.visible = false
	_update_hover()


func _restore_dialogue_hidden_items() -> void:
	for item_id in _dialogue_hidden_visibility:
		var item := item_by_id(StringName(item_id))
		if is_instance_valid(item):
			item.visible = bool(_dialogue_hidden_visibility[item_id])
	_dialogue_hidden_visibility.clear()
	if _playable:
		_update_hover()


func field_cursor() -> PhaseCursor:
	return get_tree().get_first_node_in_group("phase_cursor") as PhaseCursor


func _set_prying_mode(active: bool) -> void:
	_prying_mode = active
	if active:
		_directional_aim_active = false
	var phase_cursor := field_cursor()
	if phase_cursor != null:
		phase_cursor.set_prying_tool_active(active)
	_refresh_selection_hud()


func _set_status(text: String) -> void:
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.show_feedback(text)


func _set_objective(text: String) -> void:
	var scene_ui := get_node_or_null("/root/SceneUI") as SceneUiRuntime
	if scene_ui != null:
		scene_ui.set_objective(text)


func _on_queue_changed(_entries: Array[Dictionary]) -> void:
	_refresh_selection_hud()


func _refresh_selection_hud() -> void:
	if not is_instance_valid(_ability_hud):
		return
	var queue_entries: Array[Dictionary] = []
	for entry in _resonance_field.queue_entries():
		var instance: ResonatorInstance = entry["instance"]
		var spec := ResonanceCatalog.color_spec(instance.color_index)
		queue_entries.append({
			"source_id": int(entry["source_id"]),
			"resonator_instance_id": instance.resonator_instance_id,
			"color": spec["color"],
			"symbol": spec["symbol"],
			"texture": ResonatorVisualCatalog.texture_for(instance.color_index, instance.visual_variant_id),
		})
	var limit := ResonatorGameplayRules.GAMEPLAY_RESONATOR_LIMIT
	var replacement_id := int(queue_entries[0]["source_id"]) if not queue_entries.is_empty() else -1
	var cycle_entries: Array[Dictionary] = []
	for instance in _equipped_resonators:
		var spec := ResonanceCatalog.color_spec(instance.color_index)
		cycle_entries.append({
			"resonator_instance_id": instance.resonator_instance_id,
			"color": spec["color"],
			"symbol": spec["symbol"],
			"texture": ResonatorVisualCatalog.texture_for(instance.color_index, instance.visual_variant_id),
		})
	var language := "ru"
	var settings := get_node_or_null("/root/Settings")
	if is_instance_valid(settings):
		language = settings.current_language
	_ability_hud.set_language(language)
	_ability_hud.set_state(
		1.0,
		true,
		1.0,
		not queue_entries.is_empty(),
		1.0,
		not _equipped_resonators.is_empty(),
		queue_entries.size(),
		limit,
	)
	_ability_hud.set_resonator_cycle(cycle_entries, _selected_slot, queue_entries, replacement_id)


func _on_overlay_finished() -> void:
	var completed_mode := _overlay_mode
	_overlay_mode = &""
	if completed_mode == &"playable_dialogue":
		_restore_dialogue_hidden_items()
		# The NPC press opened the overlay, so its mouse release may have been
		# consumed while input was suspended. Do not retain that click forever.
		_volley_input_consumed = false
		_volley_requires_release = true
		_input_suspended = false
		_resonance_field.process_mode = Node.PROCESS_MODE_INHERIT
		_set_playable_hud_visible(true)
		playable_dialogue_finished.emit()
		return
	_input_suspended = false
	presentation_finished.emit()
