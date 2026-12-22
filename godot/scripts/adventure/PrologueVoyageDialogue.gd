extends Node
## Реплики пролога. Выход из Д–01 не завершает сборы. Только выбор
## «отправляемся» возвращает сцене depart, после снятия сходней начинается oath.

signal finished(result: String)
signal topic_finished(index: int)

const INTERLUDE := preload("res://scenes/InterludeOverlay.tscn")
const Notes := preload("res://scripts/documents/AstarimNotes.gd")
const CHART_SIZE := Vector2(436, 250)
const STUDY_SIZE := Vector2(436, 282)
const STONE_START := Vector2(339, 133)
const ASK := ["Я готов отвечать.", "I’m ready for the questions."]
const LEAVE := ["Ладно, я за дело.", "All right, back to work."]
const DEPART := ["Ну что, учитель, отправляемся?", "Well, teacher, shall we set sail?"]
# Вопрос ученика и ответ учителя. Оба остаются в свободном разговоре.
# Что сейчас можно спросить, определяет PrologueVoyage._lesson().
const ADVICE := {
	"desk": [
		["А где ты оставил мой Фиолетовый?", "Where did you leave my Violet?"],
		["На столе, рядом со свитком. Разверни Чертёж и поставь Фиолетовый в любую вершину.",
			"On the table, beside the scroll. Unroll the Blueprint and put your Violet on any vertex."],
	],
	"sail": [
		["Так куда мне стрелять?", "Where am I aiming, again?"],
		["На площадке перед мишенями стоит приёмник. Видишь фиолетовое стекло слева? Поставь прибор рядом и дай залп.",
			"On the training ground, look for the violet glass on the left post in front of the targets. Place your instrument nearby and fire."],
	],
	"forgot": [
		["А чем мне стрелять?", "What am I going to shoot with?"],
		["Сходи в хижину за своим Фиолетовым. Он на столе, рядом со свитком. Разверни Чертёж и поставь его в любую вершину.",
			"Go back to the hut and fetch your Violet. It’s on the table beside the scroll. Unroll the Blueprint and put it on any vertex."],
	],
	"trial": [
		["Что ты хотел, чтобы я сделал в круге?", "What am I supposed to do in the ring?"],
		["Встань в учебный круг и сбей обе мишени. Если до второй волна не дойдёт, переставь Фиолетовый.",
			"Step into the training ring and knock down both targets. If the wave falls short of the second, move your Violet closer."],
	],
	"second": [
		["И второй Фиолетовый тоже мой?", "Is that second Violet mine too?"],
		["Забирай. Вон он, у сетей под аркой. Без второго тебе с краном не управиться.",
			"Take it. It’s there, by the nets under the arch. You’ll need two to work the crane."],
	],
	"collect": [
		["Учитель, куда ты дел бинет?", "Teacher, what did you do with the bonnet?"],
		["Бинет в сетке, на площадке. Забери его и повесь на крюк крана.",
			"The bonnet is in a net on the training ground. Pick it up and hang it on the crane hook."],
	],
	"hang": [
		["Мне так и тащить бинет по сходням?", "Am I supposed to lug the bonnet up the gangplank?"],
		["А я для чего кран строил? На площадке достань бинет из Сумки и повесь на крюк крана.",
			"What did I build the crane for? Go back to the training ground, take the bonnet out of your Bag and slip the net over the hook."],
	],
	"crane": [
		["Бинет на крюке. Как мне повернуть кран?", "The bonnet’s on the hook. How do I swing the crane round?"],
		["У крана сдвоенный приёмник. Поставь по Фиолетовому с обеих сторон и дай залп. Дуга должна пройти через оба стекла.",
			"The crane has a twin receiver. Place a Violet on either side and fire. The arc needs to cross both lenses."],
	],
	"cargo": [
		["Бинет доставлен. Что дальше, учитель?", "Bonnet delivered. What’s next, teacher?"],
		["Сними с крана сдвоенный приёмник для лебёдки. Потом выйди в учебный круг и погаси оба приёмника у перил.",
			"Take the twin receiver off the crane for the winch. Then step into the ring and shut down both receivers by the rail."],
	],
	"trial2": [
		["Тебе помочь с парусом?", "Want a hand with the sail?"],
		["Справлюсь. Выйди в круг и погаси оба приёмника у перил. Тогда Фиолетовый перестанет бить током.",
			"I’ll manage. Step into the ring and shut down both receivers by the rail. Then the Violet won’t give you a shock."],
	],
	"pickup": [
		["А где приёмник от лебёдки?", "Where’s the receiver for the winch?"],
		["Ты им только что бинет перебрасывал. Сними сдвоенный приёмник с крана на площадке и принеси на корабль.",
			"You used it to swing the bonnet across. Take the twin receiver off the crane on the training ground and bring it to the ship."],
	],
	"mount": [
		["Приёмник я принёс. Куда его?", "I’ve brought the receiver. Where does it go?"],
		["Видишь пустую раму перед барабаном лебёдки? Вставь его туда.",
			"See the empty frame in front of the winch drum? Slide it in there."],
	],
	"find_pin": [
		["А если я отпущу рукоять?", "What if I let go of the crank?"],
		["Парус съедет вниз. Возьми железный клин у сундука на площадке и подбей им стопор у зубчатого колеса.",
			"The sail will slip back down. Fetch the iron wedge by the chest on the training ground and wedge the pawl against the toothed wheel."],
	],
	"fix": [
		["Барабан не удержать. Подержишь?", "It keeps unwinding. Can you hold it?"],
		["До самого Фиолетового диска? Подбей клином стопор. Видишь, как он отходит от зубцов?",
			"All the way to the Violet Disc? Wedge the pawl in place. See how it lifts off the teeth?"],
	],
	"wind": [
		["А что с фалом?", "What about the halyard?"],
		["Провис. Покрути рукоять, пока не натянется. Я придержу парус.",
			"It’s slack. Turn the crank until the rope is taut. I’ll hold the sail."],
	],
	"find_handle": [
		["А чем ты обычно крутишь этот барабан?", "How do you usually turn the drum?"],
		["Той самой рукоятью, которую ты оставил в хижине на столе. Принеси её и вставь в ось слева.",
			"With the very crank you left on the table in the hut. Fetch it and fit it to the axle on the left."],
	],
	"turn": [
		["А рукоять куда?", "Where does the crank go?"],
		["Слева в оси квадратное гнездо. Вставь туда рукоять и выбери слабину.",
			"There’s a square socket in the left end of the axle. Fit the crank there and take up the slack."],
	],
	"hoist": [
		["Всё, поднимаем?", "Ready to hoist?"],
		["Поднимаем. Я придержу фал, а ты сведи дугу на двух стёклах лебёдки. Так же, как на кране.",
			"Ready. I’ll hold the halyard. Strike an arc across the two lenses on the winch, just as you did on the crane."],
	],
	"third": [
		["Учитель, а как я его сниму? Он же привинчен.", "Teacher, how do I get it off? It’s bolted down."],
		["Вот уж не думал, что придётся уговаривать тебя что-нибудь сломать. Возьми Ковырялку и выломай Фиолетовый из помоста.",
			"I never thought I’d have to persuade you to break something. Take your Crossbar and pry the Violet off the platform."],
	],
	"trial3": [
		["А что мне искать?", "What am I looking for?"],
		["Что-нибудь, чем ты сумеешь снять свой третий Фиолетовый. Только за край помоста не лезь.",
			"Something to get your third Violet loose. And stay on the platform."],
	],
	"pair": [
		["Учитель, а какие стёкла мои?", "Teacher, which lenses are mine?"],
		["Стекло у штурвала беру на себя. Ты поставь два Фиолетовых у носа и сведи дугу на обоих стёклах. Дашь залп — мой выстрелит вместе с твоими.",
			"I’ll take the lens at the helm. Place two Violets at the bow and strike an arc across both lenses. When you fire, mine will fire with yours."],
	],
}

