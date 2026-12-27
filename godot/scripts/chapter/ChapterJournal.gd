extends Control
## Книга Бесцветного. Записи собираются заново из фактов прохождения.
## Журнал не меняет игру и не использует обрезаемый список последних действий.

signal closed
signal sound(key: String)

const Document := preload("res://scripts/ui/DocumentSurface.gd")
const Type := preload("res://scripts/ui/UiTypography.gd")
const BOOK := preload("res://chapter/documents/journal.png")
const Violet := preload("res://scripts/chapter/r26/VioletJournal.gd")
const Bead := preload("res://scripts/ui/UnreadBead.gd")
const Reading := preload("res://scripts/adventure/AdventureReading.gd")

enum { TASKS, EVIDENCE, NOTES, FINISHED, LAPSED, CHANGES }
const TABS := ["Дела", "Свидетельства", "Заметки", "Завершено", "Минуло", "Перемены"]
const BLANK := [
	"На этом листе пока ни строчки.",
	"Сюда буду вклеивать оттиски и записывать чужие слова. Потом сверю одно с другим.",
	"Столько места на полях. Хватит и для рисунков.",
	"Первое дело ещё впереди.",
	"Сюда перенесу то, что уже ни к чему делать.",
	"Интересно, что я увижу, когда пройду той же дорогой ещё раз?",
]
const HEADINGS := {
	"ferry": "Паром на том берегу", "lev": "Мешок зерна", "song": "Последняя песня",
	"camp": "Белый флаг", "court": "Пустой трон", "river": "Верхняя дверь",
	"war": "Два дома", "cat": "Собор без свода", "line": "Последняя линия",
}
const PENDING := {
	"ferry": "Мы с Рахном на этом берегу. Паром на том. У колеса мы уже вдвоём, а сдвинуть его всё равно не можем.",
	"lev": "В лавке полно пурпура, на складе зерно до крыши. А за один мешок расплатиться нечем. Куда делись монеты купца?",
	"song": "Старый кормчий берёт первую строку и умолкает. На лодке ждут продолжения. Сколько ещё человек помнят хоть по строчке?",
	"camp": "Рахн опять хочет на ту сторону. Теперь там город за стеной, а за Рахном идёт целый отряд. Кто передаст его условия?",
	"court": "На столе лежит дело. Все, у кого оно побывало, ждут последнего слова. А кресло перед столом пустует.",
	"river": "У мастерской две двери, одна над другой. Вода уже у нижней. Если она поднимется ещё, что станет с мастерской?",
	"war": "У каждого дома свой рассказ о старой переправе. Двор один. А если послушать обе стороны, выходит, будто переправ было две.",
	"cat": "На лесах уже потемнело дерево. Колотый камень всё ещё падает из-под арки. Как понять, какой свод здесь выдержат опоры?",
	"line": "Я узнал Рахна. Он ведёт Красных прямо к рубежу. Между ним и нами ещё люди. Как остановить наступление?",
}
const RESOLVED := {
	"03": "Зажёг оба окна. Тормоз отпустил, и пустой паром сам пошёл к нашему причалу.",
	"04": "Приподнял собачку. Рахн подставил упор и взялся за колесо. Дальше он вёл паром сам.",
	"05": "Сказал Рахну, что дальше пойду один. Тут уж и ему надоел паром. Мы обошли гавань пешком.",
	"07": "Достал серебро из пасти Левиафана и вернул его купцу. Он сразу принялся считать.",
	"08": "Сверил складскую меру с гирькой купца. За зерно мы условились отдать пурпур по весу.",
	"09": "Показал купцу пустую графу в книге. Он вписал туда имя и выдал расписку на долю. Серебро осталось в Левиафане.",
	"11": "Передал кормчим все три строки. После старика вступили грузчики. С этой песней мы и отчалили.",
	"12": "Показал кормчим, как расходятся зарубки, когда лодку начинает сносить. Договорились держать курс по створу.",
	"13": "Отдал швартов. Вышли без песни. За румпель встал я.",
	"14": "Передал письмо через лоток и попросил прочесть его у ворот вслух. Решили огласить всё соглашение.",
	"15": "Показал защитникам верхнюю дорогу и передал письмо. Для отряда и для тех, кто идёт на рынок, договорились о разных проходах.",
	"16": "Вернул письмо Рахну. Печать ещё цела. Он сам повёз условия под белым флагом.",
	"17": "На новой аудиенции передал дело и печать преемнику. Взял его распоряжение для караула.",
	"18": "Вернул дело чиновникам. Там же оставил печать. Из канцелярии вышел с распоряжением для караула.",
	"19": "Усадили покойного на трон. Писец подождал, сколько полагается, и вынес мне распоряжение.",
	"24": "Перевёл воду из старого русла в новые каналы. Открыл нижний отвод к колесу.",
	"25": "Выставил затворы по старой отметке. Подвёл под них тяжёлые опоры.",
	"26": "Дал полный ход. Все затворы открыты, вода пошла в город.",
	"28": "Составил один рассказ о двух настилах. Показал его обеим семьям.",
	"29": "Вместо рассказа оставил оттиски двух клейм и приписал, где нашёл накладку. Кто начал войну, я не знаю.",
	"30": "Обе реликвии лежали передо мной. Разбил их Ковырялкой.",
	"31": "Совместил на мерке два профиля. Подвели новую опору и замкнули высокий свод.",
	"32": "Проверил пролёт по мерке. Уложили свод на нижний ряд опор.",
	"33": "Сняли последнее крепление с лесов. Объявили работу законченной. Над головой осталось небо.",
	"21": "Выставил рейку и закрепил тягу на той же высоте. Оба поста подали общий сигнал.",
	"22": "Подал знак снизу. Дождался, пока всех пересчитают, и опустил створы между откосами.",
	"23": "Прошёл полный круг. За последним маяком ударил финишный брус.",
}
const PER_PAGE := 6
const INK := Color("382620")
const RUBRIC := Color("842d23")
const MUTED := Color("765741")
const GOLD := Color("e6b459")
const TAB_COLORS := ["86362d", "285654", "414d73", "455732", "694132", "5f3556"]
# The printed pages occupy x=7–49% and x=51–93% of this spread.
const SPREAD := Rect2(80, 60, 1120, 630)
const CLOSE := Document.CLOSE
const PREV := Rect2(170, 576, 74, 47)
const NEXT := Rect2(521, 576, 74, 47)
const PREV_LEAF := Rect2(685, 576, 74, 47)
const NEXT_LEAF := Rect2(1036, 576, 74, 47)
const PAGE_WIDTH := 425
const TITLE_Y := 211
const TITLE_STEP := 35
const LAST_LINE := 555
const FIGURE_BOTTOM := 557
const ROW_WIDTH := 398

