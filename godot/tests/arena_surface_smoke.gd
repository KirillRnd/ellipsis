extends SceneTree

## godot --headless --path godot --fixed-fps 30 --script res://tests/arena_surface_smoke.gd
const PLAYER := preload("res://scenes/Player.tscn")
const Trial := preload("res://scripts/chapter/ChapterTrial.gd")
const Catalog := preload("res://scripts/adventure/PrologueArenaCatalog.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 12:
			push_error(label)


# Проверяем радиус по реальным непрозрачным точкам, без пустых полей атласа.
func _radius(tex: Texture2D, transform: Transform2D, rear: float) -> float:
	var image := tex.get_image()
	if image == null or image.is_empty():
		return INF
	if image.is_compressed() and image.decompress() != OK:
		return INF
	var farthest := 0.0
	var used := image.get_used_rect()
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			if image.get_pixel(x, y).a < 0.04:
				continue
			var p := transform * Vector2(x + 0.5, y + 0.5)
			p.y -= clampf(p.y, 0.0, rear)
			farthest = maxf(farthest, p.length_squared())
	return sqrt(farthest)


func _poses(player: PlayerController) -> void:
	var visual: Node2D = player.get_node("VisualRoot")
	var body: AnimatedSprite2D = visual.get_node("Body")
	var frames := body.sprite_frames
	for name in frames.get_animation_names():
		for i in frames.get_frame_count(name):
			var tex := frames.get_frame_texture(name, i)
			var offset := -tex.get_size() * 0.5
			if name == "dash":
				offset += PlayerController.DASH_FRAME_OFFSETS[i]
			var rear := PlayerController.DASH_REAR if name == "dash" and i == 0 else 0.0
			var radius := _radius(tex, (visual.transform * body.transform).translated_local(offset), rear)
			_check(radius > 0 and radius < PlayerController.POSE_RADIUS, "%s #%d: %.2f" % [name, i, radius])
	var tool: Sprite2D = visual.get_node("CrossbarPivot/Crossbar/Visual")
	var radius := _radius(tool.texture, tool.global_transform, 0)
	_check(radius > 0 and radius < PlayerController.POSE_RADIUS, "Ковырялка: %.2f" % radius)


func _corners(player: PlayerController, surface: Rect2, id: String) -> void:
	var b := player.movement_bounds
	var safe := surface.grow(-PlayerController.POSE_RADIUS + 0.01)
	_check(safe.encloses(b), id + " опора целиком внутри настила")
	var body: AnimatedSprite2D = player.get_node("VisualRoot/Body")
	for corner in [b.position, b.end, Vector2(b.end.x, b.position.y), Vector2(b.position.x, b.end.y)]:
		player.reset_for_encounter(corner)
		player.play_action(&"dash")
		for step in 16:
			var direction := Vector2.RIGHT.rotated(TAU * step / 16)
			player._last_move_dir = direction * (0.6 if step % 2 else 1.0)
			player._update_visual_state(direction)
			var anchor := body.to_global(body.offset - PlayerController.DASH_FRAME_OFFSETS[0])
			var heel := anchor - direction * PlayerController.DASH_REAR
			_check(safe.has_point(anchor) and safe.has_point(heel) and player.global_position == corner,
				"%s рывок из %s, направление %d" % [id, corner, step])


func _run() -> void:
	root.get_node("Progress").persistence_enabled = false
	var player := PLAYER.instantiate() as PlayerController
	root.add_child(player)
	_poses(player)
	for id in Catalog.PROFILES:
		var profile := Catalog.profile(id)
		Catalog.configure_player(player, profile)
		_corners(player, Catalog.WALKABLE_SURFACES[profile.background], profile.scene_id)
		player.reset_for_encounter(profile.player_spawn)
		_check(player.global_position == profile.player_spawn, "Старт " + profile.scene_id)
		if profile.exit.mode == &"gate":
			Input.action_press("move_up")
			for tick in 160:
				await physics_frame
				if is_equal_approx(player.global_position.y, player.movement_bounds.position.y):
					break
			Input.action_release("move_up")
			_check(profile.exit.trigger.has_point(player.global_position), "Выход " + profile.scene_id)
		else:
			_check(player.movement_bounds.encloses(profile.boss.movement_bounds), "Наследство доступно в любом месте боя")
			var start := player.movement_bounds.position
			player.reset_for_encounter(start)
			Input.action_press("move_right")
			Input.action_press("dash")
			await physics_frame
			await physics_frame
			Input.action_release("dash")
			Input.action_release("move_right")
			for tick in 24:
				await physics_frame
			var expected := start + Vector2.RIGHT * PlayerController.DASH_DISTANCE
			_check(player.global_position.is_equal_approx(expected), "Рывок вдоль борта без сдвига или прибавки длины")
	player.queue_free()
	await process_frame
	var trial := Trial.new()
	root.add_child(trial)
	for id in Trial.TITLES:
		trial.begin(id, {})
		_check(trial.player.position == trial.board.origin, "Старт " + id)
		if id == "sea":
			_check(trial.player.movement_bounds.size.y == 0, "Румпель управляет только поперечным ходом")
			continue
		var projection := SceneUiContract.fit_art(SceneUiContract.VIEW_RECT, Trial.AREA)
		_corners(trial.player, projection * trial.board.WALKABLE_SURFACES[id], id)
	trial.queue_free()
	await process_frame
	print("Arena surfaces: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)
