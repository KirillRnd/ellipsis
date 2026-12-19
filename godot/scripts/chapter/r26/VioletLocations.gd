extends RefCounted
## Plate coordinates, independent of resolution. Reuse the accepted masks,
## positions and whole backgrounds at their original authored scale.
const Market := preload("res://scripts/chapter/r26/VioletMarket.gd")
const Harbour := preload("res://scripts/chapter/r26/VioletHarbour.gd")
const ROOT := "res://assets/chapter/r26/"
const LEGACY_FRAME := {"z02":"zoom-02","song":"song"}
const PLATES := {
	"z02":"scales/balance","song":"harbour/song",
	"shore":"landing/shore", "vh":"workshop/studio", "z01":"bench/walnut", "z12":"workshop/door",
	"port":"markets/street", "lev":"markets/shell", "stores":"markets/quay",
	"breakwater":"breakwater","z03":"cargo",
	"d01/entry":"shoal", "d01/hold":"hold", "d01/gap":"membrane", "d02/entry":"stern",
	"beacon":"beacon","z18":"surf/ballast","z11":"marginalia","z13":"ledger","z14":"ledger",
	"z15":"silk","z16":"horizon","z17":"horizon","z19":"marginalia"
}
const KEYS := {
	"bank.01":"o000","ferry.01":"o001","ferry.02":"o004","ferry.03":"o005","ferry.05":"o003",
	"shore.01":"o007","shore.02":"o008","vh.01":"o011","vh.02":"o009","vh.03":"o010","vh.06":"o012",
	"port.01":"o028","port.03":"o027","port.04":"o026","lev.01":"o030","lev.02":"o033",
	"lev.04":"o031","lev.05":"o032","stores.01":"o036","stores.03":"o035","stores.05":"o034",
	"song.01":"o067","song.07":"o068","song.02":"o075","song.05":"o073","song.06":"o072"
}
const LABELS := {"ferry.04":"Трос","o049.slider":"Бегунок","o050.rule":"Мерная полоска",
	"votive":"Виды гавани", "offering":"Кораблик в нише", "figurine":"Обетная ладья",
	"o026":"Тележка Разносчика","o027":"Грузчик","o028":"Пряжа на краю чана",
	"o035":"Амфора Ладьи","o036":"Мешок зерна",
	"vh.tower":"Колокольня за водой","vh.cups":"Кружки на столе",
	"shore.loop":"Тяговая петля","shore.boat":"Оставленный паром","shore.light":"Окна привода",
	"o018.glass":"Стекло стенда","o018.pin":"Мерный штырь",
	"o016.base":"Основание","o016.left":"Контактная пластина","o016.right":"Контактная пластина",
	"o016.slot":"Выемка в стенде","o018":"Стенд Крона","o017":"Перемычка","o022":"Фиолетовое стекло","o023":"Синее стекло",
	"o091":"Клапан у настила","o092":"Клапан со стороны моря","o075":"Швартов",
	"o076":"Совместить зарубки","o077":"Показать створ преемнице",
	"o060":"Строп со складской биркой","o065.loop":"Петля","o054.water":"Вода","o054.ends":"Концы нити",
	"o058.0":"Ладья","o058.1":"Раковина","o058.2":"Стёртое клеймо","o058.3":"Стёртое клеймо",
	"o053.good":"Тёмный тюк","o053.bad":"Светлая кромка","o085.post":"Причальная тумба",
	"o020":"Двойная арка","o021":"Поля Карты"}
const ROUTES := {
	"shore":{"vh":[741,140,278,249,"TR","По ступеням под латаный парус"]},
	"vh":{"shore":[45,254,214,177,"TL","По ступеням к парому"],
		"port":[1089,184,179,255,"TR","Мимо сушильных стоек в порт"],
		"z11":[835,483,269,133,"Z","Разложить Карту"],
		"z01":[380,479,418,126,"Z","Сборочный стенд"],
		"z12":[716,80,243,156,"Z","Бронзовая плита"]},
	"port":Market.EXITS.port, "lev":Market.EXITS.lev, "stores":Market.EXITS.stores,
	"breakwater":{"stores":[24,611,267,101,"BL","К складам"],"song":[470,307,224,172,"TR","К старой пристани"]},
	"d01/entry":{"stores":[30,355,233,192,"L","Лодки у причала"],"d01/A1":[544,133,458,253,"T","В пасть Левиафана"],"port":[56,91,229,148,"TL","К портовым кранам"]},
	"d01/hold":{"d01/entry":[70,235,184,158,"TL","К свету на отмели"],
		"d01/gap":[985,83,238,215,"TR","Пролом в переборке"],
		"z03":[913,498,346,175,"Z","Клейма и складская бирка"],
		"stores":[913,498,346,175,"BR","По стропу на склад"]},
	"d01/gap":{"d01/A4":[392,107,176,178,"T","Дальше к сердцу"],"d01/hold":[228,357,344,93,"B","По настилу в трюм"]},
	"song":Harbour.ROUTES,
	"d02/entry":{"song":[40,214,177,200,"L","Сойти на причал"],"vout":[700,224,242,104,"T","Отчалить"],"d02/A1":[577,453,665,198,"T","Взяться за румпель"]},
	"beacon":{"z18":[281,380,557,155,"Z","Балластные отсеки"],"z19":[1014,0,156,138,"Z","Свериться с Картой"]},
}
const TARGETS := {
	"ferry":{"ferry.02":[667,588,"ff"]},
	"vh":{"o014":[604,542,"f"],"o013":[791,152,"f"]},
	"z01":{"o018":[640,310,"ff"],"o018.glass":[249,291,"f"]},
	"z12":{"o022":[461,326,"f"],"o023":[822,326,"s"]},
	"port":Market.TARGETS_PORT,"lev":{"o032":[186,501,"f"]},
	"stores":Market.TARGETS_QUAY,
	"breakwater":{"o044":[205,445,"f"]},"breakwater/views":{"o044":[640,231,"f"]},
	"d01/hold":{"o058.0":[684,401,"f"],"o058.1":[818,407,"f"],"o058.2":[971,414,"f"],"o058.3":[1145,419,"f"]},
	"d01/gap":{"o061":[260,202,"ff"],"o062":[692,204,"ff"]},
	"song":Harbour.TARGETS,
	"beacon":{"o088":[937,302,"s"],"o089":[833,302,"fs"]},
}
const MARKS := ["mark:boat","mark:shell","mark:old1","mark:old2"]

