extends RefCounted
## The same Cyrillic serif on paper, wood, dialogue and HUD. The fallback
## families also work on machines without Georgia or Cambria installed.
const FAMILIES := ["Georgia", "Cambria", "PT Serif", "DejaVu Serif", "Liberation Serif"]
static var _faces := {}
static var _theme: Theme


static func face(weight := 400, italic := false) -> SystemFont:
	var key := Vector2i(weight, int(italic))
	if not _faces.has(key):
		var font := SystemFont.new()
		font.font_names = PackedStringArray(FAMILIES)
		font.font_weight = weight
		font.font_italic = italic
		_faces[key] = font
	return _faces[key]


static func theme() -> Theme:
	if not _theme:
		_theme = Theme.new()
		_theme.default_font = face()
	return _theme


static func title(spacing: int) -> FontVariation:
	var heading := FontVariation.new()
	heading.base_font = face()
	heading.spacing_glyph = spacing
	return heading


## Fit the complete sentence before revealing its first character. Use
## Label's actual wrap rules, including line spacing and fallback glyphs.
static func fit(label: Label, available: Vector2, preferred: int, smallest: int) -> void:
	label.clip_text = true
	label.size = available
	for px in range(preferred, smallest - 1, -1):
		label.add_theme_font_size_override("font_size", px)
		if label.get_line_count() <= label.get_visible_line_count():
			break
