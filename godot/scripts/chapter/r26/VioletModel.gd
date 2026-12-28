extends "res://scripts/chapter/ChapterState.gd"
## Projection for the existing Adventure HUD, map, inventory and blueprint.
## The only authority for movement, inventory and story outcomes is ChapterR26.
const World := preload("res://scripts/chapter/r26/ChapterR26.gd")
const Places := preload("res://scripts/chapter/r26/VioletLocations.gd")
const WAX := preload("res://scripts/chapter/r26/Lilac.gd").WAX
const NAMES := {
	"Роза":"Роза","Осколки":"Осколки",
	"Лён":"Лён","Синий маяк":"Синий маяк",
	"Лента победителя":"Лента победителя",
	"Центр · возврат волн":"Вставка Варна",
	"Письмо":"Письмо","Второй Синий":BLUE_TWO,"Рулевое весло":"Рулевое весло",
	"Ребро · повтор":"Вставка из галереи",
	"Мерная полоска": "Мерная полоска", "Расписка": "Расписка", "Журнал": JOURNAL,
	"Гирька Ладьи": "Гирька Ладьи", "Первый Синий": BLUE_ONE,
	"Ребро · полоса": "Вставка Крона", "Ребро · отражение": "Вставка из ниши"
}
const OUTCOMES := {"S1.1":["ferry",3], "L1":["lev",7], "L2":["song",11]}
const EDGES := {"": "", "cron": "Вставка Крона", "niche": "Вставка из ниши","garden":"Вставка из галереи",
	"g":"Переплетение","s":"Плотная спираль","o":"Перекрестие"}
var world: World

