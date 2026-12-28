extends "res://scripts/chapter/TrialField.gd"

const Inlay := preload("res://scripts/chapter/r26/combat/Inlay.gd")
const Mask := preload("res://scripts/chapter/r26/combat/FrontMask.gd")
const Volley := preload("res://scripts/chapter/r26/combat/VolleyBatch.gd")
const SPECIAL := ["kk", "ss", "yy", "gold_gold"]
var ground
var inlay := Inlay.new()
var cutouts := Mask.new()
var streaks := Volley.new()
var pixel_mask := true


class BattleWaves extends EchoRuntime:
	func _front_extent(wave: Dictionary) -> float:
		if wave.color_index == 4 and wave.age > DIRECTIONAL_WAVE_LIFETIME:
			return maxf(0, wave.lifetime - wave.age) * ResonanceCatalog.LINE_FRONT_NORMAL_SPEED
		return super._front_extent(wave)

	func _advance_projections(groups: Dictionary, arena: Rect2) -> void:
		# В обсерватории мозаика лежит на самом полу, а не едет вместе с фронтом.
		var lab := groups.duplicate()
		lab.erase("gold_gold")
		super._advance_projections(lab, arena)


func setup(vertices: Array, amps: Array, ids: Array = []) -> void:
	super.setup(vertices, amps, ids)
	var waves := BattleWaves.new(false)
	waves.configure(_blueprint_vertex_ids, amps, SceneUiContract.ARENA_RECT)
	_runtime = waves
	add_child(inlay)
	add_child(streaks)
	add_child(cutouts)
	inlay.show_behind_parent = true
	configure_geometry({"arena_rect": SceneUiContract.ARENA_RECT})


func put(pointer: Vector2) -> bool:
	if ground != null and (not ground.can_place(pointer) or not ground.can_place(snap_placement_position(pointer))):
		return false
	return super.put(pointer)


func _enemy_damage(amount: int) -> int:
	if ground != null and ground.room == "d07/B6":
		return 7 if amount == ENEMY_RESONANCE_DAMAGE else 4
	if ground != null and ground.room == "d09/B1":
		return 6 if amount == ENEMY_RESONANCE_DAMAGE else 3
	return amount


func clear_waves() -> void:
	super.clear_waves()
	streaks.hide()
	inlay.clear_shapes()
	if cutouts.is_inside_tree(): cutouts.prepare([])


func launch(color: int, origin: Vector2, key: StringName, facing := 0.0, side := &"enemy",
		cut := 0.0) -> void:
	fire_external(color, origin, key, facing, side)
	var front: Dictionary = _runtime.waves.back()
	if color == 4:
		front.lifetime = ResonanceRuntime.DIRECTIONAL_WAVE_LIFETIME * 2.0
	if cut > 0.0:
		front.gap_half_angle = cut
	if _audio:
		var sound: StringName = WAVE_AUDIO_EVENTS.get(ResonanceCatalog.color_spec(color).id, &"wave.launch.purple")
		_audio.play_2d(sound, origin)


func _rebuild_render_model() -> void:
	# Фронты и Ф/Ф, Ф/С по-прежнему рисует общее поле. Живущие
	# после расхождения волн фигуры имеют собственные фазы и память.
	if not inlay.is_inside_tree():
		super._rebuild_render_model()
		return
	var current: Dictionary = _snapshot.groups_by_type
	var ordinary := current.duplicate()
	for kind in SPECIAL:
		ordinary.erase(kind)
	var base := _snapshot.duplicate()
	base.groups_by_type = ordinary
	var mask := pixel_mask and cutouts.is_inside_tree() and cutouts.prepare(base.safe_zones)
	if mask and streaks.bake(ordinary.get("fs",[]),float(base.simulation_age),base.safe_zones,cutouts):
		base.groups_by_type = ordinary.duplicate()
		base.groups_by_type.erase("fs")
	else:
		streaks.hide()
	_render_commands = Contact.build_snapshot(base, arena_rect, cutouts.mark if mask else Callable())
	_snapshot = base.duplicate()
	_snapshot.groups_by_type = ordinary.duplicate()
	inlay.update_shapes(current, _snapshot)


func _pair_contact(group: Dictionary, point: Vector2, radius: float, legacy_radius: float) -> bool:
	if group.has("cells"):
		return inlay.contains(group, point, radius)
	return super._pair_contact(group, point, radius, legacy_radius)
