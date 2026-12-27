extends RefCounted
## Per save, not per button. The live pages determine which pins can be shown.

const Journal := preload("res://scripts/chapter/r26/VioletJournal.gd")
var _host
var _key: StringName
var _current := {}
var _seen := {}


func sync(stage, model = null) -> void:
	_host = stage
	_key = &"reading.voyage" if model == null else &"reading.chapter"
	_current.clear()
	for item in stage.inventory().items:
		_current["bag/" + item] = 1
	if model != null and model.s.get("r26",false) and model.has("Журнал"):
		var sections := Journal.entries(model)
		for tab in sections.size():
			for entry: Dictionary in sections[tab]:
				if tab == Journal.PATHS:
					if entry.score > 0: _current[_id(tab,entry)] = entry.score
				else:
					# Don't signal a new entry for a change of place, illustration or order.
					_current[_id(tab,entry)] = hash([entry.text,entry.get("closed",false)])
	var saved = stage.progress.progress_value(_key)
	# Pre-existing saves start from what the player already had. On a new game
	# the first room installs an empty baseline before anything is picked up.
	if saved == null:
		_seen = _current.duplicate()
	else:
		_seen = {}
		for key in _current:
			if saved.get(key) == _current[key]: _seen[key] = _current[key]
	if saved != _seen: stage.progress.set_progress_value(_key,_seen.duplicate())
	_refresh()


func _refresh() -> void:
	var bag := false
	var book := false
	for key: String in _current:
		if _seen.has(key): continue
		if key.begins_with("bag/"): bag = true
		else: book = true
	_host.settings._navigation_hud.set_unread(bag,book)


func _id(tab: int, entry: Dictionary) -> String:
	return str(tab) + "/" + entry.title


func unread_entry(tab: int, entry: Dictionary) -> bool:
	var key := _id(tab,entry)
	return _current.has(key) and not _seen.has(key)


func unread_item(item: String) -> bool:
	return _current.has("bag/"+item) and not _seen.has("bag/"+item)


func view_entry(tab: int, entry: Dictionary) -> void:
	_view(_id(tab,entry))


func view_item(item: String) -> void:
	_view("bag/"+item)


func _view(key: String) -> void:
	if not _current.has(key) or _seen.has(key): return
	_seen[key] = _current[key]
	_host.progress.set_progress_value(_key,_seen.duplicate())
	_refresh()
	_host.save_game()
