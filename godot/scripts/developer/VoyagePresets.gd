extends RefCounted
## Один маршрут для прямого входа и временной сессии в лаборатории.
## Коды 4.1 и 4.2 из графа не затрагивают старые числовые точки входа.

const SCENE := "res://scenes/PrologueVoyage.tscn"
const KEY := &"prologue.voyage"
const Places := preload("res://scripts/adventure/PrologueVoyagePlaces.gd")
const STEPS := [
	"intro", "first", "left", "glass", "briefed", "a1", "second", "bundle_sail", "hung", "cargo", "part", "a2",
	"handle", "pin", "turn", "mount", "fix", "sail", "third", "a3", "test",
	"oath", "won", "loss", "bundle", "replace", "course", "loose", "solo",
]
# Код, название RU/EN, вид, место и последнее уже совершённое действие.
const ENTRIES := {
	"home": ["П–01", "Дом Астарима", "Astyrim's house", "place", "home", ""],
	"table": ["КП–01", "Стол у окна", "Table by the window", "zoom", "table", "intro"],
	"camp": ["П–02", "Тренировочный лагерь", "Training camp", "place", "camp", "left"],
	"a1": ["А–01", "Две мишени", "Two targets", "arena", "a1", "briefed"],
	"boom": ["П–02", "Лагерь · погрузка бинета", "Camp · loading the bonnet", "place", "camp", "second"],
	"ship": ["П–03", "Корабль Астарима", "Astyrim's ship", "place", "ship", "cargo"],
	"a2": ["А–02", "Два приёмника", "Two receivers", "arena", "a2", "cargo"],
	"third": ["П–02", "Помост · третий Фиолетовый", "Platform · the third Violet", "place", "camp", "a2"],
	"winch": ["П–03", "Палуба · сборка лебёдки", "Deck · fitting the winch", "place", "ship", "pin"],
	"a3": ["А–03", "Три мишени", "Three targets", "arena", "a3", "third"],
	"pair": ["4.1", "Пробный пуск вдвоём", "Trial launch together", "place", "ship", "a3"],
	"oath": ["П–03", "Последний разговор", "The last conversation", "story", "ship", "test"],
	"duel": ["А–04", "Поединок с Астаримом", "Duel with Astyrim", "battle", "duel", "oath"],
	"legacy": ["А–04", "Наследство Астарима", "Astyrim's legacy", "story", "duel", "won"],
	"map": ["К", "Выбор курса", "Setting a course", "doc", "duel", "replace"],
	"solo": ["4.2", "Отплытие в одиночку", "Setting sail alone", "place", "solo", "course"],
	"flight": ["5.2", "Перелёт", "Flight", "game", "flight", "solo"],
}
const AFTER := {
	"home": ["home", "a3"], "table": ["table", "handle"], "camp": ["camp", "a3"],
	"a1": ["camp", "a1"], "boom": ["camp", "cargo"], "ship": ["ship", "a2"],
	"a2": ["camp", "a2"], "third": ["camp", "a2"], "winch": ["ship", "sail"], "a3": ["camp", "a3"],
	"pair": ["ship", "test"], "oath": ["duel", "oath"], "duel": ["duel", "won"],
	"legacy": ["duel", "replace"], "map": ["solo", "course"], "solo": ["flight", "solo"],
}


static func catalogue(english := false) -> Array:
	var result := []
	for id in ENTRIES:
		var row: Array = ENTRIES[id]
		result.append({"id": "voyage:" + id, "code": row[0],
			"name": row[2] if english else row[1], "kind": row[3], "disc": "voyage"})
	return result


static func thumbnail(id: String) -> Texture2D:
	var key := id.trim_prefix("voyage:")
	match key:
		"table": return Places.Table
		"camp","boom","third": return Places.Camp
		"home": return Places.House
		"a1", "a2", "a3": return Arena.BACKGROUNDS.prologue_training
		"ship","winch","pair","oath": return Places.Deck
		"duel": return Arena.BACKGROUNDS.prologue_astarim_ship
		"map": return PrologueFourRoomCatalog.OPEN_MAP
		"flight": return preload("res://assets/prologue/flight/orbit.png")
	return Places.Solo


static func screen(at: String, done: Dictionary) -> String:
	if at == "camp" and done.has("second") and not done.has("cargo"): return "boom"
	if at == "camp" and done.has("a2") and not done.has("third"): return "third"
	if at == "ship" and done.has("a3"):
		return "oath" if done.has("test") else "pair"
	if at == "ship" and done.has("a2") and not done.has("sail"): return "winch"
	if at == "duel" and done.has("won"):
		return "map" if done.has("replace") else "legacy"
	return at


static func snapshot(id: String, mode := "entry") -> Dictionary:
	var key := id.trim_prefix("voyage:")
	if key not in ENTRIES: return {}
	var entry: Array = ENTRIES[key]
	var at: String = entry[4]
	var last: String = entry[5]
	if mode == "after":
		if key not in AFTER: return {}
		at = AFTER[key][0]
		last = AFTER[key][1]
	elif mode in ["action", "interactive"]:
		match key:
			"home": last = "intro"
			"winch": last = "fix"
			"legacy": last = "loss"
			"solo": last = "loose"
	elif mode != "entry":
		return {}
	var done := {}
	for i in range(STEPS.find(last) + 1):
		done[STEPS[i]] = true
	# The platform preset demonstrates taking the freed device before hoisting.
	if key == "third" and mode == "after": done.third = true
	var result := {"at": at, "done": done}
	if mode in ["action", "interactive"]:
		var card := PrologueTutorialCatalog.for_voyage(at,done)
		if not card.is_empty(): result.skip_lesson = card.id
	return result


static func prepare(progress: ProgressState, state: Dictionary) -> void:
	progress.reset_for_new_game(false)
	if state.has("skip_lesson"):
		progress.mark_tutorial_completed(StringName(state.skip_lesson))
	var vertices := ["", "", ""]
	for i in 3:
		if state.done.has(["first", "second", "third"][i]):
			vertices[i] = "voyage-f%d" % (i + 1)
	if state.done.has("replace"):
		vertices = ["player-violet-tyrian", "player-violet-lissajous", "player-violet-third"]
	progress.set_snapshot(&"blueprint.layout", {"vertex_instance_ids": vertices, "edge_item_ids": ["", "", ""]})
	progress.set_snapshot(KEY, state)