var sections: Array = []
var reading: Reading
var _labels := TABS
var _violet := false
var section := TASKS
var selected := 0
var _hover := ""
var _item_art := {}
var _image: Texture2D
var _roman := Type.face()
var _italic := Type.face(400, true)
var _bold := Type.face(700)
var _title: Array[String] = []
var _leaves: Array[Array] = []
var _leaf := 0


func _ready() -> void:
	hide()
	name = "ChapterJournal"
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 1100
	process_mode = Node.PROCESS_MODE_ALWAYS
	Document.Surface.watch(self, queue_redraw)
	get_viewport().size_changed.connect(_fit_window)
	_fit_window()
	Document.mount_close(self, _close)
	_item_art = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/art.json")).items


func _fit_window() -> void:
	size = get_viewport_rect().size
	queue_redraw()


func _close() -> void:
	hide()
	sound.emit("book")
	closed.emit()


func open_book(model: RefCounted) -> void:
	_violet = model.s.get("r26",false)
	_labels = Violet.TABS if _violet else TABS
	sections.clear()
	for label in _labels: sections.append([])
	if _violet and not model.has("Журнал"):
		hide()
		return
	if model.has("Журнал"):
		_collect(model)
	_hover = ""
	show()
	_select(TASKS, 0)


func _entry(tab: int, title: String, text: String, place: String, art := "") -> void:
	sections[tab].append({"title": title, "text": text, "place": place, "art": art})


