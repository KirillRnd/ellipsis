extends RefCounted
## Plate coordinates, independent of resolution. Reuse the accepted masks,
## positions and whole backgrounds at their original authored scale.
const Market := preload("res://scripts/chapter/r26/VioletMarket.gd")
const Harbour := preload("res://scripts/chapter/r26/VioletHarbour.gd")
const ROOT := "res://assets/chapter/r26/"
const Lands := preload("res://scripts/chapter/r26/Territories.gd")
const LEGACY_FRAME := {"z02":"zoom-02","song":"song"}
const PLATES := {
	"z02":"scales/balance","song":"harbour/song",
	"shore":"landing/shore", "vh":"workshop/studio", "z01":"bench/walnut", "z12":"workshop/door",
	"port":"markets/street", "lev":"markets/shell", "stores":"markets/quay",
	"breakwater":"breakwater","z03":"cargo",
	"d01/entry":"shoal", "d01/hold":"hold", "d01/gap":"membrane", "d02/entry":"stern",
	"beacon":"lilac/beacon","z18":"lilac/z18","z13":"ledger","z14":"ledger",
	"z15":"silk","z16":"horizon","z17":"horizon"
}
const KEYS := {
	"bank.01":"o000","ferry.01":"o001","ferry.02":"o004","ferry.03":"o005","ferry.05":"o003",
	"shore.01":"o007","shore.02":"o008","vh.01":"o011","vh.02":"o009","vh.03":"o010","vh.06":"o012",
	"port.01":"o028","port.03":"o027","port.04":"o026","lev.01":"o030","lev.02":"o033",
	"lev.04":"o031","lev.05":"o032","stores.01":"o036","stores.03":"o035","stores.05":"o034",
	"song.01":"o067","song.07":"o068","song.02":"o075","song.05":"o073","song.06":"o072"
}
const LABELS := {"ferry.04":"Трос","o049.slider":"Бегунок со стрелкой","o050.rule":"Мерная полоска",
	"wreck":"Разбитый корабль", "tideline":"Открытое море",
	"votive":"Две гравюры", "offering":"Кораблик в нише", "figurine":"Обетная ладья",
	"o026":"Тележка Разносчика","o027":"Грузчик","o028":"Пряжа на краю чана",
	"o035":"Амфора Ладьи","o036":"Мешок зерна",
	"vh.tower":"Колокольня за водой","vh.cups":"Кружки на столе",
	"shore.loop":"Тяговая петля","shore.boat":"Паром у причала","shore.light":"Стёкла приёмника",
	"o018.glass":"Стекло приёмника","o018.pin":"Мерный штырь",
	"o016.base":"Основание","o016.left":"Контактная пластина","o016.right":"Контактная пластина",
	"o016.slot":"Выемка в стенде","o018":"Стенд Крона","o017":"Перемычка","o022":"Фиолетовое стекло","o023":"Синее стекло",
	"o091":"Клапан у настила","o092":"Клапан со стороны моря","o075":"Отдать швартов",
	"chorus":"Хор на палубе","fleet":"Корабль в проливе","copies":"Планки с зарубками",
	"o293.blue":"Синяя башня","o293.violet":"Фиолетовая башня",
	"o043.blue":"Синяя башня","o043.violet":"Фиолетовая башня",
	"lighter":"Грузовая лодка","sea":"Море","mooring":"Причальная тумба","cargo.trade":"Тюки Раковины","cargo.notes":"Расписки на доли",
	"shoal.guard":"Караул у пасти","o076":"Зарубки на перилах","o077":"Показать, где сходятся огни",
	"o060":"Строп с биркой","o065.loop":"Петля стропа","o054.water":"Таз с водой","o054.ends":"Концы нити",
	"o058.0":"Клеймо Ладьи","o058.1":"Клеймо Раковины","o058.2":"Стёртое клеймо","o058.3":"Стёртое клеймо",
	"o053.good":"Тёмный тюк","o053.bad":"Светлая кромка","o085.post":"Причальная тумба",
	"o020":"Двойная арка","o021":"Гавань с парусником"}
