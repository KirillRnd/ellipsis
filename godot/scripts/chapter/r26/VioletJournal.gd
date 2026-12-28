extends RefCounted

enum { TASKS, NOTES, PATHS }
const TABS := ["Дела","Заметки","Пути"]
const Story := preload("res://scripts/chapter/r26/ChapterR26.gd")
const INKS := [Color("914c03"), Color("415362"), Color("69417a")]
const SECOND_SHIP := {
	"11":"На втором запели «Мыс за мысом…».",
	"12":"Из гавани выходит ещё одно судно. На берегу тихо.",
	"13":"За нами вышел ещё один. Без песни."
}
const FOLLOW_UP := {
	"11":"Я было открыл рот. С берега ответили раньше.",
	"12":"Я ей как раз там показал, где поворачивать. Там и повернули.",
	"13":"Пока я это записывал, вышел третий."
}


# The HUD and the open book use the same actual entries, including tasks that
# move to the bottom of the list when completed.
class Pages:
	var sections := [[], [], []]

	func _entry(tab: int, title: String, text: String, place: String, art := "") -> void:
		sections[tab].append({"title":title, "text":text, "place":place, "art":art})


static func entries(model) -> Array:
	var pages := Pages.new()
	collect(pages,model)
	return pages.sections


# Old saves may contain the wording that was current when the object was inspected.
static func observation(title: String, results: Dictionary, fallback := "") -> String:
	match title:
		"Книга Раковины": return "Раковина · 80 тысяч мер серебра"
		"Книга Ладьи": return "Ладья · 1 200 сундуков по 100 мер серебра"
		"Второй корабль":
			var outcome: String = results.get("song","")
			if outcome in SECOND_SHIP: return SECOND_SHIP[outcome]+"\n"+FOLLOW_UP[outcome]
	return fallback


static func _closed(book, title: String, text: String, place: String, art := "") -> void:
	book._entry(TASKS,title,text,place,art)
	book.sections[TASKS][-1].closed = true


static func draw_scores(book, entries: Array) -> void:
	for i in entries.size():
		var row: Rect2 = book._row_rect(i)
		var picked: bool = book.selected==i
		var ink: Color = INKS[i]
		if picked or book._hover=="row/"+str(i):
			book._box(row,Color(ink,.104 if picked else .052),5)
		if picked: book._diamond(row.position+Vector2(12,56),6,ink)
		var score: int = entries[i].score
		book._text(Story.PATH_NAMES[Story.PATHS[i]],row.position+Vector2(32,66),270,book._bold if picked else book._roman,29,ink)
		book._text(str(score),row.position+Vector2(336,74),78,book._bold,53,ink,true)
		book.draw_line(row.position+Vector2(4,116),row.end+Vector2(-4,5),Color("98704052"),1)


static func _treasure(book, m) -> void:
	if m.s.results.has("lev"): return
	var w = m.world
	var lines := PackedStringArray()
	var place := "lev"
	if m.s.get("violet_heard",{}).has("lev/pledge"):
		lines.append("Раковине нечем расплатиться с людьми, пока всё серебро у Левиафана в животе. Помогу с расчётом — купец отдаст мне стекло для наплечника.")
	for ref in ["L1/P4","L1/P1"]:
		if w.has_fact("step:"+ref): lines.append(w.data.events[ref].journal)
	# The hold and the warehouse can be discovered before either introduction.
	if w.has_fact("step:L1/K03"):
		place = "stores"
		lines.append("Освободил строп. Теперь по нему со склада Ладьи можно спуститься прямо в трюм и выбраться обратно.")
	elif m.visited("d01/hold"):
		place = "d01/hold"
		if w.has_fact("step:L1/P2"):
			lines.append("Зажёг клейма. Разглядел пролом в переборке и бирку на стропе у сундуков.")
		else:
			lines.append("Левиафан заглотил судно целиком. В трюме на сундуках целый ряд клейм.")
	elif m.visited("d01/A1"):
		place = "d01/entry"
		lines.append("С мостков на отмели попал прямо в пасть Левиафану. Вот уж не думал, что между зубами такой сквозняк.")
	elif w.recall("o037").get("read",false) and not w.has_fact("step:L1/P1"):
		place = "stores"
		lines.append("У Ладьи записано, сколько сундуков они погрузили. А сколько серебра было на всём судне?")
	if not lines.is_empty():
		book._entry(TASKS,w.data.quests.L1.title,"\n".join(lines),m.data.rooms[place].name)