# Д–01, docs/prologue_geography.html. Первую строку Бесцветный выбирает
# и произносит. Дальше идут два вопроса Астарима и два ответа ученика.
const TOPICS := [
	[
		["Давай с самого начала. Про Поток.", "Let's start at the beginning. The Stream."],
		["Что такое Поток?", "What is the Stream?"],
		["Поток есть разумное существо, источник Спектра. Поток освещает Эллипс и приводит во вращение расположенные на нём диски.",
			"The Stream is a sentient being and the source of the Spectrum. It illuminates the Ellipse and sets its discs in motion."],
		["Где он находится?", "Where is it located?"],
		["В первом фокусе Эллипса.", "At the first focus of the Ellipse."],
	],
	[
		["Спроси меня про Эллипс.", "Ask me about the Ellipse."],
		["Что такое Эллипс?", "What is the Ellipse?"],
		["Эллипс представляет собой замкнутый прут из Мёртвого металла, имеющий форму эллипса. В первом его фокусе располагается Поток, во втором — Море обломков.",
			"The Ellipse is a closed rod of Dead Metal bent into an ellipse. The Stream occupies the first focus and the Sea of Debris the second."],
		["В котором из них мы сейчас находимся?", "Which one are we in?"],
		["Во втором.", "The second."],
	],
	[
		["Теперь про диски. Я даже все по порядку помню.", "The discs next. I even remember them all in order."],
		["Сколько дисков в Эллипсе?", "How many discs are there in the Ellipse?"],
		["В Эллипсе шестнадцать дисков. Все диски нанизаны на прут Эллипса и вращаются вокруг него. Обитаемой является наружная боковая поверхность дисков.",
			"There are sixteen discs in the Ellipse. All the discs are threaded onto the rod of the Ellipse and rotate about it. The outer rim of each disc is inhabited."],
		["Я спросил только сколько.", "I only asked how many."],
		["Шестнадцать.", "Sixteen."],
	],
	[
		["А про ваших спросишь?", "Will you ask me about your people?"],
		["Кто такие Шлемоголовые?", "Who are the Helmetheads?"],
		["Шлемоголовые представляют собой сообщество странствующих воинов, связанных общими обычаями. Каждый Шлемоголовый самостоятельно определяет цель своего странствия и выбирает, кому служить.",
			"The Helmetheads are a fellowship of wandering warriors bound by common customs. Each Helmethead determines the purpose of their travels and chooses whom to serve."],
		["А ты?", "And you?"],
		["А я пока никому.", "No one yet."],
	],
	[
		["Давай про резонаторы. Только я сначала отвечу, потом покажу.", "Let's do Resonators. I'll answer first, then show you."],
		["Что такое Резонатор?", "What is a Resonator?"],
		["Резонатор — прибор, предназначенный для создания волн цветного света. При определённых условиях пересечение волн приводит к возникновению резонанса.",
			"A Resonator is an instrument designed to generate waves of coloured light. Under certain conditions, intersecting waves produce resonance."],
		["Каких именно?", "What conditions?"],
		["А это уже следующий вопрос.", "That’s the next question."],
	],
]