# After the hit box, side and caption: optional clockwise degrees from up
# and a point for the Tab arrow. The point can follow a bend in the road
# without moving the clickable area or rotating the close-up cursor.
const ROUTES := {
	"crash":{"bank":[963,142,250,250,"TR","Под арку",23,[1118,264]]},
	"bank":{"crash":[278,617,441,101,"B","Назад вдоль берега",180,[487,660]]},
	"shore":{"vh":[741,140,278,249,"TR","К мастерской под парусом",50,[811,316]]},
	"vh":{"shore":[45,254,214,177,"TL","По ступеням к парому",-65,[155,379]],
		"port":[1089,184,179,255,"TR","Мимо сушилок в порт",19,[1127,331]],
		"z11":[835,483,269,133,"Z","Разложить Карту"],
		"z01":[380,479,418,126,"Z","Сборочный стенд"],
		"z12":[716,80,243,156,"Z","Бронзовая плита"]},
	"port":Market.EXITS.port, "lev":Market.EXITS.lev, "stores":Market.EXITS.stores,
	"breakwater":{"stores":[523,333,334,216,"T","На грузовой лодке к складу",-15],
		"song":[395,646,490,66,"B","К пристани",180,[640,654]]},
	"d01/entry":{"stores":[30,355,233,192,"L","Лодки у причала",-57,[151,472]],
		"d01/A1":[544,133,458,253,"T","В пасть Левиафана",12,[757,331]],
		"port":[56,91,229,148,"TL","К портовым кранам",-33,[160,202]]},
	"d01/hold":{"d01/entry":[70,235,184,158,"TL","К свету на отмели",-52,[206,346]],
		"d01/gap":[985,83,238,215,"TR","Пролом в переборке",36,[1102,211]],
		"z03":[913,498,346,175,"Z","Бирка над сундуками"],
		"stores":[913,498,346,175,"BR","По стропу на склад",128]},
	"d01/gap":{"d01/A4":[392,107,176,178,"TR","К сердцу Левиафана",36,[482,244]],
		"d01/hold":[228,357,344,93,"B","По настилу в трюм",170,[475,401]]},
	"song":Harbour.ROUTES,
	"d02/entry":Harbour.STERN,
	"beacon":{"z18":[288,386,355,138,"Z","Балластные отсеки",0,[425,431]],"z19":[975,20,60,159,"Z","Свериться с Картой",0,[1004,88]],
		"camp":[973,283,150,224,"TR","Вдоль берега к лагерю",15,[1046,430]]},
}
const KNOT_RADIUS := 50.0
const TARGETS := {
	"ferry":{"ferry.02":[667,588,"ff"]},
	"vh":{"o014":[604,542,"f"],"o013":[791,152,"f"]},
	"z01":{"o018":[640,310,"ff"],"o018.glass":[249,291,"f"]},
	"z12":{"o022":[461,326,"f"],"o023":[822,326,"s"]},
	"port":Market.TARGETS_PORT,"lev":{"o032":[186,501,"f"]},
	"stores":Market.TARGETS_QUAY,
	"breakwater":{"o044":[205,445,"f"]},"breakwater/views":{"o044":[640,231,"f"]},
	"d01/hold":{"o058.0":[684,401,"f"],"o058.1":[818,407,"f"],"o058.2":[971,414,"f"],"o058.3":[1145,419,"f"]},
	"d01/gap":{"o061":[257,200,"ff"],"o062":[691,202,"ff"]},
	"song":Harbour.TARGETS,
	"beacon":{"o088":[946,333,"s"],"o089":[857,333,"fs"]},
}
const MARKS := ["mark:boat","mark:shell","mark:old1","mark:old2"]

static func object_key(id: String) -> String:
	if id.begins_with("vh.") or id.begins_with("shore."): return KEYS.get(id,id)
	return KEYS.get(id,id.get_slice(".",0))

