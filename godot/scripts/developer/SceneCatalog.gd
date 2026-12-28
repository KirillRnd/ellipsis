extends Control
## The laboratory is suspended while this picker is up. Only ScenePreview
## may start a game, so keyboard and pointer entries use the same save policy.

signal dismissed

const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const Paper := preload("res://scripts/ui/DocumentSurface.gd")
const IDS := preload("res://scripts/developer/ProloguePresets.gd").IDS
const Voyage := preload("res://scripts/developer/VoyagePresets.gd")
const Presets := preload("res://scripts/developer/ChapterPresets.gd")
const Violet := preload("res://scripts/developer/VioletPresets.gd")
const Checkpoints := preload("res://scripts/developer/ChapterCheckpoints.gd")
const PAGE_SIZE := 10
const GROUPS := ["voyage", "r26", "saves", "prologue", "violet", "indigo", "blue", "arena", "zoom", "docs"]
const GROUP_NAMES := {
	"voyage": ["Пролог · r26", "Prologue · r26"],
	"prologue": ["Пролог · 1.1–4.4", "Prologue · 1.1–4.4"],
	"r26": ["Глава I · r26", "Chapter I · r26"],
	"saves": ["Сохранения", "Checkpoints"],
	"violet": ["Фиолетовый", "Violet"],
	"indigo": ["Лиловый", "Lilac"],
	"blue": ["Синий", "Blue"],
	"arena": ["Бои и испытания", "Battles & trials"],
	"zoom": ["Крупные планы", "Close-ups"],
	"docs": ["Документы и сумка", "Documents & bag"],
}
const KINDS := {
	"place": ["Локация", "Location"], "story": ["История", "Story"],
	"zoom": ["Крупный план", "Close-up"], "arena": ["Испытание", "Trial"],
	"battle": ["Бой", "Battle"], "game": ["Мини-игра", "Minigame"],
	"doc": ["Документ", "Document"], "bag": ["Сумка", "Bag"],
}
const DOCS := {
	"book": ["Журнал", "Journal"], "map": ["Карта Астарима", "Map of Astyrim"],
	"plan": ["Чертёж", "Blueprint"], "bag": ["Сумка", "Bag"],
}
const MODES := ["entry", "action", "after"]
const MODES_RU := ["С начала сцены", "Сразу к действию", "После решения"]
const MODES_EN := ["From the start", "Straight to gameplay", "After completion"]
const ROUTES_RU := ["Типовое состояние", "Золотой путь", "Серый путь", "Другой путь", "Краткий путь"]
const ROUTES_EN := ["Typical state", "Golden path", "Grey path", "Other path", "Short route"]

var _panel := Panel.new()
var _art: Dictionary
var _en := false
var _sections := {}
var _tabs: Dictionary = {}
var _rows: Array[Button] = []
var _modes: Dictionary = {}
var _page_label: Label
var _prev: Button
var _next: Button
var _caption: Label
var _picture: TextureRect
var _route_label: Label
var _route_controls := Control.new()
var _notice: Label
var _checkpoint_note: Label
var _mode_hint: Label
var _route_hint: Label
var _group := "voyage"
var _index := 0
var _mode := "entry"
var _variant := 0


func _ready() -> void:
	name = "SceneCatalog"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_en = get_node("/root/Settings").current_language == "en"
	_read_scenes()
	_build()


func open(saved: Dictionary) -> void:
	_group = str(saved.get("group", "docs" if not str(saved.get("document", "")).is_empty() else "voyage"))
	if not saved.has("group") and _group == "voyage":
		for disc in ["prologue", "r26", "saves", "violet", "indigo", "blue"]:
			for scene in _sections[disc]:
				if scene.id == saved.get("id", ""): _group = disc
	if _group not in GROUPS: _group = "voyage"
	_index = 0
	_variant = clampi(int(saved.get("variant", 0)), 0, ROUTES_RU.size() - 1)
	_mode = str(saved.get("mode", "entry"))
	if _mode not in MODES: _mode = "entry"
	var scenes: Array = _sections[_group]
	for i in scenes.size():
		if scenes[i].id == saved.get("id", "") and scenes[i].get("document", "") == saved.get("document", ""):
			_index = i
			break
	_refresh()


