extends RefCounted
## Authored positions use the unscaled painting. The viewport projects them once.
const A1 := "res://assets/prologue/standing/a1/"
const B2 := "res://assets/prologue/standing/b2/"
const B3 := "res://assets/prologue/standing/b3/"
const House := preload(A1 + "home.png")
const Camp := preload(B2 + "plate.png")
const Deck := preload(B3 + "deck.png")
const Solo := preload(B3 + "solo.png")
const Bullseye := preload(B2+"bullseye.png")
const Bonnet := preload(B2 + "bonnet.png")
const Twin := preload("res://assets/prologue/standing/twin_receiver.png")
const Wedge := preload(B2+"pin.png")
const Sail := preload(B3 + "sail.png")
const Table := preload(A1 + "table.png")
const Props := preload("res://assets/prologue/voyage/props.png")
const Plan := preload(A1+"plan.png")
const Map := preload(A1+"chart.png")
const Violet := ResonatorVisualCatalog.VIOLET_HOMEMADE_TEXTURE
const Handle := preload(A1+"handle.png")
const Spot := preload("res://scripts/adventure/PrologueVoyageItem.gd")
const NAMES := {"home":["Дом Астарима","Astyrim’s house"], "camp":["Тренировочный лагерь","Training camp"],
	"ship":["На палубе","On deck"], "table":["Стол Астарима","Astyrim’s table"],
	"solo":["У штурвала","At the helm"]}
const DETAILS := {"table":"home"}
const PARTS := {"handle":["Рукоять","Crank"],"pin":["Клин","Wedge"],"part":["Сдвоенный приёмник","Twin receiver"],
	"bundle_sail":["Бинет в сетке","Bundled bonnet"]}
const USED := {"part":"mount","handle":"turn","pin":"fix","bundle_sail":"hung"}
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
	match id:
		"bundle_sail": return Bonnet
		"part": return Twin
		"handle": return Handle
		"pin": return Wedge
		"lamp": return crop(Props,Rect2(1150,30,252,274))
	return null

