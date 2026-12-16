extends RefCounted
## События живут в разметке главы. В сохранение попадают только ключи
## уже прозвучавших сцен, ответов и отложенных реплик.

const LETTER := "Запечатанное письмо"
const ORDER := "Распоряжение для караула"
const WEIGHT := "Гирька с ладьёй"
const THREAD := "Выцветшая нить"
const PLATE := "Бронзовая накладка"
const WAX := "Слепок второго клейма"
const NEEDLE := "Латунный язычок"
const PEG := "Разметочный колышек"
const REPEATABLE := ["B29/0", "B29/1"]
const LEAVE := [
	"vh-table/2", "gates-parley/3", "B04/3", "B11/2", "B17/2", "B18/3", "B21/3",
	"B26/0", "B26/1", "B27/0", "B27/1", "B28/2", "B29/0"
]
# Действие уже совершено в игре. Если ответ начинался с середины фразы,
# Бесцветный сначала обращается к собеседнику.
const LEAD_IN := {
	"vh-varn/0": "А где лучше всего слышно?",
	"bench-visit/0": "Крон, у тебя есть пустая шпуля?",
	"lev-intro/1": "Можно взять гирьку?",
	"song-seats/0": "А ты что помнишь?",
	"B02/1": "Дашь этот язычок?",
	"B02/2": "Стекло из футляра куда делось?",
	"B02/3": "У водомера болтается конец цепочки.",
	"B02/4": "Мне нужны твои тиски.",
	"B04/2": "Можно мне к трубке?"
}