static func _court(book, w) -> void:
	var topic := ""
	if w.has_fact("step:L3/S2"):
		topic = "Оба оттиска готовы. Над окнами канцелярий на площади я видел точно такие же знаки."
		var given: Dictionary = w.recall("o118")
		if given.size()==1: topic = "В соседней канцелярии ждут ещё один оттиск. " + ("Якорь." if given.has("0") else "Звезду.")
	elif w.has_fact("step:L3/O1"):
		topic = "Государь на месте. Осталось раздвинуть занавес и позвонить у трона."
	elif w.has_fact("step:L3/G2"):
		topic = "Если бы она видела просителей за спиной, могла бы принимать их прямо в мастерской."
	elif w.has_fact("step:L3/G1"):
		topic = "Личный приём можно вести на месте. Покажу эту строчку старшей дочери."
	elif w.has_fact("step:L3/K2"):
		topic = "Им обоим дороже всего свободное время. Отец уезжал и оставлял канцеляриям печати. Интересно, кто оставался на троне?"
	elif w.has_fact("step:L3/K1"):
		topic = "Распорядок длиннее зала, и я не нашёл ни одной свободной минуты. Вон Орум уже собрал их обоих."
	elif w.has_fact("step:L3/P2") and w.has_fact("step:L3/P3"):
		topic = "Оба хотят передать трон другому! Посмотрю на распорядок дня у трона."
	elif w.has_fact("step:L3/P2"): topic = "Сестра готова отказаться от престола. А её брат, кажется, на ипподроме."
	elif w.has_fact("step:L3/P3"): topic = "Брат намерен уступить престол сестре. Поищу её среди механических птиц в Верхнем саду."
	elif w.has_fact("step:L3/P1"): topic = "Орум просил расспросить двоих. Сестра мастерит птиц в саду, брат на ипподроме. И обоим срочно понадобилось сменить веру."
	if not topic.is_empty() and not w.has_fact("result:L3"):
		book._entry(TASKS,"Пустой трон",topic,"Лиловый диск")
	if w.has_fact("step:P4/K3"):
		_closed(book,"Два соловья","Вставка из плода повторит первый залп с того места, где раньше стоял прибор.","Верхний сад","Вставка из галереи")
	elif w.has_fact("step:P4/P1") or w.has_fact("step:P4/W1"):
		var line := "Под золотой скорлупой вставка. Ветки с золотыми птицами поворачиваются."
		if w.has_fact("step:P4/W1"): line = "Соловьи у самого плода. А если оба клюнут одновременно?"
		if w.has_fact("step:P4/W3"): line = "Скорлупа раскрылась. Теперь можно забрать вставку."
		book._entry(TASKS,"Два соловья",line,"Верхний сад")

