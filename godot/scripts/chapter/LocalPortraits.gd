extends RefCounted
## Одна фигура для локации и для портрета в окне беседы.

const Harbour := preload("res://scripts/chapter/VioletPortraits.gd")
const BLUE := preload("res://chapter/people/blue_locals.png")
const INDIGO := preload("res://chapter/people/indigo_locals.png")
const FIGURES := {
	"Хозяйка первого дома": [BLUE, Rect2(48, 10, 312, 608)],
	"Хозяин второго дома": [BLUE, Rect2(452, 10, 330, 608)],
	"Хозяйка мастерской": [BLUE, Rect2(933, 10, 240, 608)],
	"Хозяин мастерской": [BLUE, Rect2(52, 630, 294, 613)],
	"Каменщик": [BLUE, Rect2(489, 630, 256, 613)],
	"Проводник": [BLUE, Rect2(892, 630, 310, 613)],
	"Писец": [INDIGO, Rect2(108, 8, 213, 610)],
	"Чиновник": [INDIGO, Rect2(450, 8, 323, 610)],
	"Сановник": [INDIGO, Rect2(820, 8, 387, 610)],
	"Посыльный": [INDIGO, Rect2(36, 627, 330, 618)],
	"Защитник": [INDIGO, Rect2(441, 627, 320, 618)],
	"Красный": [INDIGO, Rect2(846, 627, 347, 618)],
}
static var _figures := {}


static func portrait(who: String) -> Texture2D:
	if who == "Стражник": who = "Защитник"
	if not FIGURES.has(who): return Harbour.portrait(who)
	if not _figures.has(who):
		var figure := AtlasTexture.new()
		figure.atlas = FIGURES[who][0]
		figure.region = FIGURES[who][1]
		figure.filter_clip = true
		_figures[who] = figure
	return _figures[who]


static func faces_right(who: String) -> bool:
	return who in ["Ирвель", "Тиу", "Носильщик", "Начальник дозора", "Орум"] or Harbour.faces_right(who)
