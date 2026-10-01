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
	# A scroll on pale scenery must read as an available document before hover.
	blueprint_button.flat = false
	blueprint_button.add_theme_constant_override("icon_max_width", 68)
	for state in ["normal", "hover", "pressed"]:
		var style := blueprint_button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.bg_color = Color(0.075, 0.060, 0.044, 0.95) if state == "normal" else Color(0.16, 0.12, 0.07, 0.98)
		style.border_color = Color(0.72, 0.60, 0.36, 0.95)
		style.content_margin_bottom = 19.0
		blueprint_button.add_theme_stylebox_override(state, style)
	blueprint_glow = _attach_document_glow(blueprint_button, BLUEPRINT_SCROLL_TEXTURE)
	blueprint_glow.offset_bottom = -19.0
	blueprint_caption = Label.new()
	blueprint_caption.name = "BlueprintCaption"
	blueprint_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blueprint_caption.position = Vector2(2, 44)
	blueprint_caption.size = Vector2(80, 18)
	blueprint_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blueprint_caption.add_theme_font_size_override("font_size", 12)
	blueprint_caption.add_theme_color_override("font_color", Color(0.96, 0.88, 0.70))
	blueprint_button.add_child(blueprint_caption)
	root.add_child(blueprint_button)

	map_button = _document_button("MapButton", style_factory)
	_apply_rect(map_button, SceneUiContract.MAP_BUTTON_RECT)
	map_button.icon = MAP_SCROLL_TEXTURE
	map_glow = _attach_document_glow(map_button, MAP_SCROLL_TEXTURE)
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