var _overlay: InterludeOverlay
var _settings: SettingsMenu
var _audio: AudioRuntime
var _music := preload("res://scripts/audio/DialogueMusic.gd").new()
var _sheet: TextureRect
var _stone: TextureRect
var _find: TextureRect
var _fitting: Tween
var _kind := ""
var _page := ""
var _depart := false
var _advice := ""
var _broken := false
var _topic := 0
var _selected := 0
var _answers := []
var _answered := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_settings = get_node_or_null("/root/Settings") as SettingsMenu
	_audio = get_node_or_null("/root/Audio") as AudioRuntime
	if _settings != null:
		_settings.language_changed.connect(_on_language_changed)
	add_child(_music)
	_overlay = INTERLUDE.instantiate()
	add_child(_overlay)
	_overlay.set_process_input(false)
	_overlay.finished.connect(_on_block_finished)
	_sheet = _prop(_overlay, null, CHART_SIZE)
	_stone = _prop(_sheet, Notes.stone(), Vector2(72, 67))
	_sheet.draw.connect(_draw_study)
	_sheet.hide()
	_find = _prop(_overlay, preload("res://assets/items/steel_crossbar_interlude.png"), Vector2(292, 324))
	_find.hide()


func _prop(parent: Node, texture: Texture2D, bounds: Vector2) -> TextureRect:
	var prop := TextureRect.new()
	prop.texture = texture
	prop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prop.size = bounds
	parent.add_child(prop)
	return prop


