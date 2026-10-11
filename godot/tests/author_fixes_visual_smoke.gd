extends SceneTree

var failed := false
func check(value: bool, label: String) -> void:
	if not value:
		failed = true
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var cursor := PhaseCursor.new()
	root.add_child(cursor)
	cursor._set_pointer_position(Vector2(500, 300))
	cursor.set_prying_tool_active(true)
	check((cursor._visual.position + cursor._visual.pivot_offset).is_equal_approx(cursor._pointer_position), "working tip is exact input hotspot")
	check(is_equal_approx(cursor._visual.rotation, PI / 4.0), "shaft extends down-right from tip")
	cursor.set_prying_tool_active(false)
	check(cursor._visual.size == Vector2(54,54) and cursor._visual.modulate.a == 1.0, "ordinary v7 mouse compass")
	var instance := ResonatorInstance.new(&"check", 2, &"babylon", ResonatorInstance.OwnershipState.PLACED)
	var resonator := GameplayResonator.new()
	root.add_child(resonator)
	resonator.configure_instance(instance, 1, 0.0)
	resonator.trigger()
	resonator._process(0.0)
	check(resonator._sprite.scale.is_equal_approx(ResonatorVisualCatalog.world_scale(resonator._sprite.texture) * 1.096), "sprite deviation exactly 0.8 of 0.12")
	var target := AdventureItem.new()
	root.add_child(target)
	var definition := AdventureItemDefinition.new()
	definition.item_id = &"check_target"
	definition.rect = Rect2(100,200,80,80)
	definition.health_bar = true
	target.configure(definition, &"default")
	var origin := target.center_position()
	target.set_state(&"activated")
	target._process(0.03)
	check(target.center_position() == origin and target.position == Vector2(100,200), "feedback never moves physical target")
	check(target._target_hit_left > 0.0 and target._target_defeat_left > 0.0, "hit and destruction feedback always enabled")
	target.queue_free()
	resonator.queue_free()
	cursor.queue_free()
	await process_frame
	print("author_fixes_visual_smoke: ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
