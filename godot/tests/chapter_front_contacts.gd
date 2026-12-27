extends SceneTree

var checks := 0
var failed := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _initialize() -> void:
	_run.call_deferred()


func _short_chord() -> bool:
	# Луч едва задел просвет. Обе кромки разделены менее чем 0,05 px.
	var near := SafeZoneGeometry.make_zone("near", Vector2.ZERO, 1, Color.RED, "prying_tool")
	var far := SafeZoneGeometry.make_zone("far", Vector2(8, 8), 1, Color.BLUE, "prying_tool")
	var path := PackedVector2Array([Vector2(-1, .99985), Vector2(1, .99985)])
	for clip in [SafeZoneGeometry.clip_polyline, SafeZoneGeometry.clip_multiline]:
		var pieces: Dictionary = clip.call(path, [far, near], Color.WHITE)
		_check(pieces.boundaries.size() == 2, "Обе кромки короткой хорды")
		_check(pieces.visible_segments.size() == 2, "Две видимые части")
		for side in pieces.boundaries:
			_check(side.safe_zone_center == Vector2.ZERO and side.safe_zone_color == Color.RED, "Кромка нужной зоны")
	return true


func _run() -> void:
	_check(_short_chord(), "Проверка касательного пересечения")
	print("Front contact: %d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
