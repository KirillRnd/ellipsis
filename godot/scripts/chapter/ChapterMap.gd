extends Control
## Лист и маски принадлежат карте из пролога. Перечень остановок первой
## главы определяет текущая модель, в том числе после возвращения с финала.

signal closed
signal travel(disc: String)
signal sound(key: String)

const TABLE := preload("res://assets/prologue/items/wood_table_background.png")
const SHEET := preload("res://assets/prologue/items/astarim_map_sheet_alpha.png")
const Glow := preload("res://scripts/ui/AlphaMaskGlow.gd")
const Surface := preload("res://scripts/ui/HudSurface.gd")
const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const DISCS := {"blue": &"blue", "indigo": &"blue_violet", "violet": &"violet"}
const NAMES := {"blue": "Синий", "indigo": "Сине-фиолетовый", "violet": "Фиолетовый"}
const STOPS := {
	"violet": "К общему столу Шлемоголовых", "indigo": "В лагерь у белого флага",
	"blue": "К Тиу за картографический стол", "exit": "К дорожному фонарю у моря"
}
const LABELS := {
	"vh": "За общим столом", "hub": "У картографа", "exit": "У дорожного фонаря"
}
const CLOSE := Rect2(1212, 16, 52, 46)
const LANTERN := Rect2(86, 513, 219, 66)
const INK := Color("36231c")
const RUST := Color("853b29")
const BRASS := Color("b18c4f")
const IVORY := Color("f5e1b5")
const VIEW := SceneUiContract.VIEW_RECT
const BAR := SceneUiContract.CONTEXT_RECT

var model: RefCounted
var document := MapDocument.new()
var sheet_rect := Rect2()
var current := ""
var selected := ""
var _glows := {}
var _tabs := []
var _hover_close := false
var _ink_font: SystemFont
var _settings: Node
var read_only := false
var _sent := false


func _ready() -> void:
	hide()
	name = "ChapterMap"
	Surface.watch(self, queue_redraw)
	z_index = 990
	size = VIEW.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_settings = get_node_or_null("/root/Settings")
	_ink_font = SystemFont.new()
	_ink_font.font_names = PackedStringArray(["Georgia", "Cambria", "Times New Roman"])
	var bounds := SceneUiContract.MAP_SHEET_RECT
	var scaled := SHEET.get_size() * minf(bounds.size.x / SHEET.get_width(), bounds.size.y / SHEET.get_height())
	sheet_rect = Rect2(bounds.get_center() - scaled * .5, scaled)
	for id in DISCS:
		var glow := Glow.new()
		glow.stretch_mode = TextureRect.STRETCH_SCALE
		glow.position = sheet_rect.position
		glow.size = sheet_rect.size
		_glows[id] = glow
		add_child(glow)


func open_map(state: RefCounted) -> void:
	model = state
	current = "exit" if model.s.room == "exit" else model.room().disc
	_tabs.clear()
	var stops: Dictionary = model.destinations()
	for id in ["exit", "blue", "indigo", "violet"]:
		if stops.has(id): _tabs.append(id)
	_sent = false
	_hover_close = false
	selected = ""
	_highlight()
	show()
	sound.emit("book")


func _highlight() -> void:
	for id in _glows:
		var glow: Glow = _glows[id]
		if id in _tabs:
			var hover: bool = selected == id
			var color := Color(1.0, .94, .68, 1) if hover else Color(.52, .82, 1.0, .92)
			glow.configure(document.disc_glow_mask(DISCS[id]), color, 3.0 if hover else 4.5, 0.0 if hover else .18)
		glow.set_glow_active(id in _tabs)
	queue_redraw()


func _center(id: String) -> Vector2:
	if id == "exit": return Vector2(115, 546)
	return document.disc_center(DISCS[id], sheet_rect)


func _caption(id: String) -> Rect2:
	var at := _center(id)
	var width := 173 if id == "indigo" else 140
	return Rect2(at.x - width * .5, 636 if id == "indigo" else 615, width, 26)


func _at(point: Vector2) -> String:
	if LANTERN.has_point(point) and "exit" in _tabs: return "exit"
	for id in DISCS:
		if id in _tabs and _caption(id).has_point(point):
			return id
	var hit := document.disc_at_point(point, sheet_rect)
	for id in DISCS:
		if DISCS[id] == hit and id in _tabs: return id
	return ""


func _select(id: String) -> void:
	if selected == id: return
	selected = id
	_highlight()


