extends RefCounted

const Places := preload("res://scripts/chapter/r26/VioletLocations.gd")
const Journal := preload("res://scripts/chapter/r26/VioletJournal.gd")
const GLANCES := {
	"wreck":"Весь парус в клочья. А моя заплатка держится!",
	"tideline":"А на вид совсем как Поток. Только смотреть можно сколько угодно.",
	"figurine":"Ванты из золотой нитки! А парус настоящий. Интересно, она поплывёт?",
	"o033":"Из каждой такой раковины всего капля пурпура. Интересно, сколько их ушло на один парус?",
	"o035":"Вот так пробка. Даже у этой крошечной ладьи можно вёсла пересчитать.",
	"o036":"Одно зёрнышко вышить — это сколько же возни! А вон сколько настоящих сыплется на пол.",
	"o008":"Так вот отчего у всех здесь подошвы фиолетовые. Я себе тоже покрасил.",
	"o012":"На заплатах старого паруса выцвели даже нитки. А эта совсем свежая.",
	"vh.tower":"Отсюда и башню-то еле видно. А Варн с дальнего мола в колокол угодил!",
	"vh.cups":"Накрутил стружки прямо в кружку. Вторая пока чистая.",
	"shore.loop":"И как Рахн её сдёрнул? Я бы такую мокрую петлю уже резал.",
	"shore.boat":"Вот теперь, Рахн, я бы и сам на нём прокатился.",
	"shore.light":"Надо же. С того берега я оба огонька видел, а здесь их одной ладонью можно закрыть.",
	"o003":"Отсюда совсем близко. А по берегу придётся обойти всю гавань.",
	"o004":"Два фиолетовых стекла. Одно ещё светится. А вот здесь между ними прошла дуга.",
	"o005":"Собачку закусило. Пальцами не вытянуть.",
	"ferry.04":"Как натянули! Даже гудит.",
	"o028":"Четыре оттенка. А вынесешь на солнце, всё одного цвета.",
	"o031":"Даже на дне ни монетки.",
	"o040":"Почём здесь мешок зерна?",
	"o056":"Целое судно. Как оно прошло между зубами?",
	"o057":"Рябь по серебру… А я сначала решил, что это вода.",
	"o060":"Бирка со склада. А куда дальше идёт строп? Ничего не разглядеть.",
	"o058":"Даже на стёртых клеймах осталась фиолетовая эмаль.",
	"o061":"С этой стороны всего один узелок. А если зацепить его дугой?",
	"o062":"И этот край придётся отцепить. Плёнка-то тянется, хоть бы где надорвалась.",
	"o069":"Фиолетовая радужка. А если послать ему волну, моргнёт?",
	"o070":"Даже в щелях между камнями краска. Как они ему зрачок так ровно вывели?",
	"o071":"Ну? Кто первый моргнёт?",
	"o088":"Синее стекло. Такое же, как в фонаре.",
	"o089":"Две половины оправы. Синяя и фиолетовая.",
	"o090":"Шов делит поплавок пополам. От каждого клапана трубка уходит в свою половину.",
	"o093":"Вода плещется у самых досок. Борт здесь в одну планку.",
	"o291":"Такую цепь краном поднимают. А он её просто вдыхает!",
	"o292":"Лодки уже в два ряда встали. И это всё с одного судна!",
	"o043.blue":"На том мысу у башни и окон-то не разглядеть. А синий огонь видно даже днём.",
	"o043.violet":"С берега кажется, до фиолетовой башни идти прямо. А волнолом-то загибается влево.",
	"lighter":"Вон за ящиками ещё и для меня места хватит. Надо же, сколько влезает в такую лодку.",
	"o293.blue":"Запомню. На выходе синий огонь у меня слева.",
	"o293.violet":"Фиолетовая башня должна остаться справа. Отсюда видно, где кончается волнолом.",
	"chorus":"Я ведь теперь знаю, что дальше петь. А всё равно жду, кто первый подхватит.",
	"copies":"Сколько они их уже нарезали! По такой планке на каждый корабль?",
	"fleet":"А этот уже у башен. Поставил парус и пошёл. И никого не ждал.",
	"shoal.guard":"У казны теперь караул. И завтрак.",
	"cargo.trade":"Пурпур уже у Ладьи. А на узле так и болтается раковина.",
	"cargo.notes":"Три печати на одной расписке. Серебро-то у них теперь гораздо быстрее ходит."
}
var host
var pulling := false
var reflection := -1.0

