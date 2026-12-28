extends "res://scripts/chapter/ChapterSpeechFlow.gd"
## Варианты S2.1, вставки присутствующих и одноразовые решения живут в r26.
## Сохранение прерванной беседы содержит ключи, без снимков текста.

signal updated

const Story := preload("res://scripts/chapter/r26/ChapterR26.gd")
const SUPPLEMENT := "res://chapter/violet_speech.json"
const HOSTS := {"o009": "irvel", "o010": "varn", "o011": "kron"}
const Lilac := preload("res://scripts/chapter/r26/LilacVoice.gd")
const Azure := preload("res://scripts/chapter/r26/AzureVoice.gd")
const Crossing := preload("res://scripts/chapter/r26/CrossingVoice.gd")
const Well := preload("res://scripts/chapter/r26/WellVoice.gd")
const Regatta := preload("res://scripts/chapter/r26/RegattaVoice.gd")
const War := preload("res://scripts/chapter/r26/WarVoice.gd")
const Mill := preload("res://scripts/chapter/r26/MillVoice.gd")
const Last := preload("res://scripts/chapter/r26/FinalVoice.gd")
const Cathedral := preload("res://scripts/chapter/r26/CathedralVoice.gd")
const VOICES := [Lilac,Azure,Crossing,Well,Regatta,War,Mill,Last,Cathedral]
const Lands := preload("res://scripts/chapter/r26/Territories.gd")
const FERRY := {"S1.1/O1": 2, "S1.1/O2": 3, "S1.1/O3": 6}
const REPLIES := [
	"S1.1/G1", "S1.1/S1", "0.1/M1", "P1/R1", "L1/P1", "L1/P6", "L1/P7", "L1/P9",
	"L1/P11", "L1/08", "L1/09", "L2/O1", "L2/G4", "L2/S2", "0.2/K2", "0.2/R1",
]
const BYPASS_ONLY := ["L1/P11", "0.2/K2"]

var world: Story
var script_lines: Dictionary
var prompts: Dictionary


func _init(chapter: Dictionary, state: RefCounted, story: Story) -> void:
	super(chapter, state)
	world = story
	var supplement: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SUPPLEMENT))
	script_lines = supplement.lines
	prompts = supplement.prompts
	# Не подменять основной каталог реплик первой версии.
	dialogs = dialogs.duplicate()
	var people := HOSTS.keys() + ["o068"]
	for book in VOICES:
		script_lines.merge(book.LINES)
		people.append_array(book.PEOPLE.keys())
	for id in people:
		dialogs[id] = {"lines": [[name_for(id), ""]]}


func name_for(id: String) -> String:
	for book in VOICES:
		if book.PEOPLE.has(id): return book.PEOPLE[id]
	if id == "o068": return "Преемница"
	return world.data.actors[HOSTS[id]].name


func _done(ref: String) -> bool:
	return world.has_fact("step:" + ref)


func _result(quest: String) -> String:
	for path in Story.PATHS:
		if world.has_fact("result:" + quest + ":" + path): return path
	return ""


func heard(key: String) -> bool:
	return key in s.get("violet_heard", {})


func _once(key: String) -> void:
	if not s.has("violet_heard"): s.violet_heard = {}
	s.violet_heard[key] = true


func mark(key: String) -> void:
	# Факт выдачи, согласия или знакомства фиксируем после последней реплики,
	# в том числе при Esc. Просмотр списка вопросов ничего не меняет.
	for book in VOICES:
		if key in book.ONCE: _once(key)
	if key=="silk/invite": world.mark("flag:invited")
	if key=="L3/P1": world.resolve("S1.2/U1")
	if key in ["garden/g","garden/s","garden/o"]: world.claim(3,key.get_slice("/",1))
	if key.begins_with("keepsake/"):
		if world.receive(key.get_slice("/",1)):
			_once(key)
			updated.emit()
		return
	if (key in ["S1.1/J1", "S1.1/P3", "table", "L2/P1", "0.2/P1", "letter", "lev/pledge"] or key in REPLIES
			or key.begins_with("cart/") or key.begins_with("return/") or key.begins_with("alone/")):
		_once(key)
	if key == "loaders":
		world.mark("flag:heard_reply")
		if _first_line() and "L2/G2" in world.available_events():
			world.resolve("L2/G2")
	elif key == "helmsman":
		var memo := world.recall("o067")
		memo.heard = true
		world.remember("o067", memo)
	elif key.begins_with("counsel/"):
		world.claim(1, key.get_slice("/", 1))
	elif key in world.data.events and not _done(key):
		world.resolve(key)
	updated.emit()