# Только слова Бесцветного. У вещей, устройств и проходов свои действия
# на сцене. Их реплики вызываются в contact() после успешного действия.
const ANSWERS := {
	"story03-ferry/6": "Я всё-таки пойду. Ты со мной?",
	"vh-table/0": "Крон, ты сам туда идёшь?",
	"vh-table/1": "Зачем ты идёшь за Рахном?",
	"vh-table/2": "Спасибо. Я пойду.",
	"vh-cron/0": "А если я всё-таки потеряюсь?",
	"vh-cron/1": "Астарим тебя тоже учил?",
	"vh-varn/1": "А если я не хочу слушать?",
	"vh-varn/2": "Давай потеснимся.",
	"vh-irvel/0": "А если смотреть со двора?",
	"vh-irvel/1": "За верстаком тоже посмотрел?",
	"vh-irvel/2": "Ты знал Астарима?",
	"port-first/0": "Куда повезёшь зерно?",
	"lev-goods/0": "За всё зерно отдадим пурпур. Идёт?",
	"lev-share/0": "Вон сколько места в книге. Впиши его имя рядом со своим.",
	"song-port/0": "Кто тебя так петь научил?",
	"song-seats/1": "Я у грузчиков ещё одну строчку слышал.",
	"song-seats/2": "Одолжишь поплавок?",
	"song-seats/3": "Где один мыс закрывает другой?",
	"song-chorus/0": "Я начну, а вы подхватывайте.",
	"song-course/0": "Пойдём по створу. Я со скамьи покажу.",
	"port-again/0": "Где купец?",
	"vh-irvel-again/0": "Сегодня в порту опять звенит.",
	"vh-irvel-again/1": "Ирвель, вот от этого края ещё осталось.",
	"vh-irvel-again/2": "Теперь у них торгуют долями.",
	"flag-reunion/0": "Я теперь знаю, кто ты.",
	"flag-reunion/1": "Чего ты от них хочешь?",
	"flag-reunion/2": "Почему я?",
	"gates-parley/0": "О чём вы готовы с ним говорить?",
	"gates-parley/1": "А верхняя дорога куда ведёт?",
	"gates-parley/3": "Я пока оставлю письмо у себя.",
	"gates-tray/0": "Вот письмо. Пускай его вслух прочтут, при всех.",
	"gates-tray/1": "Вот письмо. А обоз пустите поверху.",
	"siege-gallery/0": "Где железный палец?",
	"town-stop/0": "Что у тебя в свёртке?",
	"town-stop/1": "Как обойти?",
	"town-stop/2": "Что за две зарубки под крышкой?",
	"court-door/0": "Ты тоже ждёшь разрешения?",
	"court-door/1": "А кто теперь правит?",
	"court-door/2": "Кто уже разрешил пройти?",
	"court-door/3": "Почему тебя самого не посадят?",
	"court-desk/0": "У вас всегда такой след остаётся?",
	"court-desk/1": "Сановник, прими печать. Все здесь, все видят.",
	"court-desk/2": "Пусть печать останется в канцелярии.",
	"court-litter/0": "Донесите его до трона. У нас ещё одно дело.",
	"court-orum-again/0": "Вон его подпись.",
	"court-orum-again/1": "Ну как тебе подпись писца?",
	"court-orum-again/2": "Видишь печать? Всё как вчера.",
	"B01/1": "А где второй?",
	"B01/2": "Крон, ты уже уходишь?",
	"B01/3": "А мне куда?",
	"B02/0": "Давно у тебя улица упирается в реку?",
	"B04/0": "Где у вас Шлюз?",
	"B04/1": "Сколько у вас времени?",
	"B04/3": "Дверь держится.",
	"B07/1": "А до каких крюков вода доходила?",
	"B08/0": "А что за метка на подвесе?",
	"B08/1": "А вы что помните?",
	"B08/2": "Как мне обойти?",
	"B09/2": "Видите зарубку у самого края?",
	"B11/0": "Впиши оба настила. Сначала нижний, потом верхний.",
	"B11/1": "Срисуй оба клейма. Остального мы не видели.",
	"B11/2": "Я ещё похожу.",
	"B13/0": "Одолжите мерку?",
	"B13/1": "Почему не свести ниже?",
	"B13/2": "Мерка пока у меня.",
	"B16/0": "Куда он выходит?",
	"B16/1": "А чья подпись там на камне?",
	"B17/0": "Где он?",
	"B17/1": "Он всё ещё там.",
	"B17/2": "Мне сейчас на рубеж.",
	"B18/0": "Варн, слышишь меня? Ты обещал ответить.",
	"B18/1": "Ты меня помнишь?",
	"B18/3": "Подойду поближе.",
	"B21/0": "Как хотите его встретить?",
	"B21/1": "А затворы здесь зачем?",
	"B21/2": "А вы давно так дружите?",
	"B21/3": "Я ещё осмотрюсь.",
	"B25/0": "Что вы здесь ищете?",
	"B25/1": "Крон, ты как здесь проходишь?",
	"B26/0": "Покажите мне, откуда её вынули.",
	"B26/1": "Крон, он сейчас ударит?",
	"B27/0": "Ты же велел ждать, где ты меня видел.",
	"B27/1": "Я подержу заслонку.",
	"B28/0": "Дай я посмотрю.",
	"B28/1": "Я сегодня уже закрывал за одним строку.",
	"B28/2": "Пойдём. Я вижу дорогу.",
	"B29/0": "Посидим ещё немного?",
	"B29/1": "Пора. Дальше я сам."
}
const AFTER_AT := {
	"bench-visit/1": "zoom-02", "lev-mouth/2": "lev", "song-seats/3": "stores",
	"secret-back/1": "iout", "B09/2": "war", "B19/0": "hub",
	"siege-gallery/1": "zoom-04", "B02/4": "zoom-07", "town-return/0": "iout"
}
const CONTACT := {
	"vh.01": "vh-cron", "vh.03": "vh-varn", "zoom-01.02": "bench-visit",
	"secret.01": "secret-back", "secret.02": "secret-back",
	"port.03": "song-port", "zoom-02.03": "stores-scale", "song.01": "song-seats",
	"song.07": "song-seats", "zoom-04.05": "siege-gallery", "court.04": "court-litter",
	"zoom-05.03": "court-desk", "hub.01": "B01", "district.01": "B03",
	"river.01": "B04", "sluice.03": "B05", "traces.01": "B09", "war.03": "B11",
	"cat.01": "B13", "vault.01": "B14", "vault.02": "B15", "varn.01": "B18",
	"road.02": "B20", "line.01": "B21", "line.02": "B21", "line.04": "B21",
	"battle.01": "B23", "battle.04": "B23", "race.01": "B24", "race.02": "B24",
	"after.01": "B25", "recogn.01": "B26", "recogn.02": "B26",
	"fight.01": "B27", "return.01": "B28", "exit.01": "B29"
}

var model: RefCounted
var data: Dictionary
var dialogs: Dictionary
var s: Dictionary:
	get: return model.s


