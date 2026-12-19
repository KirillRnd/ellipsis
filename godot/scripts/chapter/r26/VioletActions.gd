extends RefCounted

const Places := preload("res://scripts/chapter/r26/VioletLocations.gd")
const GLANCES := {
	"figurine":"Вместо вант — золотые нити. Парус из настоящей парусины.",
	"o033":"Раковины с иголками. Из каждой выходит всего капля пурпура.",
	"o035":"На глиняной пробке оттиснута крошечная ладья.",
	"o036":"Колос вышит до последнего зерна. А настоящее зерно сыплется на пол.",
	"o008":"Раковины хрустят под ногами. С ткани на ступени ещё капает краска.",
	"o012":"На заплатах старого паруса выцвели даже нитки. А эта совсем свежая.",
	"vh.tower":"Отсюда и башню-то едва видно. А Варн попал в колокол.",
	"vh.cups":"Накрутил стружки прямо в кружку. Вторая пока чистая.",
	"shore.loop":"Рахн снял тяговую петлю. Канат ещё мокрый.",
	"shore.boat":"Так и стоит. Похоже, больше никто не захотел идти пешком.",
	"shore.light":"На этом берегу оба стекла отозвались разом.",
	"o003":"Паром на том берегу. Если идти пешком, придётся обогнуть всю гавань.",
	"o004":"Два фиолетовых стекла. Одно чуть светится. Между ними след от разряда.",
	"o005":"Собачку закусило. Пальцами не вытянуть.",
	"ferry.04":"Трос натянут до звона.",
	"o028":"На солнце нити одного цвета. В тени различаю четыре.",
	"o031":"Даже на дне ни монетки.",
	"o040":"Ладья продаёт зерно. Раковине есть чем заплатить?",
	"o056":"Целое судно. Как оно прошло между зубами?",
	"o057":"Всякий раз, когда сокращается стенка, по серебру бежит рябь.",
	"o060":"Бирка со склада. В темноте не разглядеть, к каким сундукам привязан строп.",
	"o058":"На каждой печати тонкая полоса фиолетовой эмали.",
	"o061":"Тонкая плёнка тянется от узла до узла. В глубине что-то бьётся.",
	"o062":"Этот узел удерживает другой край.",
	"o069":"Глаз на носу корабля. Радужка выведена фиолетовой краской.",
	"o070":"На малом причале глаз нарисован прямо на камне.",
	"o071":"Ещё один глаз на перекладине.",
	"o088":"Синее стекло. Такое же, как в фонаре.",
	"o089":"Две половины оправы. Синяя и фиолетовая.",
	"o090":"Шов делит поплавок пополам. От каждого клапана трубка уходит в свою половину.",
	"o093":"Вода плещется у самых досок. Борт здесь в одну планку.",
	"o291":"Тяжёлые цепи поднимаются на вдохе и исчезают в пасти.",
	"o292":"Лодкам не хватает места у причала. А это серебро всего с одного судна.",
	"o043.blue":"На мысу за проливом горит синий огонь.",
	"o043.violet":"Волнолом чуть забирает влево. У самого края горит фиолетовый огонь.",
	"lighter":"Грузовая лодка у малого причала. За ящиками ещё осталось место.",
	"o293.blue":"Синий огонь на мысу. Когда выходим из гавани, он остаётся слева.",
	"o293.violet":"Фиолетовый огонь на конце волнолома. При выходе он справа.",
	"chorus":"Старик молчит. На палубе уже знают, кому подхватить.",
	"copies":"На каждой новой планке вырезан тот же угол.",
	"fleet":"Снова вышли. Дождались только ветра.",
	"shoal.guard":"У казны теперь караул. И завтрак.",
	"cargo.trade":"Раковина отдала Ладье пурпур. На узле ещё висит раковина.",
	"cargo.notes":"Расплачиваются долями. На самой мелкой расписке уже три печати."
}
var host
var pulling := false
var reflection := -1.0

func reset() -> void:
	pulling = false
	reflection = -1.0

func note(title: String, text: String) -> void:
	var s: Dictionary = host.model.s
	if not s.has("notes"): s.notes = {}
	s.notes[title] = {"place":host.model.room().name,"text":text}
	host.tell(text)

func drag(p: Vector2, released: bool) -> void:
	if host.active_id in ["z02","z15"]:
		host.view.scales.drag(host,p,released)
	elif host.active_id in ["z16","z17"]:
		host.view.sight.drag(host,p,released)
	elif pulling and released and Rect2(964,453,224,205).has_point(p):
		_secure()
		host.sync()

func _secure() -> void:
	pulling = false
	host.complete("0.2/K1","Цепь на тумбе. Ближний отсек теперь у самых досок.")
	host.snd.cue("latch")

