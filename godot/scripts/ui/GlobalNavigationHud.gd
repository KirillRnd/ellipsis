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


func build(root: Control, style_factory: Callable) -> void:
	menu_button = Button.new()
	menu_button.name = "MenuButton"
	_apply_rect(menu_button, SceneUiContract.MENU_BUTTON_RECT)
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.add_theme_font_size_override("font_size", 18)
	menu_button.add_theme_stylebox_override("normal", style_factory.call(Color(0.025, 0.03, 0.04, 0.92)))
	menu_button.add_theme_stylebox_override("hover", style_factory.call(Color(0.10, 0.12, 0.15, 0.98)))
	menu_button.add_theme_stylebox_override("pressed", style_factory.call(Color(0.16, 0.18, 0.22, 1.0)))
	root.add_child(menu_button)

	blueprint_button = _document_button("BlueprintButton", style_factory)
	_apply_rect(blueprint_button, SceneUiContract.BLUEPRINT_BUTTON_RECT)
	blueprint_button.icon = BLUEPRINT_SCROLL_TEXTURE
	# Keep Button for input, but draw its artwork with explicit shared geometry.
	# Native icon layout depends on theme margins and cannot align an alpha overlay.
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		blueprint_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		blueprint_button.add_theme_color_override("icon_%s_color" % state, Color.TRANSPARENT)
	var image_size := BLUEPRINT_SCROLL_TEXTURE.get_size()
	image_size *= minf(76.0 / image_size.x, 44.0 / image_size.y)
	var image_rect := Rect2((Vector2(84, 52) - image_size) * 0.5, image_size)
	var shadow = ALPHA_MASK_GLOW_SCRIPT.new()
	shadow.name = "ScrollSilhouetteShadow"
	_apply_rect(shadow, image_rect.grow(4.0))
	shadow.set_mask_padding(4.0)
	shadow.configure(BLUEPRINT_SCROLL_TEXTURE, Color(0.015, 0.012, 0.01, 1.0), 3.0, 0.0)
	shadow.set_glow_active(true)
	blueprint_button.add_child(shadow)
	var artwork := TextureRect.new()
	artwork.name = "ScrollArtwork"
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	artwork.texture = BLUEPRINT_SCROLL_TEXTURE
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_apply_rect(artwork, image_rect)
	blueprint_button.add_child(artwork)
	blueprint_glow = _attach_document_glow(blueprint_button, BLUEPRINT_SCROLL_TEXTURE)
	blueprint_glow.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_apply_rect(blueprint_glow, image_rect.grow(4.0))
	blueprint_glow.set_mask_padding(4.0)
	blueprint_glow.configure(BLUEPRINT_SCROLL_TEXTURE, Color(1.0, 0.91, 0.62, 0.95), 1.5, 0.0)
	blueprint_caption = Label.new()
	blueprint_caption.name = "BlueprintCaption"
	blueprint_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blueprint_caption.position = Vector2(2, 48)
	blueprint_caption.size = Vector2(80, 18)
	blueprint_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blueprint_caption.add_theme_font_size_override("font_size", 13)
	blueprint_caption.add_theme_color_override("font_color", Color(0.96, 0.88, 0.70))
	blueprint_caption.add_theme_color_override("font_outline_color", Color(0.025, 0.02, 0.015, 0.95))
	blueprint_caption.add_theme_constant_override("outline_size", 3)
	blueprint_button.add_child(blueprint_caption)
	root.add_child(blueprint_button)

	map_button = _document_button("MapButton", style_factory)
	_apply_rect(map_button, SceneUiContract.MAP_BUTTON_RECT)
	map_button.icon = MAP_SCROLL_TEXTURE
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		map_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		map_button.add_theme_color_override("icon_%s_color" % state, Color.TRANSPARENT)
	var map_size := MAP_SCROLL_TEXTURE.get_size()
	map_size *= minf(76.0 / map_size.x, 44.0 / map_size.y)
	var map_rect := Rect2((Vector2(84, 52) - map_size) * 0.5, map_size)
	var map_shadow = ALPHA_MASK_GLOW_SCRIPT.new()
	_apply_rect(map_shadow, map_rect.grow(4.0))
	map_shadow.set_mask_padding(4.0)
	map_shadow.configure(MAP_SCROLL_TEXTURE, Color(0.015, 0.012, 0.01, 1.0), 3.0, 0.0)
	map_shadow.set_glow_active(true)
	map_button.add_child(map_shadow)
	var map_artwork := TextureRect.new()
	map_artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_artwork.texture = MAP_SCROLL_TEXTURE
	map_artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_apply_rect(map_artwork, map_rect)
	map_button.add_child(map_artwork)
	map_glow = _attach_document_glow(map_button, MAP_SCROLL_TEXTURE)
	map_glow.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_apply_rect(map_glow, map_rect.grow(4.0))
	map_glow.set_mask_padding(4.0)
	map_glow.configure(MAP_SCROLL_TEXTURE, Color(1.0, 0.91, 0.62, 0.95), 1.5, 0.0)
	root.add_child(map_button)
	set_language("ru")


func set_language(language: String) -> void:
	blueprint_caption.text = "ЧЕРТЁЖ" if language == "ru" else "BLUEPRINT"


func _document_button(node_name: String, style_factory: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", DOCUMENT_ICON_MAX_WIDTH)
	button.flat = true
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_stylebox_override("normal", style_factory.call(Color(0.055, 0.045, 0.032, 0.94)))
	button.add_theme_stylebox_override("hover", style_factory.call(Color(0.15, 0.115, 0.065, 0.98)))
	button.add_theme_stylebox_override("pressed", style_factory.call(Color(0.22, 0.16, 0.08, 1.0)))
	return button


func _attach_document_glow(button: Button, mask: Texture2D):
	var glow = ALPHA_MASK_GLOW_SCRIPT.new()
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.configure(mask, Color(1.0, 0.94, 0.68, 0.96), 3.0, 0.0)
	button.add_child(glow)
	button.mouse_entered.connect(glow.set_glow_active.bind(true))
	button.mouse_exited.connect(glow.set_glow_active.bind(false))
	return glow


func _apply_rect(control: Control, rect: Rect2) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.position = rect.position
	control.size = rect.size