func reset() -> void:
	pulling = false
	reflection = -1.0

func note(title: String) -> void:
	var s: Dictionary = host.model.s
	if not s.has("notes"): s.notes = {}
	var text := Journal.observation(title,s.results)
	s.notes[title] = {"place":host.model.room().name,"text":text}
	host.tell(text)

func drag(p: Vector2, released: bool) -> void:
	if Places.Lands.region(host.active_id)==Places.Lands.Cathedral:
		host.view.cathedral.drag(host,p,released)
		return
	if Places.Lands.region(host.active_id)==Places.Lands.Mill:
		host.view.mill.drag(host,p,released)
		return
	if host.active_id=="z27":
		host.view.wharf.drag(host,p,released)
		return
	if host.active_id=="z06":
		host.view.approach.drag(host,p,released)
		return
	if host.active_id=="z04":
		host.view.hoist.drag(host,p,released)
		return
	if host.active_id in ["z02","z15"]:
		host.view.scales.drag(host,p,released)
	elif host.active_id in ["z16","z17"]:
		host.view.sight.drag(host,p,released)
	elif pulling and released and host.view.target_at(p)=="o085.post":
		_secure()
		host.sync()

func _secure() -> void:
	pulling = false
	if host.complete("0.2/K1","Цепь на тумбе. Теперь и до клапанов дотянусь."):
		host.view.moored_at = host.view.clock
		host.snd.cue("latch")

func use_item(key: String, id: String, item: String) -> bool:
	var region := Places.Lands.region(host.world.screen)
	if region and region.use(host,id,item): return true
	if host.world.screen=="z02": return host.view.scales.use_item(host,id,item)
	if item=="Расписка" and key in ["o034","o040"] and host.complete("L1/09",""):
		host.snd.cue("paper")
		return true
	host.view.impact(id,"blocked")
	host.snd.cue("blocked")
	host.tell("Сюда не подойдёт.")
	return false

