extends SceneTree
## tools/godot.cmd --headless --path godot --script res://tests/chapter_knowledge.gd
## Изолированные срезы перед разговором. Сам путь проверяют *_journey.gd.

const Story := preload("res://scripts/chapter/r26/ChapterR26.gd")
const State := preload("res://scripts/chapter/ChapterState.gd")
const Voice := preload("res://scripts/chapter/r26/VioletSpeechFlow.gd")
const Journal := preload("res://scripts/chapter/r26/VioletJournal.gd")

var world := Story.new()
var voice: Voice
var failures := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _scene(id: String, facts: Array) -> void:
	world.new_game()
	world._s.screen = id
	for fact in facts:
		world._s.facts[fact] = true


func _marks(point: String) -> Array:
	var result := []
	for part in voice.contact(point, "", "", ""):
		if part.has("mark"): result.append(part.mark)
	return result


func _war_note() -> String:
	var pages := Journal.Pages.new()
	Journal._blue(pages, world)
	for row in pages.sections[Journal.TASKS]:
		if row.title == world.data.quests.L5.title: return row.text
	return ""


func _initialize() -> void:
	if not world.load_data():
		quit(1)
		return
	var state := State.new(JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json")))
	voice = Voice.new(state.data, state, world)
	_scene("garden", ["result:S1.1:g", "result:S1.2:g", "result:L1:g", "step:L3/P2", "step:L3/K1"])
	_check(_marks("o134").is_empty() and voice.options("o134").is_empty(), "хозяйка во дворце")
	world._s.facts["step:L3/K2"] = true
	_check(_marks("o134") == ["garden/sample"] and not voice.options("o134").is_empty(), "хозяйка вернулась")
	_check(_marks("o131") == ["court/lesson"], "плод закрыт")
	world._s.facts["step:P4/W3"] = true
	_check(_marks("o131") == ["court/open"], "видна вставка")
	world._s.facts["step:P4/K3"] = true
	_check(_marks("o131") == ["court/duet"], "пустая скорлупа")

	_scene("river", [])
	_check(_marks("o195") == ["L4/P1"], "сухая площадь")
	world._s.facts["flag:water"] = true
	_check(_marks("o195") == ["mill/gin"], "первое посещение после подъёма баржи")
	world._s.facts["step:pickup/o217"] = true
	_check(_marks("o195") == ["mill/beacon"], "маяк снят")
	world._s.local["o219"] = {"heading":1}
	_check(_marks("o195") == ["mill/aim"], "маяк установлен")
	world._s.facts["step:L4/G4"] = true
	_check(_marks("o195") == ["mill/gardens"], "путь к садам")

	_scene("war", ["clear:d05/A4"])
	_check("темно" in _war_note(), "до открытия заслонок")
	world._s.facts["step:L5/G2"] = true
	_check("летописи" in _war_note(), "только прочли летопись")
	_check(_marks("o221") == ["war/houses", "L5/G3"], "знакомство после находки")
	world._s.facts["step:L5/P1"] = true
	_check(_marks("o221") == ["L5/G3"], "знакомство уже состоялось")
	world._s.facts["step:L5/G3"] = true
	_check("поручиться" in _war_note(), "согласие потомков")
	_scene("start", ["fight:o", "result:S1.3:o", "step:S1.3/23", "step:S2.3/O1"])
	_check(_marks("o283") == ["oars/grip"], "снова заговорили с Кроном до требования Рыцаря")
	world._s.facts["step:S2.3/O2"] = true
	_check(_marks("o283") == ["oars/stairs"] and _marks("o284") == ["oars/lights"],
			"после требования Рыцаря каждый продолжает свой разговор")
	_scene("line", ["fight:g", "step:0.4.4/P4", "result:S1.3:g", "step:S1.3/21"])
	_check(_marks("o192")==["post/weight"] and _marks("o281")==["post/terms"],
			"Крон просит помочь с картой, Рыцарь говорит о договоре")
	world._s.facts["step:S2.3/G1"] = true
	_check(_marks("o192")==["post/ink"] and _marks("o281")==["post/bar"],
			"Крон уже пишет, Рыцарь видит сталь")
	print("chapter_knowledge: failures=", failures)
	quit(1 if failures else 0)