func _first_line() -> bool:
	return world.recall("o067").get("heard", false) or _done("L2/G2")


func _reply_line() -> bool:
	return world.has_fact("flag:heard_reply") or _done("L2/G2")


func _irvel_topic(path: String) -> String:
	if _result("L1") != "": return "later/" + path
	if not world.has_fact("visited:port"): return "harbour/" + path
	return "counsel/" + path


func _ready_to_sing() -> bool:
	return _first_line() and _reply_line() and "L2/G3" in world.available_events()


func _table_lines(ref: String) -> Array:
	var result := []
	# Вопрос у моря звучит лишь у того, кто вернулся к Тиу после колодца.
	for line in world.dialogue_lines(ref,ref=="S2.4/K1"):
		var who: String = world.data.actors[line.speaker].name
		var text: String = line.text
		# Вопрос о верстаке доступен и до представления учителя.
		if not world.has_fact("flag:name") and line.id in prompts:
			text = prompts[line.id]
		if not world.actor_present("varn") and line.id + "/alone" in prompts:
			text = prompts[line.id + "/alone"]
		if line.id == "S2.1/K1/7" and _done("0.1/M1"):
			text = prompts[line.id + "/marked"]
		if line.id == "S2.1/K2/2" and _result("S1.1") == "o":
			text = prompts[line.id + "/walk"]
		result.append([who, text])
	return result


func _rows(key: String) -> Array:
	if key in ["S1.3/23","S2.3/O1"]:
		var rows: Array = script_lines[key].duplicate(true)
		for row in rows: row[1] = row[1].replace("{время}",Regatta.clock(world.race_time_cs()))
		return rows
	if key=="L3/S1" and world.has_fact("bypass:L3/S1"): return script_lines["court/pry"]
	if key == "keepsake/L1":
		var rows: Array = script_lines[key].duplicate(true)
		if world.lens_count() == 1: rows[-1][1] = "Да как родное. Осталось ещё одно. Спасибо!"
		if world.lens_count() == 2: rows[-1][1] = "Смотри, кольцо сошлось! Вот теперь хоть с Левиафаном в море выходи. Спасибо!"
		return rows
	if key == "table":
		var lines := []
		for i in range(1, 5):
			lines.append_array(_table_lines("S2.1/intro%d" % i))
		return lines
	if key in world.data.dialogue:
		return _table_lines(key)
	if key in FERRY:
		return dialogs["story03-ferry"].choices[FERRY[key]].lines
	match key:
		"0.1/M1", "P1/R1":
			if not world.has_fact("flag:name"):
				var rows: Array = script_lines[key].duplicate(true)
				for line in rows:
					line[1] = line[1].replace("На ней Астарим", "На ней Учитель").replace("Астарим говорил", "Учитель говорил")
				return rows
		"S1.1/J1":
			return dialogs["story03-enter"].lines
		"S1.1/P3":
			var path := _result("S1.1")
			var arrival: Array = script_lines.walk
			if path == "g": arrival = dialogs["story03-arrive03"].lines
			if path == "s": arrival = dialogs["story03-arrive04"].lines
			if heard("gift/old"): return arrival + script_lines[key]
			# Вопрос «Ты пишешь?» теперь у каждого исхода свой. Вставки со
			# старой развилкой получения Журнала в этой сцене нет.
			var gift: Array = script_lines["gift/" + path] + dialogs["ferry-journal"].lines.slice(1)
			return arrival + gift + script_lines["gift/note"] + script_lines[key]
		"S1.1/G1":
			return dialogs["story03-ferry"].choices[4].after
		"S1.1/S1":
			var offer: Dictionary = dialogs["story03-ferry"].choices[5]
			return offer.lines + offer.after
		"L1/P4": return dialogs["port-first"].lines + script_lines[key]
		"L2/G1":
			if _first_line() and _reply_line():
				return script_lines[key] + script_lines.lead
		"counsel/g", "counsel/s", "counsel/o":
			var path := key.get_slice("/", 1)
			var topic := _irvel_topic(path)
			if topic.begins_with("later/"): return script_lines[topic]
			var hint: String = world.data.rewards["1"].descriptions[path]
			return [["Ирвель", hint.trim_prefix("«").trim_suffix("»")]] + script_lines.get(topic,script_lines[key])
	return script_lines.get(key, [])


func _say(key: String) -> Array:
	if key.is_empty() or heard(key): return []
	return _part(key, _rows(key))