static func _passages(book, w, history: Dictionary) -> void:
	if not w.has_fact("step:S2.2/J0"): return
	var lines := [
		["E","g","Караванный пролив","Сверить клеймо судна Астарима в книге рейсов у Проводников.","Меня взяли в караван. Поднимусь от лоцманов к мосту.","Мне оставили место в караване."],
		["W","s","Внешняя гавань","Переговорить с капитаном у трапа. Судно идёт прямо на Лазурный.","Место за мной. Пора подняться по сходням.","Уговорил капитана взять меня на борт."],
		["N","o","Старые пристани","Узкий пролив можно пройти на лодке. В доке одна висит на цепи.","Спущу свою лодку и выйду к дальнему берегу.","Снял себе лодку со стапеля."]]
	for line in lines:
		var ref: String = "S2.2/"+line[0]
		var paid: bool = w.has_fact("step:"+ref+"2")
		if paid: history[line[1]].append(line[2]+"\n"+line[5])
		if w.has_fact("cross:"+line[0]):
			_closed(book,"× "+line[2],w.data.events[ref+"4"].journal.trim_prefix("× "),"Лазурный диск")
		else:
			var text: String = line[4] if paid else line[3]
			if line[0]=="N" and w.has_fact("visited:strait"): text = "Вернулся. Сниму Синий с борта, пока лодка у Старых пристаней."
			book._entry(TASKS,line[2],text,"Путь на Лазурный")

static func _unfinished(book,w,id:String,place:String,lines:Array) -> void:
	if w.has_fact("result:"+id): return
	for row in lines:
		if not w.has_fact(row[0]): continue
		book._entry(TASKS,w.data.quests[id].title,row[1],w.data.screens[place].title)
		return

static func _blue(book,w) -> void:
	_unfinished(book,w,"L4","river",[
		["step:L4/O4","Так вот зачем здесь двери наверху! Надо посмотреть с улицы."],
		["step:L4/S3","Противовес ушёл вниз, плиты встали. Выйду к мельнице."],
		["step:L4/G5","Ковш уже за поворотом. Пойду посмотрю, дошла ли вода до колеса."],
		["step:L4/G4","Дорожка до садов горит. Пускать машину с баржи."],
		["step:pickup/o217","На мельнице три канала. Какой из них ведёт в гору? У маяка два стекла, Синее и Фиолетовое."],
		["flag:water","Баржа на воде. На носу у неё Синий маяк, я такую же оправу видел у мельницы."],
		["step:L4/G2","Переставил крюк. Как обоз отойдёт, можно пускать воду на площадь."],
		["step:L4/G1","Лошади тащат баржу на катках. А что, если тянуть затвор? Вторая цепь под самым днищем."],
		["step:L4/S2","Машина стоит на противовесе. Под ней красный стопор. А наверху всё ещё можно договориться с обозным."],
		["step:L4/P3","Отсюда вниз к двум тягам и направо к обозу. И всё-таки как они лодку на второй этаж затащили?"],
		["step:L4/O3","Лодка висит на страховке. Если отпустить её сейчас, кольцо-то я вырву. А вода куда пойдёт?"],
		["step:L4/O2","Вода может пойти прямо в улицы. Раньше она так высоко и стояла."],
		["step:L4/P1","У шлюза скребётся землечерпалка, а у мельницы сухо. Хозяин просил посмотреть, куда делась вода. У него даже лодка над дверью повисла."],
		["visited:d04/entry","За колесом ворота в старый шлюз. До чего же громко там скребутся!"]])
	_unfinished(book,w,"L5","war",[
		["step:L5/S1","В первом шлеме… Пожалуй, их обоих стоит отдать родным."],
		["step:L5/G3","Потомки согласились поручиться за своих. Оба старших ждут на мосту."],
		["step:L5/G2","В летописи оба знака. Покажу их наверху, во дворе у пролома."],
		["step:L5/G1","Старшие не могут снять шлемы. Кто поручится за каждого, если в лицо его не узнать?"],
		["step:L5/T2","Поток поднялся над проломом, и старшие положили мечи. Хоть теперь можно поговорить."],
		["step:L5/T1","Теперь дождусь первого луча у моста."],
		["clear:d05/A4","Над мостом темно. Погляжу, что там за заслонками."],
		["step:L5/P1","У каждого дома своя история и своя половина клятвы. Пока они спорят, в проломе звенят мечи."],
		["visited:d05/entry","Мосты уходят под оба дома. За стеной кто-то есть."]])
	_unfinished(book,w,"L6","cat",[
		["step:L6/O2","Крепления сняты. Осталось опустить леса и свести концы рёбер."],
		["step:L6/G2","От стекла уже тянутся нити. Теперь бы повторить опыт на самом ребре."],
		["step:L6/S2","Кружало готово. Подниму его к противовесам по короткой лестнице."],
		["step:L6/G1","На модели две нити сошлись первыми. Я знаю эти рёбра. Это на балке у гнезда."],
		["step:L6/S1","Одну меру можно перенести на любой пролёт. Дам мастерам одинаковые образцы."],
		["step:L6/M1","В зеркале виден весь свод. А если подать на стекло две Синие волны вместе?"],
		["step:L6/K09","Здесь сменилось столько поколений птиц. Им собор давно годится. Из целого гнезда осколков выросла одна дуга."],
		["step:L6/P2","Я опустил лестницу к витражисту. Теперь через его двор попаду прямо к верхним балкам."],
		["step:L6/K1","Две розы с одного окна. И даже они разные. Наверху у птиц в гнёздах полно цветного стекла."],
		["step:L6/P1","При таких темпах его внуки ещё застанут стройку. А мне хотелось бы увидеть собор сегодня."],
		["visited:d06/entry","Сверху над лесами видны рёбра. Прямо на них птицы свили гнёзда."]])

