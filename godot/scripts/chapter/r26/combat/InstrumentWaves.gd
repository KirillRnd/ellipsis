extends ResonanceRuntime

## Общий залп личного Чертежа в Adventure и Arena. Ключ — экземпляр
## прибора. Цвет и порядок постановки не определяют ребро.
const Rules := preload("res://scripts/resonance/ResonatorGameplayRules.gd")
const PATHS := {"g": "Переплетение", "s": "Плотная спираль", "o": "Перекрестие"}
const WIDE := "Вставка Крона"
const MIRROR := "Вставка из ниши"
const COPY := "Вставка из галереи"
const RETURN := "Вставка Варна"
var returns := false
var vertices: Array = []
var effects := [[], [], []]
var crossing := -1
var frame := SceneUiContract.ARENA_RECT
var echo := {}
var native_count := 0
var glass: Node2D


func configure(ids: Array, gear: Array, bounds: Rect2) -> void:
	vertices = ids.duplicate()
	frame = bounds
	returns = gear[3] == RETURN
	crossing = gear.find(PATHS.o)
	var weave := gear.find(PATHS.g)
	for i in 3:
		effects[i] = []
		if gear[i] not in ["", PATHS.g]: effects[i].append(gear[i])
		if weave >= 0 and weave != i:
			var opposite: String = gear[3 - weave - i]
			if not opposite.is_empty(): effects[i].append(opposite)


func applies(vertex: int, title: String) -> bool:
	return vertex >= 0 and (title in effects[vertex] or title in effects[(vertex + 2) % 3])


func edge(a: Dictionary, b: Dictionary) -> int:
	if a.owner != &"player" or b.owner != &"player": return -1
	var i := vertices.find(a.resonator_instance_id)
	var j := vertices.find(b.resonator_instance_id)
	if i < 0 or j < 0 or i == j: return -1
	return i if (i + 1) % 3 == j else j


func _mirrors(origin: Vector2, limit: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for p: Vector2 in [
		Vector2(2 * frame.position.x - origin.x, origin.y),
		Vector2(2 * frame.end.x - origin.x, origin.y),
		Vector2(origin.x, 2 * frame.position.y - origin.y),
		Vector2(origin.x, 2 * frame.end.y - origin.y),
	]:
		if p.distance_to(p.clamp(frame.position, frame.end)) <= limit:
			result.append(p)
	return result


func fire_volley(sources: Array[Dictionary], cascade_mode := false, initial_age := 0.0) -> void:
	var raw := sources.duplicate()
	native_count = sources.size()
	if not echo.is_empty():
		raw.append(echo)
		echo = {}
	var volley := raw.duplicate()
	for source in raw:
		if source.owner != &"player": continue
		var i := vertices.find(source.resonator_instance_id)
		if i < 0: continue
		var limit := Rules.RESONATOR_EFFECT_RADIUS
		if applies(i, PATHS.s):
			limit += Rules.D
			source.effect_radius = limit
		if applies(i, MIRROR):
			# Каждая точка на кромке возвращает свой луч один раз.
			# Образы за стенами не участвуют в повторном отражении.
			for p in _mirrors(source.origin, limit):
				var back: Dictionary = source.duplicate()
				back.origin = p
				volley.append(back)
	var number := _next_volley_index
	super.fire_volley(volley, cascade_mode, initial_age)
	if not returns: return
	for wave in waves:
		if wave.volley_index != number or wave.owner != &"player" or wave.geometry != "circle":
			continue
		if not vertices.has(wave.resonator_instance_id): continue
		wave.turnaround = wave.lifetime
		wave.lifetime *= 2.0


func _front_extent(wave: Dictionary) -> float:
	if wave.has("turnaround") and wave.age > wave.turnaround:
		return maxf(0.0, wave.lifetime - wave.age) * ResonanceCatalog.CIRCLE_FRONT_SPEED
	return super._front_extent(wave)


func _advance_projections(groups: Dictionary, arena: Rect2) -> void:
	for kind in ["ff", "fs", "ss"]:
		if not groups.has(kind): continue
		var pairs: Array = groups[kind]
		for k in range(pairs.size() - 1, -1, -1):
			var pair: Dictionary = pairs[k]
			if pair.first.owner != &"player" or pair.second.owner != &"player":
				continue
			if pair.first.resonator_instance_id == pair.second.resonator_instance_id:
				# Эхо старого места и новые круги одного прибора не дают
				# владельцу вторую вершину Чертежа.
				pairs.remove_at(k)
				continue
			var index := edge(pair.first, pair.second)
			if index >= 0 and WIDE in effects[index]:
				pair.extra_width = Rules.SNAP_STEP * .5
		if pairs.is_empty(): groups.erase(kind)
	super._advance_projections(groups, arena)


func _rebuild_snapshot(arena: Rect2) -> void:
	super._rebuild_snapshot(arena)
	if is_instance_valid(glass):
		var groups: Dictionary = _snapshot.groups_by_type
		var raw := groups.duplicate()
		groups.erase("ss")
		glass.update_shapes(raw, _snapshot)


func clear() -> void:
	super.clear()
	echo = {}
	if is_instance_valid(glass): glass.clear_shapes()


## Залп ушёл из старых точек, следующая постановка и следующий залп
## видят новые. Записи очереди соответствуют узлам тех же экземпляров.
func exchange(field) -> bool:
	if crossing < 0: return false
	var a: StringName = vertices[crossing]
	var b: StringName = vertices[(crossing + 1) % 3]
	var pair := {}
	for entry in field.queue_entries():
		var id: StringName = entry.instance.resonator_instance_id
		if id == a or id == b: pair[id] = entry
	if not pair.has(a) or not pair.has(b): return false
	var before: Vector2 = pair[a].position
	pair[a].position = pair[b].position
	pair[b].position = before
	for source in field._sources:
		var id: StringName = source.resonator_instance.resonator_instance_id
		if pair.has(id):
			source.position = pair[id].position
			source.trigger()
	return true
