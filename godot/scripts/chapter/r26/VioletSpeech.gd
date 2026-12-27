extends "res://scripts/chapter/ChapterSpeech.gd"
## Показ, ввод, затемнение музыки и пауза поля остаются у ChapterSpeech.
## На стороне r26 только выбор реплик, имена участников и переход в обход.

signal leave_to(screen_id: String)
signal afterthought(text: String)

const Market := preload("res://scripts/chapter/r26/VioletMarket.gd")
const Harbour := preload("res://scripts/chapter/r26/VioletHarbour.gd")
const World := preload("res://scripts/chapter/r26/ChapterR26.gd")
const VioletFlow := preload("res://scripts/chapter/r26/VioletSpeechFlow.gd")
const Score := preload("res://scripts/chapter/r26/VioletSound.gd")

var world: World
var routes: VioletFlow
var score: Score


func bind_world(state: World) -> void:
	world = state


func setup(data: Dictionary, model: RefCounted, adventure: Adventure = null) -> void:
	super.setup(data, model, adventure)
	routes = VioletFlow.new(data, model, world)
	routes.updated.connect(changed.emit)
	flow = routes


func start_room(_id: String) -> bool:
	if visible: return false
	var saved: Dictionary = flow.s.get("speech", {})
	flow.s.erase("speech")
	if saved.get("violet_screen") == world.screen:
		var parts := routes.resume_scene(saved)
		if _begin(parts, saved): return true
	return _begin(routes.opening(world.screen))


func after_event(ref: String) -> bool:
	if visible: return false
	return _begin(routes.reaction(ref))


func _remember() -> void:
	super._remember()
	flow.s.speech.violet_screen = world.screen


func _present() -> void:
	# Вслед за сделкой слово остаётся у Бесцветного. Убираем купца
	# из портретов, даже если игрок сохранился на его последней фразе.
	if str(_current.get("mark", "")).begins_with("alone/"):
		_partner = ""
		participants.clear()
	# После вставки третьего лица вопросы остаются адресованы тому,
	# на кого нажал игрок. Присутствующих не дублируем на заднем плане.
	if _current.has("ask"):
		_partner = routes.name_for(_current.ask)
	if score != null:
		var lead := _partner
		if lead.is_empty():
			for line in _current.get("lines", []):
				if line[0] != "Бесцветный":
					lead = line[0]
					break
		score.dialogue(_current.get("mark", ""),lead)
	for pair in _current.get("lines", []):
		var alias := ""
		match pair[0]:
			"Незнакомец": alias = "Рахн"
			"Купец Ладьи", "Купец Раковины": alias = "Купец"
			"Преемница": alias = "Кормчий"
			"Грузчик": alias = "Носильщик"
		if alias != "" and alias not in participants:
			participants.append(alias)
	super._present()
	# Корабль уходит вдоль левого края кадра. На время монолога
	# занимаем свободное место справа. Сам шлем асимметричен.
	if str(_current.get("mark", "")).begins_with("alone/L2/"):
		_overlay._left.position = _overlay._right.position


func _voice(who: String) -> StringName:
	match who:
		"Каменщик": return &"irvel"
		"Витражист": return &"violet"
		"Возчик": return &"orum"
		"Первый старший","Второй старший": return &"hollow_armor"
		"Караульный","Кровельщик": return &"violet"
		"Судья","Дед","Ветеран","Хозяин мастерской": return &"irvel"
		"Синий","Обозный": return &"orum"
		"Бабка","Внучка": return &"tiu"
		"Проводник","Хозяин дока": return &"irvel"
		"Капитан": return &"violet"
		"Служащий","Старшая дочь": return &"tiu"
		"Младший сын": return &"violet"
		"Церемониймейстер": return &"irvel"
		"Кормчий у башни": return &"violet"
		"Купец Ладьи": return &"orum"
		"Купец Раковины": return &"irvel"
		"Преемница": return &"tiu"
	return super._voice(who)


func _portrait_fraction(who: String) -> float:
	# Эти портреты уже заканчиваются у пояса.
	if who in ["Купец Ладьи", "Красильщик", "Преемница"]: return 1.0
	return super._portrait_fraction(who)


func _faces_right(who: String) -> bool:
	if who in ["Первый старший","Внучка","Дед"]: return true
	if who == "Преемница": return world.screen == "d02/entry"
	return super._faces_right(who)


func _face(who: String) -> Texture2D:
	if who=="Варн" and world.screen=="d07/talk":
		return load("res://assets/chapter/r26/well/varn.png")
	var local := VioletFlow.Lands.portrait(who)
	if local: return local
	var figure := Market.portrait(who)
	if figure != null: return figure
	if who == "Преемница":
		if world.screen == "d02/entry": return Harbour.HELM
		# На пристани оставляем в кадре чашку, отсекаем ящик и весло.
		if not _portraits.has(who):
			var seated := AtlasTexture.new()
			seated.atlas = Harbour.SUCCESSOR
			seated.region = Rect2(42, 0, 824, 690)
			_portraits[who] = seated
		return _portraits[who]
	return super._face(who)


func _finish(event := {}) -> void:
	if score != null: score.end_dialogue()
	var mark: String = _current.get("mark", "")
	var walk: bool = mark == "S1.1/O3" and world.has_fact("step:S1.1/O3")
	super._finish(event)
	# Resolve by story mark so resuming a saved conversation works too.
	if mark == "L1/P11":
		afterthought.emit("Весь тюк развернулся! Так и есть, справа кромка выцвела. Беру левый.")
	if walk and world.screen == "ferry": leave_to.emit("shore")
