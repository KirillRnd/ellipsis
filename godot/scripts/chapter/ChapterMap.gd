extends Control
## Отметки и маршруты первой главы на открытой карте. Лист, его границы
## и обработчик закрытия принадлежат общему окну документов.

signal closed
signal travel(disc: String)
signal hint_changed(value: String)

const Glow := preload("res://scripts/ui/AlphaMaskGlow.gd")
const Notes := preload("res://scripts/documents/AstarimNotes.gd")
const DISCS := {"blue": &"blue", "indigo": &"blue_violet", "violet": &"violet"}
const NAMES := {"blue": "Синий", "indigo": "Лиловый", "violet": "Фиолетовый"}
const STOPS := {
	"violet": "К мастерской Крона", "indigo": "В лагерь у белого флага",
	"blue": "К Тиу за картографический стол", "exit": "К дорожному фонарю у моря"
}
const LABELS := {
	"vh": "За общим столом", "hub": "У картографа", "exit": "У дорожного фонаря"
}
const INK := Color("36231c")
const RUST := Color("853b29")
const BRASS := Color("b18c4f")
const IVORY := Color("f5e1b5")

var model: RefCounted
var document: MapDocument
var sheet_rect := Rect2()
var current := ""
var selected := ""
var _glows := {}
var _tabs := []
var _ink_font: SystemFont
var read_only := false
var _sent := false


func _ready() -> void:
	hide()
	name = "ChapterMap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ink_font = SystemFont.new()
	_ink_font.font_names = PackedStringArray(["Georgia", "Cambria", "Times New Roman"])
	for id in DISCS:
		var glow := Glow.new()
		glow.stretch_mode = TextureRect.STRETCH_SCALE
		_glows[id] = glow
		add_child(glow)


func open_map(state: RefCounted, rendered: Rect2, shared_map: MapDocument) -> void:
	model = state
	document = shared_map
	sheet_rect = rendered
	for glow: Glow in _glows.values():
		glow.position = rendered.position
		glow.size = rendered.size
	current = "exit" if model.s.room == "exit" else model.room().disc
	_tabs.clear()
	var stops: Dictionary = model.destinations()
	for id in ["exit", "blue", "indigo", "violet"]:
		if stops.has(id): _tabs.append(id)
	_sent = false
	selected = ""
	show()
	_highlight()


func _highlight() -> void:
	for id in _glows:
		var glow: Glow = _glows[id]
		if id in _tabs and not read_only:
			var hover: bool = selected == id
			var color := Color(1.0, .94, .68, 1) if hover else Color(.52, .82, 1.0, .92)
			glow.configure(document.disc_glow_mask(DISCS[id]), color, 3.0 if hover else 4.5, 0.0 if hover else .18)
		glow.set_glow_active(id in _tabs and not read_only)
	queue_redraw()
	hint_changed.emit(message())


func _center(id: String) -> Vector2:
	if id == "exit": return Vector2(sheet_rect.position.x + 70, sheet_rect.end.y - 143)
	return document.disc_center(DISCS[id], sheet_rect)


func _caption(id: String) -> Rect2:
	var at := _center(id)
	var width := 173 if id == "indigo" else 140
	return Rect2(at.x - width * .5, sheet_rect.end.y - (49 if id == "indigo" else 67), width, 26)


func _at(point: Vector2) -> String:
	if not sheet_rect.has_point(point): return ""
	if "exit" in _tabs and Rect2(_center("exit") - Vector2(29, 33), Vector2(219, 66)).has_point(point): return "exit"
	for id in DISCS:
		if id in _tabs and _caption(id).has_point(point):
			return id
	var hit := document.disc_at_point(point, sheet_rect)
	for id in DISCS:
		if DISCS[id] == hit and id in _tabs: return id
	return ""


func _select(id: String) -> void:
	if read_only or selected == id: return
	selected = id
	_highlight()


func _choose(id: String) -> void:
	if read_only or id.is_empty() or not model.destinations().has(id): return
	_sent = true
	travel.emit(id)


func _close() -> void:
	_sent = true
	closed.emit()


