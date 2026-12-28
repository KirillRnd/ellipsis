extends ArenaResonanceField

## Арены главы используют общий расчёт фронтов, пересечений и защиты.
## Приёмники здесь неподвижны и могут реагировать на выбранное ребро.

const REACH := ResonatorGameplayRules.RESONATOR_EFFECT_RADIUS
const Equipment := preload("res://scripts/chapter/ChapterEquipment.gd")
const STEP := ResonatorGameplayRules.SNAP_STEP


const EchoRuntime := preload("res://scripts/chapter/r26/combat/InstrumentWaves.gd")


var devices: Array[ResonatorInstance] = []
var cycle: Array[Dictionary] = []
var cursor := 0
var inserts: Array = []
var previous: Dictionary = {}
var cache_fronts := true


func setup(vertices: Array, amps: Array, ids: Array = []) -> void:
	clear_field()
	var echoes := EchoRuntime.new(false)
	_runtime = echoes
	configure_geometry({})
	inserts = amps.duplicate()
	devices.clear()
	cycle.clear()
	cursor = 0
	previous.clear()
	var resolved := Equipment.resolved_ids(vertices, ids)
	echoes.configure(resolved, amps, arena_rect)
	for i in 3:
		var instance_id := resolved[i]
		var item := Equipment.instance(instance_id)
		_blueprint_vertex_ids[i] = instance_id
		devices.append(item)
		cycle.append({
			"resonator_instance_id": instance_id,
			"texture": ResonatorVisualCatalog.texture_for_instance(item),
			"symbol": vertices[i],
			"color": ResonanceCatalog.color_spec(item.color_index).color,
		})


func _installed(i: int, title: String) -> bool:
	return _runtime.applies(i, title)


func put(pointer: Vector2) -> bool:
	var next := devices[cursor]
	var where := snap_placement_position(pointer)
	var removed := {}
	for entry in queue_entries():
		if entry.instance == next:
			removed = entry
		elif where.distance_to(entry.position) < STEP:
			return false
	if not place(next, pointer):
		return false
	if not removed.is_empty() and _installed(cursor, "Вставка из галереи"):
		previous = next.runtime_spec(removed.source_id, removed.position, 0.0, &"player")
	cursor = (cursor + 1) % 3
	return true


func _source_specs() -> Array[Dictionary]:
	var raw := super._source_specs()
	if not previous.is_empty():
		raw.append(previous)
		previous = {}
	return raw


func fire_volley(long_spiral := false, initial_age := 0.0) -> bool:
	if not super.fire_volley(long_spiral, initial_age): return false
	_runtime.exchange(self)
	return true


func _draw() -> void:
	super._draw()
	if not previous.is_empty():
		draw_arc(previous.origin, 20, 0, TAU, 48, Color("c9def8"), 2, true)
		draw_circle(previous.origin, 14, Color("83b9fc59"))


func protected_at(p: Vector2) -> bool:
	return ResonatorGameplayRules.point_suppressed_by_prying_tools(p, _runtime.prying_tools)


## Receiver windows and damage use the same physical front. The sluice
## keeps separate marks so a single flash can never consume a blue pair.
func wave_hits(p: Vector2, radius: float, marks: Dictionary) -> int:
	if Contact.suppressed(_snapshot, p):
		return 0
	return _visible_hits(p, radius, marks)


func _visible_hits(p: Vector2, radius: float, marks: Dictionary) -> int:
	var fronts: Dictionary = _snapshot.get("front_points", {}) if cache_fronts else {}
	var total := 0
	for wave in _runtime.waves:
		if ResonanceRuntime.wave_side(wave) != &"player":
			continue
		var returning: bool = wave.has("turnaround") and wave.age > wave.turnaround
		var mark := -int(wave.id) if returning else int(wave.id)
		if marks.has(mark) or not DeveloperWaveGeometry.cached_front_intersects_circle(wave, p, radius, fronts):
			continue
		marks[mark] = true
		total += 1
	return total


## Одно касание на цель и волну. На обратном пути можно попасть вторично.
## Маяк шлюза требует синюю пару, остальным приёмникам достаточно одиночной волны.
func impact(p: Vector2, radius: float, marks: Dictionary, blue_pair := false) -> int:
	if Contact.suppressed(_snapshot, p):
		return 0
	var total := 0 if blue_pair else _visible_hits(p, radius, marks) * DIRECT_WAVE_DAMAGE
	if physical_pairs:
		total = mini(total, DIRECT_WAVE_DAMAGE)
	for groups in _snapshot.get("groups_by_type", {}).values():
		for group in groups:
			if not _group_can_damage_targets(group) or marks.has(group.resonance_key):
				continue
			var a := int(group.first.color_index)
			var b := int(group.second.color_index)
			if blue_pair and (a != 1 or b != 1):
				continue
			# Встреча с внешним источником даёт резонанс без личного ребра.
			var bonus := float(group.get("extra_width", 0.0))
			# В старых испытаниях у узлов остался запас в одну клетку
			# (со вставкой Крона — полторы). В r26 работает сама нить.
			var hit := _pair_contact(group, p, radius, radius + STEP + bonus)
			if not hit and not physical_pairs and group.resonance.id in ["ff", "fs"]:
				hit = _node_contact(group, p, radius + STEP + bonus)
			if hit:
				marks[group.resonance_key] = true
				var amount := SAME_COLOR_RESONANCE_DAMAGE if a == b else MIXED_RESONANCE_DAMAGE
				total = maxi(total, amount) if physical_pairs else total + amount
	return total