func _init(chapter: Dictionary, state: RefCounted) -> void:
	model = state
	data = chapter
	dialogs = data.dialogs


func heard(key: String) -> bool:
	return key in s.spoken


func mark(key: String) -> void:
	if not key.is_empty() and not heard(key):
		s.spoken.append(key)


func spoken_line(key: String, index: int, original: String) -> String:
	# Меняются только реплики, зависящие от того, что уже сделал игрок.
	match key:
		"story03-ferry/0":
			if index == 1: return "Погоди. Второе окошко даже не мигнуло."
		"vh-cron":
			if index == 6 and not model.taken("Вставка Крона"): return "Была. Я тебе её на краешке оставил."
		"bench-visit/1":
			if index == 1: return "А ползунок у тебя на сколько ушёл?"
			if index == 3: return "Ты полоску переверни. Видишь?"
		"town-stop/2":
			if index == 0: return "Два огонька у меня, два внизу. Клянусь, они у меня оба горели!"
		"lev-mouth/1":
			if not model.has("Костяная чека"): return "Теперь зубец не выскочит."
		"B08/0":
			if index == 2:
				var wax := "Воск у вас?" if model.taken("Восковая лепёшка") else "Воск вон там."
				return "Со старого спуска. Пока у нас мостки из-под ног не выдернули. " + wax + " На дереве ещё знак остался."
		"B08/1":
			if index == 3:
				var cloth := "Ткань-то вы взяли." if model.taken("Ткань с вышитым знаком") else "Ткань моя на столе."
				return cloth + " Наложите вышивку на доску. Увидите, какой стороной она раньше лежала."
		"after/B19/0":
			if index == 0 and not heard("B17"): return "Ну? Вот он у меня. Варн. И строчкой ниже опять Варн."
		"B18":
			if not model.did("mirror"):
				if index == 1: return "Тут же темно."
				if index == 2: return "А шлем у тебя белый."
		"B14":
			if model.did("plumb") and model.did("wedge"):
				if index == 1: return "Виден. До клина как раз в ладонь было."
				if index == 2: return "А теперь?"
				if index == 3: return "На месте. Руку убирай."
	return original


func _part(key: String, rows: Array) -> Array:
	return [] if rows.is_empty() or heard(key) else [{"mark": key, "lines": rows}]


func _talk(id: String, initial := false, ask := true) -> Array:
	if initial and heard(id):
		return []
	var parts := _part(id, dialogs[id].lines)
	if ask and not dialogs[id].choices.is_empty():
		parts.append({"ask": id})
	return parts


func _option(key: String) -> Dictionary:
	return dialogs[key.get_slice("/", 0)].choices[int(key.get_slice("/", 1))]


func _reply(key: String, repeat := false) -> Array:
	var c := _option(key)
	var rows: Array = c.lines.duplicate()
	if LEAD_IN.has(key): rows.push_front(["Бесцветный", LEAD_IN[key]])
	# Direct contact skips the choice that normally supplies this question.
	elif repeat and key == "port-first/0": rows.push_front(["Бесцветный", ANSWERS[key]])
	if not AFTER_AT.has(key) and not _later(c.number):
		rows.append_array(c.after)
	var parts := _part("" if repeat else key, rows)
	if repeat and not parts.is_empty(): parts[0].again = key
	return parts


func _valid_option(key: String) -> bool:
	var id := key.get_slice("/", 0)
	var number := key.get_slice("/", 1)
	return dialogs.has(id) and number.is_valid_int() and int(number) >= 0 and int(number) < dialogs[id].choices.size()


func resume(parts: Array) -> Array:
	# В сохранении только ключи. Для текущей фразы заново читаем текст из данных главы.
	var restored := []
	for part in parts:
		if not part is Dictionary: return []
		if part.has("mark"):
			var key: String = part.get("again", part.mark)
			if key.begins_with("after/"):
				var ref := key.trim_prefix("after/")
				if AFTER_AT.has(ref): restored.append_array(_part(key, _option(ref).after))
				elif data.goals.has(ref): restored.append_array(_part(key, model.choice(ref).after))
			elif dialogs.has(key): restored.append_array(_talk(key, false, false))
			elif _valid_option(key): restored.append_array(_reply(key, part.has("again") or key in REPEATABLE))
		elif dialogs.has(part.get("ask", "")):
			restored.append(part)
		elif part.has("ending"):
			restored.append(part)
	return restored