func _draw_study() -> void:
	if _sheet.texture == null:
		Notes.detail(_sheet, Notes.CITY_MARGIN, Rect2(Vector2.ZERO, _sheet.size))

func active() -> bool:
	return not _kind.is_empty()


func begin(kind: String, context: Dictionary = {}) -> void:
	if active(): return
	_music.lower(true)
	_kind = kind
	_depart = context.get("depart", false)
	_advice = context.get("advice", "")
	_broken = context.get("broken", false)
	_page = context.get("page", "main")
	_answered = context.get("answered",false)
	_topic = clampi(int(context.get("topic", 0)), 0, TOPICS.size() - 1)
	_selected = int(context.get("selected", 0))
	_present(int(context.get("index", 0)))


func snapshot() -> Dictionary:
	if not active(): return {}
	return {"kind": _kind, "depart": _depart, "page": _page, "topic": _topic,
		"advice": _advice, "broken": _broken,
		"selected": _selected, "answered": _answered, "index": _overlay._message_index}


func _intro() -> Array:
	return [
		PrologueFourRoomCatalog._line(
			"Бесцветный, ты проснулся? Сегодня день финального экзамена и отплытие.",
			"Colorless, are you awake? It’s your final exam today, and then we set sail."),
		PrologueFourRoomCatalog._colorless_line(
			"А если я не сдам? Ты один поплывёшь?",
			"What if I fail? Are you sailing off by yourself?"),
		PrologueFourRoomCatalog._line(
			"Тогда у тебя сегодня ещё и пересдача. Чертёж лежит на столе.",
			"Then you’ll be sitting it twice today. Your Blueprint is on the table."),
		PrologueFourRoomCatalog._colorless_line(
			"А Фиолетовый можно взять твой?",
			"Can I borrow your Violet?"),
		PrologueFourRoomCatalog._line(
			"Возьми резонатор, который ты сделал вчера. Он работает, но качество оставляет желать лучшего.",
			"Take the Resonator you made yesterday. It works, but the workmanship leaves much to be desired."),
		PrologueFourRoomCatalog._colorless_line(
			"Ты же сказал, что такого ещё не видел! А в какую вершину Чертежа его ставить?",
			"You said you’d never seen anything like it! Which vertex of the Blueprint does it go on?"),
		PrologueFourRoomCatalog._line(
			"В любую. Потом иди по мосткам на площадку и спусти бинет перед мишенями. А я пока дорисую башню.",
			"Any of them. Then cross the bridge to the training ground and lower the bonnet in front of the targets. I’ll finish drawing this tower."),
		PrologueFourRoomCatalog._colorless_line(
			"Ты про тот латаный парус? Ты же сам велел мне к нему с резонатором и близко не подходить. Я до ночи зашивал эту дыру!",
			"That patched sail? You told me never to go near it with a Resonator again. I was up half the night patching that hole!"),
		PrologueFourRoomCatalog._line(
			"Ветра мало. Привяжем бинет снизу к большому парусу. А ты на этот раз целься в стекло на стойке. Волна откроет защёлку.",
			"There’s little wind. We’ll lace the bonnet to the foot of the big sail. This time aim at the glass on the post. A wave will release the catch."),
	]


func _at_the_sail() -> Array:
	var lines := []
	if _broken:
		lines.append(PrologueFourRoomCatalog._line(
			"Бесцветный, где стекло? Я ведь только вчера его вставил.",
			"Colorless, where’s the glass? I only fitted it yesterday."))
		lines.append(PrologueFourRoomCatalog._colorless_line(
			"Где-то здесь. Осторожно, учитель, не наступи.",
			"Around here somewhere. Watch your step, teacher."))
	else:
		lines.append(PrologueFourRoomCatalog._colorless_line(
			"Учитель, посмотри! Даже нитку не задел.",
			"Look, teacher! Didn’t so much as singe a thread."))
	lines.append(PrologueFourRoomCatalog._line(
		"Давай сюда край. Пока я сворачиваю бинет, выйди в учебный круг и сбей обе мишени.",
		"Pass me that end. Step into the training ring and knock down both targets while I roll up the bonnet."))
	lines.append(PrologueFourRoomCatalog._colorless_line(
		"А по-моему, отсюда и одним Фиолетовым до обеих достану.",
		"I bet I can reach both with just one Violet from here."))
	lines.append(PrologueFourRoomCatalog._line(
		"Тогда я, пожалуй, успею свернуть только половину.",
		"Then I suppose I’ll only have time to roll up half of it."))
	if _advice == "forgot": lines.append(_reminder())
	return lines