func click(key: String, id: String, mode: String, item: String) -> void:
	var w = host.world
	var room: String = w.screen
	var c = host.view
	c.impact(id,"do")
	if room in ["z02","z15"]:
		c.scales.click(host,id,mode,item)
		return
	if mode=="pry":
		pulling = false
		if room=="ferry" and key=="o005":
			if not host.complete("S1.1/S1","Рахн подставил упор. Трос пошёл."):
				host.tell("У ворота уже кто-то работает." if not host.step("S1.1/J1") else "Тормоз отпущен.")
		elif key=="o066": _cargo(id,true)
		elif key=="o093" and room=="z18":
			if not host.complete("0.2/K2","Вода бьёт через пробоину. Маяк лёг на настил.",true): host.tell("Без цепи его сразу унесёт.")
		else:
			c.impact(id,"blocked")
			host.tell("Здесь нечего поддеть.")
		return
	if mode=="use":
		if item=="Расписка" and key in ["o034","o040"] and host.complete("L1/09","Расписку приняли. На сдачу дали ещё одну, поменьше."):
			host.snd.cue("paper")
		else:
			host.snd.cue("blocked")
			host.tell("Здесь эта вещь не пригодится.")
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
			if not host.complete("0.1/M1","У двойной арки Крон показал другой заход."): host.tell("За аркой начинается дорога к большой гавани.")
		"o021": host.tell("Здесь удобно делать пометки.")
		"o032":
			note("Книга Раковины","Раковина. Вес серебра — 80 тысяч мер.")
			if not host.complete("L1/P1","На каждой записи о погрузке стоит клеймо."):
				if host.step("L1/K11") and not w.recall("o037").get("read",false): host.tell("Вес есть. Сколько сундуков записано у Ладьи?")
				else: host.complete("L1/P6","Обе партии в третьем трюме. А если Левиафан уплывёт?")
		"o037":
			w.remember(key,{"read":true})
			note("Книга Ладьи","Ладья. 1 200 сундуков. В каждом сто мер серебра.")
		"o038": host.complete("L1/P10","На гирьке выбита ладья.")
		"o044":
			var previous: String = w.recall(key).get("view","")
			w.remember(key,{"view":id})
			if previous!="" and previous!=id and host.complete("L1/P7","Пристройки разные. Спина Левиафана на том же месте."): return
			host.tell("У сарая лодка. За ней в воде спина с плавником." if id=="o044.0" else "Здесь уже целый ряд складов. А плавник всё там же.")
		"o073":
			if host.complete("L2/S1","Две волны мимо. На третьей пробку сносит в сторону."): c.cork_at = c.clock
		"o075":
			if host.complete("L2/O1","Отдал конец. Можно подниматься на корабль."): host.snd.cue("release")
		"mooring":
			host.tell("На тумбе уже чужой канат." if host.step("L2/P3") else "Тумба свободна. Швартов на борту.")
		"o294","sea":
			if host.step("L2/P3"): host.tell("Отсюда видны огни, мимо которых мы прошли.")
			elif w.has_fact("result:L2"): host.tell("За румпелем преемница. Впереди открытое море.")
			elif host.step("L2/O1"): host.tell("Румпель у меня. В море как раз подул ветер.")
			else: host.tell("Корабль ещё держит швартов. Конец обёрнут вокруг тумбы на пристани.")
		"o083":
			var line: String = {"11":"Песню слышно даже здесь.","12":"Второе судно тоже выходит по створу.","13":"Следом вышел ещё один. Без песни."}.get(host.model.s.results.get("song",""),"Корабль ещё в проливе.")
			note("Второй корабль",line)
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
			if not host.complete("0.2/B1","Под крышкой Синий. В швах кристаллы соли."): host.tell("Слишком высоко. Если бы удалось накренить поплавок…")
		"o087": host.complete("0.2/R1","Круги на воде погасли. Синий на третьей вершине Чертежа.")
		"o094":
			if id!="o094.1": host.tell("Другая крыша. У ответившей башни два окна.")
			elif not host.complete("0.2/M1","Башня с двумя окнами. До гавани придётся пересечь город."): host.tell("Эту башню я уже отметил.")
		_:
			var desc: String = GLANCES.get(key,GLANCES.get(id,w.data.objects.get(key,{}).get("text","")))
			if key=="o026" and w.has_fact("result:L1"): desc="Тележку нагрузили зерном. Разносчик уже собирается в дорогу."
			if key=="o040" and w.has_fact("result:L1"): desc="Разносчику отсыпали два мешка. А здесь и не убыло."
			if key=="o004" and host.step("S1.1/G1"): desc="Теперь горят оба окна."
			host.tell(desc)