func _collect(m: RefCounted) -> void:
	if _violet:
		sections = Violet.entries(m)
		return
	var s: Dictionary = m.s
	var rooms: Dictionary = m.data.rooms
	var result: Dictionary = s.results
	var errand := "Доставить карту Астарима Пеме Норбу в Таши-Ло."
	if "exit" in s.seen:
		errand += "\n\nПроверил у фонаря. Дорогу я нашёл. Карта всё ещё у меня."
	elif "ferry-journal" in s.spoken:
		errand += "\n\nРахн дал мне этот Журнал. Сказал записывать, кому чего обещал. И кто чего обещал мне."
	else:
		errand += "\n\nЗаписал имя на первом листе. Пусть всегда будет под рукой."
	_entry(TASKS, "Поручение Астарима", errand, "Таши-Ло", "Журнал")
	for id in HEADINGS:
		if not result.has(id) and _knows_task(m, id):
			var body: String = PENDING[id]
			if id == "line" and m.did("race_start"):
				body = "Стартовый флажок упал. Гонку отменили, а я всё-таки выхожу на круг. Крон с Рыцарем остались на рубеже."
			if id == "camp" and m.has("Запечатанное письмо"):
				body += "\n\nПисьмо у меня. Печать цела."
			_entry(TASKS, HEADINGS[id], body, rooms[id].name, "Запечатанное письмо" if id == "camp" and m.has("Запечатанное письмо") else "")
	for number in result.values():
		var goal: Dictionary = m.data.goals[number]
		_entry(FINISHED, HEADINGS[goal.start], RESOLVED[number], rooms[goal.start].name)
	for number in s.witnessed:
		var goal: Dictionary = m.data.goals[number]
		if result.get(goal.start) == number:
			_entry(CHANGES, HEADINGS[goal.start], goal.effect, rooms[goal.witness].name)
	if result.get("song") == "13" and not m.did("landed"):
		_entry(TASKS, "Среди гряд", "В стороне от корабля тянется белая полоса. У самого борта пену несёт поперёк курса.", "В море")
	elif result.get("song") == "13":
		_entry(FINISHED, "Среди гряд", "Поймал просвет между камнями. К тому времени, как причалили, у меня уже гудели руки.", "В море")
	if "siege" in s.seen:
		if "town" in s.seen:
			_entry(FINISHED, "Мосток", "На другом конце настила уже слышно, как в городе переговариваются люди.", "У городской стены")
		else:
			_entry(TASKS, "Мосток", "До города всего несколько шагов. А между мной и городом разрыв в настиле.", "У городской стены")
	if "varn" in s.seen:
		if m.did("varnWon"):
			_entry(FINISHED, "Варн", "В камере стихло. Постоял у светового колодца, пока не перестало звенеть в ушах.", "Подземелье Варна")
		else:
			_entry(TASKS, "Варн", "За перегородкой Варн. Я всё ещё помню его за общим столом.", "У светового колодца")
	if "fight" in s.seen:
		if "return" in s.seen:
			_entry(FINISHED, "Дорога к морю", "Крон пропустил меня между камнями и задержал Рыцаря. У поворота я снова услышал его шаги.", "За рубежом")
		else:
			_entry(TASKS, "Дорога к морю", "Рыцарь требует отдать Ковырялку. У него за спиной камни, за камнями дорога. Крон ещё на площадке.", "За рубежом")
	_evidence(m)
	_observations(m)
	_lapsed(m)


func _knows_task(m: RefCounted, id: String) -> bool:
	var s: Dictionary = m.s
	if id not in s.seen: return false
	# Вид с порога не раскрывает чужого рассказа.
	match id:
		"song": return m.did("song.01") or "song-seats" in s.spoken
		"lev": return m.did("lev.01") or "lev-intro" in s.spoken or "lev.04" in s.saw
		"war": return m.did("war.01") or "B08" in s.spoken
		"line": return "B21" in s.spoken or m.did("line.01") or m.did("race_start")
		"camp": return "flag-reunion" in s.spoken or m.did("camp.01") or m.taken("Запечатанное письмо")
	return true