func _read_scenes() -> void:
	for key in GROUPS:
		_sections[key] = []
	_sections.voyage = Voyage.catalogue(_en)
	_sections.r26 = Violet.catalogue()
	_sections.saves = Checkpoints.catalogue(_en)
	for i in IDS.size():
		var id: String = IDS[i]
		var title := PrologueFourRoomCatalog.room_title(i)
		if _en: title = SceneUiRuntime.PROLOGUE_TITLES_EN.get(id, title)
		var kind := "place"
		if i in PrologueArenaCatalog.PROFILES:
			kind = "battle" if id == "4.2" else "arena"
		elif SceneUiContract.prologue_scene_type(i) == SceneUiContract.SceneType.DOCUMENT:
			kind = "doc"
		var scene := {"id": id, "code": id, "name": title, "kind": kind, "disc": "prologue", "lesson": i}
		_sections.prologue.append(scene)
		if i in PrologueArenaCatalog.PROFILES: _sections.arena.append(scene)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/data.json"))
	_art = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/art.json"))
	var rooms: Array = data.rooms.values()
	rooms.sort_custom(func(a, b): return a.index < b.index)
	for room in rooms:
		var scene := {"id": room.id, "code": room.code, "name": room.name, "kind": room.kind, "disc": room.disc}
		if room.kind == "arena":
			if room.id in ["varn", "battle", "fight"]: scene.kind = "battle"
			elif room.id in ["sea", "race"]: scene.kind = "game"
			_sections.arena.append(scene)
		elif room.kind == "zoom":
			_sections.zoom.append(scene)
		_sections[room.disc].append(scene)
	for key in DOCS:
		_sections.docs.append({
			"id": "exit", "code": {"book":"J", "map":"M", "plan":"B", "bag":"I"}[key],
			"name": DOCS[key][int(_en)], "kind": "bag" if key == "bag" else "doc",
			"disc": "blue", "document": key,
		})


func _label(bounds: Rect2, value: String, px: int, title := false, centered := false, parent: Control = null) -> Label:
	var label := Label.new()
	label.position = bounds.position
	label.size = bounds.size
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if centered: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", MenuSkin.MUTED)
	if title: MenuSkin.title(label, 1)
	(parent if parent != null else _panel).add_child(label)
	return label


func _button(id: String, bounds: Rect2, caption: String, cb: Callable, role := "quiet", left := false, parent: Control = null) -> Button:
	var button := Button.new()
	button.name = id
	button.position = bounds.position
	button.size = bounds.size
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	if left: button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 18 if role == "primary" else 16)
	MenuSkin.button(button, role)
	button.pressed.connect(cb)
	(parent if parent != null else _panel).add_child(button)
	return button


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(MenuSkin.SHADE, 1.0)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.name = "Index"
	_panel.size = Vector2(1184, 660)
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	MenuSkin.mount(_panel, 16, 86)
	_label(Rect2(41, 24, 408, 52), "SCENE CATALOGUE" if _en else "КАТАЛОГ СЦЕН", 27, true)
	_label(Rect2(433, 24, 502, 52), "Temporary session   ·   Saves stay intact" if _en else "Временная сессия   ·   Сохранения не изменятся", 15)
	_button("Laboratory", Rect2(945, 29, 201, 42), "←   Laboratory" if _en else "←   Лаборатория", dismissed.emit)

	_label(Rect2(40, 95, 235, 34), "SECTION" if _en else "РАЗДЕЛ", 16, true)
	_label(Rect2(306, 95, 430, 34), "SCENE" if _en else "СЦЕНА", 16, true)
	_caption = _label(Rect2(808, 95, 344, 34), "", 15, true, true)
	for i in GROUPS.size():
		var key: String = GROUPS[i]
		var y := 137 + i * 41
		var b := _button("Group_" + key, Rect2(38, y, 246, 37), GROUP_NAMES[key][int(_en)], _group_change.bind(key), "quiet", true)
		_label(Rect2(196, 0, 42, 37), str(_sections[key].size()), 14, false, true, b)
		_tabs[key] = b
	_mode_hint = _label(Rect2(51, 548, 226, 25), "", 14)
	_route_hint = _label(Rect2(51, 573, 226, 25), "Tab      Route" if _en else "Tab      Путь", 14)
	for i in PAGE_SIZE:
		var b := _button("Scene%d" % i, Rect2(304, 137 + i * 41, 478, 37), "", _row.bind(i), "quiet", true)
		b.add_theme_font_size_override("font_size", 15)
		_rows.append(b)
	_prev = _button("Prev", Rect2(304, 555, 75, 38), "←", _page.bind(-1))
	_next = _button("Next", Rect2(707, 555, 75, 38), "→", _page.bind(1))
	_page_label = _label(Rect2(386, 555, 314, 38), "", 16, false, true)

	var frame := Panel.new()
	frame.position = Vector2(807, 137)
	frame.size = Vector2(339, 176)
	frame.add_theme_stylebox_override("panel", MenuSkin.inset())
	_panel.add_child(frame)
	_picture = TextureRect.new()
	_picture.position = Vector2(4, 4)
	_picture.size = frame.size - Vector2(8, 8)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(_picture)
	_checkpoint_note = _label(Rect2(807, 326, 339, 152), "", 16, false, true)
	for i in MODES.size():
		var key: String = MODES[i]
		var caption: String = MODES_EN[i] if _en else MODES_RU[i]
		_modes[key] = _button("Mode_" + key, Rect2(807, 326 + 41 * i, 339, 36), caption, _mode_change.bind(key))
	_route_controls.position = Vector2(807, 462)
	_route_controls.size = Vector2(339, 43)
	_panel.add_child(_route_controls)
	_button("PreviousRoute", Rect2(0, 0, 49, 42), "‹", _variant_change.bind(-1), "quiet", false, _route_controls)
	_button("NextRoute", Rect2(290, 0, 49, 42), "›", _variant_change.bind(1), "quiet", false, _route_controls)
	_route_label = _label(Rect2(51, 0, 237, 42), "", 16, false, true, _route_controls)
	_notice = _label(Rect2(804, 508, 344, 30), "", 13, false, true)
	_button("Launch", Rect2(807, 543, 339, 51), "Start    ·    Enter" if _en else "Запустить    ·    Enter", _launch, "primary")
	_label(Rect2(36, 600, 1112, 36),
		"← →   Section          ↑ ↓   Scene          PgUp / PgDn   Page          F5   Retry          F6   Catalogue          Esc   Laboratory" if _en else
		"← →   Раздел         ↑ ↓   Сцена         PgUp / PgDn   Листать         F5   Заново         F6   Каталог         Esc   Лаборатория", 14, false, true)