func resume_scene(saved: Dictionary) -> Array:
	var parts: Array = saved.get("parts", [])
	# Старые сохранения во время сделки ещё не содержали следующую сцену.
	if parts.size() == 1:
		var key: String = parts[0].get("mark", "")
		if key in ["L1/08", "L1/09"]: return reaction(key)
		# В старой беседе с Рахном первые 2–3 реплики были о втором судне.
		if key == "0.2/P1":
			var path := _result("L2")
			if not heard("alone/L2/" + path):
				var intro := 3 if path == "o" else 2
				var index := int(saved.get("index", 0))
				saved.index = maxi(0, index - intro)
				if index < intro: return opening("beacon")
				_once("alone/L2/" + path)
	return resume(parts)


func resume(parts: Array) -> Array:
	var result := []
	for token in parts:
		if token.has("ask") and dialogs.has(token.ask):
			result.append({"ask": token.ask})
		elif token.has("mark"):
			result.append_array(_say(token.mark))
	return result


func opening(room: String) -> Array:
	if Lands.region(room)==Lands.Cathedral: return Cathedral.opening(self,room)
	if Lands.region(room)==Lands.Last: return Last.opening(self,room)
	if room in ["z30","line"]:
		var last := Last.opening(self,room)
		if not last.is_empty(): return last
	if Lands.region(room)==Lands.Mill: return Mill.opening(self,room)
	if Lands.region(room)==Lands.War: return War.opening(self,room)
	if room=="start" and _done("S1.3/23"): return Regatta.opening(self,room)
	if Lands.region(room)==Lands.Well: return Well.opening(self,room)
	if room in ["line","start","quay","district","hub"]:
		var passage := Crossing.opening(self,room)
		if not passage.is_empty(): return passage
		if room=="line": return Azure.opening(self,room)
	if Lands.region(room)==Lands.Lilac: return Lilac.opening(self,room)
	if Lands.region(room)==Lands.Azure: return Azure.opening(self,room)
	match room:
		"crash":
			# В старых сохранениях эту сцену отмечала нижняя строка.
			if not s.get("thoughts", {}).has("sea_air"): return _say("alone/crash")
		"d01/entry":
			if _done("L1/07") and not s.get("thoughts", {}).has("cranes"):
				return _say("alone/L1/g")
		"ferry":
			if _done("S1.1/G1"): return _say("S1.1/G1")
		"shore":
			if _done("S1.1/P3"): return _say("S1.1/P3")
		"vh":
			if _done("S2.1/intro4"): return _say("table")
		"port":
			if _done("L1/P5"): return _say("cart/" + _result("L1"))
		"song":
			# The player may have travelled or reloaded during the three-eye flash.
			if _done("L2/G4") and not _done("L2/P3"): return reaction("L2/G4")
			if _done("L2/P1") and _result("L2") == "": return _say("L2/P1")
		"z18": return reaction("0.2/K2")
		"beacon":
			# У пристани уже возможен исход, но увидеть второй корабль
			# можно только по завершении перехода, перед встречей с Рахном.
			if _done("0.2/P1") and not _done("0.2/R1") and not heard("0.2/P1"):
				var arrival := _say("alone/L2/" + _result("L2")) if _done("L2/P3") else []
				return arrival + _say("0.2/P1")
	return []


func reaction(ref: String) -> Array:
	for book in VOICES:
		if ref in book.LINES and ref in book.ONCE and _done(ref): return _say(ref)
	if ref not in REPLIES or not _done(ref): return []
	if ref in BYPASS_ONLY and not world.has_fact("bypass:" + ref): return []
	if ref in ["L1/08", "L1/09"]:
		return _say(ref) + _say("alone/L1/" + _result("L1"))
	return _say(ref)


