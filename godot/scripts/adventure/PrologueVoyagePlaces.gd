extends RefCounted
## Authored positions use the unscaled painting. The viewport projects them once.
const ROOT := "res://assets/prologue/"
const Station := preload("res://assets/prologue/voyage/stations.png")
const Deck := preload("res://assets/prologue/voyage/deck.png")
const Hoisted := preload("res://assets/prologue/voyage/hoisted.png")
const Sailing := preload("res://assets/prologue/voyage/under_sail.png")
const Props := preload("res://assets/prologue/voyage/props.png")
const House := preload("res://assets/prologue/backgrounds/astarim_workshop_16x9.png")
const Ast := preload("res://assets/prologue/actors/astarim_3quarter_alpha_cropped.png")
const Stone := preload("res://assets/arena/mechanisms/stone.png")
const Plan := preload("res://assets/prologue/items/rolled_blueprint_scroll_alpha.png")
const Map := preload("res://assets/prologue/items/astarim_map_sheet_alpha.png")
const Violet := preload("res://assets/prologue/resonators/resonator_purple_tyrian_alpha_cropped.png")
const Spot := preload("res://scripts/adventure/PrologueVoyageItem.gd")
const CROPS := {
	"handle":Rect2(44,46,305,251), "pin":Rect2(426,101,240,151),
	"part":Rect2(749,26,319,282), "lamp":Rect2(1150,30,252,274),
	"packs":Rect2(23,369,335,308), "load":Rect2(393,331,314,355),
	"hook":Rect2(846,333,119,339), "brake":Rect2(1125,353,284,301),
	"target":Rect2(38,704,259,368), "cloth":Rect2(351,714,350,341),
	"fold":Rect2(1085,805,362,118)
}
const PANELS := {"table":Rect2(2,2,832,466), "boom":Rect2(838,2,832,466),
	"winch":Rect2(2,473,832,466), "camp":Rect2(838,473,832,466)}
const NAMES := {"home":["Дом Астарима","Astyrim’s house"], "camp":["Тренировочный лагерь","Training camp"],
	"ship":["На палубе","On deck"], "table":["Стол Астарима","Astyrim’s table"],
	"boom":["Грузовая стрела","Cargo crane"], "winch":["Мачтовая лебёдка","Mast winch"],
	"solo":["У штурвала","At the helm"]}
const DETAILS := {"table":"home","boom":"camp","winch":"ship"}
const PARTS := {"handle":["Рукоять","Crank"],"pin":["Клин","Wedge"],"part":["Сдвоенный приёмник","Twin receiver"]}
var _items: Array[Dictionary] = []
var _en := false
var _d: Dictionary

static func crop(base: Texture2D, region: Rect2) -> AtlasTexture:
	var piece := AtlasTexture.new()
	piece.atlas = base
	piece.region = region
	piece.filter_clip = true
	return piece

static func prop(id: String) -> Texture2D:
	return crop(Props, CROPS[id])