static func object_key(id: String) -> String:
	if id.begins_with("vh.") or id.begins_with("shore."): return KEYS.get(id,id)
	return KEYS.get(id,id.get_slice(".",0))

static func prepare(data: Dictionary, art: Dictionary, world) -> void:
	var rooms := {}
	for id in world.data.screens:
		var record: Dictionary = world.data.screens[id]
		if record.disc != 0 and id not in ["beacon","z18","z19"]: continue
		var src: String = LEGACY_FRAME.get(id,id)
		var room: Dictionary = data.rooms.get(src,{}).duplicate(true)
		room.id = id
		room.name = record.title
		room.disc = "violet" if record.disc == 0 else "indigo"
		room.kind = "arena" if record.kind in ["arena","boss"] else record.kind
		room.items = room.get("items",[]).filter(func(x):return x.id in KEYS or x.id=="ferry.04")
		# The new drawings register their own silhouettes. Old plate bounds
		# (including invisible people) must not participate in hover or Tab.
		if id in ["shore","vh","port","stores","lev"]:
			room.items.clear()
		room.erase("placement")
		if PLATES.has(id):
			art.backgrounds[id] = ROOT+PLATES[id]+".png"
		elif room.kind == "arena":
			art.backgrounds[id] = art.backgrounds.sea if id.begins_with("d02/") else ROOT+"leviathan.png"
		if (PLATES.has(id) and not LEGACY_FRAME.has(id)) or room.kind=="arena":
			# The two knots are 432 field units apart. Keep the entire painting
			# in the same fixed window and leave room for their shared source.
			room.art = [0,0,800,450] if id=="d01/gap" else [0,0,1280,720]
			room.size = [1672,941]
		room.original = {}
		for route in room.get("routes",[]): room.original[route.to] = route
		rooms[id] = room
	data.rooms = rooms

static func map_on_table(world) -> bool:
	return world.has_fact("step:S2.1/K1") and not world.has_fact("step:0.1/M1") and world.actor_present("kron")

static func refresh(room: Dictionary, world, results: Dictionary) -> void:
	room.routes = []
	var id: String = room.id
	if id=="d01/entry" and results.get("lev")=="07": room.music_location = "port"
	for edge in world.available_exits():
		var to: String = edge.to
		if to == "camp": continue
		if id == "song" and results.has("song") and to in ["z16","z17"]: continue
		var coords: Array = ROUTES.get(id,{}).get(to,[])
		if id == "song" and results.has("song"):
			var alias: String = {"breakwater":"sea","d02/entry":"vout"}.get(to,to)
			var box: Array = preload("res://scripts/chapter/ChapterState.gd").DEPARTURES[results.song][alias]
			coords = box + ["T" if to=="d02/entry" else "L", "На корму" if to=="d02/entry" else ("К волнолому" if to=="breakwater" else "На улицу")]
		if coords.is_empty() and room.original.has(to):
			room.routes.append(room.original[to])
			continue
		if coords.is_empty():
			if room.kind == "arena" or id=="vout": continue
			coords = [500,640,170,60,"B","Отойти"]
		var title: String = "Карта на столе" if to=="z11" and map_on_table(world) else coords[5]
		if to=="z12" and world.has_fact("step:P2/K1"): title = "Открытая ниша"
		room.routes.append({"to":to,"hit":coords.slice(0,4),"side":coords[4],"landmark":title,
			"pin":[coords[0]+coords[2]*.5,coords[1]+coords[3]*.5],
			"polygon":[[10,0],[90,0],[100,25],[100,75],[90,100],[10,100],[0,75],[0,25]]})