func _evidence(m: RefCounted) -> void:
	var song := PackedStringArray()
	if m.did("song.01"): song.append("«Мыс за мысом, глаз за глазом…»")
	if m.did("port.03"): song.append("«Третью пену пропусти».")
	if m.did("song.07"): song.append("«Ветер в щёку, вёсла в воду».")
	if not song.is_empty():
		_entry(EVIDENCE, "Строки песни", "\n\n".join(song), "Гавань")
	if m.did("lev.05"):
		_entry(EVIDENCE, "Из книги купца", "В книге есть сумма за проглоченный груз. Графа рядом с ней осталась пустой.", "Лавка купца")
	if m.did("weigh"):
		_entry(EVIDENCE, "Гирька с ладьёй", "Складское коромысло проверено гирькой купца. На донышке у неё маленькая ладья.", "Складская пристань", "Гирька с ладьёй")
	if m.did("float"):
		_entry(EVIDENCE, "Боковое течение", "Третья гряда пены тянет пробку в сторону. С берега кажется, что вода идёт прямо.", "Гавань", "Пробковый поплавок")
	if m.did("stores.04"):
		_entry(EVIDENCE, "Створ у склада", "Присел у зарубки. С этой высоты ближний мыс как раз закрывает дальний.", "Складская пристань")
	if m.taken("Печать"):
		_entry(EVIDENCE, "Край печати", "На ободке печати скол. На воске от него остаётся разрыв.", "У трона", "Печать")
	if m.did("gauge"):
		_entry(EVIDENCE, "Метка на штоке", "Латунный язычок зацепился за зубец. Вода опустится, а он там и останется.", "Мастерская у реки", "Латунный язычок")
	if m.taken("Бронзовая накладка"):
		_entry(EVIDENCE, "Два знака на бронзе", "Птица и цветок. Оба клейма на одном куске бронзы. Срисовал их рядом, как нашёл.", "Старая переправа", "Бронзовая накладка")
	if m.taken("Слепок второго клейма"):
		var detail := "Тонкий край с зарубкой лежит в пазу футляра." if m.did("case") else "За самый край страшно браться. Воск ещё мягкий."
		_entry(EVIDENCE, "Оттиск на воске", "Цветок отпечатался целиком. " + detail, "Старая переправа", "Слепок второго клейма")
	if m.did("arch"):
		_entry(EVIDENCE, "Скол на арке", "Приложил к сколу мерку каменщика. Изгиб совпал с профилем обломка.", "На лесах", "Мерка")
	if "B26" in m.s.spoken:
		_entry(EVIDENCE, "Две выемки", "У самого конца Ковырялки выемка. На другом конце такая же, только мельче. Рыцарь назвал её Стальной Поперечиной Креста Аннигиляции.", "За рубежом")
	for pair in m.data.pairs:
		if pair.a + "|" + pair.b in m.s.mixes:
			_entry(EVIDENCE, pair.a + " и " + pair.b.to_lower(), pair.effect, "Сверка", pair.b)


func _observations(m: RefCounted) -> void:
	var heard: Array = m.s.spoken
	if "ferry" in m.s.seen:
		_entry(NOTES, "Одно окно темно", "Один огонь виден издалека. Во втором окне темно. Рахн навалился на рукоять всем весом, а колесо стоит.", "Переправа")
	if m.s.talk > 0 and not m.s.results.has("ferry"):
		_entry(NOTES, "В обход гавани", "Рахн говорит, дорога идёт вокруг всей гавани. Долго, зато ногами.", "Переправа")
	if "vh-table" in heard:
		_entry(NOTES, "За общим столом", "Варн посадил меня на сухое место. Ирвель успел пересчитать все мои приборы. Крон первым спросил об Астариме.", "У Шлемоголовых")
	if "vh-table/0" in heard:
		_entry(NOTES, "За городом", "Крон сказал спросить Тиу. Только сперва сказать, что мы с Кроном знакомы.", "У Шлемоголовых")
	if "vh-cron/0" in heard:
		_entry(NOTES, "Если потеряюсь", "Крон велел ждать там, где он в последний раз меня видел. Обещал вернуться.", "У верстака")
	if "vh-varn/0" in heard:
		_entry(NOTES, "Уговор с Варном", "Два раза. Мы с Варном условились, что я постучу два раза.", "За общим столом")
	if "vh-irvel/1" in heard:
		_entry(NOTES, "Две борозды", "Ирвель заглянул за верстак. Обе борозды уходят под крышку. Он оставил там на ночь три Фиолетовых и так ничего и не добился.", "У Шлемоголовых")
	if "B17" in heard or "after/B19/0" in heard:
		var last := "Попросил Тиу закрыть и вторую." if "after/B19/0" in heard else "Между этими записями его хоронили."
		_entry(NOTES, "Две строки", "Варн дважды вписан в книгу Тиу. " + last, "У Тиу")
	if m.did("latch"):
		_entry(NOTES, "Рисунок под крышкой", "Две вспышки подряд. Наверху два фиолетовых огня, под ними фиолетовый и синий.", "Внутренний проход")
	if m.did("mirror"):
		var reflection := "За перегородкой теперь никого." if m.did("varnWon") else "За перегородкой показался Варн."
		_entry(NOTES, "У светового колодца", "Повернул стекло целым краем вверх. " + reflection, "Смотровой люк", "Треснувший отражатель")
	for id in m.s.saw:
		var room: Dictionary = m.data.rooms.get(id.get_slice(".", 0), {})
		for x in room.get("items", []):
			if x.id == id and x.group == "2.1":
				_entry(NOTES, x.name, x.look, room.name)
	for item in m.s.collected:
		if item.begins_with("Вставка"):
			_entry(NOTES, item, m.data.inventory[item].keep, "На полях Чертежа", item)


