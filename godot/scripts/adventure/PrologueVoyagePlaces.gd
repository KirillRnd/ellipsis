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
const WINCH := "res://assets/prologue/standing/winch/"
const CraneLenses := preload(WINCH+"crane_lenses.png")
const CraneEmpty := preload(WINCH+"crane_empty.png")
const DeckLenses := preload(WINCH+"deck_lenses.png")
const Wedge := preload(B2+"pin.png")
const Sail := preload(B3 + "sail.png")
const Table := preload(A1 + "table.png")
const TABLE_BEARING := -68
const TABLE_PIN := Vector2(394,631)
const RING := Rect2(350,350,560,224)
const RING_BEARING := 3
const Props := preload("res://assets/prologue/voyage/props.png")
const Plan := preload(A1+"plan.png")
const Notes := preload("res://scripts/documents/AstarimNotes.gd")
const Violet := ResonatorVisualCatalog.VIOLET_HOMEMADE_TEXTURE
const Handle := preload(A1+"handle.png")
const Spot := preload("res://scripts/adventure/PrologueVoyageItem.gd")
const NAMES := {"home":["Хижина Астарима","Astyrim’s hut"], "camp":["Тренировочная площадка","Training ground"],
	"ship":["Корабль","Ship"], "table":["Стол Астарима","Astyrim’s table"],
	"solo":["Корабль","Ship"]}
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
	if d.has("a2"): return d.has("sail")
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
			_add("coal","Угольные оттиски","Charcoal rubbings",Rect2(78,168,304,112))
			if not released(done):
				_add("stones","Камень с подоконника","Windowsill stone",Rect2(114,275,89,82),Notes.stone(),3)
				_add("chart","Карта Астарима","Astyrim’s map",Rect2(37,303,458,190),Notes.sheet(true))
				_outline([49,350, 343,311, 484,414, 148,479])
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
		"crane":
			if not _d.has("part"): effects.hint_owner = "case"
		"winch": effects.hint_owner = "case" if _d.has("mount") else "socket"
		"plan": effects.hint_owner = "first"
	_items.append({"id":id,"label":en if _en else ru,"rect":rect,"z":z, "effects":effects,
		"runtime_script":Spot, "enabled":live, "persistent":false, "texture":texture,
		"kind":"npc" if id=="astarim" else "object",
		"pry_action":"extract" if id=="third" and _d.has("a3") else ""})

# Polygons follow the projection in the painting. The same contour supplies
# pointer tests and Tab, while the enclosing rect remains in field units.
func _outline(points: Array) -> void:
	var item := _items.back() as Dictionary
	var contour := PackedVector2Array()
	for i in range(0, points.size(), 2):
		contour.append(Vector2(points[i], points[i+1]) - item.rect.position)
	item.effects.outline = contour

func _home() -> void:
	_add("table", "Стол Астарима", "Astyrim’s table", Rect2(0,416,881,304), null, 1, TABLE_BEARING)
	_items.back().effects.pin = TABLE_PIN
	_outline([0,459, 390,422, 647,417, 881,427, 582,686, 569,720, 0,720])
	_add("masks","Шлемы","Helmets",Rect2(562,56,190,112))
	_add("camp","На площадку","To the training ground",Rect2(955,175,261,288),null,1,1)
	_items.back().effects.pin = Vector2(1089,373)
	_outline([955,436, 1002,329, 959,292, 969,225, 1170,209, 1170,175, 1216,175, 1216,463, 967,457])
	if not _d.has("a3"):
		_add("packs","Два свёртка","Two packs",Rect2(788,300,202,182),preload(A1+"packs.png"),3)
	if not released(_d):
		_add("distant_sail","","",Rect2(1052,240,49,42),preload(B2+"cloth.png"),0,INF,false)
		_add("chart","Карта Астарима","Astyrim’s map",Rect2(80,438,424,168),Notes.sheet(true),2)
		_outline([92,480, 356,445, 489,535, 183,590])
		_add("stones","Камень с подоконника","Windowsill stone",Rect2(85,434,58,54),Notes.stone(),3)
		_add("astarim","Астарим","Astyrim",Rect2(112,114,488,374),preload(A1+"astarim.png"),7)
	elif _d.has("hung") and not _d.has("cargo"):
		_add("distant_load","","",Rect2(1061,242,28,29),preload(B2+"load.png"),0,INF,false)
	elif _d.has("sail"):
		_add("distant_raised","","",Rect2(1112,208,31,25),preload(B2+"sail.png"),0,INF,false)
	if not _d.has("first"):
		_add("table_plan","Чертёж","Blueprint",Rect2(446,437,160,102),Plan,4,TABLE_BEARING)
		_add("table_first","Самодельный Фиолетовый","Homemade Violet",Rect2(589,405,111,130),Violet,5,TABLE_BEARING)
	if not _d.has("handle"):
		_add("table_handle","Рукоять","Crank",Rect2(700,409,112,104),Handle,4,TABLE_BEARING)

