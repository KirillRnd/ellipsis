extends Control
## Книга Бесцветного. Записи собираются заново из фактов прохождения.
## Журнал не меняет игру и не использует обрезаемый список последних действий.

signal closed
signal sound(key: String)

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
const CLOSE := Rect2(1178, 63, 53, 53)
const PREV := Rect2(158, 571, 74, 47)
const NEXT := Rect2(521, 571, 74, 47)

var sections: Array = []
var section := TASKS
var selected := 0
var _hover := ""
var _item_art := {}
var _image: Texture2D
var _roman := SystemFont.new()
var _italic := SystemFont.new()
var _bold := SystemFont.new()


func _ready() -> void:
	hide()
	name = "ChapterJournal"
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 1100
	process_mode = Node.PROCESS_MODE_ALWAYS
	for font in [_roman, _italic, _bold]:
		font.font_names = PackedStringArray(["Georgia", "PT Serif", "DejaVu Serif", "Liberation Serif"])
	_italic.font_italic = true
	_bold.font_weight = 700
	_item_art = JSON.parse_string(FileAccess.get_file_as_string("res://chapter/art.json")).items


func open_book(model: RefCounted) -> void:
	sections = [[], [], [], [], [], []]
	if model.has("Журнал"):
		_collect(model)
	_hover = ""
	show()
	_select(TASKS, 0)


func _entry(tab: int, title: String, text: String, place: String, art := "") -> void:
	sections[tab].append({"title": title, "text": text, "place": place, "art": art})


func _collect(m: RefCounted) -> void:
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


func _select(tab: int, index: int) -> void:
	section = tab
	selected = clampi(index, 0, maxi(0, sections[section].size() - 1))
	_image = null
	if not sections[section].is_empty():
		var path: String = _item_art.get(sections[section][selected].art, "")
		if not path.is_empty():
			_image = load(path) as Texture2D
	queue_redraw()


func _tab_rect(i: int) -> Rect2:
	return Rect2(131 + i * 170, 45 if i == section else 57, 167, 61)


func _row_rect(i: int) -> Rect2:
	return Rect2(153, 213 + i * 57, 444, 54)


func _first() -> int:
	return selected - selected % PER_PAGE


func _target(p: Vector2) -> String:
	if CLOSE.has_point(p):
		return "close"
	for i in TABS.size():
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
	return ""


func _change(tab: int, index: int) -> void:
	var old := selected
	var previous := section
	_select(tab, index)
	if old != selected or previous != section:
		sound.emit("book" if previous != section or old - old % PER_PAGE != _first() else "button")


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_LEFT: _change(posmod(section - 1, TABS.size()), 0)
		KEY_RIGHT: _change((section + 1) % TABS.size(), 0)
		KEY_TAB: _change(posmod(section + (-1 if event.shift_pressed else 1), TABS.size()), 0)
		KEY_UP: _change(section, selected - 1)
		KEY_DOWN: _change(section, selected + 1)
		KEY_PAGEUP: _change(section, _first() - PER_PAGE)
		KEY_PAGEDOWN: _change(section, _first() + PER_PAGE)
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
		MOUSE_BUTTON_WHEEL_UP: _change(section, selected - 1)
		MOUSE_BUTTON_WHEEL_DOWN: _change(section, selected + 1)
		MOUSE_BUTTON_LEFT:
			match hit.get_slice("/", 0):
				"tab": _change(int(hit.get_slice("/", 1)), 0)
				"row": _change(section, int(hit.get_slice("/", 1)))
				"prev": _change(section, _first() - PER_PAGE)
				"next": _change(section, _first() + PER_PAGE)
				"close":
					hide()
					sound.emit("book")
					closed.emit()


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