func prepare(state: World, art: Dictionary, snapshot: Dictionary) -> void:
	world = state
	Places.prepare(data, art, world)
	data.pairs = []
	data.known_exits = world.data.known_exits
	for path in World.PATHS:
		var title: String = EDGES[path]
		art.items[title] = Places.ROOT+"azure/link_"+path+".tres"
		data.inventory[title] = {"label":title,"inspect":world.data.rewards["5"].descriptions[path]}
	art.items["Письмо"] = Places.ROOT+"lilac/letter.png"
	for i in 2:
		art.items[WAX[i]] = Places.ROOT+"lilac/"+["star","anchor"][i]+".tres"
		data.inventory[WAX[i]] = {"label":WAX[i],"inspect":"Звезда о восьми лучах. Точь-в-точь как на площади." if i==0 else "Кто бы мог подумать, что вторая канцелярия ведает ещё и морем."}
	art.items["Лён"] = Places.ROOT+"azure/flax.png"
	art.items["Роза"] = Places.ROOT+"vaults/rosette.png"
	data.inventory["Роза"] = {"label":"Стеклянная роза","inspect":"Стекло тёплое, как ладонь. С краю заусенец. Ободок, кажется, размыкается."}
	art.items["Осколки"] = Places.ROOT+"vaults/shards.png"
	data.inventory["Осколки"] = {"label":"Сросшиеся осколки","inspect":"Одна дуга из целой пригоршни осколков. А швов почти не видать."}
	data.inventory["Лён"] = {"label":"Льняная прядь","inspect":"Прочная, с маслом. В самый раз, чтобы обмотать шток под крышкой."}
	art.items["Синий маяк"] = Places.ROOT+"azure/beacon.png"
	data.inventory["Синий маяк"] = {"label":"Синий маяк","inspect":"На оправе следы от поворотной опоры. Так вот что было на мельнице!"}
	art.items["Лента победителя"] = Places.ROOT+"azure/ribbon.png"
	data.inventory["Лента победителя"] = {"label":"Лента победителя","inspect":"Моё имя едва поместилось на синей полоске. Я занял первое место в отменённой гонке Проводников."}
	art.items["Вставка из галереи"] = Places.ROOT+"lilac/repeater.png"
	art.items["Вставка Варна"] = Places.ROOT+"well/center.png"
	data.inventory["Вставка Варна"] = {"label":"Сердцевина винтовки","inspect":"А вот и вторая волна. Доходит до предела, поворачивает и идёт обратно. Примерю эту штуку в центр Чертежа."}
	data.inventory["Вставка из галереи"] = {"label":"Вставка соловьёв","inspect":"Если переставить прибор с этого ребра, первый залп прозвучит и со старого места. Достал из золотого плода."}
	data.inventory["Письмо"] = {"label":"Письмо Рахна","inspect":"Ткань по краям прошита насквозь. А с обратной стороны печати — знак, как на шлеме Рахна."}
	for key in ["Мерная полоска", "Расписка", "Гирька Ладьи"]:
		var other: String = {"Мерная полоска":"Шкальная полоска","Расписка":"Расписка на долю","Гирька Ладьи":"Гирька с ладьёй"}[key]
		art.items[key] = art.items[other]
		data.inventory[key] = data.inventory[other].duplicate()
	art.items["Мерная полоска"] = Places.ROOT+"bench/strip.png"
	data.inventory["Мерная полоска"].inspect = "У нуля глубокий надрез. В деления набилась бронзовая пыль."
	data.inventory["Расписка"].inspect = "Восьмая часть доли Раковины. Выдана Разносчику в счёт долга. На бумаге печать Раковины."
	data.inventory["Гирька Ладьи"].inspect = "Одна мера. На донышке выбита ладья."
	data.inventory[BLUE_ONE].label = "Первый Синий"
	data.inventory[BLUE_TWO].label = "Второй Синий"
	data.inventory[BLUE_TWO].inspect = "Снял с борта своей лодки. У него даже лопасти серебряные. Погляжу, что за стекло получится, если на Чертёж поставить оба."
	data.inventory["Рулевое весло"] = {"label":"Рулевое весло","inspect":"Моё. С той же синей полосой, что у лодки. Примерю к корме."}
	data.inventory[BLUE_ONE].inspect = "На эмали скол. В швах соль. На синем стекле остался след от оправы."
	data.inventory["Вставка Крона"].inspect = "Собрал у Крона. Если поставить на ребро Чертежа, полоса резонанса у этой пары станет шире."
	data.inventory["Вставка из ниши"].inspect = "Нашёл под бронзовой плитой. Волны обоих приборов на концах выбранного ребра один раз отражаются от края поля."
	for key in ["speech","violet_heard","devices","notes","thoughts"]:
		if snapshot.get(key) is Dictionary: s[key] = snapshot[key].duplicate(true)
	# При загрузке старого разговора на дальнем берегу сохраняем исходный
	# порядок реплик. В том слоте Рахн уже вручил Журнал до переправы.
	if snapshot.get("world",{}).get("schema")==1 and world.screen=="shore" and world.has_fact("item:Журнал"):
		if not s.has("violet_heard"): s.violet_heard = {}
		s.violet_heard["gift/old"] = true
	s.r26 = true
	refresh_world()
	s.edge_installed = snapshot.get("edge_installed", s.amp.slice(0,3).any(func(id): return id != ""))

func presentation() -> Dictionary:
	var snapshot := {"world":world.save_state(), "edge_installed":s.edge_installed}
	for key in ["speech","violet_heard","devices","notes","thoughts"]:
		if s.has(key): snapshot[key] = s[key].duplicate(true)
	return snapshot

func store_gear() -> void:
	var vertices := gear.vertices().map(func(id):return str(id))
	var edges: Array = s.amp.slice(0,3).map(func(label):return EDGES.find_key(label))
	if not world.set_blueprint(vertices,edges,"varn" if s.amp[3]=="Вставка Варна" else ""): refresh_world()