func _reminder() -> Dictionary:
	var answer: Array = ADVICE[_advice][1]
	return PrologueFourRoomCatalog._line(answer[0], answer[1])


func _crane() -> Array:
	var order: Dictionary
	match _advice:
		"crane":
			order = PrologueFourRoomCatalog._line(
				"Вижу, ты уже подвесил бинет. Теперь проведи дугу через оба стекла сдвоенного приёмника на кране. Я приму бинет на корабле.",
				"I see you’ve hung up the bonnet. Now strike an arc across both lenses at the foot of the crane. I’ll catch the load on deck.")
		"hang":
			order = PrologueFourRoomCatalog._line(
				"Раз уж бинет у тебя, повесь его на крюк крана. Я приму на корабле.",
				"Since you’ve got the bonnet, slip the net over the crane hook. Swing the bonnet across to me. I’ll catch it on the ship.")
		_:
			order = PrologueFourRoomCatalog._line(
				"Я сложил бинет в сетку. Забери его на площадке и повесь на крюк крана. Я приму на корабле.",
				"I packed the bonnet in a net. Pick it up on the training ground and hang it on the crane hook. I’ll catch it on the ship.")
	return [
		PrologueFourRoomCatalog._line(
			"Вот и второй. Я, признаться, не ожидал, что из одного куска коралла и разбитого кристалла ты сумеешь сделать столько мусора.",
			"Here’s the second one. I confess I never thought you could make so much debris out of a single lump of coral and a broken crystal."),
		PrologueFourRoomCatalog._colorless_line(
			"А ты посмотри, как он работает! Я бы и третий сделал, только у меня кристаллы кончились.",
			"Just watch it work! I’d have made a third one, but I ran out of crystals."),
		order,
		PrologueFourRoomCatalog._colorless_line(
			"А ты успеешь добежать до корабля, учитель?",
			"Think you can reach the ship in time, teacher?"),
	]


func _delivery() -> Array:
	return [
		PrologueFourRoomCatalog._line("Принял! Сними с крана сдвоенный приёмник. Он понадобится на лебёдке.",
			"Got it! Take the twin receiver off the crane. We’ll need it on the winch."),
		PrologueFourRoomCatalog._colorless_line("А третий Фиолетовый? Я ведь только два сделал.", "What about the third Violet? I only made two."),
		PrologueFourRoomCatalog._line("Вон он, у дальних перил. Сначала выйди в учебный круг и погаси оба приёмника по бокам. А то тряхнёт.",
			"See the one by the far rail? First, step into the ring and shut down the receivers on either side. Unless you fancy a shock."),
	]


func _scavenge() -> Array:
	return [
		PrologueFourRoomCatalog._line("С Дисков опять сыплется. Пока я схожу за вещами, сбегай на площадку. Посмотри, не упадёт ли в учебный круг чего полезного.",
			"More debris coming off the Discs. While I fetch our things, go to the training ring and see if anything useful falls there."),
		PrologueFourRoomCatalog._colorless_line("А в прошлый раз ты меня за это ругал.",
			"You told me off for that last time."),
		PrologueFourRoomCatalog._line("В прошлый раз ты за ним прыгнул.",
			"Last time you jumped off after it."),
	]