func _cover() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("100f18bd"))
	var cover := Rect2(86, 93, 1108, 564)
	for i in 10:
		_box(Rect2(cover.position + Vector2(5, 11), cover.size).grow(13 - i), Color("06050911"), 25)
	_box(cover, Color("210e0a"), 19)
	_box(cover.grow(-4), Color("67291e"), 16)
	_box(cover.grow(-8), Color("985239"), 13)
	_box(cover.grow(-10), Color("62281f"), 12)
	_box(Rect2(610, 87, 60, 574), Color("3c1911"), 8)
	for i in 5:
		_box(Rect2(613, 120 + i * 121, 54, 22), Color("843f27"), 4)
	for side: int in [-1, 1]:
		for end: int in [-1, 1]:
			var a := Vector2(640 + side * 548, 375 + end * 276)
			var b := a - Vector2(side * 57, 0)
			var c := a - Vector2(0, end * 57)
			draw_colored_polygon(PackedVector2Array([a, b, c]), Color("a96c2d"))
			draw_line(b, c, GOLD, 2, true)
			for offset: Vector2 in [Vector2(12, 12), Vector2(34, 8), Vector2(8, 34)]:
				var nail := a - offset * Vector2(side, end)
				draw_circle(nail, 4, INK, true, -1, true)
				draw_circle(nail + Vector2(-1, -1), 2.7, GOLD, true, -1, true)


