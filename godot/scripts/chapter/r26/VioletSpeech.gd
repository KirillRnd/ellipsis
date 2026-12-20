extends "res://scripts/chapter/ChapterSpeech.gd"
## Показ, ввод, затемнение музыки и пауза поля остаются у ChapterSpeech.
## На стороне r26 только выбор реплик, имена участников и переход в обход.

signal leave_to(screen_id: String)
signal afterthought(text: String)

const Market := preload("res://scripts/chapter/r26/VioletMarket.gd")
const World := preload("res://scripts/chapter/r26/ChapterR26.gd")
const VioletFlow := preload("res://scripts/chapter/r26/VioletSpeechFlow.gd")

var world: World
var routes: VioletFlow
var _music: MusicDirector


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
		var parts := routes.resume(saved.get("parts", []))
		if _begin(parts, saved): return true
	return _begin(routes.opening(world.screen))


func after_event(ref: String) -> bool:
	if visible: return false
	return _begin(routes.reaction(ref))


func _remember() -> void:
	super._remember()
	flow.s.speech.violet_screen = world.screen


func _current_message() -> void:
	super._current_message()
	# Впервые называя себя, Рахн всё ещё подписан Незнакомцем.
	# Узнаваемый вступительный ритм на одну фразу, без перехода к бою.
	if _current.get("mark") != "S1.1/J1" or _index + 1 >= _current.lines.size():
		return
	if _current.lines[_index][0] != "Незнакомец" or _current.lines[_index+1][0] != "Рахн":
		return
	if is_instance_valid(_audio) and _audio.current_music_cue_id() == &"rahn_i.continuous":
		_music = _audio.get_node("MusicDirector") as MusicDirector
		_music.play_motif(&"rahn_dialogue", 7.4)


func _present() -> void:
	# После вставки третьего лица вопросы остаются адресованы тому,
	# на кого нажал игрок. Присутствующих не дублируем на заднем плане.
	if _current.has("ask"):
		_partner = routes.name_for(_current.ask)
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


func _voice(who: String) -> StringName:
	match who:
		"Купец Ладьи": return &"orum"
		"Купец Раковины": return &"irvel"
		"Преемница": return &"tiu"
	return super._voice(who)


func _portrait_fraction(who: String) -> float:
	# Two waist-up paintings already end at the counter.
	if who in ["Купец Ладьи", "Красильщик"]: return 1.0
	return super._portrait_fraction(who)


func _faces_right(who: String) -> bool:
	return who == "Разносчик" or super._faces_right(who)


func _face(who: String) -> Texture2D:
	var figure := Market.portrait(who)
	if figure != null: return figure
	if who == "Преемница": return super._face("Кормчий")
	return super._face(who)


func _finish(event := {}) -> void:
	if is_instance_valid(_music):
		_music.end_motif()
		_music = null
	var mark: String = _current.get("mark", "")
	var walk: bool = mark == "S1.1/O3" and world.has_fact("step:S1.1/O3")
	super._finish(event)
	# Resolve by story mark so resuming a saved conversation works too.
	match mark:
		"L1/09": afterthought.emit("Любопытно, как скоро эта бумажка обойдёт всю улицу.")
		"L1/P11": afterthought.emit("Весь тюк развернулся! Так и есть, справа кромка выцвела. Беру левый.")
	if walk and world.screen == "ferry": leave_to.emit("shore")