func _choose(id: String) -> void:
	if read_only or id.is_empty() or not model.destinations().has(id): return
	_sent = true
	sound.emit("travel")
	travel.emit(id)


func _close() -> void:
	_sent = true
	sound.emit("book")
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible or _sent or (_settings != null and _settings.is_open()): return
	get_viewport().set_input_as_handled()
	if event is InputEventMouse:
		var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		var over := CLOSE.has_point(point)
		if over != _hover_close:
			_hover_close = over
			queue_redraw()
		_select(_at(point))
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and over):
				_close()
			elif event.button_index == MOUSE_BUTTON_LEFT:
				_choose(selected)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_M: _close()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _choose(selected)
			KEY_TAB, KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN:
				if not _tabs.is_empty():
					var direction := -1 if event.keycode in [KEY_LEFT, KEY_UP] or event.shift_pressed else 1
					var previous := _tabs.find(selected)
					if previous < 0 and direction < 0: previous = 0
					_select(_tabs[posmod(previous + direction, _tabs.size())])
			_:
				if event.physical_keycode == KEY_M: _close()


func message() -> String:
	if read_only: return "Сейчас идёт разговор. Отправиться в путь можно после него."
	if not selected.is_empty() and model.destinations().has(selected): return STOPS[selected]
	if model.s.results.has("song") and not model.did("landed"):
		return "Мы уже отчалили. Другую дорогу выберу на берегу."
	if model.room().kind == "arena":
		return "Я посреди испытания. Вернусь на дорогу, тогда и сверюсь с картой."
	if model.room().kind == "zoom":
		return "Сначала отойду, чтобы видеть дорогу."
	if _tabs.is_empty():
		if model.did("race_start") and not model.s.results.has("line"):
			return "Заезд начался. Свернуть с трассы уже нельзя."
		if model.s.results.has("line"):
			return "Сначала доберусь до моря вместе с Кроном."
		return "Здесь пока одна моя отметка. Другие поставлю по дороге."
	return "Куда вернуться?"


func _draw() -> void:
	if model == null: return
	draw_texture_rect(TABLE, VIEW, false)
	draw_rect(VIEW, Color(.02, .015, .01, .28))
	Surface.paint(self, Surface.current(self), VIEW.grow(-12), true)
	draw_texture_rect(SHEET, sheet_rect, false)
	var font := get_theme_default_font()
	var disc: String = model.room().disc
	draw_string(_ink_font, Vector2(85, 88), "Карта Астарима", HORIZONTAL_ALIGNMENT_LEFT, 288, 33, INK)
	draw_line(Vector2(86, 106), Vector2(325, 106), BRASS, 1.4, true)
	_diamond(Vector2(205, 106), 4, RUST)
	draw_string(_ink_font, Vector2(86, 148), NAMES[disc] + " диск", HORIZONTAL_ALIGNMENT_LEFT, 270, 22, RUST)
	var room: String = LABELS.get(model.s.room, model.room().name)
	draw_multiline_string(_ink_font, Vector2(86, 177), room, HORIZONTAL_ALIGNMENT_LEFT, 209, 20, 3, INK)
	for id in DISCS:
		if id != current and id not in _tabs: continue
		var box := _caption(id)
		var ink := RUST if id == selected or id == current else INK
		draw_string(_ink_font, box.position + Vector2(0, 20), NAMES[id], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 18, ink)
		if id == selected:
			draw_line(Vector2(box.position.x + 17, box.end.y - 2), box.end - Vector2(17, 2), RUST, 1.5, true)
	if current == "exit" or "exit" in _tabs: _lantern()
	if current != "exit": _pin(_center(current))
	draw_style_box(MenuSkin.close_style(_hover_close), CLOSE)
	draw_string(font, CLOSE.position + Vector2(0, 32), "×", HORIZONTAL_ALIGNMENT_CENTER, CLOSE.size.x, 27, MenuSkin.PAPER if _hover_close else MenuSkin.GOLD)
	draw_style_box(MenuSkin.inset(Color("170f0cf7"), MenuSkin.EDGE), BAR)
	draw_string(font, BAR.position + Vector2(17, 30), message(), HORIZONTAL_ALIGNMENT_LEFT, 778, 17, MenuSkin.PAPER)
	var prompt := "Esc    Свернуть" if _tabs.is_empty() else "←  →    Выбор     Enter    В путь     Esc    Свернуть"
	draw_string(font, BAR.position + Vector2(810, 29), prompt, HORIZONTAL_ALIGNMENT_RIGHT, 420, 15, IVORY)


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
