extends RefCounted
## QA and the in-game scene catalogue start with the same prerequisites.
const IDS := ["1.1","1.2","1.3","1.4","2.1","2.2","2.3","3.1","3.2","3.3","4.1","4.2","4.3","4.4"]


static func prepare(progress: ProgressState, index: int) -> void:
	progress.reset_for_new_game(false)
	progress.set_progress_value(&"prologue.room",index)
	progress.set_progress_value(&"prologue.layout_version",PrologueFourRooms.PROLOGUE_LAYOUT_VERSION)
	# Only prerequisites/inventory are seeded; the selected lesson's outcome is unsolved.
	var vertices := ["","",""]
	if index >= 1: progress.set_story_flag(&"prologue.cyan_acquired")
	if index >= 2: vertices[0] = "prologue-cyan-babylon"
	if index >= 4: progress.set_story_flag(&"prologue.green_acquired")
	if index >= 5: vertices[1] = "prologue-green-celtic"
	if index >= 7: progress.set_story_flag(&"prologue.yellow_acquired")
	if index >= 8: vertices[2] = "prologue-yellow-helios"
	if index >= 12:
		progress.set_story_flag(&"prologue.violet_legacy_acquired")
		vertices = ["player-violet-tyrian","player-violet-lissajous","player-violet-third"] if index == 13 else ["","",""]
	progress.set_snapshot(&"blueprint.layout",{"vertex_instance_ids":vertices,"edge_item_ids":["","",""]})
