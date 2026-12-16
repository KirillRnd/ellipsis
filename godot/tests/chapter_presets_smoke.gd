extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/chapter_presets_smoke.gd

const Presets := preload("res://scripts/developer/ChapterPresets.gd")
const Model := preload("res://scripts/chapter/ChapterState.gd")
const Flow := preload("res://scripts/chapter/ChapterSpeechFlow.gd")
var presets := Presets.new()
var failures := 0
var checks := 0
var total := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	var serialized := progress.serialize().duplicate(true)
	var model := Model.new(JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json")))
	var flow := Flow.new(model.data, model)
	for path in 5:
		for room in model.data.rooms:
			for after in [false, true]:
				if after and not Presets.supports_after(room, path): continue
				var label := "%s %d %s" % [room, path, after]
				_check(_load(model, flow, room, path, after) == true, "presets: " + label)
	_check(total == 405, "all 230 entrances and 175 local results")
	_check(progress.serialize() == serialized, "global progress unchanged")
	_check(presets.snapshot("unknown").is_empty() and presets.snapshot("vh", -1).is_empty(), "invalid entry")
	var one := presets.snapshot("fight", 1)
	one.bag.clear()
	_check(not presets.snapshot("fight", 1).bag.is_empty(), "retry has an independent bag")
	print("chapter_presets_smoke: %d states, %d checks, %d failures" % [total, checks, failures])
	quit(1 if failures else 0)


func _load(model: Model, flow: Flow, room: String, path: int, after: bool) -> bool:
	var state := presets.snapshot(room, path, after)
	if state.is_empty(): return false
	model.restore(state)
	if model.s != state or not model.s.room in model.s.seen: return false
	if not after and model.s.room != room: return false
	if model.has("Журнал") != (room != "bank"): return false
	if room == "ferry" and not after and flow.opening(room).is_empty(): return false
	if room == "shore" and not after and flow.opening(room).is_empty(): return false
	if room in Model.APPROACHES:
		if after != (room in state.cleared): return false
		if not after and state.get("trial_from","") not in Model.APPROACHES[room]: return false
		if after and room == "sea" and state.room != "vout": return false
		if room == "varn" and model.has("Вставка Варна"): return false
		if room == "race" and not model.did("race_start"): return false
		if room == "fight" and model.did("rescue") != after: return false
	if room in Presets.STORIES and after and not state.results.has(room): return false
	if room == "exit":
		if path in [1,2,3]:
			if state.results.size() != 9: return false
			for n in state.results.values():
				if model.data.goals[n].path != ["gold","grey","other"][path-1]: return false
		if path == 4 and state.results.size() != 3: return false
		if path == 1 and (model.blue() != 2 or state.amp != Model.Equipment.INSERTS): return false
		if state.witnessed != state.results.values(): return false
	if room == "zoom-02" and not model.has("Гирька с ладьёй"): return false
	if room == "zoom-01" and model.did("fixed") != after: return false
	if room == "zoom-03" and model.has("Серебро") != after: return false
	if room == "zoom-10" and model.did("mirror") != after: return false
	if room == "secret" and model.has("Вставка из ниши") != after: return false
	if room in ["battle", "race"] and not after and state.results.has("line"): return false
	if not after and room in Model.APPROACHES:
		var origin: String = state.trial_from
		model.withdraw_trial(room)
		if model.s.room != origin or not model.error.is_empty(): return false
	total += 1
	return true
