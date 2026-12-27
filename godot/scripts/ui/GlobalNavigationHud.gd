class_name GlobalNavigationHud
extends RefCounted

const BLUEPRINT_SCROLL_TEXTURE := preload("res://assets/prologue/items/rolled_blueprint_scroll_alpha.png")
const MAP_SCROLL_TEXTURE := preload("res://assets/prologue/items/rolled_map_scroll_alpha.png")
const DOCUMENT_ICON_MAX_WIDTH := 128
const ALPHA_MASK_GLOW_SCRIPT := preload("res://scripts/ui/AlphaMaskGlow.gd")
const MAGNIFIER := preload("res://assets/ui/magnifier.png")
const Bead := preload("res://scripts/ui/UnreadBead.gd")
const DOCUMENT_ACTIONS := {&"open_bag":"bag", &"open_journal":"book", &"open_map":"map", &"open_blueprint":"plan"}

var menu_button: Button
var blueprint_button: Button
var map_button: Button
var blueprint_glow
var map_glow
var blueprint_caption: Label
var map_caption: Label
var bag_button: Button
var journal_button: Button
var magnifier: Button
var _chapter := false
var _language := "ru"


static func document_for(event: InputEvent) -> String:
	for action: StringName in DOCUMENT_ACTIONS:
		if event.is_action_pressed(action, false, true):
			return DOCUMENT_ACTIONS[action]
	return ""


func build(root: Control) -> void:
	menu_button = Button.new()
	menu_button.name = "MenuButton"
	_apply_rect(menu_button, SceneUiContract.MENU_BUTTON_RECT)
	menu_button.focus_mode = Control.FOCUS_NONE
	preload("res://scripts/ui/MenuPlate.gd").decorate(menu_button)
	root.add_child(menu_button)

	blueprint_button = _document_button("BlueprintButton", SceneUiContract.BLUEPRINT_BUTTON_RECT, BLUEPRINT_SCROLL_TEXTURE)
	blueprint_glow = blueprint_button.get_node("AlphaMaskGlow")
	blueprint_caption = blueprint_button.get_node("BlueprintCaption")
	root.add_child(blueprint_button)
	map_button = _document_button("MapButton", SceneUiContract.MAP_BUTTON_RECT, MAP_SCROLL_TEXTURE)
	map_glow = map_button.get_node("AlphaMaskGlow")
	map_caption = map_button.get_node("MapCaption")
	root.add_child(map_button)
	set_language("ru")


func add_chapter_items(bag: Texture2D, journal: Texture2D) -> void:
	if bag_button != null: return
	var root := menu_button.get_parent()
	var bounds := SceneUiContract.MAP_BUTTON_RECT
	bounds.position.x -= 90
	journal_button = _document_button("JournalButton", bounds, journal)
	bounds.position.x -= 90
	bag_button = _document_button("BagButton", bounds, bag)
	magnifier = _document_button("MagnifierButton", bounds, MAGNIFIER)
	root.add_child(magnifier)
	magnifier.hide()
	root.add_child(journal_button)
	root.add_child(bag_button)
	Bead.attach(journal_button,Vector2(59,10))
	Bead.attach(bag_button,Vector2(70,10))
	bag_button.hide()
	journal_button.hide()


func set_unread(bag: bool, journal: bool) -> void:
	bag_button.get_node("Unread").visible = bag
	journal_button.get_node("Unread").visible = journal


func show_journal_pickup() -> Tween:
	return _pickup(journal_button, journal_button.icon, SceneUiContract.STAGE_RECT.get_center(), true)


func show_journal_art(shown: bool) -> void:
	# Keep the caption as a landing target. Never show two copies of the book.
	for part in ["ScrollArtwork","AlphaMaskGlow","ScrollSilhouetteShadow","Unread"]:
		journal_button.get_node(part).self_modulate = Color.WHITE if shown else Color.TRANSPARENT


func show_bag_pickup(texture: Texture2D, origin: Vector2) -> Tween:
	return _pickup(bag_button, texture, origin, false)


func _pickup(button: Button, texture: Texture2D, origin: Vector2, journal: bool) -> Tween:
	if not button.is_visible_in_tree() or texture == null: return null
	var art := button.get_node("ScrollArtwork") as TextureRect
	var icon := Sprite2D.new()
	icon.name = "JournalPickup" if journal else "BagPickup"
	icon.texture = texture
	button.add_child(icon)
	icon.global_position = origin
	icon.scale = Vector2.ONE * ((148.0 if journal else 82.0) / maxf(texture.get_width(), texture.get_height()))
	var tween := button.create_tween()
	if journal:
		show_journal_art(false)
		tween.tween_interval(.24)
	var duration := .62 if journal else .4
	var target := art.size/texture.get_size() if journal else icon.scale * .32
	tween.tween_property(icon, "position", art.get_rect().get_center(), duration).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(icon, "scale", target, duration).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(icon.queue_free)
	if journal: tween.tween_callback(show_journal_art.bind(true))
	tween.tween_property(art, "self_modulate", Color(1.9,1.7,1.4), 0.06)
	tween.tween_property(art, "self_modulate", Color.WHITE, 0.18)
	return tween