func click(key: String, id: String, mode: String) -> void:
	var w = host.world
	var room: String = w.screen
	var c = host.view
	c.impact(id,"do")
	var region := Places.Lands.region(room)
	if region:
		region.click(host,id,mode)
		return
	if room in ["z02","z15"]:
		c.scales.click(host,id,mode)
		return
	if mode=="pry":
		pulling = false
		if room=="ferry" and key=="o005":
			if not host.complete("S1.1/S1",""):
				host.tell("Надо ему сначала сказать. Если я сейчас подниму собачку, его же рукоятью ударит." if not host.step("S1.1/J1") else "Тормоз отпущен.")
		elif key=="o066": _cargo(id,true)
		elif key=="o093" and room=="z18":
			if not host.complete("0.2/K2","Вода бьёт через пробоину. Маяк лёг на настил.",true): host.tell("Без цепи его сразу унесёт.")
		else:
			c.impact(id,"blocked")
			host.tell("")
		return
	if id in ["votive","offering"]:
		host.show_views(true)
		return
	match room:
		"z01": c.violet_bench.click(host,id); return
		"z12": c.plate.click(host,id); return
		"z13","z14": c.ledger.click(host,id); return
		"z16","z17": c.sight.click(host,id); return
		"z03": _cargo(id,false); return
	host.snd.cue({"o032":"paper","o037":"paper","o038":"weight","o044":"stone","o085":"latch","o091":"weight","o092":"weight","o094":"paper"}.get(key,"look"))
	match key:
		"o020":
			if not host.complete("0.1/M1",""): host.tell("Надо же, какая она здесь маленькая. Мы с Учителем под ней в два ряда сети вешали.")
		"o021": host.tell("Через город, к другой гавани. Хорошо, что обвёл." if host.step("0.1/M1") else "Тут ещё одна пристань. И даже корабль.")
		"o032":
			note("Книга Раковины")
			if not host.complete("L1/P1","Оба клейма на одной странице. Они всё своё серебро отправили на одном судне?"):
				if host.step("L1/K11") and not w.recall("o037").get("read",false): host.tell("Здесь восемьдесят тысяч мер. Посмотрю, сколько записано у Ладьи.")
				else: host.complete("L1/P6","")
		"o037":
			w.remember(key,{"read":true})
			note("Книга Ладьи")
		"o038": host.complete("L1/P10","На донышке ладья. Вот этим и проверю весы.")
		"o044":
			var previous: String = w.recall(key).get("view","")
			w.remember(key,{"view":id})
			if previous!="" and previous!=id and host.complete("L1/P7","Сарай снесли, склады выстроили… А Левиафан за всё это время даже не повернулся."): return
			host.tell("Одна лодка у сарая. А это у них за лодкой что, плавник?" if id=="o044.0" else "Ну и склады! Даже подъёмников два. А в воде за ними торчит плавник.")
		"o073":
			if host.complete("L2/S1",""): c.cork_at = c.clock
		"o075":
			if host.complete("L2/O1",""): host.snd.cue("release")
		"mooring":
			host.tell("Пока мы ходили, здесь уже кто-то другой пришвартовался." if host.step("L2/P3") else "Конец уже на борту. Что ж, полезу следом.")
		"o294","sea":
			if host.step("L2/P3"): host.tell("Отсюда между башнями, кажется, и десять кораблей рядом пройдут.")
			elif w.has_fact("result:L2"): host.tell("Она уже взялась за румпель. Посмотрю-ка, как отсюда выходят в море.")
			elif host.step("L2/O1"): host.tell("А румпель на удивление лёгкий. И ветер как раз в море.")
			else: host.tell("Мда, далеко я так уйду… Швартов-то до сих пор на тумбе, на пристани.")
		"o083":
			note("Второй корабль")
		"o085":
			if id.ends_with("post"):
				if pulling: _secure()
				else: host.tell("На тумбе свободен верхний виток.")
			else:
				pulling = true
				host.tell("Цепь у меня в руке. За что её зацепить?")
		"o091","o092":
			if not host.step("0.2/K1"): host.tell("Не дотянуться. Маяк уносит.")
			elif host.step("0.2/K2"): host.tell("Фонарь уже на досках.")
			elif key=="o092":
				var full := not bool(w.recall(key).get("full",false))
				w.remember(key,{"full":full})
				host.snd.cue("release")
				host.tell("Фонарь накренился в море!" if full else "Вода уходит. Фонарь снова стоит прямо.")
			elif w.recall("o092").get("full",false): host.tell("Сначала надо слить воду с той стороны.")
			else: host.complete("0.2/K2","Фонарь наклонился ко мне и лёг на доски.")
		"o086":
			if not host.step("0.2/K1"): host.tell("До фонаря не дотянуться. А вот до цепи…")
			elif not host.complete("0.2/B1","Под крышкой Синий. В швах кристаллы соли."): host.tell("Слишком высоко. Если бы удалось накренить поплавок…")
		"o087": host.complete("0.2/R1","Круги на воде погасли. Кого бы мне на Чертеже заменить Синим?")
		"o094":
			if id!="o094.1": host.tell("Другая крыша. У ответившей башни два окна.")
			elif not host.complete("0.2/M1","Башня с двумя окнами. До гавани придётся пересечь город."): host.tell("Эту башню я уже отметил.")
		_:
			var desc: String = GLANCES.get(key,GLANCES.get(id,w.data.objects.get(key,{}).get("text","")))
			if key=="o026" and w.has_fact("result:L1"): desc="А ведь у него тут целый мешок. Я бы на этой тележке и до первого поворота не довёз."
			if key=="o040" and w.has_fact("result:L1"): desc="Целую тележку нагрузили, а тут и не заметно, что хоть горсть взяли."
			if key=="o004" and host.step("S1.1/G1"): desc="Теперь оба светятся. Красиво."
			host.tell(desc)

