extends SceneTree

const CATALOG := preload("res://scripts/content/ChapterOneCatalog.gd")
const JOURNAL := preload("res://scripts/content/ChapterOneJournal.gd")
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var progress := root.get_node("Progress") as ProgressState
	progress.persistence_enabled = false
	progress.reset_for_new_game(false)
	check(not JOURNAL.can_travel_to(progress, &"violet"), "new game still needs the prologue")
	progress.set_story_flag(&"prologue.completed")
	check(JOURNAL.can_travel_to(progress, &"violet"), "prologue opens the Violet route")
	check(not JOURNAL.resolve(progress, &"unknown", &"golden"), "unknown stories cannot change progress")
	check(not JOURNAL.resolve(progress, &"last_song", &"unknown"), "unknown paths cannot change progress")
	var optional_count := 0
	for story in CATALOG.STORIES:
		if not CATALOG.STORIES[story]["main_story"]:
			optional_count += 1
	check(CATALOG.STORIES.size() == 9 and optional_count == 6, "nine stories include six local stories")
	for path in CATALOG.PATHS:
		for story in CATALOG.STORIES:
			progress.reset_for_new_game(false)
			check(JOURNAL.resolve(progress, story, path), "%s/%s resolves" % [story, path])
			var first_state := progress.serialize()
			check(not JOURNAL.resolve(progress, story, path), "repeat cannot grant the same outcome twice")
			var alternative: StringName = &"gray" if path != &"gray" else &"other"
			check(not JOURNAL.resolve(progress, story, alternative), "locked decision cannot switch paths")
			check(progress.serialize() == first_state, "rejected interactions leave progress unchanged")
			progress.reset_for_new_game(false)
			progress.restore(first_state, false)
			check(JOURNAL.decisions(progress).get(story) == path, "save restoration retains the chosen path")
			check(JOURNAL.path_totals(progress)[path] == 1, "restoration cannot multiply path credit")
	progress.reset_for_new_game(false)
	JOURNAL.resolve(progress, &"rahn_crossing", &"gray")
	check(JOURNAL.can_travel_to(progress, &"blue_violet"), "song and treasury never gate departure after Rahn I")
	JOURNAL.resolve(progress, &"last_song", &"other")
	check(JOURNAL.can_travel_to(progress, &"blue_violet"), "leaving without the song remains nonblocking")
	JOURNAL.resolve(progress, &"rahn_white_flag", &"other")
	check(JOURNAL.can_travel_to(progress, &"blue"), "dead ruler is not a mandatory main-route quest")
	JOURNAL.resolve(progress, &"rahn_last_line", &"golden")
	check(JOURNAL.red_campaign_stopped(progress), "every Rahn III outcome stops the campaign")
	check(JOURNAL.path_totals(progress) == {&"golden": 1, &"gray": 1, &"other": 2}, "three path totals accumulate independently")
	progress.reset_for_new_game(false)
	check(JOURNAL.decisions(progress).is_empty(), "new game cannot inherit decisions")
	progress.restore({"version": 3, "snapshots": {}}, false)
	check(JOURNAL.path_totals(progress) == {&"golden": 0, &"gray": 0, &"other": 0}, "v7 save without a journal loads with zero path totals")
	for failure in failures:
		push_error(failure)
	print("v8_chapter_journal_smoke: %s (27 outcomes, mixed paths, restoration and routing)" % ("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)


func check(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)
