extends RefCounted

static func collect(book,m) -> void:
	var w = m.world
	if not w.has_fact("flag:journal"): return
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
		current += "\n\nШвартов снят. Можно взяться за румпель самому."
	elif w.has_fact("step:0.1/M1"):
		current += "\n\nДвойная арка давно лежит. Отметил на полях, где теперь пересаживаться на судно до Синего."
	elif m.visited("port"):
		current += "\n\nБольшие корабли стоят у дальнего причала."
	elif m.visited("shore"):
		current += "\n\nРахн видел троих Шлемоголовых в мастерской под навесом."
	elif w.has_fact("result:S1.1"):
		current += "\n\nМы с Рахном можем перебраться на тот берег."
	else: current += "\n\nМы с Рахном на этом берегу. Паром на том."
	book._entry(book.TASKS,"Поручение Астарима",current,"Таши-Ло","Журнал")
	if w.has_fact("step:P1/T1"):
		if w.has_fact("step:P1/R1"):
			book._entry(book.FINISHED,"Верстак Крона","Прибор забрал. Теперь можно ставить его на ребро Чертежа.","Мастерская", "Вставка Крона")
		else:
			book._entry(book.TASKS,"Верстак Крона",w.data.events["P1/T1"].journal,"Мастерская")
	if w.has_fact("step:P2/B1"):
		book._entry(book.FINISHED,"Второй круг","Под плитой лежала вставка. Волна выбранной пары один раз отражается от края.","Мастерская","Вставка из ниши")
	for row in [["lev","Казна Левиафана","L1/P4","L1/P1"],["song","Последняя песня","L2/P1","L2/G1"]]:
		if m.s.results.has(row[0]): continue
		var text := ""
		for ref in row.slice(2):
			if not w.has_fact("step:"+ref): continue
			if ref=="L2/P1":
				text += "Кормчий начинает и сбивается. Со вчерашнего дня большие корабли стоят у причала.\n"
			elif ref=="L2/G1" and w.has_fact("step:L2/G3"):
				text += "Теперь преемница помнит песню целиком. Почему глаза гавани закрыты?\n"
			elif ref=="L2/G1" and (w.has_fact("step:L2/G2") or (w.has_fact("flag:heard_reply") and w.recall("o067").get("heard",false))):
				text += "Запев и ответ у меня. Преемница знает, что петь дальше.\n"
			else: text += w.data.events[ref].journal+"\n"
		if text!="": book._entry(book.TASKS,row[1],text,m.data.rooms[row[0]].name)
	for line in w.journal_entries():
		var e: Dictionary = w.data.events[line.ref]
		if line.ref in ["P1/T1","L1/P4","L1/P1","L2/P1","L2/G1"]: continue
		var tab = book.FINISHED if e.set.any(func(f):return f.begins_with("result:")) else book.NOTES
		if line.ref in ["L1/P2","L1/K03","L2/G2"]: tab = book.EVIDENCE
		# В №11 и №12 исход закрепляется на причале. Сам переход ещё впереди.
		var text: String = line.text
		if not w.has_fact("step:L2/P3"):
			if line.ref=="L2/11": text = "Преемница подхватила запев старика. Она поведёт судно."
			if line.ref=="L2/12": text = "Показал преемнице, как совместить огни. Теперь она может вести судно без песни."
		book._entry(tab,e.title,text,m.data.rooms[e.screens[0]].name)
	if w.has_fact("step:L1/P6") or w.has_fact("step:L1/K03"):
		book._entry(book.EVIDENCE,"Клейма домов","Трюм III. Партии Раковины №17 и №19, Ладьи №18 и №20.\n\nВ одном сундуке сто мер.","Казначейское судно")
	if not w.has_fact("step:L2/G2"):
		if w.has_fact("flag:heard_reply"): book._entry(book.EVIDENCE,"Грузчики","«Третью пену пропусти!»","Порт")
		if w.recall("o067").get("heard",false): book._entry(book.EVIDENCE,"Запев","«Мыс за мысом, глаз за глазом…»","Причал")
	if w.has_fact("step:L1/P5"):
		book._entry(book.CHANGES,"Тележка","Зерно у Разносчика. "+w.data.events["L1/"+m.s.results.lev].journal,"Порт")
	if w.has_fact("step:L2/P3"):
		book._entry(book.CHANGES,"Второй корабль",{"11":"На воде подхватили запев.","12":"Второй корабль лёг на створ.","13":"За нами вышел ещё один. Без песни."}[m.s.results.song],"Плавучий маяк")
	for title in m.s.get("notes",{}):
		var note: Dictionary = m.s.notes[title]
		book._entry(book.NOTES,title,note.text,note.place)