static func carried(d: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for id in PARTS:
		if d.has(id) and not d.has(USED[id]): result.append(id)
	return result

static func released(d: Dictionary) -> bool:
	return d.has("glass") or d.has("break") or d.has("a1")

static func trial_ready(d: Dictionary) -> bool:
	if d.has("a2"): return d.has("sail") and d.has("third")
	if d.has("a1"): return d.has("cargo")
	return released(d) and d.has("first")

func make(at: String, done: Dictionary, en: bool) -> Dictionary:
	_items = []
	_d = done
	_en = en
	var plate: Texture2D
	match at:
		"home":
			plate = House
			_home()
		"table":
			plate = Table
			_add("stones","Камни с оттисками","Stone impressions",Rect2(380,95,184,190))
			_add("coal","Угольные оттиски","Charcoal rubbings",Rect2(78,168,304,112))
			if not released(done):
				_add("chart","Карта Астарима","Astyrim’s map",Rect2(37,303,458,190),Map)
			if not done.has("first"):
				_add("plan","Чертёж","Blueprint",Rect2(474,303,209,133),Plan)
				_add("first","Самодельный Фиолетовый","Homemade Violet",Rect2(665,241,170,201),Violet,3)
			if not done.has("handle"): _add("handle","Рукоять","Crank",Rect2(908,260,189,175),Handle)
		"camp":
			plate = Camp
			_camp()
		"ship","solo":
			plate = Solo if at == "solo" else Deck
			_deck(at == "solo")
	return {"id":"voyage_"+at, "title":NAMES[at][int(en)], "items":_items, "background":plate, "intro_text":""}

func _add(id:String, ru:String, en:String, rect:Rect2, texture:Texture2D=null, z:=1, angle:=INF, live:=true) -> void:
	var effects := {}
	if is_finite(angle): effects.bearing = angle
	# Several surfaces can lead to one action. Show only its main marker.
	match id:
		"table_plan","table_first","table_handle": effects.hint_owner = "table"
		"target0","target1","target2","sentinel_l","sentinel_r": effects.hint_owner = "range"
		"crane": effects.hint_owner = "case"
		"winch": effects.hint_owner = "case" if _d.has("mount") else "socket"
		"plan": effects.hint_owner = "first"
	_items.append({"id":id,"label":en if _en else ru,"rect":rect,"z":z, "effects":effects,
		"runtime_script":Spot, "enabled":live, "persistent":false, "texture":texture,
		"kind":"npc" if id=="astarim" else "object",
		"pry_action":"break" if id=="glass" else ("extract" if id=="third" else "")})

# Polygons follow the projection in the painting. The same contour supplies
# pointer tests and Tab, while the enclosing rect remains in field units.
func _outline(points: Array) -> void:
	var item := _items.back() as Dictionary
	var contour := PackedVector2Array()
	for i in range(0, points.size(), 2):
		contour.append(Vector2(points[i], points[i+1]) - item.rect.position)
	item.effects.outline = contour

func _home() -> void:
	_add("table", "Стол учителя", "Teacher’s table", Rect2(0,416,881,304), null, 1, 184)
	_outline([0,459, 390,422, 647,417, 881,427, 582,686, 569,720, 0,720])
	_add("masks","Шлемы","Helmets",Rect2(562,56,190,112))
	_add("camp","В лагерь","To camp",Rect2(955,175,261,288),null,1,4)
	_items.back().effects.pin = Vector2(1088,360)
	_outline([955,436, 1002,329, 959,292, 969,225, 1170,209, 1170,175, 1216,175, 1216,463, 967,457])
	if not _d.has("a3"):
		_add("packs","Два свёртка","Two packs",Rect2(788,300,202,182),preload(A1+"packs.png"),3)
	if not released(_d):
		_add("distant_sail","","",Rect2(1052,240,49,42),preload(B2+"cloth.png"),0,INF,false)
		_add("chart","Карта Астарима","Astyrim’s map",Rect2(80,438,424,168),Map,2)
		_add("astarim","Астарим","Astyrim",Rect2(112,114,488,374),preload(A1+"astarim.png"),7)
	elif _d.has("hung") and not _d.has("cargo"):
		_add("distant_load","","",Rect2(1061,242,28,29),preload(B2+"load.png"),0,INF,false)
	elif _d.has("sail"):
		_add("distant_raised","","",Rect2(1112,208,31,25),preload(B2+"sail.png"),0,INF,false)
	if not _d.has("first"):
		_add("table_plan","Чертёж","Blueprint",Rect2(446,437,160,102),Plan,4,186)
		_add("table_first","Самодельный Фиолетовый","Homemade Violet",Rect2(589,405,111,130),Violet,5,180)
	if not _d.has("handle"):
		_add("table_handle","Рукоять","Crank",Rect2(700,409,112,104),Handle,4,173)

func _camp() -> void:
	_add("home","К дому","To the house",Rect2(25,99,200,179),null,1,-38)
	_outline([28,102, 123,107, 210,215, 218,251, 172,274, 99,180, 26,164])
	_add("ship","По сходням на корабль","Across to the ship",Rect2(956,257,324,245),null,1,55)
	_items.back().effects.pin = Vector2(1070,320)
	_outline([959,370, 1148,260, 1279,254, 1279,494, 1185,454, 1119,373, 1047,405])
	_add("crane","Грузовая стрела","Cargo crane",Rect2(912,23,210,248))
	_outline([911,18, 1114,79, 1102,150, 1121,211, 1121,267, 1002,267, 979,162, 1039,146, 1006,100, 914,51])
	_add("nets","Сети между арками","Nets between arches",Rect2(228,87,241,171))
	if not _d.has("pin"):
		_add("pin","Железный клин","Iron wedge",Rect2(126,377,92,61),Wedge,9)
	if released(_d) and not _d.has("second"):
		_add("astarim","Астарим","Astyrim",Rect2(192,126,130,271),preload(B2+"astarim.png"),7)
	if not _d.has("a1"):
		var screen := Rect2(576,124,256,222)
		if not released(_d):
			_add("cloth","Бинет · добавочный парус","Bonnet · extra sail",screen,preload(B2+"cloth.png"),6)
			_add("glass","Фиолетовое стекло","Violet glass",Rect2(592,217,36,36),preload(B2+"glass.png"),7)
			_outline([584,214, 637,214, 637,258, 584,258])
		else:
			var lowered := preload(B2+"down_broken.png") if _d.has("break") else preload(B2+"down.png")
			_add("down","Спущенный бинет","Lowered bonnet",screen,lowered,6)
	elif not _d.has("second"):
		_add("second","Второй Фиолетовый","Second Violet",Rect2(373,225,85,115),ResonatorVisualCatalog.VIOLET_CORAL_TEXTURE,4)
	if not _d.has("part"):
		_add("case","Сдвоенный приёмник","Twin receiver",Rect2(1065,208,48,21),Twin,4)
		_outline([1052,197,1123,197,1123,241,1052,241])
	if _d.has("sail"):
		_add("raised","","",Rect2(1104,0,176,140),preload(B2+"sail.png"),1,INF,false)
	if _d.has("a1") and not _d.has("bundle_sail"):
		_add("bundle_sail","Бинет в сетке","Bundled bonnet",Rect2(493,207,168,112),Bonnet,4)
	if _d.has("hung") and not _d.has("cargo"):
		# The metal hook is already in the painting. Only suspend the ropes below it.
		_add("load","Бинет на крюке","Bonnet on the hook",Rect2(859,122,134,119),
				crop(preload(B2+"load.png"),Rect2(0,23,174,155)),2)
	else:
		_add("crane_hook","Грузовой крюк","Cargo hook",Rect2(900,70,53,75),null,3)
	# One firing line, three configurations. The back rail is well behind
	# the sail, the bundled cargo and the player's near circle.
	var ready := trial_ready(_d)
	var trial := 3 if _d.has("a2") else (2 if _d.has("a1") else 1)
	var label: String = ["Первое испытание","Второе испытание","Третье испытание"][trial-1]
	var english: String = ["First trial","Second trial","Third trial"][trial-1]
	if _d.has("third"):
		_add("splinters","","",Rect2(713,265,63,8),preload(B2+"tear.png"),1,INF,false)
	elif _d.has("a1"):
		var free := _d.has("a2")
		var fixed := crop(ResonatorVisualCatalog.VIOLET_PLATFORM_TEXTURE, ResonatorVisualCatalog.FASTENED_PLATFORM_REGION)
		_add("third" if free else "fixed_violet","Третий Фиолетовый" if free else "Фиолетовый на помосте",
			"Third Violet" if free else "Platform Violet",Rect2(718,220,53,51),fixed,5)
		if not free:
			for side in [-1,1]:
				_add("sentinel_l" if side < 0 else "sentinel_r",
					label if ready else "Приёмник на помосте",english if ready else "Training receiver",
					Rect2(731 + side*70,253,44,48),prop("lamp"),4,5 if ready else INF)
	if not _d.has("a1") or (trial == 3 and ready and not _d.has("a3")):
		var targets := [preload(B2+"target0.png"),preload(B2+"target1.png"),preload(B2+"target2.png")]
		var stands := [Rect2(816,182,57,114),Rect2(882,179,56,108)]
		if trial == 3:
			stands = [Rect2(494,173,57,114),Rect2(661,178,53,102),Rect2(844,192,60,100)]
		for i in stands.size():
			_add("target%d"%i,label if ready else "Мишени",english if ready else "Targets",
				stands[i],targets[i],5-i,5 if ready else INF)
	if not _d.has("a3"):
		_add("range","На помост · "+label if ready else "Помост","Training floor · "+english if ready else "Training floor",
			Rect2(301,347,627,237),null,1,9 if ready else INF)
	else:
		_add("floor","Помост","Empty platform",Rect2(301,347,627,237))
	_outline([305,447, 427,390, 603,354, 786,336, 915,346, 912,398, 851,470, 663,554, 480,566, 355,534])

func _deck(solo: bool) -> void:
	if not solo:
		if not _d.has("part"):
			_add("distant_case","","",Rect2(1157,159,36,16),Twin,1,INF,false)
		if _d.has("hung") and not _d.has("cargo"):
			_add("distant_load","","",Rect2(1072,95,108,96),crop(preload(B2+"load.png"),Rect2(0,23,174,155)),1,INF,false)
		_add("camp","В лагерь","To camp",Rect2(818,67,462,388),null,1,28)
		_items.back().effects.pin = Vector2(1040,326)
		_outline([810,136, 860,67, 1094,62, 1118,11, 1246,39, 1279,158, 1279,245, 1175,262, 1044,451, 925,442, 1048,247, 935,263, 825,223])
		if _d.has("cargo") and not _d.has("a2"):
			_add("load","Бинет в сетке","Bundled bonnet",Rect2(143,337,192,128),Bonnet,2)
		if not _d.has("a2"):
			_add("heavy","Крюк фала","Halyard hook",Rect2(523,0,37,202),preload(B3+"hook.png"),3)
		elif not _d.has("sail"):
			_add("furled","Парус на рее","Furled sail",Rect2(246,0,671,105),crop(Props,Rect2(1085,859,362,62)),2)
		if _d.has("sail"):
			_add("tension","","",Rect2(520,33,210,320),preload(B3+"tension.png"),1,INF,false)
			_add("yard","Рея","Yardarm",Rect2(185,0,956,66),Sail,2)
		elif not _d.has("a2"):
			_add("yard","Снасти","Rigging",Rect2(302,0,197,107))
		if _d.has("a3"):
			_add("packs","Оба свёртка","Both packs",Rect2(606,350,137,93),preload(B3+"packs.png"),3)
		else:
			_add("beds","Две койки","Two bunks",Rect2(618,349,310,83))
		if _d.has("second"):
			_add("astarim","Астарим","Astyrim",Rect2(694,207,229,378),preload(B3+"astarim.png"),7)
			_items.back().effects.shadow = preload(B3+"shadow.png")
	else:
		_add("packs","Оба свёртка","Both packs",Rect2(624,354,112,79))
		_add("yard","Рея","Yardarm",Rect2(185,0,956,66),Sail,2)
	_add("bow","Носовые стёкла","Bow glasses",Rect2(120,278,82,56),null,3)
	_add("helm","Стекло у штурвала","Helm glass",Rect2(1128,400,48,56),null,3)
	_add("wheel","Штурвал","Wheel",Rect2(1019,305,225,326),null,2)
	_outline([1070,302, 1197,302, 1244,393, 1235,494, 1194,502, 1222,608, 1019,639, 1087,490, 1027,500, 1061,421, 1016,395, 1026,376, 1058,391, 1082,355])
	if not _d.has("loose"):
		var line := preload(B3+"mooring.png") if solo else null
		_add("rope","Швартов","Mooring",Rect2(905,206,165,146),line,4)
		if solo:
			_outline([886,349, 1049,183, 1080,219, 930,373, 889,371])
		else:
			_outline([928,321, 1052,183, 1083,206, 962,345, 955,388, 929,378])
	else:
		_add("rope","Пустой рым","Mooring ring",Rect2(886,328,51,42),null,2)
	_add("winch","Мачтовая лебёдка","Mast winch",Rect2(306,306,330,170),null,2)
	_outline([335,369, 368,338, 405,314, 555,302, 601,325, 631,452, 459,479, 338,461, 354,406, 335,397])
	# The two visible fittings share the drum's large use target. Only the
	# cartridge itself reacts to waves. The smaller rectangles follow the art.
	if _d.has("turn"):
		_add("crank","Рукоять на оси","Fitted crank",Rect2(275,364,91,63),preload(B3+"crank.png"),4,INF,not solo)
	elif not solo:
		_add("axle","Квадрат на оси","Square drive",Rect2(327,345,62,70),null,4)
	if _d.has("mount"):
		_add("case","Сдвоенный приёмник","Twin receiver",Rect2(479,391,69,31),null if solo else Twin,4,INF,not solo)
		_outline([456,370,561,370,561,436,456,436])
		if _d.has("fix") and not solo:
			_add("pinned","","",Rect2(538,382,22,15),Wedge,5,INF,false)
	elif not solo:
		_add("socket","Гнездо приёмника","Receiver socket",Rect2(456,374,105,62),null,4)