static func _last(w) -> String:
	if w.has_fact("step:S2.3/P1"): return "У самой воды Караванный пролив. Крон обещал догнать меня."
	if w.has_fact("step:S2.3/S2") or w.has_fact("step:S2.3/O2") or w.has_fact("step:S2.3/G2"):
		return "Рыцарь идёт за мной. Через обсерваторию можно спуститься прямо к воде."
	if w.has_fact("step:S2.3/G1"): return "Я положил Ковырялку на карту. Взять её обратно, пока Рыцарь не забрал."
	if w.has_fact("result:S1.3:g"): return "Теперь даже стол один на двоих. А у карты опять задирается угол."
	if w.has_fact("step:S2.3/O1"): return "У финиша стоят два фонаря. Он всё смотрит на лодку."
	if w.has_fact("result:S1.3:o"): return "Я выиграл. Один Крон подошёл спросить время."
	if w.has_fact("fight:s"): return "У арки мы с Кроном вдвоём. Оба фонаря так и стоят наверху."
	if w.has_fact("fight:g"): return "Я встал посередине. Никогда бы не подумал, что они так сработаются."
	if w.has_fact("step:S1.3/D1"): return "Показал на карте, где встану. До самой арки могу передумать."
	if w.has_fact("step:S1.3/A3"): return "Дозор вернулся весь. Крон с Рыцарем ждут у карты."
	return "Дозор уже у моста. А у трибун до сих пор поднимается стартовый флажок."