func _cargo(id: String, bypass: bool) -> void:
	if host.step("L1/K03"):
		host.tell("Петля свободна. Можно подниматься.")
		return
	var w = host.world
	var state: Dictionary = w.recall("o063")
	match id:
		"o063.0","o063.1":
			state[id] = true
			host.tell("Ладья. Партии №18 и №20." if id=="o063.0" else "Раковина. Партии №17 и №19.")
		"o064":
			state.old = true
			host.tell("А у этих клеймо совсем другое. Сколько им лет? Даже грани стёрлись.")
		"o065":
			state.tag = true
			host.tell("Склад Ладьи. Дальше по верёвке… Ага, вот эта петля.")
		"o066","o065.loop":
			if bypass: state.split = true
			if not (state.has("o063.0") and state.has("o063.1") and state.has("old")):
				host.tell("Вот и петля. Сверю обе печати с клеймом под досками." if state.has("split") else "Под досками тоже серебро. Интересно, клеймо такое же, как на сундуках?")
			elif state.has("split") or (state.has("tag") and id=="o065.loop"):
				host.complete("L1/K03","Вот и всё. По этому стропу я прямо на склад Ладьи выберусь.",state.has("split"))
				host.snd.cue("release")
			else: host.tell("Под обломком две верёвки. Мне нужна та, что с биркой.")
	w.remember("o063",state)
	if state.has("split") and state.has("o063.0") and state.has("o063.1") and state.has("old") and not host.step("L1/K03"):
		host.complete("L1/K03","Петля свободна. Строп ведёт на склад.",true)

func wave(id: String, kind: String) -> void:
	var w = host.world
	var region := Places.Lands.region(w.screen)
	if region:
		region.wave(host,id,kind)
		return
	if kind=="simultaneous":
		match id:
			"z12": host.complete("P2/K1","Плита поднялась до упора.")
			"d01/gap": host.complete("L1/G1","")
			"song":
				if not host.complete("L2/G4",""): host.tell("Все три разом! А на берегу даже не обернулись.")
		return
	if id in ["o018","o018.glass"]: host.view.violet_bench.flash(host,id)
	if id in ["o022","o023"]: host.view.plate.flash(host,id)
	match id:
		"ferry.02":
			# The glass lights on contact. One hint follows the first failed volley.
			if kind=="partial": return
			if not host.step("S1.1/J1"):
				host.tell("Я ведь ему сейчас руки покалечу. Надо предупредить.")
			elif not host.step("S1.1/G1"):
				host.complete("S1.1/G1","")
		"o018":
			if host.step("P1/F2"): return
			if not host.complete("P1/F1","На корпусе зажглись две риски."):
				if not host.complete("P1/F2","Одна яркая полоса."): host.tell("Риски не совпадают." if host.step("P1/K2") else "Разряд прошёл по стенду.")
		"o022": host.complete("P2/F1","Под плитой на миг открылась щель.")
		"o088":
			if w.mark("flag:glass"):
				host.tell("Пятно света качается на стене.")
				host.sync()
			if reflection==host.waves.last_volley: _light_post()
		"o089":
			reflection = host.waves.last_volley
			if w.has_fact("flag:glass"): _light_post()
			else: host.tell("Отражатель повернулся. Света нет.")
		"o014": host.tell("Вон они, оба контакта! Без света я бы их так и не заметил.")
		"o013":
			if not host.step("P2/K1"): host.tell("Чуть-чуть приподнялась. А синее стекло даже не мигнуло.")
		"o028": host.tell("А ведь концы выцвели. В сгибе гораздо темнее.")
		"o032": host.tell("Вот и на обложке раковина. А без волны её и не разглядеть.")
		"o040": host.tell("Чаши качнулись и замерли вровень." if host.step("L1/K02") else "Коромысло дрогнуло.")
		"o041": host.tell("Теперь вижу клейма на бирках.")
		"o044": host.tell("Под эмалью глаз! Сколько же их здесь нарисовали?")
		_:
			if id.begins_with("o058."):
				if w.mark(Places.MARKS[int(id.get_slice(".",1))]):
					if host.step("L1/P2"):
						host.view.opening_at = host.view.clock
						host.tell("В переборке пролом! И бирку на стропе теперь видно.")
					elif host._first_thought("brand"):
						host.tell("Клеймо не гаснет.")
					host.sync()

func _light_post() -> void:
	if host.complete("0.2/P2","Башня за стеной ответила. На полях Карты есть похожие."): host.snd.cue("glass")