func _lapsed(m: RefCounted) -> void:
	var s: Dictionary = m.s
	var r: Dictionary = s.results
	if r.has("ferry") and r.ferry != "05" and s.talk > 0:
		_entry(LAPSED, "В обход гавани", "Рахн оказался прав. Пешком было бы куда дольше. Мы всё-таки переправились.", "Переправа")
	if r.get("ferry") == "05":
		_entry(LAPSED, "У воротка", "Оставили ворот как есть. Обратно за паромом уже не пойдём.", "Переправа")
	if r.has("lev") and r.lev != "08" and m.did("weigh"):
		_entry(LAPSED, "Обмен пурпура", "Вес я проверил, да отдавать товар за зерно уже не придётся.", "Лавка купца")
	if r.get("lev") == "09" and "treasure" in s.seen:
		_entry(LAPSED, "Проглоченный груз", "На мою долю есть расписка. Поднимать монеты из пасти незачем.", "У Левиафана")
	if r.get("song") == "13" and (m.did("song.01") or m.did("port.03") or m.did("song.07")):
		_entry(LAPSED, "Спеть на отходе", "Причал уже позади. Что успел услышать, оставлю в Журнале.", "Гавань")
	if r.get("camp") == "16" and "gates" in s.seen:
		_entry(LAPSED, "У прорези", "Мне уже не передавать письмо. Рахн повёз его сам.", "Городские ворота")
	if r.get("war") == "30" and m.did("war.01"):
		_entry(LAPSED, "Сверка реликвий", "Остались осколки. Положить перед домами обе вещи, как они были, теперь нельзя.", "Во дворе")
	if r.get("cat") == "33" and m.taken("Мерка"):
		_entry(LAPSED, "Мерка для свода", "Леса сняты. Больше не придётся таскать наверх мерку каменщика.", "У собора")
	if m.did("race_start") and "battle" in s.seen:
		_entry(LAPSED, "На постах", "Я ушёл на трассу. Рубеж остался на Кроне и Рыцаре.", "Рубеж")


func _entry_for_page() -> Dictionary:
	if sections[section].is_empty():
		return {"title": _labels[section], "text": BLANK[0] if _violet else BLANK[section], "place": "", "art": ""}
	return sections[section][selected]


func _select(tab: int, index: int) -> void:
	section = tab
	selected = clampi(index, 0, maxi(0, sections[section].size() - 1))
	var entry := _entry_for_page()
	if reading and _violet: reading.view_entry(section,entry)
	var path: String = _item_art.get(entry.art, "")
	_image = null if path.is_empty() else load(path) as Texture2D
	if _violet:
		var key = preload("res://scripts/chapter/r26/Keepsakes.gd").LABEL.find_key(entry.art)
		if key != null: _image = preload("res://scripts/chapter/r26/KeepsakePage.gd").texture(key)
	_title = _wrap(entry.title, _bold, 28, PAGE_WIDTH)
	_leaf = 0
	_leaves.clear()
	var lines: Array[String] = []
	var y := _body_y()
	for line in _wrap(entry.text, _roman, 22, PAGE_WIDTH):
		if y > _last_line(_leaves.size()) and not lines.is_empty():
			_leaves.append(lines)
			lines = []
			y = _body_y()
		if line.is_empty() and lines.is_empty():
			continue
		lines.append(line)
		y += _step(line)
	_leaves.append(lines)
	queue_redraw()