func _cargo(id: String, bypass: bool) -> void:
	if host.step("L1/K03"):
		host.tell("Петля свободна. По стропу можно выбраться к причалу.")
		return
	var w = host.world
	var state: Dictionary = w.recall("o063")
	match id:
		"o063.0","o063.1":
			state[id] = true
			host.tell("Ладья. Партии №18 и №20." if id=="o063.0" else "Раковина. Партии №17 и №19.")
		"o064":
			state.old = true
			host.tell("На слитках под обшивкой совсем другое клеймо. Грани стёрты.")
		"o065":
			state.tag = true
			host.tell("Бирка склада. Эта верёвка идёт под обломок к самой петле.")
		"o066","o065.loop":
			if bypass: state.split = true
			if not (state.has("o063.0") and state.has("o063.1") and state.has("old")):
				host.tell("Обломок в стороне. Прежде чем уйти, сверю груз." if state.has("split") else "Под досками тоже что-то есть. Надо сверить клейма.")
			elif state.has("split") or (state.has("tag") and id=="o065.loop"):
				host.complete("L1/K03","Петля свободна. Строп уходит на склад.",state.has("split"))
				host.snd.cue("release")
			else: host.tell("Под обломком две верёвки. Которая идёт на склад?")
	w.remember("o063",state)
	if state.has("split") and state.has("o063.0") and state.has("o063.1") and state.has("old") and not host.step("L1/K03"):
		host.complete("L1/K03","Печати сверены. Петля свободна.",true)

func wave(id: String, kind: String) -> void:
	var w = host.world
	if kind=="simultaneous":
		match id:
			"z12": host.complete("P2/K1","Плита поднялась с обеих сторон.")
			"d01/gap": host.complete("L1/G1","Оба края разошлись. Видно сердце.")
			"song":
				if not host.complete("L2/G4","Все три глаза вспыхнули разом."): host.tell("Глаза вспыхнули. С берега не ответили.")
		return
	if id in ["o018","o018.glass"]: host.view.violet_bench.flash(host,id)
	if id in ["o022","o023"]: host.view.plate.flash(host,id)
	match id:
		"ferry.02":
			if kind=="partial":
				host.tell("Левое стекло отозвалось. Второе осталось тёмным.")
			elif not host.step("S1.1/J1"):
				host.tell("Оба стекла вспыхнули. Надо предупредить того, кто держит рукоять.")
			elif not host.step("S1.1/G1"):
				host.complete("S1.1/G1","Оба окна загорелись. Привод подхватил трос.")
		"o018.glass":
			if not host.step("P1/K2"): host.tell("Стекло отвечает на волну. На стенде ещё нет целого прибора.")
		"o018":
			if host.step("P1/F2"): return
			if not host.complete("P1/F1","На пластинах проступили две риски."):
				if not host.complete("P1/F2","Вспыхнула одна сплошная черта."): host.tell("Риски ещё не совпали." if host.step("P1/K2") else "Контакты пусты.")
		"o022": host.complete("P2/F1","Плита дёрнулась вверх. Внизу мелькнула щель.")
		"o061","o062":
			if not host.step("L1/G1"): host.tell("Один край отошёл. Второй держит.")
		"o088":
			if w.mark("flag:glass"):
				host.tell("Пятно света качается на стене.")
				host.sync()
			if reflection==host.waves.last_volley: _light_post()
		"o089":
			reflection = host.waves.last_volley
			if w.has_fact("flag:glass"): _light_post()
			else: host.tell("Отражатель повернулся. Света нет.")
		"o014": host.tell("В выемке на миг блеснули два контакта.")
		"o013":
			if not host.step("P2/K1"): host.tell("Плита дрогнула. Синее стекло осталось тёмным.")
		"o028": host.tell("На сгибе пряжа темнее. Концы уже выцвели.")
		"o032": host.tell("На обложке проступило клеймо Раковины.")
		"o040": host.tell("Чаши качнулись и выровнялись." if host.step("L1/K02") else "Коромысло снова завалилось вправо.")
		"o041": host.tell("На бирках засветились оттиски торговых домов.")
		"o044": host.tell("Под стёртой эмалью открылся глаз.")
		_:
			if id.begins_with("o058."):
				if w.mark(Places.MARKS[int(id.get_slice(".",1))]):
					host.tell("Теперь видны пролом в борту и бирка на стропе." if host.step("L1/P2") else "Клеймо продолжает светиться.")
					host.sync()

func _light_post() -> void:
	if host.complete("0.2/P2","Башня за стеной ответила. На полях Карты есть похожие."): host.snd.cue("glass")
