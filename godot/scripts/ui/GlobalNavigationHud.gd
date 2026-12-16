class_name GlobalNavigationHud
extends RefCounted

const BLUEPRINT_SCROLL_TEXTURE := preload("res://assets/prologue/items/rolled_blueprint_scroll_alpha.png")
const MAP_SCROLL_TEXTURE := preload("res://assets/prologue/items/rolled_map_scroll_alpha.png")
const DOCUMENT_ICON_MAX_WIDTH := 128
const ALPHA_MASK_GLOW_SCRIPT := preload("res://scripts/ui/AlphaMaskGlow.gd")

var menu_button: Button
var blueprint_button: Button
var map_button: Button
var blueprint_glow
var map_glow
var blueprint_caption: Label
var map_caption: Label
var bag_button: Button
var journal_button: Button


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
	root.add_child(journal_button)
	root.add_child(bag_button)
	bag_button.hide()
	journal_button.hide()


func set_language(language: String) -> void:
	blueprint_caption.text = "ЧЕРТЁЖ" if language == "ru" else "BLUEPRINT"
	map_caption.text = "КАРТА" if language == "ru" else "MAP"
	if bag_button != null:
		bag_button.get_node("BagCaption").text = "СУМКА" if language == "ru" else "BAG"
		journal_button.get_node("JournalCaption").text = "ЖУРНАЛ" if language == "ru" else "JOURNAL"


func _document_button(node_name: String, bounds: Rect2, texture: Texture2D) -> Button:
	var button := Button.new()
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
	artwork.texture = texture
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_apply_rect(artwork, rect)
	button.add_child(artwork)
	var glow = ALPHA_MASK_GLOW_SCRIPT.new()
	_apply_rect(glow, rect.grow(4.0))
	glow.set_mask_padding(4.0)
	glow.configure(mask, Color(1.0, 0.91, 0.62, 0.95), 1.5, 0.0)
	button.add_child(glow)
	button.mouse_entered.connect(glow.set_glow_active.bind(true))
	button.mouse_exited.connect(glow.set_glow_active.bind(false))
	var caption := Label.new()
	caption.name = node_name.trim_suffix("Button") + "Caption"
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.position = Vector2(2, 48)
	caption.size = Vector2(80, 18)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 13)
	caption.add_theme_color_override("font_color", Color(0.96, 0.88, 0.70))
	caption.add_theme_color_override("font_outline_color", Color(0.025, 0.02, 0.015, 0.95))
	caption.add_theme_constant_override("outline_size", 3)
	button.add_child(caption)
	return button


func _apply_rect(control: Control, rect: Rect2) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.position = rect.position
	control.size = rect.size