func _found() -> Array:
	return [
		PrologueFourRoomCatalog._line("Ну, нашёл что-нибудь?", "Well? Find anything?"),
		PrologueFourRoomCatalog._colorless_line("Вот. Пробила две доски. Видишь, какая у неё прорезь посередине?",
			"Look. Went through two planks. See that slot in the middle?"),
		PrologueFourRoomCatalog._line("Дай-ка сюда…", "Let me see…"),
		PrologueFourRoomCatalog._line("Ох, судьба моя… Столько лет. И надо же было ей свалиться мне под ноги именно сегодня.",
			"Fate, you old tormentor… All these years. And of all days for it to fall at my feet, you had to pick today."),
		PrologueFourRoomCatalog._colorless_line("Вообще-то под ноги мне. Отдай, пожалуйста, мою Ковырялку.",
			"My feet, actually. May I have my Crossbar back, please?"),
		PrologueFourRoomCatalog._line("Твою… Ковырялку?! Это ж надо было придумать такое дурацкое название.",
			"Your… Crossbar?! How on earth did you come up with such a ridiculous name?"),
		PrologueFourRoomCatalog._colorless_line("А ты сейчас посмотри, как я ею вон тот Фиолетовый выковыряю.",
			"Just watch what happens when I wedge it across those boards and pry out that Violet."),
	]


func _oath() -> Array:
	var lines := [
		PrologueFourRoomCatalog._colorless_line(DEPART[0], DEPART[1]),
		PrologueFourRoomCatalog._line(
			"Погоди, Бесцветный. Разверни Карту. Помнишь башню, которую я дорисовывал?",
			"Wait, Colorless. Unroll the map. Remember the tower I was drawing?"),
		PrologueFourRoomCatalog._colorless_line(
			"Это же камень с нашего окна. Смотри, на нём такой же узор, как на башне!",
			"That's the one from our windowsill. Look, it has the same pattern as the tower!"),
		PrologueFourRoomCatalog._line(
			"Это часть башни. Я отмечал на Карте города, откуда к нам приносило обломки.",
			"It's part of the tower. I marked the cities whose debris reached us on the map."),
		PrologueFourRoomCatalog._colorless_line(
			"А я думал, ты просто любишь старые камни.",
			"And I thought you just liked old stones."),
		PrologueFourRoomCatalog._line(
			"Я надеялся найти хотя бы один город, который ещё стоит. Их уничтожали один за другим. Вот здесь след обрывается. Почти у самого Таши-Ло.",
			"I hoped to find at least one city still standing. They were destroyed one by one. The trail ends here, almost at Tashi-Lo."),
	]
	# От вопроса о дороге до конца клятвы звучит авторская версия STORY09.
	var errand: Array = PrologueFourRoomCatalog.causality_completion_dialogue().messages
	lines.append_array(errand.slice(4))
	for i in range(1, lines.size()):
		lines[i].chart = true
		lines[i].stone = i >= 2 and i <= 4
	lines.append_array(PrologueFourRoomCatalog.story09_dialogue("prologue.astarim.battle.entry").messages)
	return lines


func _talk(language: String) -> Array:
	var lang := 1 if language == "en" else 0
	match _page:
		"advice":
			var q: Array = ADVICE[_advice][0]
			return [PrologueFourRoomCatalog._colorless_line(q[0], q[1]), _reminder()]
		"request":
			return [PrologueFourRoomCatalog._colorless_line(ASK[0], ASK[1]),
				PrologueFourRoomCatalog._line("Вот как? Что ж, с чего начнём?", "Are you now? Where shall we begin?")]
		"grade":
			return [PrologueFourRoomCatalog._colorless_line("Ну как?", "How did I do?"),
				PrologueFourRoomCatalog._line("Всё правильно.", "All correct."),
				PrologueFourRoomCatalog._colorless_line("Превосходно. Тогда я за дело.", "Excellent. Back to work, then.")]
		"question":
			var lines := []
			for i in TOPICS[_topic].size():
				var pair: Array = TOPICS[_topic][i]
				lines.append(PrologueFourRoomCatalog._colorless_line(pair[0], pair[1])
					if i % 2 == 0 else PrologueFourRoomCatalog._line(pair[0], pair[1]))
			return lines
	if _page == "topics":
		for rows in TOPICS:
			_answers.append(rows[0][lang])
		_answers.append((["Ну как?","How did I do?"] if _answered else LEAVE)[lang])
	else:
		if _advice != "": _answers.append(ADVICE[_advice][0][lang])
		_answers.append(ASK[lang])
		_answers.append(LEAVE[lang])
		if _depart: _answers.append(DEPART[lang])
	_selected = clampi(_selected, 0, _answers.size() - 1)
	var prompt := PrologueFourRoomCatalog._colorless_line("", "")
	prompt.answers = _answers
	prompt.selected = _selected
	return [prompt]