func _selected(button: Button, active: bool) -> void:
	var background := MenuSkin.inset(Color("62411f"), MenuSkin.GOLD, 2) if active else MenuSkin.inset(Color("281e15b0"), Color("745839"))
	if button.alignment == HORIZONTAL_ALIGNMENT_LEFT: background.content_margin_left = 14
	button.add_theme_stylebox_override("normal", background)
	button.add_theme_color_override("font_color", MenuSkin.GOLD if active else MenuSkin.PAPER)


func _thumbnail(scene: Dictionary) -> Texture2D:
	if scene.disc == "saves": return Violet.thumbnail("r26:" + scene.room, _art.backgrounds)
	if scene.disc == "voyage": return Voyage.thumbnail(scene.id)
	if scene.disc == "r26": return Violet.thumbnail(scene.id, _art.backgrounds)
	match scene.get("document", ""):
		"bag":
			var chest := AtlasTexture.new()
			chest.atlas = load(_art.actors.chest.path)
			chest.region = preload("res://scripts/chapter/ChapterCanvas.gd").box(_art.actors.chest.rect)
			return chest
		"book": return load(_art.items["Журнал"])
		"map": return Paper.MAP
		"plan": return Paper.BLUEPRINT
	if scene.disc != "prologue": return load(_art.backgrounds[scene.id])
	if scene.lesson in PrologueArenaCatalog.PROFILES:
		return Arena.BACKGROUNDS[PrologueArenaCatalog.PROFILES[scene.lesson].background]
	if scene.id == "4.4": return Paper.MAP
	if scene.kind == "doc": return Paper.BLUEPRINT
	return PrologueFourRoomCatalog.room(scene.lesson).get("background")