static func carried(d: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for id in PARTS:
		if d.has(id) and not d.has({"part":"mount","handle":"turn","pin":"fix"}[id]): result.append(id)
	return result

func make(at: String, done: Dictionary, en: bool) -> Dictionary:
	_items = []
	_d = done
	_en = en
	var plate: Texture2D
	if PANELS.has(at): plate = crop(Station, PANELS[at])
	match at:
		"home":
			plate = House
			_add("table", "Стол учителя", "Teacher’s table", Rect2(43,333,491,189), null, 1, 215)
			_add("masks","Шлемы","Helmets",Rect2(55,82,394,217))
			_add("camp","В лагерь","To camp",Rect2(754,102,330,488),null,1,34)
			if not done.has("a3"): _add("packs","Два свёртка","Two packs",Rect2(650,390,150,133),prop("packs"),3)
			if not done.has("left"):
				_add("chart","Карта Астарима","Astyrim’s map",Rect2(195,370,211,73),Map,2)
				_teacher(Rect2(460,113,228,474))
			if not done.has("first"): _add("table_plan","Чертёж","Blueprint",Rect2(75,370,141,72),Plan,3,201)
		"table":
			_add("stones","Камни с оттисками","Stone impressions",Rect2(380,95,184,190))
			_add("coal","Угольные оттиски","Charcoal rubbings",Rect2(78,168,304,112))
			if not done.has("left"): _add("chart","Карта Астарима","Astyrim’s map",Rect2(56,308,371,191),Map)
			if not done.has("first"):
				_add("plan","Чертёж","Blueprint",Rect2(396,343,321,114),Plan)
				_add("first","Самодельный Фиолетовый","Homemade Violet",Rect2(641,252,160,194),Violet,3)
			if not done.has("handle"): _add("handle","Рукоять","Crank",Rect2(895,268,209,164),prop("handle"))
		"camp": _camp()
		"boom":
			if not done.has("part"):
				_add("case","Сдвоенный приёмник","Twin receiver",Rect2(464,209,359,310),prop("part"),3)
			else:
				_add("socket","Гнездо приёмника","Receiver socket",Rect2(458,443,414,110))
			if done.has("a1") and not done.has("cargo"):
				_add("load","Парус в сетке","Bundled sail",Rect2(918,214,243,269),prop("load"))
			elif done.has("cargo"):
				_add("hook","Пустой крюк","Empty hook",Rect2(969,16,87,221),prop("hook"))
		"ship","solo":
			plate = Hoisted if done.has("sail") else Deck
			_deck(at == "solo")
		"winch":
			if not done.has("turn") and not done.has("rip"):
				_add("brake","Стопор барабана","Drum brake",Rect2(76,332,201,212),prop("brake"),2)
			elif done.has("turn"):
				_add("brake_out","Рукоять","Crank",Rect2(170,229,284,224),prop("handle"))
			else:
				_add("brake_out","Сорванный стопор","Broken brake",Rect2(117,266,181,202))
			if done.has("mount"):
				_add("case","Сдвоенный приёмник","Twin receiver",Rect2(522,210,313,263),prop("part"),3)
				if done.has("fix"):
					_add("pinned","Клин на месте","Wedge in place",Rect2(756,405,109,68),prop("pin"),5)
				else: _add("slot","Паз под клин","Wedge slot",Rect2(814,337,87,148),null,4)
			else: _add("socket","Пустое ложе","Empty housing",Rect2(483,239,388,272))
			_add("line","Фал","Halyard",Rect2(933,50,215,451))
	return {"id":"voyage_"+at, "title":NAMES[at][int(en)], "items":_items, "background":plate, "intro_text":""}

func _add(id:String, ru:String, en:String, rect:Rect2, texture:Texture2D=null, z:=1, angle:=INF, live:=true) -> void:
	var effects := {}
	if is_finite(angle): effects.bearing = angle
	# Several surfaces can lead to one action. Show only its main marker.
	match id:
		"table_plan": effects.hint_owner = "table"
		"target0","target1","target2","down": effects.hint_owner = "range"
		"crane_hook": effects.hint_owner = "boom"
		"load":
			if is_finite(angle): effects.hint_owner = "boom"
		"plan": effects.hint_owner = "first"
	_items.append({"id":id,"label":en if _en else ru,"rect":rect,"z":z, "effects":effects,
		"runtime_script":Spot, "enabled":live, "persistent":false, "texture":texture,
		"grounded":id in ["astarim","first","second","third","packs","target0","target1","target2"],
		"kind":"npc" if id=="astarim" else "object",
		"pry_action":"break" if id in ["brake","glass"] else ""})

func _teacher(rect: Rect2) -> void:
	_add("astarim","Астарим","Astyrim",rect,Ast,7)

func _camp() -> void:
	_add("home","К дому","To the house",Rect2(196,148,149,223),null,1,-24)
	_add("ship","По сходням на корабль","Down to the ship",Rect2(932,441,270,270),null,1,146)
	_add("boom","Грузовая стрела","Cargo crane",Rect2(947,41,299,378),null,1,37)
	_add("nets","Сети между арками","Nets between arches",Rect2(468,172,431,166))
	if not _d.has("pin"): _add("pin","Железный клин","Iron wedge",Rect2(8,366,95,61),prop("pin"),9)
	if not _d.has("a1"):
		_teacher(Rect2(53,183,156,302))
		if not (_d.has("break") or _d.has("glass")):
			_add("cloth","Латаный полог","Patched screen",Rect2(364,215,310,278),prop("cloth"),3)
			_add("glass","Фиолетовое стекло","Violet glass",Rect2(364,329,76,83),prop("lamp"),5)
		else:
			_add("down","Спущенный полог","Lowered screen",Rect2(378,402,290,93),prop("fold"),3)
	elif not _d.has("second"):
		_teacher(Rect2(53,183,156,302))
		_add("second","Второй Фиолетовый","Second Violet",Rect2(383,321,99,123),Violet,4)
	if _d.has("a1") and not _d.has("cargo"):
		_add("load","Парус в сетке","Bundled sail",Rect2(1103,82,155,179),prop("load"),4,38)
	else: _add("crane_hook","Грузовой крюк","Cargo hook",Rect2(1158,58,65,184),prop("hook"),3,37)
	for i in 3:
		if _d.has("a%d"%(i+1)): continue
		_add("target%d"%i, "Мишени","Targets",Rect2(677+i*92, 342-i*21, 106,154),prop("target"),5-i,2)
	if not _d.has("a3"):
		_add("range","На помост","Training floor",Rect2(432,500,446,134),null,1,8)
	else:
		_add("floor","Помост","Empty platform",Rect2(446,391,413,183))

func _deck(solo: bool) -> void:
	if not solo: _add("camp","В лагерь","To camp",Rect2(8,461,278,249),null,1,-135)
	if _d.has("cargo") and not _d.has("a2"):
		_add("load","Парус в сетке","Bundled sail",Rect2(331,265,161,170),prop("load"),2)
	if not _d.has("a2"):
		_add("heavy","Крюк фала","Halyard hook",Rect2(474,157,91,266),prop("hook"),3)
	elif not _d.has("sail"):
		_add("furled","Парус на рее","Furled sail",Rect2(164,13,903,165),prop("fold"),2)
	if _d.has("loose"):
		var free := crop(Sailing,Rect2(1177,705,495,236))
		_add("bare_cleat","","",Rect2(901,539,379,181),free,1,INF,false)
	if _d.has("a3"):
		_add("packs","Оба свёртка","Both packs",Rect2(1112,292,108,98),prop("packs"),3)
	else: _add("beds","Две койки","Two bunks",Rect2(1080,267,165,130))
	if _d.has("second") and not solo:
		_teacher(Rect2(825,127,189,333) if _d.has("a3") else Rect2(839,169,196,387))
	if _d.has("sail") and not _d.has("third"):
		_add("third","Третий Фиолетовый","Third Violet",Rect2(754,339,92,113),Violet,4)
	_add("bow","Носовые стёкла","Bow glasses",Rect2(65,273,139,85),null,3)
	_add("helm","Стекло у штурвала","Helm glass",Rect2(1093,180,81,90),null,3)
	_add("wheel","Штурвал","Wheel",Rect2(1076,94,134,95))
	_add("rope","Швартов" if not _d.has("loose") else "Пустой кнехт","Mooring" if not _d.has("loose") else "Bare bollard",Rect2(993,542,283,160),null,2)
	_add("winch","Мачтовая лебёдка","Mast winch",Rect2(474,389,367,177),null,2,185 if not solo else INF)
	_add("yard","Рея","Yardarm",Rect2(226,24,740,128))