func _present(index := 0) -> void:
	_stop_voice()
	_answers = []
	var language := _settings.current_language if _settings != null else "ru"
	var config := {
		"left": PrologueFourRoomCatalog.ASTARIM_PATH, "left_flip_h": true,
		"right": PrologueFourRoomCatalog.COLORLESS_PATH, "portrait_voices": ["astarim", "colorless"]
	}
	match _kind:
		"intro": config.messages = _intro()
		"exam": config.messages = _at_the_sail()
		"crane": config.messages = _crane()
		"delivery": config.messages = _delivery()
		"scavenge": config.messages = _scavenge()
		"found": config.messages = _found()
		"talk": config.messages = _talk(language)
		"oath": config.messages = _oath()
		"loss":
			config = PrologueFourRoomCatalog._colorless_dialogue([
				PrologueFourRoomCatalog._colorless_line(
					"Я всё ждал, когда ты перестанешь давать мне задания. Дождался.",
					"I kept waiting for you to stop giving me assignments. Well, you have."),
				PrologueFourRoomCatalog._colorless_line(
					"А резонаторы ты мне всё-таки оставил. Все три.",
					"So you did leave me your Resonators after all. All three of them."),
			])
		"legacy":
			config = PrologueFourRoomCatalog._colorless_dialogue([
				PrologueFourRoomCatalog._colorless_line(
					"Столько раз просил их попробовать. Надо было точнее объяснить, чего я хочу.",
					"All those times I asked to try them. I should have been more specific."),
				PrologueFourRoomCatalog._colorless_line(
					"Ну что, учитель. Швартов я и сам отдам. А у штурвала теперь придётся за двоих.",
					"Well, teacher. I can cast off on my own. I suppose I’ll be doing both our jobs at the helm now."),
			])
		"map": config = PrologueFourRoomCatalog.first_map_dialogue()
		_:
			push_error("Unknown prologue dialogue: " + _kind)
			_finish(_kind)
			return
	config.portrait_crop_fraction = .64
	config.in_field = true
	# Older saves can point past the end of the shortened soliloquies.
	config.start_index = clampi(index, 0, config.messages.size() - 1)
	if _kind in ["loss","legacy","map"]: config.portrait_voices = ["colorless", ""]
	_overlay.show_interlude(config, language)
	_refresh_sheet()


func _refresh_sheet() -> void:
	var index := _overlay._message_index
	var line: Dictionary = _overlay._messages[index]
	_find.visible = _kind == "found" and index > 0
	if _find.visible:
		var frame := _overlay._surface.get_global_rect()
		_find.position = Vector2(frame.get_center().x - _find.size.x * 0.5,
			_overlay._panel.global_position.y - _find.size.y - 14).round()
	if _kind == "oath":
		# Keep both helmets clear of the unfolded sheet for this whole exchange.
		_overlay._left.position.x = -48
		_overlay._right.position.x = _overlay._surface.size.x - _overlay._right.size.x + 48
	if _fitting != null and _fitting.is_valid(): _fitting.kill()
	_sheet.visible = line.get("chart", false)
	if not _sheet.visible: return
	_sheet.texture = null if index <= 4 else Notes.sheet()
	_sheet.size = STUDY_SIZE if index <= 4 else CHART_SIZE
	_sheet.queue_redraw()
	var align := index == 3 and _stone.visible and _stone.position == STONE_START
	_stone.visible = line.get("stone", false)
	var field := _overlay._surface.get_global_rect()
	_sheet.position = (Vector2(field.get_center().x, _overlay._panel.global_position.y - 12)
		- Vector2(_sheet.size.x * .5, _sheet.size.y)).round()
	if not _stone.visible: return
	if index == 2:
		_stone.position = STONE_START
		_stone.rotation = .16
		return
	# Set the stone beside the tower, keeping both inscriptions in view.
	var tower := Notes.project(Notes.CITY, Notes.CITY_MARGIN, Rect2(Vector2.ZERO, _sheet.size))
	var sign := tower.position + tower.size * Vector2(Notes.TOWER_SIGN) / Notes.STUDY[Notes.CITY].size
	var fit := sign + Vector2(145, 0) - _stone.size * .5
	if align:
		_fitting = _stone.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_fitting.tween_property(_stone, "position", fit, .55)
		_fitting.tween_property(_stone, "rotation", 0.0, .55)
	else:
		_stone.position = fit
		_stone.rotation = 0.0