func _refresh() -> void:
	var scenes: Array = _sections[_group]
	var page := _index / PAGE_SIZE
	for key in _tabs:
		_selected(_tabs[key], key == _group)
	for i in PAGE_SIZE:
		var index := page * PAGE_SIZE + i
		var button := _rows[i]
		button.visible = index < scenes.size()
		if not button.visible: continue
		var entry: Dictionary = scenes[index]
		var prefix := "    ↳   " if entry.kind == "zoom" else ""
		button.text = "%s%s    %s" % [prefix, entry.code, entry.name]
		button.tooltip_text = button.text
		_selected(button, index == _index)
	_prev.disabled = page == 0
	_next.disabled = (page + 1) * PAGE_SIZE >= scenes.size()
	_page_label.text = "%d / %d" % [page + 1, ceili(float(scenes.size()) / PAGE_SIZE)]
	var scene: Dictionary = scenes[_index]
	_picture.texture = _thumbnail(scene)
	var saved := _group == "saves"
	_checkpoint_note.visible = saved
	_route_controls.visible = scene.disc not in ["voyage", "prologue", "saves"]
	_route_hint.visible = _route_controls.visible
	for key in _modes:
		_modes[key].visible = not saved
	_prev.visible = not saved
	_next.visible = not saved
	_page_label.visible = not saved
	_notice.text = ""
	if saved:
		_mode_hint.text = "1 – 4    Checkpoint" if _en else "1 – 4    Сохранение"
		_caption.text = ("Chapter I   ·   " if _en else "Глава I   ·   ") + scene.code
		_checkpoint_note.text = scene.note + ("\n\nF5 reloads this checkpoint." if _en else "\n\nF5 вернёт к этой точке.")
		return
	_mode_hint.text = "1 – 3    Entry mode" if _en else "1 – 3    Режим входа"
	_caption.text = "%s   ·   %s" % [GROUP_NAMES[scene.disc][int(_en)], KINDS[scene.kind][int(_en)]]
	_route_label.text = ROUTES_EN[_variant] if _en else ROUTES_RU[_variant]
	_modes.entry.disabled = _group == "docs"
	if _group == "voyage":
		_modes.after.disabled = scene.id.trim_prefix("voyage:") not in Voyage.AFTER
	elif _group == "r26":
		_modes.after.disabled = scene.id.trim_prefix("r26:") not in Violet.AFTER
	else:
		_modes.after.disabled = _group == "docs" or scene.disc == "prologue" or not Presets.supports_after(scene.id, _variant)
	if _modes[_mode].disabled: _mode = "action"
	for key in _modes:
		_selected(_modes[key], key == _mode)
	if scene.id == "sea" and _mode == "after":
		_notice.text = "After the crossing" if _en else "На берегу после морского пути"


func _group_change(key: String) -> void:
	_group = key
	_index = 0
	_mode = "action" if key in ["docs", "zoom", "arena"] else "entry"
	_refresh()


func _row(row: int) -> void:
	_index = _index / PAGE_SIZE * PAGE_SIZE + row
	_refresh()


func _move(delta: int) -> void:
	_index = clampi(_index + delta, 0, _sections[_group].size() - 1)
	_refresh()


func _page(direction: int) -> void:
	if _group == "saves": return
	_move(direction * PAGE_SIZE)


func _variant_change(delta: int) -> void:
	_variant = wrapi(_variant + delta, 0, ROUTES_RU.size())
	_refresh()


func _mode_change(key: String) -> void:
	_mode = key
	_refresh()


func _launch() -> void:
	var scene: Dictionary = _sections[_group][_index]
	var options := {
		"id": scene.id, "mode": _mode, "variant": _variant, "group": _group,
		"document": scene.get("document", ""),
	}
	if not get_node("/root/ScenePreview").launch(options):
		_notice.text = "Scene unavailable" if _en else "Не удалось открыть сцену"


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		_page(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	if not event is InputEventKey: return
	get_viewport().set_input_as_handled()
	if not event.pressed: return
	if event.echo and event.keycode not in [KEY_UP, KEY_DOWN]: return
	if _group == "saves" and event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
		_row(event.keycode - KEY_1)
		return
	match event.keycode:
		KEY_ESCAPE, KEY_F6: dismissed.emit()
		KEY_F7: _group_change("saves")
		KEY_UP: _move(-1)
		KEY_DOWN: _move(1)
		KEY_PAGEUP: _page(-1)
		KEY_PAGEDOWN: _page(1)
		KEY_1, KEY_2, KEY_3:
			var key: String = MODES[event.keycode - KEY_1]
			if not _modes[key].disabled: _mode_change(key)
		KEY_TAB:
			if _route_controls.visible: _variant_change(-1 if event.shift_pressed else 1)
		KEY_LEFT, KEY_RIGHT:
			var delta := 1 if event.keycode == KEY_RIGHT else -1
			_group_change(GROUPS[wrapi(GROUPS.find(_group) + delta, 0, GROUPS.size())])
		KEY_ENTER, KEY_KP_ENTER: _launch()