func _camp() -> void:
	_add("home","В хижину","To the hut",Rect2(25,99,200,179),null,1,-49)
	_items.back().effects.pin = Vector2(142,196)
	_outline([28,102, 123,107, 210,215, 218,251, 172,274, 99,180, 26,164])
	_add("ship","На корабль","To the ship",Rect2(956,257,324,245),null,1,51)
	_items.back().effects.pin = Vector2(1068,326)
	_outline([959,370, 1148,260, 1279,254, 1279,494, 1185,454, 1119,373, 1047,405])
	_add("crane","Кран","Crane",Rect2(912,23,210,248))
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
		_add("case","Сдвоенный приёмник","Twin receiver",Rect2(1040,204,84,46),CraneLenses,4)
		_outline([1041,206,1124,204,1124,247,1041,251])
	else:
		_add("empty_crane","Гнездо приёмника","Receiver socket",Rect2(1040,204,84,46),CraneEmpty,4)
		_items.back().effects.hint_owner = "crane"
	if _d.has("sail"):
		_add("raised","","",Rect2(1104,0,176,140),preload(B2+"sail.png"),1,INF,false)
	if _d.has("a1") and not _d.has("bundle_sail"):
		_add("bundle_sail","Бинет в сетке","Bundled bonnet",Rect2(493,207,168,112),Bonnet,4)
	if _d.has("hung") and not _d.has("cargo"):
		# The metal hook is already in the painting. Only suspend the ropes below it.
		_add("load","Бинет на крюке","Bonnet on the hook",Rect2(859,122,134,119),
				crop(preload(B2+"load.png"),Rect2(0,23,174,155)),2)
	else:
		_add("crane_hook","Крюк крана","Crane hook",Rect2(900,70,53,75),null,3)
	if (_d.has("hung") or _d.has("cargo")) and not _d.has("a2"):
		_add("distant_bonnet","","",preload("res://scripts/adventure/VoyageCrane.gd").LANDED,Bonnet,1,INF,false)
		_items.back().visible = _d.has("cargo")
	# One firing line, three configurations. The back rail is well behind
	# the sail, the bundled cargo and the player's near circle.
	var ready := trial_ready(_d)
	var trial := 3 if _d.has("a2") else (2 if _d.has("a1") else 1)
	var label: String = ["Первое испытание","Второе испытание","Обломки с Дисков"][trial-1]
	var english: String = ["First trial","Second trial","Debris from the Discs"][trial-1]
	if _d.has("third"):
		_add("splinters","","",Rect2(713,265,63,8),preload(B2+"tear.png"),1,INF,false)
	elif _d.has("a1"):
		var free := _d.has("a2")
		var fixed := crop(ResonatorVisualCatalog.VIOLET_PLATFORM_TEXTURE, ResonatorVisualCatalog.FASTENED_PLATFORM_REGION)
		_add("third" if free else "fixed_violet","Третий Фиолетовый" if free else "Фиолетовый у перил",
			"Third Violet" if free else "Platform Violet",Rect2(718,220,53,51),fixed,5)
		if not free:
			for side in [-1,1]:
				_add("sentinel_l" if side < 0 else "sentinel_r",
					"Приёмник у перил","Training receiver",
					Rect2(731 + side*70,253,44,48),prop("lamp"),4)
	if not _d.has("a1"):
		var targets := [preload(B2+"target0.png"),preload(B2+"target1.png")]
		var stands := [Rect2(816,182,57,114),Rect2(882,179,56,108)]
		if released(_d):
			stands = [Rect2(430,218,58,116),Rect2(860,216,57,114)]
		for i in stands.size():
			_add("target%d"%i,"Мишень","Target",stands[i],targets[i],5-i)
	# The projected centre is the entrance for all three trials. While the
	# sail or crane needs a volley, only the near rim can be inspected.
	if ready and not _d.has("a3"):
		_add("range","Учебный круг · "+label,"Training ring · "+english,RING,null,1,RING_BEARING)
		_outline([350,458, 382,407, 474,366, 614,350, 764,366, 873,408, 910,464,
				878,517, 782,558, 638,574, 496,558, 388,517])
		return
	var rim := Rect2(330,554,597,146)
	if not _d.has("a3"):
		_add("range","Учебный круг","Training ring",rim)
	else:
		_add("floor","Помост","Empty platform",rim)
	_outline([330,565, 445,583, 656,597, 796,583, 927,554, 924,605, 810,666, 644,700, 479,675, 346,619])

func _deck(solo: bool) -> void:
	if not solo:
		_add("distant_case","","",Rect2(1156,152,42,23),CraneEmpty if _d.has("part") else CraneLenses,1,INF,false)
		if _d.has("hung") and not _d.has("cargo"):
			_add("distant_load","","",Rect2(1072,95,108,96),crop(preload(B2+"load.png"),Rect2(0,23,174,155)),1,INF,false)
		_add("camp","На площадку","To the training ground",Rect2(818,67,462,388),null,1,32)
		_items.back().effects.pin = Vector2(1032,357)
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
	_items.back().effects.rig = {"fixed":_d.has("fix"),"taut":_d.has("taut"),
			"raised":_d.has("sail"),"hooked":_d.has("a2")}
	# All parts share a single camera and the same mounting points in both
	# deck states. The socket and catch are distinct from the wave target.
	if not solo and not _d.has("sail"):
		var title := "Стопор с клином" if _d.has("fix") else "Стопор барабана"
		_add("pawl",title,"Wedged pawl" if _d.has("fix") else "Drum pawl",Rect2(394,414,62,69),null,4)
		_outline([398,426,407,414,452,431,455,481,421,475,399,455])
	if _d.has("turn"):
		_add("crank","Рукоять на оси","Fitted crank",Rect2(269,366,91,63),preload(B3+"crank.png"),4,INF,not solo)
		_outline([267,403,302,402,305,369,359,364,359,396,334,398,331,425,269,432])
	elif not solo:
		_add("axle","Квадрат на оси","Square drive",Rect2(327,345,62,70),null,4)
	if _d.has("mount"):
		_add("case","Сдвоенный приёмник","Twin receiver",Rect2(464,387,100,54),DeckLenses,4,INF,not solo)
		_outline([455,383,567,381,568,442,457,445])
	elif not solo:
		_add("socket","Гнездо приёмника","Receiver socket",Rect2(455,382,112,62),null,4)