func _on_language_changed(_language: String) -> void:
	if active(): _present(_overlay._message_index)


func advance() -> void:
	if not active(): return
	if not _answers.is_empty():
		select_answer(_selected)
		return
	_stop_voice()
	_overlay.advance()
	if _overlay.is_active(): _refresh_sheet()


func select_answer(i: int) -> void:
	if i < 0 or i >= _answers.size(): return
	if _page == "topics":
		if i == TOPICS.size():
			if _answered:
				_page = "grade"
				_present()
			else: _finish("talk")
			return
		_topic = i
		_page = "question"
		_selected = i
	elif _advice != "" and i == 0:
		_page = "advice"
		_selected = 0
	elif i == int(_advice != ""):
		_page = "request"
		_selected = 0
	else:
		_finish("depart" if _depart and i == _answers.size() - 1 else "talk")
		return
	_present()


func skip() -> void:
	if active(): _finish(_kind)


func _on_block_finished() -> void:
	if not active(): return
	if _kind == "talk" and _page == "advice":
		_page = "main"
		_present()
		return
	if _kind == "talk" and _page in ["request", "question"]:
		var answered := _page == "question"
		if answered: _answered = true
		_page = "topics"
		_present()
		if answered: topic_finished.emit(_topic)
		return
	_finish(_kind)


func _finish(result: String) -> void:
	_kind = ""
	_music.lower(false)
	_answers = []
	_stop_voice()
	_overlay.finish()
	finished.emit(result)


func _stop_voice() -> void:
	if is_instance_valid(_audio): _audio.stop_group(&"dialogue.voice")


func _exit_tree() -> void:
	if active(): _stop_voice()


func _highlight(i: int) -> void:
	if _selected == i: return
	_selected = i
	_overlay.highlight_answer(i)


func set_panel_open(open: bool) -> void:
	if not active() or _overlay.visible == (not open): return
	if open: _stop_voice()
	_overlay.visible = not open
	_overlay.set_process(not open)

func _input(event: InputEvent) -> void:
	if not active() or not _overlay.visible: return
	if _settings != null and (_settings.is_open() or _settings.is_menu_button_pointer_event(event)): return
	if not GlobalNavigationHud.document_for(event).is_empty(): return
	if event is InputEventMouse:
		var point: Vector2 = _overlay.transform.affine_inverse() * event.position
		if not _overlay.contains_pointer(point): return
		var hit := -1
		for i in _answers.size():
			if _overlay.answer_rect(i).has_point(point):
				hit = i
				_highlight(i)
				break
		if event is InputEventMouseButton and event.pressed:
			get_viewport().set_input_as_handled()
			if event.button_index == MOUSE_BUTTON_LEFT:
				if _answers.is_empty(): advance()
				elif hit >= 0: select_answer(hit)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				skip()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed(&"toggle_pause_menu") and event.keycode != KEY_ESCAPE: return
		match event.keycode:
			KEY_ESCAPE: skip()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: advance()
			KEY_UP, KEY_DOWN, KEY_TAB:
				if not _answers.is_empty():
					var step := -1 if event.keycode == KEY_UP or event.shift_pressed else 1
					_highlight(posmod(_selected + step, _answers.size()))
			_:
				if event.keycode < KEY_1 or event.keycode > KEY_9: return
				select_answer(event.keycode - KEY_1)
		get_viewport().set_input_as_handled()
