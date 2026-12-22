extends "res://tests/violet_journey.gd"
## --headless --path godot --fixed-fps 30 --script res://tests/adventure_item_cursor.gd
## The same bag and phase cursor are used on the voyage and in the chapter.
const Presets := preload("res://scripts/developer/VioletPresets.gd")

func _aim(at: Vector2, item: String, opened := false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	await wait()
	var cursor: PhaseCursor = h.adventure.field_cursor()
	var compass := cursor._visual
	var sprite := cursor._item_sprite
	check(sprite.texture == h.good(item) and sprite.is_visible_in_tree() and sprite.modulate == Color.WHITE,
		"same visible sprite as the bag: " + item)
	check(compass.texture == PhaseCursor.CURSOR_TEXTURE and compass.is_visible_in_tree() and
		(compass.self_modulate.a == 1 or cursor._iris.visible or cursor._needle.visible), "ordinary cursor stays visible")
	check((compass.get_global_transform() * compass.pivot_offset).is_equal_approx(at), "contact stays on the pixel")
	check(cursor._iris.visible == opened, "the ring still opens on a socket")
	var rect := sprite.get_global_rect()
	check(root.get_visible_rect().encloses(rect) and not Rect2(at - compass.size * 0.6, compass.size * 1.2).intersects(rect),
		"object stays visible and clears the entire ring")
	if opened:
		await wait(5)
		check(sprite.get_global_rect() == rect, "opening the ring does not move the item")

func _empty() -> void:
	var cursor: PhaseCursor = h.adventure.field_cursor()
	check(h.armed.is_empty() and not cursor._item_sprite.visible and cursor._visual.texture == PhaseCursor.CURSOR_TEXTURE,
		"the item leaves the pointer with the hand")

func _run() -> void:
	Presets.prepare(root.get_node("Progress"), Presets.snapshot("z02"))
	change_scene_to_file(Presets.SCENE)
	await scene_changed
	if current_scene == null or not current_scene.has_method("good"):
		push_error("Violet stage did not load")
		quit(1)
		return
	h = current_scene
	await wait(5)
	await use_item("Гирька Ладьи")
	# The parcel on the right raises the left pan above its level position.
	await click(113,410,"o051")
	check(h.armed=="Гирька Ладьи" and h.mode=="use" and not h.world.recall("o049").get("weight",false),
		"blocked before unloading and fitting the scale, the weight stays in hand")
	await click(983,562,"o049")
	check(h.armed=="Гирька Ладьи" and not h.world.recall("o049").get("unloaded",false),
		"an item miss never triggers the target's default action")
	await _aim(SceneUiContract.DETAIL_BACK.get_center(), "Гирька Ладьи")
	for corner in [Vector2(1,1), Vector2(1279,1), Vector2(1,719), Vector2(1279,719)]:
		await _aim(corner, "Гирька Ладьи")
	await key(KEY_ESCAPE)
	_empty()
	check(h.active_id == "z02", "first Escape only puts the weight away")
	await use_item("Гирька Ладьи")
	await key(KEY_I)
	_empty()
	await key(KEY_ESCAPE)
	await click(983,562,"o049")
	await drag(Vector2(917,179),Vector2(718,142))
	await use_item("Мерная полоска")
	await click(113,489,"o051")
	check(h.armed=="Мерная полоска" and h.mode=="use", "wrong pan keeps the strip in hand")
	await _aim(h.art_space.to_global(Vector2(810,228)), "Мерная полоска", true)
	await click(810,228)
	_empty()
	await drag(Vector2(810,228),Vector2(723,229))
	await use_item("Гирька Ладьи")
	await _aim(h.art_space.to_global(Vector2(113,489)), "Гирька Ладьи", true)
	await click(113,489)
	_empty()
	await drag(Vector2(708,133),Vector2(813,141))
	check(h.step("L1/K02"),"weighing with both items")
	unload_current_scene()
	root.get_node("Audio").stop_all_sfx()
	root.get_node("Audio").stop_music(0.0)
	for i in 14:
		OS.delay_msec(10)
		await process_frame
	print("adventure_item_cursor: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
