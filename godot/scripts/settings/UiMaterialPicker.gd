extends Control

## Materials belong to the current playthrough. Discovery comes from the
## existing travel history, including saves made before this option existed.
signal material_changed

const MenuSkin := preload("res://scripts/ui/MenuSkin.gd")
const PREFERENCE := &"ui.material"
const AUTO := "auto"
const DEFAULT := "coral"
const Surface := preload("res://scripts/ui/HudSurface.gd")
const BY_DISC := {"violet": "tyre", "indigo": "lapis", "blue": "chartres"}
const MATERIALS := {
	"coral": ["Коралл", "Coral", "Обесцвеченный коралл", "Bleached coral", "Море обломков", "Sea of Debris"],
	"tyre": ["Ткань", "Cloth", "Тирская ткань", "Tyrian cloth", "Фиолетовый диск", "Violet disc"],
	"lapis": ["Лазурит", "Lapis", "Лазурит", "Lapis lazuli", "Лиловый диск", "Lilac disc"],
	"chartres": ["Стекло", "Glass", "Шартрское стекло", "Chartres glass", "Синий диск", "Blue disc"],
	"garden-g": ["Эмаль", "Enamel", "Перегородчатая эмаль", "Cloisonné", "Верхний сад", "Upper Garden"],
	"garden-s": ["Металл", "Metal", "Узорчатый металл", "Engraved metal", "Верхний сад", "Upper Garden"],
	"garden-o": ["Перламутр", "Pearl", "Перламутровая мозаика", "Pearl mosaic", "Верхний сад", "Upper Garden"],
}

var material_id := DEFAULT
var _local := DEFAULT
var _unlocked := {DEFAULT: true}
var _progress: ProgressState
var _title := Label.new()
var _automatic := Button.new()
var _buttons := {}
var _language := "ru"
var _save_failed := false


func setup(progress: ProgressState) -> void:
	_progress = progress
	name = "UiMaterialPicker"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.size = Vector2(310, 32)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", MenuSkin.PAPER)
	add_child(_title)
	_automatic.name = "ByDisc"
	_automatic.position = Vector2(338, 0)
	_automatic.size = Vector2(152, 32)
	_automatic.toggle_mode = true
	_automatic.pressed.connect(select.bind(AUTO))
	add_child(_automatic)
	for id in MATERIALS:
		var button := Button.new()
		button.name = id
		button.toggle_mode = true
		button.position = Vector2(125 * _buttons.size(), 39)
		button.size = Vector2(115, 64)
		button.pressed.connect(select.bind(id))
		var swatch := TextureRect.new()
		swatch.name = "Swatch"
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch.position = Vector2(5, 5)
		swatch.size = Vector2(105, 31)
		swatch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		swatch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		button.add_child(swatch)
		var locked := Label.new()
		locked.name = "Locked"
		locked.mouse_filter = Control.MOUSE_FILTER_IGNORE
		locked.position = swatch.position
		locked.size = swatch.size
		locked.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		locked.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		locked.add_theme_font_size_override("font_size", 13)
		locked.modulate = Color("bcaa90")
		button.add_child(locked)
		var caption := Label.new()
		caption.name = "Caption"
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.position = Vector2(0, 37)
		caption.size = Vector2(115, 24)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size", 15)
		button.add_child(caption)
		add_child(button)
		_buttons[id] = button
	var selected := StyleBoxFlat.new()
	selected.bg_color = Color("372f24")
	selected.border_color = Color("ecc886")
	selected.set_border_width_all(2)
	selected.set_corner_radius_all(4)
	for button in _buttons.values() + [_automatic]:
		MenuSkin.button(button, "quiet")
		button.add_theme_stylebox_override("pressed", selected)
		button.add_theme_stylebox_override("hover_pressed", selected)
		button.add_theme_color_override("font_pressed_color", Color("ffe6b0"))
	_progress.active_slot_changed.connect(_on_slot_changed)
	refresh()


func _on_slot_changed(_slot: int) -> void:
	set_context()


func set_context(disc := "", seen: Array = [], rooms: Dictionary = {}) -> void:
	_local = BY_DISC.get(disc, DEFAULT)
	_unlocked = {DEFAULT: true}
	_unlocked[_local] = true
	if disc in BY_DISC:
		var facts: Array = _progress.snapshot(&"chapter1.r26").get("world",{}).get("facts",[])
		for id in Surface.GARDEN:
			if "reward:3:"+id.right(1) in facts: _unlocked[id] = true
	for room_id in seen:
		var visited_disc: String = rooms.get(room_id, {}).get("disc", "")
		if BY_DISC.has(visited_disc):
			_unlocked[BY_DISC[visited_disc]] = true
	_save_failed = false
	refresh()


func select(id: String) -> bool:
	if id != AUTO and not _unlocked.has(id):
		return false
	_save_failed = false
	var previous: String = str(_progress.progress_value(PREFERENCE, AUTO))
	if previous != id:
		_progress.set_progress_value(PREFERENCE, id)
		var error := _progress.commit_scene()
		if error != OK:
			_progress.set_progress_value(PREFERENCE, previous)
			_save_failed = true
			push_error("Cannot save UI material: " + error_string(error))
	refresh()
	return not _save_failed


func refresh(language: String = _language) -> void:
	_language = language
	var ru := language == "ru"
	var lang := 0 if ru else 1
	var preference := str(_progress.progress_value(PREFERENCE, AUTO))
	var automatic := not _unlocked.has(preference)
	var next: String = _local if automatic else preference
	_title.text = "Фактура интерфейса" if ru else "Interface material"
	if _save_failed:
		_title.text = "Не удалось сохранить выбор" if ru else "Could not save your choice"
	_automatic.text = "По диску" if ru else "By disc"
	_automatic.tooltip_text = "Менять при переходе на другой диск" if ru else "Switch when travelling to another disc"
	_automatic.set_pressed_no_signal(automatic)
	var five := Surface.GARDEN.any(func(id):return id in _unlocked)
	var index := 0
	for id in _buttons:
		var button: Button = _buttons[id]
		button.visible = id not in Surface.GARDEN or id in _unlocked
		if not button.visible: continue
		button.position.x = index*(99 if five else 125)
		button.size.x = 94 if five else 115
		index += 1
		var swatch: TextureRect = button.get_node("Swatch")
		var caption: Label = button.get_node("Caption")
		var locked: Label = button.get_node("Locked")
		swatch.size.x = button.size.x-10
		locked.size.x = swatch.size.x
		caption.size.x = button.size.x
		var labels: Array = MATERIALS[id]
		button.disabled = not _unlocked.has(id)
		button.set_pressed_no_signal(not automatic and id == next)
		caption.text = labels[lang]
		locked.visible = button.disabled
		locked.text = "Закрыто" if ru else "Locked"
		if button.disabled:
			swatch.texture = null
			button.tooltip_text = ("Посетите " if ru else "Visit ") + labels[4 + lang]
		else:
			swatch.texture = Surface.fabric(id)
			button.tooltip_text = labels[2 + lang] + " · " + labels[4 + lang]
		caption.modulate = Color("bcaa90") if button.disabled else Color("ffe6b0") if id == next else Color.WHITE
	if material_id != next:
		material_id = next
		material_changed.emit()