func contact(point: String, _number: String, _verb: String, _item: String) -> Array:
	if point=="o068" and world.screen=="d02/entry" and _result("L2") in ["g","s"] and not _done("L2/P3"):
		return _say("helm/"+_result("L2"))
	if point not in world.visible_objects() and not (point=="o025" and world.screen=="port" and world.has_fact("result:L1")):
		return []
	for book in VOICES:
		if book.PEOPLE.has(point): return book.contact(self,point,_item)
	if HOSTS.has(point):
		if not options(point).is_empty(): return [{"ask": point}]
		return _say("idle/" + HOSTS[point])
	var l1 := _result("L1")
	var l2 := _result("L2")
	match point:
		"o001":
			for ref in ["S1.1/J1", "S1.1/O1", "S1.1/O2", "S1.1/O3"]:
				if ref in world.available_events(): return _say(ref)
		"o006": return _say("S1.1/P3")
		"o025":
			if l1 != "": return _say("paid/" + l1)
			if not _done("L1/P4"): return _say("L1/P4")
			return _say("delivery")
		"o027":
			if _done("L2/P3"): return _say("cargo")
			if l2 != "": return _say("loading")
			return _say("loaders")
		"o029": return _say("dyer")
		"o030":
			if l1 != "":
				var after := _say("shell/" + l1)
				if Story.Gifts.available(world,"L1"):
					if not heard("lev/pledge"): after.append_array(_say("lev/paid"))
					after.append_array(_say("keepsake/L1"))
				return after
			var visit := "ledger" if _done("L1/P1") else "shell"
			if "L1/P3" in world.available_events(): visit = "L1/P3"
			elif _done("L1/P6"): visit = "island"
			return _say(visit) + _say("lev/pledge")
		"o034":
			if l1 != "": return _say("grain/" + l1)
			if _done("L1/P9"): return _say("bill")
			if _done("L1/K02"): return _say("weighed")
			if "L1/P10" in world.available_events(): return _say("L1/P10")
			if _done("L1/P10"): return _say("balance")
			return _say("grain")
		"o045": return _say("ingot" if _done("L1/P7") else "shoreline")
		"o067": return _say("hush" if l2 != "" else "helmsman")
		"o068":
			if l2 in ["g", "s"] and not _done("L2/P3"): return _say("depart/" + l2)
			if l2 != "":
				var after := _say("pilot/" + l2)
				if Story.Gifts.available(world,"L2"): after.append_array(_say("keepsake/L2"))
				return after
			if "L2/G1" in world.available_events():
				return _say("L2/G1") + [{"ask": "o068"}]
			if _ready_to_sing(): return _say("lead") + [{"ask": "o068"}]
			if _done("L2/G3"): return _say("eyes")
			return _say("missing/reply" if _first_line() else "missing/lead")
		"o084":
			if not heard("0.2/P1") and not _done("0.2/R1"): return _say("0.2/P1")
			if _done("0.2/M1") and not heard("letter"): return _say("letter")
			if _done("0.2/P2"): return _say("tower")
			if _done("0.2/R1"): return _say("flag")
			if _done("0.2/K2"): return _say("moored")
			if not _done("0.2/K1"): return _say("chain")
			return _say("lantern/walk" if _result("S1.1") == "o" else "lantern")
	return []


func address(point: String, _who: String) -> Array:
	return contact(point, "", "", "")


func proposals(_point: String) -> Array:
	return []


func _choice(key: String, text: String) -> Dictionary:
	return {"key": key, "text": text, "number": ""}


func options(id: String) -> Array:
	var result := []
	for book in VOICES:
		if book.PEOPLE.has(id): return book.options(self,id)
	if id == "o068":
		if _ready_to_sing(): result.append(_choice("L2/G3", prompts["L2/G3"]))
		return result
	if not HOSTS.has(id) or id not in world.visible_objects(): return result
	for key in world.topics(HOSTS[id]):
		result.append(_choice(key, world.data.dialogue[key].ask))
	if id == "o009":
		var selected := world.reward(1)
		for path in Story.PATHS:
			var prefix := "[%s 1] " % Story.PATH_NAMES[path]
			if selected == "" and world.score(path) >= 1:
				result.append(_choice("counsel/" + path, prefix + prompts[_irvel_topic(path)]))
			elif selected == path and _result("L2") == "":
				result.append(_choice("song/" + path, prefix + prompts["song/" + path]))
		var end := _result("L1")
		if end != "" and not heard("return/" + end):
			result.append(_choice("return/" + end, prompts["return/" + end]))
	return result


func is_resolution(_key: String) -> bool:
	return false


func answer(key: String) -> Array:
	for book in VOICES:
		if key not in book.LINES: continue
		var talking: bool = book.PEOPLE.keys().any(func(person):
			return person in world.visible_objects() and options(person).any(func(item):return item.key==key))
		if not talking: return []
		if key in ["silk/rank","silk/rank2"]: return _say(key)+[{"ask":"o095"}]
		return _say(key)
	var id := "o009"
	if key == "L2/G3":
		return _say(key) if _ready_to_sing() else []
	if key in world.data.dialogue:
		id = HOSTS.find_key(world.data.dialogue[key].owner)
	if not options(id).any(func(item): return item.key == key): return []
	return _say(key) + [{"ask": id}]