static func collect(book,m) -> void:
	var w = m.world
	if not w.has_fact("flag:journal"): return
	var history := {"g":[], "s":[], "o":[]}
	var current := "Доставить Карту Астарима Пеме Норбу в Таши-Ло."
	if w.has_fact("flag:ready"):
		current += "\n\n"+_last(w)
	elif w.has_fact("step:0.4.4/P4"):
		current += "\n\nКрон разложил карту на камне. Сколько ни поправляет, край всё норовит завернуться."
	elif w.has_fact("step:0.4/P4"):
		current += "\n\nСпустимся от синего витража к трибунам и выйдем к мосту."
	elif w.has_fact("step:0.4/P3"):
		current += "\n\nКрон провожает последнюю повозку. Карту он оставил в мастерской Тиу."
	elif w.has_fact("step:0.4/K1"):
		current += "\n\nСменится год, а на том берегу останутся те же пристани. Погляжу с набережной, что там у Золотых."
	elif w.has_fact("step:0.4/P2"):
		current += "\n\nДо следующего Сближения можно и подождать. Сравню берега на модели Тиу. На стекле останется отпечаток, если свести на нём два Синих."
	elif w.has_fact("step:0.4/P1"):
		current += "\n\nНа Лазурный меня не пропустят. Узнаю у старика со стулом, надолго ли Красные здесь."
	elif w.has_fact("step:S2.2/P3"):
		current += "\n\nКрасные стоят на всех трёх дорогах. Пойду к их обозу вверх по набережной. Может быть, Рахн меня пропустит?"
	elif w.has_fact("step:S2.2/J0"):
		current += "\n\nЗа Синим — Лазурный. Из мастерской пойду мимо золотой рыбы и дальше на парус. С набережной видны все три пристани."
	elif w.has_fact("step:S2.2/P1"):
		current += "\n\nВ мастерской Тиу целый Эллипс на столе. Поверну рукоятку и сверюсь с Картой Учителя."
	elif w.has_fact("visited:hub"):
		current += "\n\nТиу записал меня дважды. Теперь моя очередь расписаться в его книге."
	elif w.has_fact("step:S1.2/P3"):
		current += "\n\nТеперь я по эту сторону стены. Вниз по улице, к башне с двумя окнами. Оттуда на Синий."
	elif w.has_fact("step:S1.2/O1"):
		current += "\n\nРахн сам поехал с белым флагом. От его шатра видно всё поле."
	elif w.has_fact("step:S1.2/G2"):
		current += "\n\nРахна ждут у царского выезда. Три птицы должны поклониться его свите."
	elif w.has_fact("step:S1.2/S4"):
		current += "\n\nДозор принял письмо. Пойду посмотрю, как они пройдут над рынком."
	elif w.has_fact("flag:field"):
		current += "\n\nНужно провести Красных через город. Дозор боится, что они так в нём и останутся. Поле теперь могу пересечь спокойно."
		if w.has_fact("flag:invited"): current += "\nРахн приглашён. Осталось передать письмо церемониймейстеру."
		elif w.has_fact("step:S1.2/G1"): current += "\nМожно вернуться к шатру и пригласить Рахна со свитой."
		if w.has_fact("flag:span_down"): current += "\nВерхняя дорога открыта. Могу отдать письмо дозору."
	elif w.has_fact("item:Письмо"):
		current += "\n\nПройду между щитами к дозору. А если передумаю, могу просто вернуть письмо."
	elif w.has_fact("visited:camp"):
		current += "\n\nПод белым флагом на столе письмо Рахна для городского дозора."
	elif w.has_fact("step:0.2/M1"):
		current += "\n\nИз трёх гаваней принимает одна. До неё придётся пересечь город."
	elif w.has_fact("step:0.2/P2"):
		current += "\n\nЗа стеной ответила башня с двумя окнами. Где я её видел?"
	elif w.has_fact("item:Первый Синий"):
		current += "\n\nУ настила сигнальный пост. Интересно, с той башни меня видно?"
	elif m.visited("beacon"):
		if w.has_fact("step:0.2/K2"): current += "\n\nФонарь лёг на доски. Теперь, чтобы достать Синий, придётся нагнуться."
		elif w.has_fact("step:0.2/K1"): current += "\n\nЦепь я закрепил. Теперь маяк от меня никуда не денется. До фонаря всё равно не достаю."
		else: current += "\n\nУ настила застрял последний плавучий маяк. Его огонь вёл меня к берегу."
	elif w.has_fact("result:L2"):
		current += "\n\nКормчая уже у румпеля. С кормы виден проход между башнями."
	elif w.has_fact("step:L2/O1"):
		current += "\n\nШвартов на борту. Могу вести сам. С кормы как раз виден проход между башнями."
	elif w.has_fact("step:0.1/M1"):
		current += "\n\nКрон показал, где пересесть на корабль до Синего. Придётся пройти через город. Двойную арку искать незачем, я на неё дома насмотрелся."
	elif m.visited("port"):
		current += "\n\nЗа портовой улицей есть ещё одна пристань. Там стоят большие корабли."
	elif m.visited("shore"):
		current += "\n\nПод латаным парусом мастерская. Рахн насчитал там троих Шлемоголовых. Спрошу у них."
	book._entry(TASKS,"Поручение Астарима",current,"Таши-Ло","Журнал")
	_passages(book,w,history)
	_court(book,w)
	_blue(book,w)
	if w.has_fact("step:P3/P5"):
		var core := "А волны теперь и у меня возвращаются." if w.blueprint().center=="varn" else "У меня на Чертёже под неё как раз есть место."
		_closed(book,"Световой колодец","Я вытащил сердцевину. Винтовка всё-таки замолчала. "+core,"Световой колодец","Вставка Варна")
	elif w.has_fact("clear:d07/B6"):
		book._entry(TASKS,"Световой колодец","Варн мёртв. Его винтовка осталась внизу, у стекла.","Световой колодец")
	elif w.has_fact("flag:pane"):
		book._entry(TASKS,"Световой колодец","Я видел Варна за стеклом. Из мастерской Тиу можно спуститься прямо к нему.","Мастерская Тиу")
	elif w.has_fact("step:P3/P1"):
		book._entry(TASKS,"Световой колодец","Под третьей сменой дважды расписался Варн. Первую подпись Тиу зачеркнул. Говорит, что сам его хоронил.","Мастерская Тиу")
	elif w.has_fact("step:P3/H1"):
		book._entry(TASKS,"Световой колодец","Из люка у шкафа Тиу доносятся два удара подряд. Почти один в один.","Мастерская Тиу")
	if w.has_fact("step:P1/T1"):
		if w.has_fact("step:P1/R1"):
			_closed(book,"Верстак Крона","Крон отдал мне усилитель. Я его сам собрал! Если вставить в кружок на ребре Чертежа, дуга возьмёт шире.",m.data.rooms.vh.name, "Вставка Крона")
		else:
			book._entry(TASKS,"Верстак Крона",w.data.events["P1/T1"].journal,m.data.rooms.vh.name)
	if w.has_fact("step:P2/B1"):
		_closed(book,"Второй круг","Зажёг оба стекла, и плита поднялась. Спрятанная за ней вставка возвращает волны от края поля.",m.data.rooms.vh.name,"Вставка из ниши")
	_treasure(book,m)
	if not m.s.results.has("song"):
		var text := ""
		for ref in ["L2/P1","L2/G1"]:
			if not w.has_fact("step:"+ref): continue
			if ref=="L2/P1":
				text += "Пока старик не может петь, корабли стоят. Надо как-то вывести первый за башни. Интересно, кто держит руль, пока он поёт?\n"
			elif ref=="L2/G1" and w.has_fact("step:L2/G3"):
				text += "Вспомнили с преемницей всю песню. Теперь она ждёт, когда три глаза в гавани откроются разом.\n"
			elif ref=="L2/G1" and (w.has_fact("step:L2/G2") or (w.has_fact("flag:heard_reply") and w.recall("o067").get("heard",false))):
				text += "Когда преемница запоёт, я и сам могу ответить ей за грузчиков. Свою строчку с лодки она помнит.\n"
			else: text += w.data.events[ref].journal+"\n"
		if w.has_fact("step:L2/G1"):
			text += "Девушка обещала застёжку. Дед оглядывался на башни и делал зарубки. Может, я и без песни пойму, когда поворачивать?"
		if text!="": book._entry(TASKS,w.data.quests.L2.title,text,m.data.rooms.song.name)
	for line in w.journal_entries():
		var e: Dictionary = w.data.events[line.ref]
		if line.ref in ["S2.4/P1","S2.3/P1"] and not m.s.get("violet_heard",{}).has(line.ref): continue
		if line.ref in ["L4/P1","L4/P3","L5/P1","L5/G1","L5/T2","L6/P1","L6/P2"]: continue
		if line.ref.begins_with("S2.2/") and line.ref.right(1)=="4": continue
		if line.ref in ["P1/T1","L1/P4","L1/P1","L2/P1","L2/G1"]: continue
		# В №11 и №12 исход закрепляется на причале. Сам переход ещё впереди.
		var text: String = line.text
		if not w.has_fact("step:L2/P3"):
			if line.ref=="L2/11": text = "Она всё-таки допела за деда первую строчку. Теперь она у нас кормчая."
			if line.ref=="L2/12": text = "Показал преемнице, как с лодки сходятся огни. Теперь она знает, когда надо повернуть. Можем идти без песни."
		var place: String = m.data.rooms[e.screens[0]].name
		if e.set.any(func(f):return f.begins_with("result:")):
			var quest: String = w.data.quests[line.ref.get_slice("/",0)].title
			var id: String = line.ref.get_slice("/",0)
			if Story.Gifts.available(w,id):
				var donor: Array = Story.Gifts.DONORS[id]
				var room: String = w.data.objects[donor[0]].screen
				book._entry(TASKS,"За наградой · "+quest,text+"\n\n"+Story.Gifts.question(w,id),w.data.screens[room].title)
			elif w.received(id):
				_closed(book,quest,text+"\n\nНа память — "+Story.Gifts.LABEL[id].to_lower()+".",place,Story.Gifts.LABEL[id])
			else:
				_closed(book,quest,text,place)
			for fact: String in e.set:
				if fact.begins_with("result:") and fact.get_slice_count(":")==3:
					history[fact.get_slice(":",2)].append(quest+"\n"+text)
		else:
			book._entry(NOTES,e.title,text,place)
	if w.has_fact("step:L1/P6") or w.has_fact("step:L1/K03"):
		book._entry(NOTES,"Клейма домов","Трюм III. Партии Раковины №17 и №19, Ладьи №18 и №20.\n\nВ одном сундуке сто мер.",m.data.rooms["d01/hold"].name)
	if not w.has_fact("step:L2/G2"):
		if w.has_fact("flag:heard_reply"): book._entry(NOTES,"Грузчики","«Третью пену пропусти!»",m.data.rooms.port.name)
		if w.recall("o067").get("heard",false): book._entry(NOTES,"Запев","«Мыс за мысом, глаз за глазом…»",m.data.rooms.song.name)
	if w.has_fact("step:L1/P5"):
		book._entry(NOTES,"Тележка","Зерно у Разносчика. "+w.data.events["L1/"+m.s.results.lev].journal,m.data.rooms.port.name)
	if w.has_fact("step:L2/P3") and not m.s.get("notes",{}).has("Второй корабль"):
		book._entry(NOTES,"Второй корабль",SECOND_SHIP[m.s.results.song],m.data.rooms.beacon.name)
	for title in m.s.get("notes",{}):
		var note: Dictionary = m.s.notes[title]
		book._entry(NOTES,title,observation(title,m.s.results,note.get("text","")),note.place)
	var tasks: Array = book.sections[TASKS]
	book.sections[TASKS] = tasks.filter(func(t):return not t.has("closed")) + tasks.filter(func(t):return t.has("closed"))
	for i in w.PATHS.size():
		var path: String = w.PATHS[i]
		# До завершения дела уже видны решение и очко. Подарок ещё у хозяина.
		for id: String in w.data.commitments:
			if not id.begins_with("L") or w.has_fact("result:"+id): continue
			var lock: String = w.data.commitments[id][path]
			if w.has_fact(lock):
				var ref := lock.trim_prefix("step:")
				history[path].append(w.data.quests[id].title+"\n"+w.data.events[ref].title)
		var decisions: String = "\n\n".join(history[path])
		book._entry(PATHS,Story.PATH_NAMES[path]+" путь",decisions,"" if decisions.is_empty() else "Мои решения")
		book.sections[PATHS][-1].score = w.score(path)