func _later(n: String) -> bool:
	# Эту часть диалога услышит игрок, когда впервые дойдёт до места последствий.
	return n in ["07", "08", "09", "11", "12", "13", "14", "15", "16",
		"21", "22", "23", "24", "25", "26", "31", "32", "33"]


func _goal_key(n: String) -> String:
	var id: String = data.goals[n].sid
	for i in range(dialogs[id].choices.size()):
		if dialogs[id].choices[i].number == n:
			return id + "/" + str(i)
	return ""


func outcome(number: String) -> Array:
	if not data.goals.has(number):
		return []
	var goal: Dictionary = data.goals[number]
	if s.results.get(goal.start) != number:
		return []
	var parts := _talk(goal.sid, false, false) + _reply(_goal_key(number))
	if number == "04":
		parts.append_array(_talk("story03-boarding"))
	return parts


func opening(room: String) -> Array:
	var parts := []
	for n in s.results.values():
		if _later(n) and data.goals[n].witness == room:
			parts.append_array(_part("after/" + n, model.choice(n).after))
	for key in AFTER_AT:
		if key in ["siege-gallery/1", "B02/4"]: continue
		if key == "lev-mouth/2" and not model.taken("Серебро"): continue
		if AFTER_AT[key] == room and heard(key):
			parts.append_array(_part("after/" + key, _option(key).after))
	match room:
		"ferry":
			if not s.results.has("ferry"):
				parts.append_array(_talk("story03-enter") + _talk("ferry-journal", false, false) + _reply("ferry-journal/0"))
		"shore":
			var n: String = s.results.get("ferry", "")
			if n in ["03", "04"]:
				parts.append_array(_talk("story03-arrive" + n))
			if not n.is_empty():
				parts.append_array(_talk("story03-farewell"))
		"vh":
			if not model.absent("vh.01"): parts.append_array(_talk("vh-table", true))
		"port":
			if not s.results.has("lev"):
				parts.append_array(_talk("port-again" if "sea" in s.cleared else "port-first", true))
		"zoom-01":
			if "camp" not in s.seen:
				parts.append_array(_talk("bench-visit", true))
		"zoom-02":
			if not s.results.has("lev"):
				parts.append_array(_talk("stores-scale", true))
		"zoom-03":
			if not model.taken("Серебро") and s.results.get("lev") != "09":
				parts.append_array(_talk("lev-mouth", true))
		"camp":
			if not s.results.has("camp"):
				parts.append_array(_talk("flag-reunion", true))
		"zoom-05":
			if not s.results.has("court"):
				parts.append_array(_talk("court-desk", true))
		"hub":
			if not model.absent("hub.01"): parts.append_array(_talk("B01", true))
		"district": parts.append_array(_talk("B03", true, false))
		"river":
			if s.results.has("river"):
				parts.append_array(_talk("B07", true))
		"varn":
			if not model.did("varnWon"):
				parts.append_array(_talk("B18", true))
			elif not model.taken("Вставка Варна"):
				parts.append_array(_talk("B19", true))
		"road":
			if "line" not in s.seen:
				parts.append_array(_talk("B20", true))
		"line":
			if not model.did("race_start") and not s.results.has("line"):
				parts.append_array(_talk("B21", true))
		"battle": parts.append_array(_talk("B23", true, false))
		"race":
			parts.append_array(outcome("23") if s.results.get("line") == "23" else _talk("B24", true, false))
		"after": parts.append_array(_talk("B25", true))
		"recogn": parts.append_array(_talk("B26", true))
		"fight":
			if _safe():
				parts.append_array(_talk("B27", true))
		"return": parts.append_array(_talk("B28", true))
		"exit": parts.append_array(_talk("B29", true))
	return parts


func _safe() -> bool:
	return model.did("rescue") and "fight" in s.cleared


func address(point: String, who: String) -> Array:
	# Several people can share one point. Use the existing lines of the
	# person addressed without applying the action on the object beside them.
	if who == "Разносчик":
		# On the quay the merchant is standing beside him. Keep the question
		# about the grain, without replaying the cart scene or asking for directions.
		if point == "stores.05": return _reply("port-first/0", true)
		var topic := "port-again" if "sea" in s.cleared else "port-first"
		if s.results.has("lev") or (heard(topic) and options(topic).is_empty()):
			return _reply("port-first/0", true)
		return _talk(topic)
	if who == "Красильщик": return _reply("port-first/1", heard("port-first/1"))
	if point == "town.04" and who == "Писец" and model.did("latch") and not s.results.has("court"):
		return _reply("town-stop/2")
	if point == "exit.01": return _talk("B29")
	return contact(point, "", "do", "")


