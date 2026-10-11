extends SceneTree

var failed := false
func check(value: bool, label: String) -> void:
	if not value:
		failed = true
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../docs/v8/narrative/PROLOGUE_STORY09/r6/handoff.json"))
	check(source == PrologueFourRoomCatalog.story09(), "runtime is exact frozen r6 handoff")
	var total := 0
	for event in source["events"]:
		var expected: Array = source["events"][event]["messages"]
		var actual: Array = PrologueFourRoomCatalog.story09_dialogue(event)["messages"]
		check(expected == actual, "frozen bilingual block " + event)
		total += actual.size()
	check(source["events"].size() == 26 and total == 89, "26 blocks / 89 lines")
	var entries := {0:"workshop.enter",1:"prologue.first_blueprint.entry",2:"prologue.cyan.entry",3:"prologue.cyan.arena.entry",4:"prologue.green.blueprint.entry",5:"prologue.zg.entry",6:"prologue.zg.arena.entry",7:"prologue.yellow.blueprint.entry",8:"prologue.yellow.entry",9:"prologue.trio.entry",10:"prologue.order.entry",11:"prologue.astarim.battle.entry",12:"prologue.legacy.loss",13:"prologue.first_map.entry"}
	for room in entries:
		check(PrologueFourRoomCatalog.scene_dialogue(room)["messages"] == source["events"][entries[room]]["messages"], "entry dispatch " + str(room))
	for row in [[2,"prologue.cyan.inspect"],[5,"prologue.zg.inspect"],[8,"prologue.yellow.inspect"],[10,"prologue.order.inspect"]]:
		var config := PrologueFourRoomCatalog.room(row[0])
		for item in config["items"]:
			if item["id"] == &"astarim":
				check(item["effects"]["inspect"]["payload"]["dialogue"]["messages"] == source["events"][row[1]]["messages"], "short optional inspect " + str(row[0]))
	check(PrologueFourRoomCatalog.resume_index({}, "prologue.order.completion", 2, "prologue.order_lesson") == 3, "old order index migration")
	check(PrologueFourRoomCatalog.resume_index({}, "prologue.order.completion", 6, "prologue.order_lesson") == 14, "old end remains end")
	check(PrologueFourRoomCatalog.resume_index({}, "prologue.legacy.loss", 2, "prologue.legacy.presentation.loss") == 4, "old loss end remains end")
	check(PrologueFourRoomCatalog.resume_index({"story_revision":6,"story_message_id":source["events"]["prologue.zg.completion"]["messages"][2]["id"]}, "prologue.zg.completion", 0, "prologue.zg_lesson") == 2, "stable id overrides ordinal")
	check(PrologueFourRoomCatalog.resume_index({"phase":"reaction","outcome":"pry_bypass"}, "prologue.cyan.completion.pry", 1, "prologue.cyan_lesson") == 0, "old cyan without index restarts only reaction")
	check(PrologueFourRoomCatalog.resume_index({"story_revision":3}, "prologue.legacy.loss", 2, "prologue.legacy.presentation.loss") == 2, "r3 loss uses semantic migration")
	check(PrologueFourRoomCatalog.resume_index({"story_revision":5}, "prologue.astarim.battle.entry", 19, "prologue.boss.presentation") == 8, "r5 boss resumes mapped final line")
	check(PrologueFourRoomCatalog.resume_index({"story_revision":5}, "prologue.astarim.battle.entry", 20, "prologue.boss.presentation") == 9, "old boss array end stays finished")
	for label in source["starter_instrument_labels"]:
		check(PrologueFourRoomCatalog.starter_label(label["instance_id"], "ru", true) == label["combined"]["ru"], "accepted owner label")
	print("story09_binding_smoke: ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