func _body_y() -> int:
	return TITLE_Y + TITLE_STEP * _title.size() + 10


func _last_line(leaf: int) -> int:
	# Leave the illustration on the first leaf, even in a long entry.
	return LAST_LINE - 92 if leaf == 0 and _image else LAST_LINE


func _step(line: String) -> int:
	return 15 if line.is_empty() else 31


func _tab_rect(i: int) -> Rect2:
	var y := 11 if i == section else 23
	if _violet:
		return Rect2(156 + i * 156, y, 145, 70 - y)
	return Rect2(158 + i * 162, y, 154, 70 - y)


func _row_rect(i: int) -> Rect2:
	if _violet and section==Violet.PATHS:
		return Rect2(168, 200 + i * 122, 429, 111)
	return Rect2(168, 197 + i * 61, 429, 55)


func _first() -> int:
	return selected - selected % PER_PAGE


func _target(p: Vector2) -> String:
	for i in _labels.size():
		if _tab_rect(i).has_point(p):
			return "tab/" + str(i)
	var count: int = sections[section].size()
	for i in mini(PER_PAGE, count - _first()):
		if _row_rect(i).has_point(p):
			return "row/" + str(_first() + i)
	if _first() > 0 and PREV.has_point(p):
		return "prev"
	if _first() + PER_PAGE < count and NEXT.has_point(p):
		return "next"
	if _leaf > 0 and PREV_LEAF.has_point(p):
		return "prev_leaf"
	if _leaf + 1 < _leaves.size() and NEXT_LEAF.has_point(p):
		return "next_leaf"
	return ""


func _change(tab: int, index: int) -> void:
	var old := selected
	var previous := section
	if _violet and tab==Violet.PATHS and previous!=tab:
		var rows: Array = sections[tab]
		for i in rows.size():
			if rows[i].score > rows[index].score: index = i
	_select(tab, index)
	if old != selected or previous != section:
		sound.emit("book" if previous != section or old - old % PER_PAGE != _first() else "button")


func _turn(direction: int, by_page := false) -> void:
	var to := _leaf + direction
	if to >= 0 and to < _leaves.size():
		_leaf = to
		sound.emit("book")
		queue_redraw()
		return
	var index := _first() + direction * PER_PAGE if by_page else selected + direction
	if index >= 0 and index < sections[section].size():
		_change(section, index)
		if direction < 0 and not by_page:
			_leaf = _leaves.size() - 1


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_LEFT: _change(posmod(section - 1, _labels.size()), 0)
		KEY_RIGHT: _change((section + 1) % _labels.size(), 0)
		KEY_TAB: _change(posmod(section + (-1 if event.shift_pressed else 1), _labels.size()), 0)
		KEY_UP: _turn(-1)
		KEY_DOWN: _turn(1)
		KEY_PAGEUP: _turn(-1, true)
		KEY_PAGEDOWN: _turn(1, true)
		KEY_HOME: _change(section, 0)
		KEY_END: _change(section, sections[section].size() - 1)
		_: return
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouse:
		return
	var hit := _target(event.position)
	if hit != _hover:
		_hover = hit
		mouse_default_cursor_shape = CURSOR_ARROW if hit.is_empty() else CURSOR_POINTING_HAND
		queue_redraw()
	if not event is InputEventMouseButton or not event.pressed:
		return
	accept_event()
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP: _turn(-1)
		MOUSE_BUTTON_WHEEL_DOWN: _turn(1)
		MOUSE_BUTTON_RIGHT: _close()
		MOUSE_BUTTON_LEFT:
			match hit.get_slice("/", 0):
				"tab": _change(int(hit.get_slice("/", 1)), 0)
				"row": _change(section, int(hit.get_slice("/", 1)))
				"prev": _change(section, _first() - PER_PAGE)
				"next": _change(section, _first() + PER_PAGE)
				"prev_leaf": _turn(-1)
				"next_leaf": _turn(1)