func _leaves() -> void:
	for side: int in [-1, 1]:
		var left := side < 0
		# Лёгкий изгиб стопки листов возле корешка.
		for k in range(7, -1, -1):
			var edge := 640 + side * (516 + k)
			var fold := 640 + side * 2
			var top := 111 + k
			var base := 620 + k * 2
			var corners := PackedVector2Array([
				Vector2(fold, top + 8), Vector2(640 + side * 44, top - 4),
				Vector2(640 + side * 132, top - 8), Vector2(edge, top),
				Vector2(edge, base + 5), Vector2(640 + side * 138, base),
				Vector2(640 + side * 50, base + 2), Vector2(fold, base + 14),
			])
			var paper := Color("f6e8c6") if left else Color("f9edcf")
			if k > 0:
				paper = Color("b18c5a") if k % 2 else Color("e6c894")
			draw_colored_polygon(corners, paper)
			draw_polyline(corners, Color("8b633d9b"), 1, true)
		for j in 35:
			var a := pow(1.0 - j / 35.0, 2)
			draw_line(Vector2(640 + side * (j + 2), 119 - j * .28), Vector2(640 + side * (j + 2), 634 - j * .29), Color(.22, .1, .02, a * .36), 1.2)
			draw_line(Vector2(640 + side * (516 - j), 111), Vector2(640 + side * (516 - j), 625), Color(.54, .33, .13, a * .13), 1.2)
		for y in range(120, 616, 28):
			draw_line(Vector2(640 + side * 44, y), Vector2(640 + side * 494, y), Color("a6894d10"), 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 389
	for _i in 2200:
		var p := Vector2(rng.randf_range(126, 1154), rng.randf_range(120, 618))
		draw_line(p, p + Vector2(rng.randf_range(.8, 2.2), .4), Color(.35, .19, .06, rng.randf_range(.025, .09)), 1)
	for i in 5:
		var pos := Vector2(640, 155 + 103 * i)
		for j in [-1, 1]:
			draw_circle(pos + Vector2(j * 9, j * 2), 2.5, INK)
		draw_line(pos - Vector2(9, 2), pos + Vector2(9, 2), Color("eed2a0"), 2, true)


func _tabs() -> void:
	for i in TABS.size():
		var tab := _tab_rect(i)
		var tint := Color(TAB_COLORS[i])
		var active := i == section
		if _hover == "tab/" + str(i):
			tint = tint.lightened(.12)
		_box(tab.grow(1), Color("341c15"), 8)
		_box(tab, tint, 7)
		draw_line(tab.position + Vector2(7, 5), tab.position + Vector2(tab.size.x - 7, 5), GOLD if active else Color("e7ba7659"), 1)
		_text(TABS[i], tab.position + Vector2(5, 33), tab.size.x - 10, _bold if active else _roman, 19, Color("fff3d4"), true)
		if active:
			_diamond(tab.position + Vector2(83, 48), 5, GOLD)
	var center := CLOSE.get_center()
	draw_circle(center, 27, Color("30160f"), true, -1.0, true)
	draw_circle(center, 24, GOLD, true, -1.0, true)
	draw_circle(center, 22, Color("a0462c") if _hover == "close" else Color("62281f"), true, -1.0, true)
	for side in [-1, 1]:
		var vector := Vector2(9, 9 * side)
		draw_line(center - vector, center + vector, Color("fff0ca"), 3, true)


func _index() -> void:
	var entries: Array = sections[section]
	_text("Журнал", Vector2(162, 167), 224, _italic, 41, RUBRIC)
	_text("Бесцветный", Vector2(425, 166), 159, _italic, 22, MUTED, true)
	_rule(162, 191, 425)
	for i in PER_PAGE:
		var row := _row_rect(i)
		var idx := _first() + i
		draw_line(row.position + Vector2(6, 55), row.end + Vector2(-9, 1), Color("a180504b"), 1)
		if idx >= entries.size():
			continue
		var picked := idx == selected
		if picked or _hover == "row/" + str(idx):
			_box(row, Color("ae652a2a") if picked else Color("aa774c1d"), 4)
		if picked:
			_diamond(row.position + Vector2(15, 27), 6, RUBRIC)
		var font := _bold if picked else _roman
		var lines := _wrap(entries[idx].title, font, 21, 398)
		for j in lines.size():
			var offset := 34 if lines.size() == 1 else 22 + j * 23
			_text(lines[j], row.position + Vector2(32, offset), 398, font, 21, RUBRIC if picked else INK)
	if entries.is_empty():
		_text("Чистый лист", Vector2(161, 250), 418, _italic, 22, MUTED, true)
	var pages := maxi(1, ceili(entries.size() / float(PER_PAGE)))
	var page := 1 + floori(selected / float(PER_PAGE))
	_text("%d   /   %d" % [page, pages], Vector2(262, 602), 225, _roman, 20, MUTED, true)
	for step in [-1, 1]:
		var rect := PREV if step == -1 else NEXT
		var available := page > 1 if step == -1 else page < pages
		var middle := rect.get_center()
		if available and _hover == ("prev" if step == -1 else "next"):
			_box(rect, Color("a25b3725"), 6)
		var ink := RUBRIC if available else Color("936f3d54")
		var tip := middle + Vector2(step * 16, 0)
		draw_line(middle - Vector2(step * 16, 0), tip, ink, 2.5, true)
		for sign_y in [-1, 1]:
			draw_line(tip, tip + Vector2(-step * 10, sign_y * 8), ink, 2.5, true)


func _page() -> void:
	var entries: Array = sections[section]
	var entry: Dictionary = entries[selected] if not entries.is_empty() else {
		"title": TABS[section], "text": BLANK[section], "place": "",
	}
	_text(entry.place, Vector2(686, 159), 424, _italic, 20, MUTED)
	_rule(686, 176, 425)
	var y := 223
	for line in _wrap(entry.title, _bold, 29, 425):
		_text(line, Vector2(686, y), 425, _bold, 29, RUBRIC)
		y += 36
	y += 12
	for line in _wrap(entry.text, _roman, 22, 425):
		_text(line, Vector2(686, y), 425, _roman, 22, INK)
		y += 15 if line.is_empty() else 31
	if _image != null:
		var limit := mini(156, 566 - y)
		if limit >= 52:
			var extent := _image.get_size()
			extent *= limit / maxf(extent.x, extent.y)
			draw_texture_rect(_image, Rect2(Vector2(900, 561 - limit * .5) - extent * .5, extent), false)
	_rule(686, 582, 425)
	_text(TABS[section], Vector2(686, 607), 425, _italic, 17, MUTED, true)
	draw_colored_polygon(PackedVector2Array([Vector2(1119, 625), Vector2(1156, 591), Vector2(1156, 625)]), Color("bd9764"))
	draw_colored_polygon(PackedVector2Array([Vector2(1119, 625), Vector2(1156, 591), Vector2(1124, 594)]), Color("ebd2a0"))
	draw_line(Vector2(1119, 625), Vector2(1156, 591), MUTED, 1.0, true)


func _draw() -> void:
	if sections.is_empty():
		return
	_cover()
	_tabs()
	_leaves()
	_index()
	_page()