func refresh_world() -> void:
	s.room = world.screen
	for tier in ["d06/A4","d06/A5"]:
		if data.rooms.has(tier):
			data.rooms[tier].kind="room" if world.cleared(tier) else "arena"
	s.seen.clear()
	s.cleared.clear()
	for k in data.rooms:
		if world.has_fact("visited:"+k): s.seen.append(k)
		if world.cleared(k): s.cleared.append(k)
	s.bag.clear()
	# При высадке S1.1/P3 уже запущена. Показываем личный документ,
	# когда Рахн закончил вручение, в том числе по Esc и после загрузки.
	var heard: Dictionary = s.get("violet_heard",{})
	for item in NAMES:
		if item==JOURNAL and world.screen=="shore" and not heard.has("S1.1/P3") and not heard.has("gift/old"):
			continue
		if world.has_fact("item:"+item):
			if item=="Синий маяк" and world.recall("o219").has("heading"): continue
			if item=="Рулевое весло" and world.has_fact("item:Лодка"): continue
			if item=="Мерная полоска" and world.recall("o049").get("rule",false): continue
			if item=="Гирька Ладьи" and world.recall("o049").get("weight",false): continue
			s.bag.append(NAMES[item])
			_add(s.collected,NAMES[item])
	if world.has_fact("item:Путевой усилитель") and world.reward(5)!="":
		var title: String = EDGES[world.reward(5)]
		s.bag.append(title)
		_add(s.collected,title)
	if world.has_fact("step:L3/S2") and not world.has_fact("step:L3/18"):
		var given: Dictionary = world.recall("o118")
		for i in 2:
			if not given.has(str(i)):
				s.bag.append(WAX[i])
				_add(s.collected,WAX[i])
	World.Gifts.inventory(world,s,data.inventory)
	var bp := world.blueprint()
	s.vertex_ids = bp.vertices
	s.tri = bp.vertices.map(func(id):return "С" if id in Equipment.BLUE else "Ф")
	s.amp = bp.edges.map(func(id):return EDGES[id])
	s.amp.append("Вставка Варна" if bp.center=="varn" else "")
	s.results.clear()
	for q in OUTCOMES:
		for i in 3:
			if world.has_fact("result:"+q+":"+World.PATHS[i]):
				s.results[OUTCOMES[q][0]] = "%02d" % (OUTCOMES[q][1]+i)
	Places.refresh(data.rooms[s.room],world,s.results)

func room() -> Dictionary:
	return data.rooms[s.room]

func is_blueprint_part(item: String) -> bool:
	return item in Equipment.BLUE_ITEMS or item in Equipment.INSERTS or item in Equipment.PATH_INSERTS

func visited(id: String) -> bool:
	return world.has_fact("visited:"+id)

func company_present(who: String) -> bool:
	if who != "Разносчик": return true
	return world.screen == "port" and (world.has_fact("result:L1") or not world.has_fact("step:L1/P6"))

func absent(id: String) -> bool:
	if id == "vh.03": return not world.actor_present("varn")
	if id == "vh.01": return not world.actor_present("kron")
	return false

func did(id: String) -> bool:
	if id == "landed": return visited("beacon")
	return super.did(id)

func taken(item: String) -> bool:
	if item == "Пробковый поплавок": return world.has_fact("step:L2/S1") or world.has_fact("result:L2")
	return super.taken(item)

func blocked(to: String) -> String:
	if world.available_exits().any(func(edge): return edge.to == to): return ""
	return "Сюда сейчас не пройти."

func destinations() -> Dictionary:
	var result := {}
	for id in world.map_destinations():
		if data.rooms.has(id): result[data.rooms[id].disc] = id
	return result

func _point(id: String) -> Dictionary:
	var key := Places.object_key(id)
	var label: String = Places.LABELS.get(id, world.data.objects.get(key, {}).get("name",""))
	if key=="o068": label="Кормчая у руля" if world.screen=="d02/entry" else "Преемница"
	if key=="o030": label="Купец дома Раковины"
	if key=="o034": label="Купец дома Ладьи"
	if key=="o001" and not world.has_fact("step:S1.1/J1"): label="Незнакомец у ворота"
	if id=="ferry.05" and s.results.has("ferry"): label="Сесть на паром"
	if id=="o086" and world.has_fact("step:0.2/B1"): label="Открытый фонарь"
	var kind: String = world.data.objects.get(key,{}).get("kind","")
	return {"id":id,"name":label,"group":{"npc":"2.3","item":"2.2","use":"2.4"}.get(kind,"2.1")}