func _wrap(value: String, font: Font, px: int, width: float) -> Array[String]:
	var lines: Array[String] = []
	for paragraph in value.split("\n"):
		var line := ""
		for word in paragraph.split(" ", false):
			var combined := word if line.is_empty() else line + " " + word
			if not line.is_empty() and font.get_string_size(combined, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
				lines.append(line)
				line = word
			else:
				line = combined
			# Keep unusually long names legible without shrinking a whole page.
			while line.length() > 1 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
				var count := 1
				while count < line.length() and font.get_string_size(line.left(count + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width:
					count += 1
				lines.append(line.left(count))
				line = line.substr(count)
		lines.append(line)
	return lines


func _text(value: String, pos: Vector2, width: float, font: Font, px: int, ink: Color, centered := false) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	while px > 15 and font.get_string_size(value, align, -1, px).x > width:
		px -= 1
	draw_string(font, pos, value, align, width, px, ink)


func _box(rect: Rect2, color: Color, radius: int) -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = color
	frame.set_corner_radius_all(radius)
	draw_style_box(frame, rect)


func _diamond(p: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		p + Vector2.UP * r, p + Vector2.RIGHT * r, p + Vector2.DOWN * r, p + Vector2.LEFT * r,
	]), color)


func _rule(x: int, y: int, width: int) -> void:
	var p := Vector2(x, y)
	draw_line(p, p + Vector2(width, 0), Color("9b784b"), 1.0, true)
	_diamond(p, 3.5, MUTED)
	_diamond(p + Vector2(width, 0), 3.5, MUTED)


func _tabs() -> void:
	# Leave the lower end of each fabric tab behind the book cover.
	for i in _labels.size():
		var tab := _tab_rect(i)
		var tint := Color(TAB_COLORS[i])
		var active := i == section
		if _hover == "tab/" + str(i):
			tint = tint.lightened(.11)
		var cloth := Rect2(tab.position, tab.size + Vector2(0, 12))
		_box(Rect2(cloth.position + Vector2(2, 4), cloth.size).grow(2), Color("140b0980"), 7)
		_box(cloth.grow(1), Color("341c15"), 6)
		_box(cloth, tint, 5)
		var strip := cloth.grow(-3)
		var weave := Document.Surface.TEXTURES.tyre
		draw_texture_rect_region(weave, strip, Rect2(Vector2(205 + i * 202, 410), strip.size), Color(1,1,1,.21))
		var seam := tab.position + Vector2(6, 6)
		draw_dashed_line(seam, seam + Vector2(tab.size.x - 12, 0), GOLD if active else Color("f4d39680"), 1.0, 3.0)
		_text(_labels[i], tab.position + Vector2(5, 33), tab.size.x - 10, _bold if active else _roman, 19, Color("fff3d4"), true)
		if active:
			_diamond(tab.position + Vector2(tab.size.x*.5, 47), 5, GOLD)
		if reading and _violet and sections[i].any(func(e): return reading.unread_entry(i,e)):
			Bead.paint(self,tab.position+Vector2(tab.size.x-13,15))


func _index() -> void:
	var entries: Array = sections[section]
	_text("Журнал", Vector2(170, 161), 216, _italic, 41, RUBRIC)
	_text("Бесцветный", Vector2(420, 160), 175, _italic, 22, MUTED, true)
	_rule(170, 184, PAGE_WIDTH)
	if _violet and section==Violet.PATHS:
		Violet.draw_scores(self,entries)
		if reading:
			for i in entries.size():
				if reading.unread_entry(section,entries[i]):
					Bead.paint(self,_row_rect(i).position+Vector2(12,56))
		return
	for i in PER_PAGE:
		var row := _row_rect(i)
		var idx := _first() + i
		draw_line(row.position + Vector2(4, 57), row.end + Vector2(-4, 2), Color("98704052"), 1)
		if idx >= entries.size():
			continue
		var picked := idx == selected
		if picked or _hover == "row/" + str(idx):
			_box(row, Color("ae652a22") if picked else Color("aa774c1d"), 4)
		if reading and _violet and reading.unread_entry(section,entries[idx]):
			Bead.paint(self,row.position+Vector2(12,27))
		elif entries[idx].get("closed",false):
			var check := row.position + Vector2(11,28)
			draw_line(check+Vector2(-6,0),check+Vector2(-1,5),MUTED,2.4,true)
			draw_line(check+Vector2(-1,5),check+Vector2(7,-7),MUTED,2.4,true)
		elif picked:
			_diamond(row.position + Vector2(12, 27), 6, RUBRIC)
		var font := _bold if picked else _roman
		var lines := _wrap(entries[idx].title, font, 21, ROW_WIDTH)
		for j in lines.size():
			var offset := 34 if lines.size() == 1 else 22 + j * 23
			_text(lines[j], row.position + Vector2(26, offset), ROW_WIDTH, font, 21, RUBRIC if picked else INK)
	if entries.is_empty():
		_text("Чистый лист", Vector2(170, 230), PAGE_WIDTH, _italic, 22, MUTED, true)
	_folio(PREV, NEXT, 1 + floori(selected / float(PER_PAGE)), ceili(entries.size() / float(PER_PAGE)), _labels[section])
	if reading and _violet and entries.size()>PER_PAGE:
		# An unread mark on the active tab may point beyond the current leaf.
		var before := entries.slice(0,_first())
		var after := entries.slice(_first()+PER_PAGE)
		if before.any(func(e): return reading.unread_entry(section,e)):
			Bead.paint(self,PREV.get_center()+Vector2(-30,0))
		if after.any(func(e): return reading.unread_entry(section,e)):
			Bead.paint(self,NEXT.get_center()+Vector2(30,0))


func _folio(prev: Rect2, next: Rect2, page: int, total: int, caption: String) -> void:
	var suffix := "" if prev == PREV else "_leaf"
	var number := "%d   /   %d" % [page, total] if total > 1 else caption
	_text(number, Vector2(prev.position.x, 606), PAGE_WIDTH, _italic, 19, MUTED, true)
	for direction in [-1, 1]:
		if (direction < 0 and page <= 1) or (direction > 0 and page >= total):
			continue
		var rect := prev if direction < 0 else next
		var middle := rect.get_center()
		if _hover == ("prev" if direction < 0 else "next") + suffix:
			_box(rect, Color("a25b3725"), 6)
		var tip := middle + Vector2(direction * 16, 0)
		draw_line(middle - Vector2(direction * 16, 0), tip, RUBRIC, 2.5, true)
		for sign_y in [-1, 1]:
			draw_line(tip, tip + Vector2(-direction * 10, sign_y * 8), RUBRIC, 2.5, true)


func _figure_rect() -> Rect2:
	if _leaf != 0 or _image == null:
		return Rect2()
	var y := _body_y()
	for line in _leaves[0]:
		y += _step(line)
	var limit := mini(148, FIGURE_BOTTOM - y)
	var extent := _image.get_size()
	extent *= limit / maxf(extent.x, extent.y)
	return Rect2(Vector2(897.5 - extent.x * .5, FIGURE_BOTTOM - extent.y), extent)


func _page() -> void:
	var entry := _entry_for_page()
	_text(entry.place, Vector2(685, 151), PAGE_WIDTH, _italic, 20, MUTED)
	_rule(685, 168, PAGE_WIDTH)
	for i in _title.size():
		_text(_title[i], Vector2(685, TITLE_Y + i * TITLE_STEP), PAGE_WIDTH, _bold, 28, RUBRIC)
	var y := _body_y()
	for line in _leaves[_leaf]:
		_text(line, Vector2(685, y), PAGE_WIDTH, _roman, 22, INK)
		y += _step(line)
	if _leaf == 0 and _image:
		draw_texture_rect(_image, _figure_rect(), false)
	_rule(685, 571, PAGE_WIDTH)
	_folio(PREV_LEAF, NEXT_LEAF, _leaf + 1, _leaves.size(), "")


func _draw() -> void:
	if sections.is_empty():
		return
	var paper := Document.fitted(BOOK, SPREAD)
	Document.paint(self, Document.Surface.current(self), BOOK, paper)
	_tabs()
	draw_texture_rect(BOOK, paper, false)
	_index()
	_page()