func contact(point: String, number: String, verb: String, item: String) -> Array:
	if not number.is_empty():
		return outcome(number)
	if verb == "again":
		return []
	if model.absent(point): return []
	var look := verb == "look"
	var r: Dictionary = s.results
	match point:
		"ferry.01":
			if verb == "do" and not r.has("ferry") and s.talk in [1, 2]:
				var parts := _reply("story03-ferry/" + str(1 + int(s.talk)))
				if s.talk == 2: parts.append({"ask": "story03-ferry"})
				return parts
		"ferry.02", "ferry.03":
			if look and not r.has("ferry"):
				return _reply("story03-ferry/0" if point == "ferry.02" else "story03-ferry/1")
		"ferry.04": return []
		"vh.01", "vh.03":
			if "camp" in s.seen or look: return []
			if point == "vh.03":
				return _talk("vh-varn", false, false) + _reply("vh-varn/0") + [{"ask": "vh-varn"}]
			return _talk("vh-cron") + (_talk("vh-table") if heard("vh-cron") else [])
		"vh.02":
			if not look:
				if r.has("lev"): return _talk("vh-irvel-again")
				if not model.did("lev.01"): return _talk("vh-irvel")
		"vh.04":
			if not look and model.has("Вставка Крона") and "camp" not in s.seen: return _reply("vh-cron/2")
		"zoom-01.02", "zoom-01.04":
			if "camp" in s.seen: return []
			if item == "Шкальная полоска": return _reply("bench-visit/1")
			if not look and point == "zoom-01.02" and model.has("Пустая шпуля"): return _reply("bench-visit/0")
		"secret.01", "secret.02":
			if not model.did("slab"): return []
			if verb == "pair": return _reply("secret-back/1")
			if model.taken("Вставка из ниши"): return _reply("secret-back/2")
			return _talk("secret-back") + (_reply("secret-back/0") if "vh.06" in s.saw or heard("vh-irvel/1") else [])
		"port.02":
			if r.has("lev") or look: return []
			if model.has(THREAD): return _reply("port-first/1")
		"port.03":
			if r.has("song") or look: return []
		"lev.01", "lev.03", "lev.04", "lev.05", "lev.06":
			if r.has("lev"): return []
			if item == THREAD: return _reply("lev-intro/2")
			if point == "lev.04": return _reply("lev-intro/0")
			if look: return []
			if point == "lev.06" and model.has(WEIGHT): return _reply("lev-intro/1")
			if point == "lev.05": return _reply("lev-intro/3")
			if model.has("Серебро"): return _talk("lev-metal")
			return _talk("lev-intro")
		"stores.01", "stores.05":
			if look: return []
			var n := "08" if point == "stores.01" else "09"
			if model.need_goal(n).is_empty(): return _talk(data.goals[n].sid)
		"zoom-02.01", "zoom-02.02", "zoom-02.03":
			if r.has("lev") or look: return []
			if point == "zoom-02.01": return _reply("stores-scale/0")
			if point == "zoom-02.02": return _reply("stores-scale/4")
			if verb == "do": return _reply("stores-scale/1")
			if item == WEIGHT: return _reply("stores-scale/2")
			if item == THREAD and heard("lev-intro/2"): return _reply("stores-scale/3")
		"zoom-03.04", "zoom-03.05", "zoom-03.06":
			if model.taken("Серебро") or r.get("lev") == "09": return []
			if point == "zoom-03.04": return _reply("lev-mouth/0")
			if point == "zoom-03.05" and model.did("hold"): return _reply("lev-mouth/1")
			if point == "zoom-03.06" and model.did("shutter") and model.did("hold"): return _reply("lev-mouth/2")
		"song.01", "song.07":
			if r.has("song") or look: return []
			if point == "song.07": return _reply("song-seats/0")
		"song.02":
			if look and not r.has("song"): return _talk("song-cast-off")
		"song.03":
			if not look and not r.has("song"):
				if model.need_goal("11").is_empty(): return _talk("song-chorus")
				if model.need_goal("12").is_empty(): return _talk("song-course")
		"camp.01", "camp.02", "camp.03":
			if r.has("camp") or look: return []
			if point == "camp.02": return _reply("flag-reunion/3")
			if point == "camp.03": return _reply("flag-reunion/4")
			return _talk("flag-reunion")
		"gates.01", "gates.02", "gates.03", "gates.06":
			if r.has("camp"): return []
			if point == "gates.03": return _reply("gates-parley/2") if verb == "pair" else []
			if not model.has(LETTER): return []
			if point == "gates.01" and verb == "do": return _talk("gates-parley")
			if point == "gates.06" or item == LETTER or not look: return _talk("gates-tray")
		"zoom-04.04":
			if item == "Петля от щита": return _reply("siege-gallery/1")
		"zoom-04.06":
			if heard("siege-gallery/1") and model.has("Вставка из галереи"):
				return _part("after/siege-gallery/1", _option("siege-gallery/1").after)
		"town.04", "town.06":
			if look: return []
			if item == ORDER: return _talk("town-return") + _reply("town-return/0")
			if model.has(ORDER): return []
			if not r.has("court"): return _talk("town-stop")
		"court.01", "court.02":
			if not look: return _talk("court-orum-again" if r.has("court") else "court-door")
		"court.04", "zoom-05.03":
			if r.has("court"): return []
			return _talk(CONTACT[point])
		"hub.01":
			if "line" in s.seen: return []
		"hub.02":
			if not look: return _talk("B02")
		"hub.03":
			if model.has("Второй Синий Резонатор") and not look:
				return _reply("B01/0") + (_talk("B01") if model.blue() == 1 and "line" not in s.seen else [])
		"zoom-06.01", "zoom-06.02", "zoom-06.03":
			if verb == "take": return _reply("B02/" + str(int(point.get_slice(".", 1))))
		"zoom-06.05":
			if item == "Зубчатый сектор": return _reply("B02/4")
		"district.01", "district.04":
			if point == "district.04" and item == "Обломок синей шкалы" and r.has("river"): return _reply("B03/1")
			if verb in ["wave", "pry"]: return _reply("B03/0")
			return _talk("B03")
		"river.01", "river.06":
			if look: return []
			if r.has("river"):
				if item == "Свинцовая пломба": return _reply("B07/2")
				if point == "river.06" and model.did("gauge"): return _reply("B07/0")
				return _talk("B07")
			if item == NEEDLE: return _reply("B04/2")
		"river.02":
			if item == "Свинцовая пломба" and r.has("river"): return _reply("B07/2")
		"zoom-07.03":
			if item == "Зубчатый сектор" and heard("B02/4"):
				return _part("after/B02/4", _option("B02/4").after)
		"sluice.03":
			if not model.did("sluiceOpen") or r.has("river"): return []
		"war.01", "war.02", "war.03", "war.05":
			if r.has("war") or look: return []
			if verb == "pry" and model.did("leverWar"): return _talk("B12")
			if point == "war.03": return _talk("B11") if model.need_goal("29").is_empty() else []
			if point == "war.05": return _reply("B10/1") if item == "Щепа с краской" else []
			if item == PLATE: return _talk("B10") + _reply("B10/0")
			if item == WAX: return _talk("B10") + _reply("B10/2" if model.did("case") else "B10/3")
			if point == "war.02": return _talk("B10") if model.has(PLATE) or model.has(WAX) else []
			return _talk("B08")
		"traces.01":
			if r.has("war"): return []
			return _talk("B09")
		"zoom-08.01":
			if verb == "take" and not r.has("war"): return _reply("B09/0")
		"zoom-08.04":
			if item == "Ткань с вышитым знаком" and not r.has("war"): return _reply("B09/1")
		"cat.01", "cat.06":
			if r.has("cat"):
				if item == "Мерка" or heard("B16"): return _talk("B16")
				return []
		"vault.01", "vault.02":
			if r.has("cat"): return []
			if point == "vault.02" and not model.did("ties"): return []
		"varn.01", "varn.03":
			if model.did("varnWon"): return []
			if not look and (point == "varn.01" or model.did("light")): return _talk("B18")
		"zoom-10.03":
			if verb == "do" and heard("vh-varn/0") and not model.did("varnWon"): return _reply("B18/0")
		"varn.02":
			if not look and model.did("varnWon") and model.has("Вставка Варна"): return _talk("B19", false, false) + _reply("B19/0")
		"line.05":
			if r.has("line"): return []
			if model.did("race_start"): return _talk("B22", false, false) + _reply("B22/1")
			if look: return _talk("B22")
		"battle.01", "battle.04", "race.01", "race.02", "line.01", "line.02", "line.04", "road.02":
			if r.has("line"): return []
			if item == PEG and point == "race.01": return _reply("B24/0")
			if point == "road.02": return _talk("B20") + _reply("B20/0") + _reply("B20/1")
			if model.did("race_start") and not point.begins_with("race."): return []
		"fight.01":
			if not _safe(): return []
		"exit.01": return []
	if CONTACT.has(point) and not look:
		return _talk(CONTACT[point])
	return []


