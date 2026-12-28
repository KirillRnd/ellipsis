extends RefCounted
## Срезы реального прохождения. В двух точках у Тиу одна локация,
## но разные истории, предметы, состояние Журнала и Чертежа.
const ROOT := "res://content/developer/checkpoints/"
const ROWS := {
	"save:beacon": {
		"room": "beacon",
		"title": ["Лиловый · Плавучий маяк", "Lilac · Floating beacon"],
		"note": ["Море позади. Впереди лагерь Рахна\nи осаждённый город.", "Beyond the sea lie Rahn’s camp\nand the besieged city."],
	},
	"save:tiu": {
		"room": "hub",
		"title": ["Синий · У Тиу", "Blue · At Tiu’s"],
		"note": ["Первый визит в мастерскую.\nВсе три дороги ещё впереди.", "First visit to the workshop.\nAll three routes are open."],
	},
	"save:well": {
		"room": "hub",
		"title": ["Синий · Перед встречей с Варном", "Blue · Before meeting Varn"],
		"note": ["Снова у Тиу. Все шесть подарков\nсобраны. Варн ещё в колодце.", "Back at Tiu’s with all six gifts.\nVarn is still in the well."],
	},
	"save:stone": {
		"room": "line",
		"title": ["Синий · У камня перед финалом", "Blue · At the stone before the finale"],
		"note": ["Шесть подарков и вставка Варна.\nРешение у карты ещё впереди.", "Six gifts and Varn’s centrepiece.\nThe choice at the map lies ahead."],
	},
}


static func catalogue(english: bool) -> Array:
	var entries := []
	for id in ROWS:
		var row: Dictionary = ROWS[id]
		entries.append({"id": id, "code": "%02d" % (entries.size() + 1),
			"disc": "saves", "kind": "save", "name": row.title[int(english)],
			"room": row.room, "note": row.note[int(english)]})
	return entries


static func read(id: String) -> Dictionary:
	if not ROWS.has(id): return {}
	# Временный узел вне дерева не мигрирует слоты. У действующего Progress
	# чтение с диска при F5 уже выключено вместе с автосохранением.
	var reader := ProgressState.new()
	var data := {}
	if reader.load_from_disk(ROOT + id.trim_prefix("save:") + ".cfg") == OK:
		var location := reader.session_location()
		if location.destination_id == &"chapter_one" and location.scene_id == ROWS[id].room \
				and reader.story_flag(&"prologue.completed") and reader.snapshot(&"chapter1.r26").has("world"):
			data = reader.serialize()
	reader.free()
	return data
