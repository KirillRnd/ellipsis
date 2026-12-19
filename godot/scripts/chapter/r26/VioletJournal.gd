extends RefCounted

enum { TASKS, NOTES, PATHS }
const TABS := ["Дела","Заметки","Пути"]
const Story := preload("res://scripts/chapter/r26/ChapterR26.gd")
const INKS := [Color("914c03"), Color("415362"), Color("69417a")]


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
	for ref in ["L1/P4","L1/P1"]:
		if w.has_fact("step:"+ref): lines.append(w.data.events[ref].journal)
	# The hold and the warehouse can be discovered before either introduction.
	if w.has_fact("step:L1/K03"):
		place = "stores"
		lines.append("Освободил строп. Теперь со склада Ладьи можно спуститься прямо в трюм.")
	elif m.visited("d01/hold"):
		place = "d01/hold"
		if w.has_fact("step:L1/P2"):
			lines.append("В свете клейм разглядел пролом в переборке и бирку на стропе.")
		else:
			lines.append("Левиафан проглотил казначейское судно целиком. В трюме на сундуках видны клейма.")
	elif m.visited("d01/A1"):
		place = "d01/entry"
		lines.append("С мостков на отмели можно попасть в пасть Левиафана.")
	elif w.recall("o037").get("read",false) and not w.has_fact("step:L1/P1"):
		place = "stores"
		lines.append("В книге Ладьи записано, сколько сундуков погрузили на судно. Куда делся груз?")
	if not lines.is_empty():
		book._entry(TASKS,w.data.quests.L1.title,"\n".join(lines),m.data.rooms[place].name)


static func collect(book,m) -> void:
	var w = m.world
	if not w.has_fact("flag:journal"): return
	var history := {"g":[], "s":[], "o":[]}
	var current := "Доставить Карту Астарима Пеме Норбу в Таши-Ло."
	if w.has_fact("step:0.2/M1"):
		current += "\n\nИз трёх гаваней принимает одна. До неё придётся пересечь город."
	elif w.has_fact("step:0.2/P2"):
		current += "\n\nЗа стеной ответила башня с двумя окнами. Где я её видел?"
	elif w.has_fact("item:Первый Синий"):
		current += "\n\nС берега видна высокая башня. У самого настила стоит сигнальный пост."
	elif m.visited("beacon"):
		if w.has_fact("step:0.2/K2"): current += "\n\nФонарь лежит на досках. Теперь до Синего рукой подать."
		elif w.has_fact("step:0.2/K1"): current += "\n\nЦепь закреплена. Фонарь всё ещё слишком высоко."
		else: current += "\n\nУ настила застрял последний плавучий маяк. Его огонь вёл меня к берегу."
	elif w.has_fact("result:L2"):
		current += "\n\nПреемница поведёт судно. Пора на корму."
	elif w.has_fact("step:L2/O1"):
		current += "\n\nОтдал швартов. С кормы видно, где выйти в море."
	elif w.has_fact("step:0.1/M1"):
		current += "\n\nДвойная арка давно лежит. Отметил на полях, где теперь пересаживаться на судно до Синего."
	elif m.visited("port"):
		current += "\n\nБольшие корабли стоят у дальнего причала."
	elif m.visited("shore"):
		current += "\n\nРахн видел троих Шлемоголовых в мастерской под навесом."
	book._entry(TASKS,"Поручение Астарима",current,"Таши-Ло","Журнал")
	if w.has_fact("step:P1/T1"):
		if w.has_fact("step:P1/R1"):
			_closed(book,"Верстак Крона","Прибор забрал. Теперь можно ставить его на ребро Чертежа.",m.data.rooms.vh.name, "Вставка Крона")
		else:
			book._entry(TASKS,"Верстак Крона",w.data.events["P1/T1"].journal,m.data.rooms.vh.name)
	if w.has_fact("step:P2/B1"):
		_closed(book,"Второй круг","Под плитой лежала вставка. Волна выбранной пары один раз отражается от края.",m.data.rooms.vh.name,"Вставка из ниши")
	_treasure(book,m)
	if not m.s.results.has("song"):
		var text := ""
		for ref in ["L2/P1","L2/G1"]:
			if not w.has_fact("step:"+ref): continue
			if ref=="L2/P1":
				text += "Кормчий начинает и сбивается. Со вчерашнего дня большие корабли стоят у причала.\n"
			elif ref=="L2/G1" and w.has_fact("step:L2/G3"):
				text += "Теперь преемница помнит песню целиком. Она ждёт, когда ей ответят три глаза гавани.\n"
			elif ref=="L2/G1" and (w.has_fact("step:L2/G2") or (w.has_fact("flag:heard_reply") and w.recall("o067").get("heard",false))):
				text += "Запев и ответ у меня. Преемница знает, что петь дальше.\n"
			else: text += w.data.events[ref].journal+"\n"
		if text!="": book._entry(TASKS,w.data.quests.L2.title,text,m.data.rooms.song.name)
	for line in w.journal_entries():
		var e: Dictionary = w.data.events[line.ref]
		if line.ref in ["P1/T1","L1/P4","L1/P1","L2/P1","L2/G1"]: continue
		# В №11 и №12 исход закрепляется на причале. Сам переход ещё впереди.
		var text: String = line.text
		if not w.has_fact("step:L2/P3"):
			if line.ref=="L2/11": text = "Преемница подхватила запев старика. Она поведёт судно."
			if line.ref=="L2/12": text = "Показал преемнице, как совместить огни. Теперь она может вести судно без песни."
		var place: String = m.data.rooms[e.screens[0]].name
		if e.set.any(func(f):return f.begins_with("result:")):
			var quest: String = w.data.quests[line.ref.get_slice("/",0)].title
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
		book._entry(NOTES,"Второй корабль",{"11":"На воде подхватили запев.","12":"Второй корабль лёг на створ.","13":"За нами вышел ещё один. Без песни."}[m.s.results.song],m.data.rooms.beacon.name)
	for title in m.s.get("notes",{}):
		var note: Dictionary = m.s.notes[title]
		book._entry(NOTES,title,note.text,note.place)
	var tasks: Array = book.sections[TASKS]
	book.sections[TASKS] = tasks.filter(func(t):return not t.has("closed")) + tasks.filter(func(t):return t.has("closed"))
	for i in w.PATHS.size():
		var path: String = w.PATHS[i]
		var decisions: String = "\n\n".join(history[path])
		if decisions.is_empty(): decisions = "На этом листе ещё нет записей."
		book._entry(PATHS,Story.PATH_NAMES[path]+" путь",decisions,"Мои решения")
		book.sections[PATHS][-1].score = w.score(path)
