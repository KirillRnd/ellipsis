extends RefCounted
## Full figures for the scene. The dialogue overlay crops these same regions.

const SHEET := preload("res://chapter/people/violet_harbour.png")
const REGIONS := {
	"Разносчик": Rect2(48, 18, 306, 572),
	"Грузчик": Rect2(449, 18, 388, 569),
	"Красильщик": Rect2(904, 18, 261, 569),
	"Старый кормчий": Rect2(79, 625, 265, 615),
	"Кормчий": Rect2(447, 627, 292, 611),
	"Гребец": Rect2(888, 620, 291, 618),
	"Гребцы": Rect2(447, 620, 732, 618),
}
static var _figures := {}


static func portrait(who: String) -> Texture2D:
	if who == "Кормчий с лодки":
		who = "Кормчий"
	if not REGIONS.has(who):
		return null
	if not _figures.has(who):
		var figure := AtlasTexture.new()
		figure.atlas = SHEET
		figure.region = REGIONS[who]
		figure.filter_clip = true
		_figures[who] = figure
	return _figures[who]


static func faces_right(who: String) -> bool:
	return who in ["Старый кормчий", "Грузчик"]
