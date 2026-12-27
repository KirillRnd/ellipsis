extends RefCounted
## Чертёж хранит экземпляры. Цвета в tri нужны правилам главы и старым сохранениям.

const VIOLET := [&"player-violet-tyrian", &"player-violet-lissajous", &"player-violet-third"]
const BLUE := [&"player-blue-first", &"player-blue-second"]
const BLUE_ITEMS := ["Первый Синий Резонатор", "Второй Синий Резонатор"]
const VARIANTS := [&"tyrian", &"lissajous", &"violet-sibling-3"]
const INSERTS := ["Вставка Крона", "Вставка из ниши", "Вставка из галереи", "Вставка Варна"]
const PATH_INSERTS := ["Переплетение", "Плотная спираль", "Перекрестие"]
const EFFECTS := [
	"Пара волн срабатывает и при небольшом опоздании одной из них.",
	"Волны обоих резонаторов на этом ребре один раз отражаются от края поля.",
	"Перенесённый прибор даёт ещё один залп с прежнего места.",
	"Все волны достигают предела и идут обратно. Ритм сохраняется.",
	"На двух других рёбрах действуют сразу обе их вставки.",
	"Волны обоих приборов на ребре проходят на один шаг дальше.",
	"Приборы на ребре после залпа меняются местами. Очередь прежняя.",
]

var _s: Dictionary
var _items: Dictionary


func _init(state: Dictionary, items: Dictionary = {}) -> void:
	_s = state
	_items = items


static func instance(id: StringName) -> ResonatorInstance:
	var blue := id in BLUE
	var variant: StringName = &"standard" if blue else VARIANTS[VIOLET.find(id)]
	return ResonatorInstance.new(id, int(blue), variant, ResonatorInstance.OwnershipState.BLUEPRINT)


func _owned() -> Array:
	var owned := VIOLET.duplicate()
	for i in BLUE.size():
		if BLUE_ITEMS[i] in _s.bag:
			owned.append(BLUE[i])
	return owned


func resonators() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in _owned():
		var item := instance(id)
		result.append({
			"instance_id": id, "color_index": item.color_index, "visual_variant_id": item.visual_variant_id,
			"label": "С%d" % (BLUE.find(id) + 1) if id in BLUE else "Ф%d" % (VIOLET.find(id) + 1),
		})
	return result


func modifiers() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var collection := INSERTS + PATH_INSERTS if _s.get("r26",false) else INSERTS
	for i in collection.size():
		var title: String = collection[i]
		if title not in _s.bag:
			continue
		if _items.is_empty():
			_items = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/art.json")).items
		result.append({
			"instance_id": StringName(title), "item_type": &"modifier", "central": i == 3,
			"label": title, "hint": "На этом ребре полоса резонанса шире." if i==0 and _s.get("r26",false) else EFFECTS[i],
			"texture": load(_items[title]),
		})
	return result


static func resolved_ids(colors: Array, saved: Array = [], bag: Array = []) -> Array[StringName]:
	var result: Array[StringName] = [&"", &"", &""]
	var blues := []
	for i in BLUE.size():
		if BLUE_ITEMS[i] in bag:
			blues.append(BLUE[i])
	# Испытания и старые снимки поля могут передавать только три цвета.
	if blues.size() < colors.count("С"):
		blues = BLUE.duplicate()
	# В старой главе фиолетовый корпус определялся номером вершины.
	if saved.is_empty():
		saved = VIOLET
	# Сначала закрепляем все известные экземпляры, включая неполный чертёж пролога.
	for i in mini(3, saved.size()):
		var id := StringName(str(saved[i]))
		var candidates: Array = blues if colors[i] == "С" else VIOLET
		if id in candidates and id not in result:
			result[i] = id
	for i in 3:
		if result[i] != &"":
			continue
		var candidates: Array = blues if colors[i] == "С" else VIOLET
		for id in candidates:
			if id not in result:
				result[i] = id
				break
	return result


func vertices() -> Array[StringName]:
	return resolved_ids(_s.tri, _s.vertex_ids, _s.bag)


func restore() -> void:
	if not _s.vertex_ids.is_empty():
		_s.vertex_ids = vertices()
	var inserts := []
	for i in 4:
		var title := str(_s.amp[i]) if i < _s.amp.size() else ""
		inserts.append(title if _fits(title, i, inserts) else "")
	_s.amp = inserts


func _fits(title: String, slot: int, installed: Array) -> bool:
	if title == "":
		return true
	return (title in INSERTS or (_s.get("r26",false) and title in PATH_INSERTS)) and title in _s.bag and title not in installed \
		and (title == INSERTS[3]) == (slot == 3)


func inherit_blueprint(ids: Array) -> void:
	if _s.vertex_ids.is_empty():
		_s.vertex_ids = resolved_ids(_s.tri, ids, _s.bag)


func set_colors(colors: Array) -> void:
	_equip(resolved_ids(colors, vertices(), _s.bag))


func apply(ids: Array, mods: Array) -> void:
	if ids.size() != 3 or mods.size() != 4:
		return
	var owned := _owned()
	var selected: Array[StringName] = []
	for value in ids:
		var id := StringName(str(value))
		if id not in owned or id in selected:
			return
		selected.append(id)
	var inserts := []
	for i in 4:
		var title := str(mods[i])
		if not _fits(title, i, inserts):
			return
		inserts.append(title)
	_s.amp = inserts
	_equip(selected)


func _equip(ids: Array[StringName]) -> void:
	var old := vertices()
	_s.vertex_ids = ids
	for i in 3:
		_s.tri[i] = "С" if ids[i] in BLUE else "Ф"
	if ids == old:
		return
	# В сохранённых комнатах i обозначает вершину, а точка принадлежит прибору.
	# Заменивший снятый прибор занимает его точку, как при автосборке по цвету.
	var remap := [ids.find(old[0]), ids.find(old[1]), ids.find(old[2])]
	for i in 3:
		if remap[i] == -1 and i not in remap:
			remap[i] = i
	for i in 3:
		if i not in remap:
			remap[remap.find(-1)] = i
	for room in _s.get("devices", {}).values():
		room.cursor = remap[int(room.get("cursor", 0)) % 3]
		var placements: Array = room.get("balls", []).duplicate()
		if not room.get("ghost", {}).is_empty():
			placements.append(room.ghost)
		for entry in placements:
			entry.i = remap[int(entry.i)]
			entry.c = _s.tri[entry.i]