func proposals(point: String) -> Array:
	var result := []
	for n in data.goals:
		if data.goals[n].target == point and _available(_goal_key(n)):
			result.append(n)
	return result


func options(id: String) -> Array:
	var choices := []
	for i in range(dialogs[id].choices.size()):
		_append_choice(choices, id + "/" + str(i))
	if id == "song-chorus":
		_append_choice(choices, "song-course/0")
	if id == "gates-parley":
		# Вопросы о дороге и оглашении не обязывают отдавать письмо.
		_append_choice(choices, "gates-tray/0")
		_append_choice(choices, "gates-tray/1")
	if id == "B02" and not model.did("varnWon") and (not heard("B17") or not options("B17").is_empty()):
		choices.append({"key": "B17", "text": "А что слышно о Варне?", "number": ""})
	return choices


func _append_choice(choices: Array, key: String) -> void:
	if _available(key):
		choices.append({"key": key, "text": ANSWERS[key], "number": _option(key).number})


func _available(key: String) -> bool:
	if not ANSWERS.has(key) or (heard(key) and key not in REPEATABLE): return false
	var n: String = _option(key).number
	if not n.is_empty(): return model.need_goal(n).is_empty()
	var r: Dictionary = s.results
	match key:
		"song-seats/1": return model.did("port.03")
		"song-seats/2": return model.did("song.01") and not model.taken("Пробковый поплавок")
		"song-seats/3": return not model.did("stores.04")
		"vh-irvel-again/0": return r.get("lev") == "07"
		"vh-irvel-again/1": return r.get("lev") == "08" and model.has(THREAD)
		"vh-irvel-again/2": return r.get("lev") == "09"
		"flag-reunion/0": return heard("vh-table")
		"siege-gallery/0": return not model.did("drum")
		"town-stop/2": return model.did("latch")
		"court-orum-again/0": return r.get("court") == "17"
		"court-orum-again/1": return r.get("court") == "18"
		"court-orum-again/2": return r.get("court") == "19"
		"B01/1": return model.has("Второй Синий Резонатор") and model.blue() == 1
		"B01/2", "B01/3": return "line" not in s.seen
		"B02/0": return not r.has("river")
		"B07/1": return not model.did("gauge")
		"B08/0", "B08/1": return model.did("war.01")
		"B09/2": return heard("B10/3")
		"B13/0": return not model.taken("Мерка")
		"B13/2": return model.has("Мерка") and "vault" in s.seen
		"B16/1": return "cat.06" in s.saw
		"B17/0": return "varn" not in s.seen
		"B17/1": return "varn" in s.seen
		"B18/0": return heard("vh-varn/0")
		"B21/3": return not model.taken(PEG)
		"B27/0": return heard("vh-cron/0")
		"B28/1": return heard("after/B19/0")
	return true


func is_resolution(key: String) -> bool:
	return key == "B29/1" or (ANSWERS.has(key) and not _option(key).number.is_empty())


func answer(key: String) -> Array:
	if key == "B17" and s.room == "hub" and not model.did("varnWon"):
		return _talk("B17")
	if not _available(key): return []
	var n: String = _option(key).number
	if not n.is_empty():
		model.choose(n)
		return outcome(n)
	var parts := _reply(key, key in REPEATABLE)
	if key == "B29/1": parts.append({"ending": true})
	elif key not in LEAVE: parts.append({"ask": key.get_slice("/", 0)})
	return parts
