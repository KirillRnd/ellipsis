class_name ChapterOneJournal
extends RefCounted

const CATALOG := preload("res://scripts/content/ChapterOneCatalog.gd")
const SNAPSHOT := &"chapter1.journal"


static func resolve(progress: ProgressState, story: StringName, path: StringName) -> bool:
	if not CATALOG.valid_outcome(story, path):
		return false
	var journal := progress.snapshot(SNAPSHOT)
	var decisions: Dictionary = journal.get("decisions", {})
	if decisions.has(story):
		return false
	decisions[story] = path
	var sequence: Array = journal.get("sequence", [])
	sequence.append(story)
	progress.set_snapshot(SNAPSHOT, {"decisions": decisions, "sequence": sequence})
	progress.set_story_flag(StringName("chapter1.%s.completed" % story))
	# The caller applies the matching scene state/reward only on this first true
	# result, then commits the whole scene. Repeated interactions are idempotent.
	return true


static func decisions(progress: ProgressState) -> Dictionary:
	return progress.snapshot(SNAPSHOT).get("decisions", {}).duplicate(true)


static func path_totals(progress: ProgressState) -> Dictionary:
	var totals := {&"golden": 0, &"gray": 0, &"other": 0}
	var resolved := decisions(progress)
	for story in resolved:
		var path := StringName(resolved[story])
		if CATALOG.valid_outcome(StringName(story), path):
			totals[path] += 1
	return totals


static func can_travel_to(progress: ProgressState, region: StringName) -> bool:
	var resolved := decisions(progress)
	match region:
		&"violet":
			return progress.story_flag(&"prologue.completed")
		&"blue_violet":
			return resolved.has(&"rahn_crossing")
		&"blue":
			return resolved.has(&"rahn_white_flag")
	return false


static func red_campaign_stopped(progress: ProgressState) -> bool:
	return decisions(progress).has(&"rahn_last_line")