static func prepare(data: Dictionary, art: Dictionary, world) -> void:
	var rooms := {}
	for id in world.data.screens:
		var record: Dictionary = world.data.screens[id]
		var territory := Lands.region(id)
		if not territory and record.disc != 0 and id not in ["beacon","z18","z19"]: continue
		var src: String = LEGACY_FRAME.get(id,id)
		var room: Dictionary = data.rooms.get(src,{}).duplicate(true)
		room.id = id
		room.name = record.title
		room.disc = ["violet","indigo","blue"][int(record.disc)]
		room.kind = "arena" if world.data.combat.arenas.has(id) else record.kind
		room.items = room.get("items",[]).filter(func(x):return x.id in KEYS or x.id=="ferry.04")
		# The new drawings register their own silhouettes. Old plate bounds
		# (including invisible people) must not participate in hover or Tab.
		if id in ["shore","vh","port","stores","lev"]:
			room.items.clear()
		room.erase("placement")
		if territory:
			room.items.clear()
			room.routes = []
			art.backgrounds[id] = Lands.path(id)
		elif id == "crash":
			art.backgrounds[id] = "res://assets/prologue/flight/crash.png"
		elif id in ["z11","z19"]:
			art.backgrounds[id] = preload("res://scripts/documents/AstarimNotes.gd").PAPER.resource_path
		elif PLATES.has(id):
			art.backgrounds[id] = ROOT+PLATES[id]+".png"
		elif room.kind == "arena":
			art.backgrounds[id] = art.backgrounds.sea if id.begins_with("d02/") else ROOT+"leviathan.png"
		if territory or (PLATES.has(id) and not LEGACY_FRAME.has(id)) or room.kind=="arena" or id in ["crash","z11","z19"]:
			# Preserve the membrane's field coordinates and its shared-source
			# solution without changing the size of the Adventure window.
			room.art = [0,0,800,450] if id=="d01/gap" else [0,0,1280,720]
			room.size = [1672,941]
		room.original = {}
		for route in room.get("routes",[]):
			# The first two screens retain the original Adventure polygons.
			if id=="bank" and route.to=="ferry": route.angle = -24
			if id=="ferry" and route.to=="shore": route.angle = 50
			room.original[route.to] = route
		rooms[id] = room
	data.rooms = rooms

static func map_on_table(world) -> bool:
	return world.has_fact("step:S2.1/K1") and not world.has_fact("step:0.1/M1") and world.actor_present("kron")

static func _door(to: String, coords: Array) -> Dictionary:
	var route := {"to":to,"hit":coords.slice(0,4),"side":coords[4],"landmark":coords[5],
		"pin":coords[7] if coords.size()>7 else [coords[0]+coords[2]*.5,coords[1]+coords[3]*.5],
		"polygon":[[10,0],[90,0],[100,25],[100,75],[90,100],[10,100],[0,75],[0,25]]}
	if coords.size()>6: route.angle = coords[6]
	return route

# Read the painting's geometry even when the story has no outgoing edge yet.
# A look must never become a valid destination for walking or pathfinding.
static func passage(room: Dictionary, to: String, world) -> Dictionary:
	var area := Lands.region(room.id)
	var coords: Array = Lands.route(room.id,to,world) if area else ROUTES.get(room.id,{}).get(to,[])
	if coords.is_empty() and area:
		coords = area.ROUTES.get(room.id,{}).get(to,[])
	if coords.is_empty(): return room.original.get(to,{})
	return _door(to,coords)

static func refresh(room: Dictionary, world, results: Dictionary) -> void:
	room.routes = []
	var id: String = room.id
	for edge in world.available_exits():
		var to: String = edge.to
		if to=="d08/A4" and edge.kind!=world.recall("o272").get("side",""): continue
		if id == "song" and results.has("song") and to in ["z16","z17"]: continue
		var coords: Array = ROUTES.get(id,{}).get(to,[])
		if Lands.region(id):
			coords = Lands.route(id,to,world)
			if coords.is_empty() and room.kind!="zoom": continue
		if coords.is_empty() and room.original.has(to):
			room.routes.append(room.original[to])
			continue
		if coords.is_empty():
			if room.kind == "arena" or id=="vout": continue
			coords = [500,640,170,60,"B","Отойти"]
		var route := _door(to,coords)
		if to=="z11" and map_on_table(world): route.landmark = "Карта на столе"
		if to=="z12" and world.has_fact("step:P2/K1"): route.landmark = "Открытая ниша"
		if id=="beacon" and to=="z18":
			if world.has_fact("step:0.2/K2"): route.pin = [520,480]
			elif world.recall("o092").get("full",false): route.pin = [415,464]
		room.routes.append(route)