func set_language(language: String) -> void:
	_language = language
	var russian := language == "ru"
	# In the chapter these names are already shown in the lower strip.
	map_button.tooltip_text = "" if _chapter else ("Открыть Карту Астарима" if russian else "Open Astyrim's map")
	blueprint_button.tooltip_text = "" if _chapter else ("Открыть Чертёж" if russian else "Open Blueprint")
	menu_button.tooltip_text = "" if _chapter else ("Меню и пауза" if russian else "Menu and pause")
	blueprint_caption.text = "ЧЕРТЁЖ" if russian else "BLUEPRINT"
	map_caption.text = "КАРТА" if russian else "MAP"
	if bag_button != null:
		bag_button.get_node("BagCaption").text = "СУМКА" if russian else "BAG"
		journal_button.get_node("JournalCaption").text = "ЖУРНАЛ" if russian else "JOURNAL"
		magnifier.get_node("MagnifierCaption").text = "ОСМОТР" if russian else "INSPECT"


func chapter_layout(active: bool, has_book: bool) -> void:
	if not active and not _chapter: return
	_chapter = active
	set_language(_language)
	# Reuse the document button over the live queue. There is only one
	# blueprint input target, even while the chapter dialogue is open.
	for child in blueprint_button.get_children():
		if child != blueprint_caption and child != blueprint_glow: child.visible = not active
	blueprint_glow.set_glow_active(false)
	if not active:
		_apply_rect(blueprint_button, SceneUiContract.BLUEPRINT_BUTTON_RECT)
		_apply_rect(map_button, SceneUiContract.MAP_BUTTON_RECT)
		_apply_rect(blueprint_caption, Rect2(2,48,80,18))
		blueprint_button.mouse_default_cursor_shape = Control.CURSOR_ARROW
		return
	var queue := SceneUiContract.ACTION_QUEUE_RECT
	queue.position += SceneUiContract.ACTION_DOCK_RECT.position
	queue.size.y += 14
	_apply_rect(blueprint_button, queue)
	_apply_rect(blueprint_caption, Rect2(0,132,queue.size.x,21))
	blueprint_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var rect := SceneUiContract.BLUEPRINT_BUTTON_RECT
	for button in [map_button, journal_button, bag_button, magnifier]:
		if button == journal_button and not has_book: continue
		_apply_rect(button,rect)
		rect.position.x -= 90


func over_queue() -> bool:
	return _chapter and blueprint_button.is_visible_in_tree() and blueprint_button.is_hovered()


func hover_caption() -> String:
	if not _chapter: return ""
	if magnifier.is_hovered() and not magnifier.disabled: return "Показать предметы и выходы"
	if bag_button.is_hovered(): return "Сумка"
	if journal_button.visible and journal_button.is_hovered(): return "Журнал"
	if map_button.is_hovered(): return "Карта Астарима"
	if over_queue(): return "Чертёж"
	return ""


func _document_button(node_name: String, bounds: Rect2, texture: Texture2D) -> Button:
	var button := Button.new()
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.name = node_name
	_apply_rect(button, bounds)
	button.focus_mode = Control.FOCUS_NONE
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", DOCUMENT_ICON_MAX_WIDTH)
	button.flat = true
	button.icon = texture
	# Keep input on the button and align the artwork, shadow and hover to the same image.
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.add_theme_color_override("icon_%s_color" % state, Color.TRANSPARENT)
	var size := texture.get_size()
	size *= minf(76.0 / size.x, 44.0 / size.y)
	var rect := Rect2((Vector2(bounds.size.x, 52) - size) * 0.5, size)
	# A shader sees the whole atlas in UV space. Isolate the chest silhouette.
	var mask := texture
	if texture is AtlasTexture:
		var region := texture.get_image()
		if region != null and not region.is_empty():
			# Build the small levels from the chest alone, never its neighbours.
			if region.is_compressed(): region.decompress()
			region.generate_mipmaps()
			mask = ImageTexture.create_from_image(region)
	var shadow = ALPHA_MASK_GLOW_SCRIPT.new()
	shadow.name = "ScrollSilhouetteShadow"
	_apply_rect(shadow, rect.grow(4.0))
	shadow.set_mask_padding(4.0)
	shadow.configure(mask, Color(0.015, 0.012, 0.01, 1.0), 3.0, 0.0)
	shadow.set_glow_active(true)
	button.add_child(shadow)
	var artwork := TextureRect.new()
	artwork.name = "ScrollArtwork"
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	artwork.texture = mask
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_apply_rect(artwork, rect)
	button.add_child(artwork)
	var glow = ALPHA_MASK_GLOW_SCRIPT.new()
	_apply_rect(glow, rect.grow(4.0))
	glow.set_mask_padding(4.0)
	glow.configure(mask, Color(1.0, 0.91, 0.62, 0.95), 1.5, 0.0)
	button.add_child(glow)
	button.mouse_entered.connect(func(): glow.set_glow_active(not _chapter or glow != blueprint_glow))
	button.mouse_exited.connect(glow.set_glow_active.bind(false))
	button.add_child(_caption(node_name.trim_suffix("Button") + "Caption"))
	return button


func _caption(id: String) -> Label:
	var caption := Label.new()
	caption.name = id
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.clip_text = true
	caption.position = Vector2(2, 48)
	caption.size = Vector2(80, 18)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 13)
	caption.add_theme_color_override("font_color", Color(0.96, 0.88, 0.70))
	caption.add_theme_color_override("font_outline_color", Color(0.025, 0.02, 0.015, 0.95))
	caption.add_theme_constant_override("outline_size", 3)
	return caption


func _apply_rect(control: Control, rect: Rect2) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.position = rect.position
	control.size = rect.size