func handle_event(event: InputEvent) -> bool:
	if not is_visible_in_tree() or _sent: return false
	if event is InputEventMouse:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		_select(_at(point))
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				_close()
				return true
			elif event.button_index == MOUSE_BUTTON_LEFT:
				_choose(selected)
		return sheet_rect.has_point(point)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_choose(selected)
				return true
			KEY_TAB, KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN:
				if not _tabs.is_empty():
					var direction := -1 if event.keycode in [KEY_LEFT, KEY_UP] or event.shift_pressed else 1
					var previous := _tabs.find(selected)
					if previous < 0 and direction < 0: previous = 0
					_select(_tabs[posmod(previous + direction, _tabs.size())])
				return true
	return false


func message() -> String:
	if read_only: return ""
	if model.s.get("r26",false) and selected=="indigo": return "К плавучему маяку"
	if not selected.is_empty() and model.destinations().has(selected): return STOPS[selected]
	if not model.s.get("r26",false) and model.s.results.has("song") and not model.did("landed"):
		return "Мы уже отчалили. Другую дорогу выберу на берегу."
	if model.room().kind == "arena":
		return "Я посреди испытания. Вернусь на дорогу, тогда и сверюсь с картой."
	if _tabs.is_empty():
		if model.did("race_start") and not model.s.results.has("line"):
			return "Заезд начался. Свернуть с трассы уже нельзя."
		if model.s.results.has("line"):
			return "Сначала доберусь до моря вместе с Кроном."
	return ""


func _draw() -> void:
	if model == null: return
	var at := sheet_rect.position + Vector2(36, sheet_rect.size.y * .32 + 22)
	var room: String = model.room().name
	if not model.s.get("r26",false): room = LABELS.get(model.s.room, room)
	draw_multiline_string(_ink_font, at, room, HORIZONTAL_ALIGNMENT_LEFT, 146, 18, 3, RUST)
	if model.s.get("r26",false):
		var notes: Array = model.world.map_notes()
		Notes.marks(self, Rect2(Vector2.ZERO, Notes.PAPER.get_size()), sheet_rect,
			"0.1/M1" in notes, "0.2/M1" in notes)
		# Below the lighthouse in the left margin, clear of the drawing
		# and of long place names. Crossed routes live in the Journal.
		at.y = sheet_rect.position.y + sheet_rect.size.y*.507
		for key in notes:
			if key in ["0.1/M1", "0.2/M1"]: continue
			at.y += 57
			draw_multiline_string(_ink_font, at, model.world.data.map_notes[key].title, HORIZONTAL_ALIGNMENT_LEFT, 146, 16, 3, INK)
	for id in DISCS:
		if id != current and id not in _tabs: continue
		var box := _caption(id)
		var ink := RUST if id == selected or id == current else INK
		draw_string(_ink_font, box.position + Vector2(0, 20), NAMES[id], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 18, ink)
		if id == selected:
			draw_line(Vector2(box.position.x + 17, box.end.y - 2), box.end - Vector2(17, 2), RUST, 1.5, true)
	if current == "exit" or "exit" in _tabs: _lantern()
	if current != "exit": _pin(_center(current))


func _diamond(p: Vector2, radius: float, color: Color) -> void:
	var x := Vector2(radius, 0)
	var y := Vector2(0, radius)
	draw_colored_polygon(PackedVector2Array([p - y, p + x, p + y, p - x]), color)


func _pin(p: Vector2) -> void:
	# Неподвижная печать отмечает текущее место. Светящаяся кромка остаётся
	# только у контуров, которые действительно разрешают переход.
	draw_circle(p, 14, INK, true, -1, true)
	draw_circle(p, 12, IVORY, true, -1, true)
	draw_circle(p, 10, RUST, true, -1, true)
	_diamond(p, 6, IVORY)


func _lantern() -> void:
	var at := _center("exit")
	var hover := selected == "exit"
	var color := RUST if hover or current == "exit" else INK
	var label := "У фонаря" if current == "exit" else "К фонарю"
	if current == "exit":
		_pin(at)
	else:
		draw_arc(at - Vector2(0, 10), 6, PI, TAU, 15, color, 1.8, true)
		draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 19)), Color("ffdf80") if hover else Color("eedba2"))
		draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 19)), color, false, 1.8)
		_diamond(at, 5, RUST)
		for offset in [-10, 11]:
			draw_line(at + Vector2(-13, offset), at + Vector2(13, offset), color, 2, true)
	draw_string(_ink_font, at + Vector2(24, 8), label, HORIZONTAL_ALIGNMENT_LEFT, 170, 23, color)
	draw_line(at + Vector2(25, 16), at + Vector2(140, 16), color if hover else BRASS, 1.3, true)
