extends Node
## Реплики пролога. Выход из Д–01 не завершает сборы. Только выбор
## «отправляемся» возвращает сцене depart, после снятия сходней начинается oath.

signal finished(result: String)
signal topic_finished(index: int)

const INTERLUDE := preload("res://scenes/InterludeOverlay.tscn")
const STONE := preload("res://assets/arena/mechanisms/stone.png")
const ASK := ["А давай ты меня ещё раз спросишь?", "How about you quiz me again?"]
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
		["В лагере на левой стойке перед мишенями есть фиолетовое стекло. Поставь прибор рядом и дай залп.",
			"At camp, look for the violet glass on the left post in front of the targets. Place your instrument nearby and fire."],
	],
	"forgot": [
		["А чем мне стрелять?", "What am I going to shoot with?"],
		["Сходи домой за своим Фиолетовым. Он на столе, рядом со свитком. Разверни Чертёж и поставь его в любую вершину.",
			"Go home and fetch your Violet. It’s on the table beside the scroll. Unroll the Blueprint and put it on any vertex."],
	],
	"trial": [
		["Что ты хотел, чтобы я сделал на помосте?", "What am I supposed to do on the platform?"],
		["Встань в круг и сбей обе мишени. Если до второй волна не дойдёт, переставь Фиолетовый.",
			"Step into the circle and knock down both targets. If the wave falls short of the second, move your Violet closer."],
	],
	"second": [
		["И второй Фиолетовый тоже мой?", "Is that second Violet mine too?"],
		["Забирай. Вон он, у сетей под аркой. Без второго тебе с грузовой стрелой не управиться.",
			"Take it. It’s there, by the nets under the arch. You’ll need two to work the crane."],
	],
	"collect": [
		["Учитель, куда ты дел бинет?", "Teacher, what did you do with the bonnet?"],
		["Я свернул его и оставил у сетей в лагере. Забери свёрток и подвесь на крюк грузовой стрелы.",
			"I rolled it up and left it by the nets at camp. Pick up the bundle and hang it on the crane hook."],
	],
	"hang": [
		["Мне так и тащить парус по сходням?", "Am I supposed to lug this sail up the gangplank?"],
		["А я для чего стрелу строил? Вернись в лагерь, достань свёрток из Сумки и зацепи сетку за крюк.",
			"What did I build the crane for? Go back to camp, take the bundle out of your Bag and slip the net over the hook."],
	],
	"crane": [
		["Парус на крюке. Как мне повернуть стрелу?", "The sail’s on the hook. How do I swing the crane round?"],
		["У основания стрелы два стекла. Поставь по Фиолетовому с обеих сторон и дай залп. Дуга должна пройти через оба стекла.",
			"There are two lenses at the foot of the crane. Place a Violet on either side and fire. The arc needs to cross both lenses."],
	],
	"cargo": [
		["Парус доставлен. Что дальше, учитель?", "Sail delivered. What’s next, teacher?"],
		["Сними приёмник со стрелы, он подойдёт к лебёдке. А пока я привязываю бинет, погаси оба приёмника на помосте и выломай оттуда Фиолетовый.",
			"Take the receiver off the crane. It’ll fit the winch. While I lace on the bonnet, shut down both receivers on the platform and pry the Violet loose."],
	],
	"trial2": [
		["Тебе помочь с парусом?", "Want a hand with the sail?"],
		["Справлюсь. А ты ступай на помост. Сначала погаси оба приёмника, потом поддень Фиолетовый Ковырялкой.",
			"I’ll manage. Back to the platform with you. Shut down both receivers first, then pry the Violet loose with your Crossbar."],
	],
	"pickup": [
		["А где приёмник от лебёдки?", "Where’s the receiver for the winch?"],
		["Ты им только что парус перебрасывал. Сними со стрелы в лагере и принеси сюда, к мачте.",
			"You used it to swing the sail across. Take it off the crane at camp and bring it here to the mast."],
	],
	"mount": [
		["Приёмник я принёс. Куда его?", "I’ve brought the receiver. Where does it go?"],
		["Видишь пустую раму перед барабаном лебёдки? Вставь его туда.",
			"See the empty frame in front of the winch drum? Slide it in there."],
	],
	"find_pin": [
		["А чем закрепить приёмник?", "How do I secure the receiver?"],
		["Я оставил железный клин у сундука в лагере. Подбей им приёмник.",
			"I left an iron wedge by the chest at camp. Use that to hold the receiver in place."],
	],
	"fix": [
		["А он точно не вылетит?", "Are you sure it won’t fly out?"],
		["Вылетит, конечно. Железный клин тебе для чего? Подбей им приёмник.",
			"Of course it’ll fly out. What do you think the iron wedge is for? Wedge the receiver in."],
	],
	"find_handle": [
		["А чем ты обычно крутишь этот барабан?", "How do you usually turn the drum?"],
		["Той самой рукоятью, которую ты оставил дома на столе. Принеси её и вставь в ось слева.",
			"With the very crank you left on the table at home. Fetch it and fit it to the axle on the left."],
	],
	"turn": [
		["А рукоять куда?", "Where does the crank go?"],
		["Слева в оси квадратное гнездо. Вставь туда рукоять и выбери слабину.",
			"There’s a square socket in the left end of the axle. Fit the crank there and take up the slack."],
	],
	"hoist": [
		["Всё, поднимаем?", "Ready to hoist?"],
		["Поднимаем. Я придержу фал, а ты сведи дугу на двух стёклах лебёдки. Так же, как на стреле.",
			"Ready. I’ll hold the halyard. Strike an arc across the two lenses on the winch, just as you did on the crane."],
	],
	"third": [
		["Учитель, а как я его сниму? Он же привинчен.", "Teacher, how do I get it off? It’s bolted down."],
		["Вот уж не думал, что придётся уговаривать тебя что-нибудь сломать. Возьми Ковырялку и выломай Фиолетовый из помоста.",
			"I never thought I’d have to persuade you to break something. Take your Crossbar and pry the Violet off the platform."],
	],
	"trial3": [
		["Теперь-то я всё сдал?", "Have I passed everything now?"],
		["Я выставил на помосте три боевые мишени. Эти стреляют в ответ. Пока ты с ними разбираешься, я схожу за нашими вещами.",
			"I set up three live targets on the platform. These shoot back. I’ll fetch our things while you deal with them."],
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
		["Поток — разумное существо, источник Спектра. Он даёт миру свет и цвет и приводит во вращение диски Эллипса.",
			"The Stream is a sentient being, the source of the Spectrum. It gives the world light and color and sets the discs of the Ellipse spinning."],
		["А каково на него смотреть?", "And what's it like to look at it?"],
		["Понятия не имею. Я же отсюда ни разу не выбирался. Ты мне обещал показать.",
			"No idea. I've never been away from here. You promised you'd show me."],
	],
	[
		["Спроси меня про Эллипс.", "Ask me about the Ellipse."],
		["Что такое Эллипс?", "What is the Ellipse?"],
		["Огромный прут из Мёртвого металла, изогнутый в форме эллипса. В одном его фокусе находится Поток, в другом — Море обломков.",
			"A huge rod of Dead Metal bent into an ellipse. The Stream is at one focus, the Sea of Debris at the other."],
		["А что ты в прошлый раз поместил во второй фокус?", "And what did you put at the second focus last time?"],
		["Наш дом. Ты у меня тогда ещё полдня выяснял, далеко ли он от середины.",
			"Our house. You spent half the day asking me how far it was from the middle."],
	],
	[
		["Теперь про диски. Я даже все по порядку помню.", "The discs next. I even remember them all in order."],
		["Сколько дисков в Эллипсе и где на них живут люди?", "How many discs are there in the Ellipse, and where on them do people live?"],
		["Шестнадцать. Диски нанизаны на прут. Люди живут на наружной боковой поверхности каждого диска. Пока участок этой поверхности обращён к Потоку, там день. Потом наступает ночь.",
			"Sixteen. The discs are strung on the rod. People live on the outer rim of each disc. While a stretch of the rim faces the Stream, it's day there. Then night falls."],
		["Я про ночь не спрашивал.", "I didn't ask you about night."],
		["А ты всегда следующим спрашиваешь про ночь.", "You always ask about night next."],
	],
	[
		["А про ваших спросишь?", "Will you ask me about your people?"],
		["Кто такие Шлемоголовые?", "Who are the Helmetheads?"],
		["Странствующие воины. Служат проводниками, нанимаются на войну, берутся за опасные поручения. У них общие обычаи, а за кого сражаться, каждый решает сам.",
			"Wandering warriors. They work as guides, hire out as soldiers and take on dangerous jobs. They share the same customs, but each decides whom to fight for."],
		["Допустим, ты встречаешь троих за одним столом. Как узнаешь, кто у них старший?",
			"Suppose you meet three of them at the same table. How will you find out who's in charge?"],
		["Я им так и скажу, что ты велел узнать. А сам отойду подальше.",
			"I'll tell them you told me to find out. Then I'll stand well back."],
	],
	[
		["Давай про резонаторы. Только я сначала отвечу, потом покажу.", "Let's do Resonators. I'll answer first, then show you."],
		["Что такое Резонатор?", "What is a Resonator?"],
		["Прибор, выпускающий волну цветного света. В точках пересечения волн одинаковых или соседних цветов возникает резонанс.",
			"An instrument that emits a wave of colored light. Resonance occurs where waves of the same or adjacent colors intersect."],
		["А если дуга пройдёт мимо?", "And if the arc misses?"],
		["Переставлю резонатор. Учитель, я это уже с закрытыми глазами могу.",
			"I'll move the Resonator. Teacher, I can do this with my eyes shut by now."],
	],
]

var _overlay: InterludeOverlay
var _settings: SettingsMenu
var _audio: AudioRuntime
var _sheet: TextureRect
var _stone: TextureRect
var _kind := ""
var _page := ""
var _depart := false
var _advice := ""
var _broken := false
var _topic := 0
var _selected := 0
var _answers := []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_settings = get_node_or_null("/root/Settings") as SettingsMenu
	_audio = get_node_or_null("/root/Audio") as AudioRuntime
	if _settings != null:
		_settings.language_changed.connect(_on_language_changed)
	_overlay = INTERLUDE.instantiate()
	add_child(_overlay)
	_overlay.set_process_input(false)
	_overlay.finished.connect(_on_block_finished)
	_sheet = _prop(_overlay, PrologueFourRoomCatalog.OPEN_MAP, Vector2(358, 205))
	_stone = _prop(_sheet, STONE, Vector2(58, 54))
	_stone.position = Vector2(212, 70)
	_sheet.draw.connect(_draw_city)
	_stone.draw.connect(_draw_mark.bind(_stone, Vector2(30, 26), 2.2))
	_sheet.hide()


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


# На оригинальном листе есть только диски. В свободном поле между фокусами
# Астарим дорисовал город. Ромб на башне повторяется на обломке с окна.
func _draw_city() -> void:
	var ink := Color("472818cc")
	for roof in [
		[Vector2(133, 120), Vector2(136, 106), Vector2(142, 99), Vector2(148, 105), Vector2(156, 104), Vector2(157, 119)],
		[Vector2(181, 117), Vector2(182, 101), Vector2(190, 96), Vector2(198, 102), Vector2(201, 119)],
		[Vector2(130, 120), Vector2(151, 121), Vector2(171, 119), Vector2(207, 120)],
		[Vector2(155, 119), Vector2(158, 85), Vector2(178, 85), Vector2(181, 119)],
		[Vector2(152, 85), Vector2(161, 80), Vector2(168, 67), Vector2(174, 79), Vector2(184, 85), Vector2(152, 85)],
	]:
		_sheet.draw_polyline(PackedVector2Array(roof), ink, 1.2, true)
	for x in [139, 145, 151, 186, 192, 197]:
		_sheet.draw_line(Vector2(x, 108), Vector2(x, 113), ink, 1.6, true)
	_sheet.draw_arc(Vector2(168, 119), 8, PI, TAU, 12, ink, 1.3, true)
	_draw_mark(_sheet, Vector2(168, 97), 1)


func _draw_mark(item: CanvasItem, center: Vector2, scale: float) -> void:
	var mark := PackedVector2Array()
	for delta in [Vector2(-7, -5), Vector2(0, 5), Vector2(7, -5), Vector2(0, -9), Vector2(-7, -5)]:
		mark.append(center + delta * scale)
	item.draw_polyline(mark, Color("442315bf"), 1.3 * scale, true)
	item.draw_circle(center - Vector2.DOWN * 3 * scale, 1.6 * scale, Color("442315cc"), true, -1, true)


func active() -> bool:
	return not _kind.is_empty()


func begin(kind: String, context: Dictionary = {}) -> void:
	if active(): return
	_kind = kind
	_depart = context.get("depart", false)
	_advice = context.get("advice", "")
	_broken = context.get("broken", false)
	_page = context.get("page", "main")
	_topic = clampi(int(context.get("topic", 0)), 0, TOPICS.size() - 1)
	_selected = int(context.get("selected", 0))
	_present(int(context.get("index", 0)))


func snapshot() -> Dictionary:
	if not active(): return {}
	return {"kind": _kind, "depart": _depart, "page": _page, "topic": _topic,
		"advice": _advice, "broken": _broken,
		"selected": _selected, "index": _overlay._message_index}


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
			"В любую. Потом иди по мосткам в лагерь и спусти бинет перед мишенями. А я пока дорисую башню.",
			"Any of them. Then cross the bridge to camp and lower the bonnet in front of the targets. I’ll finish drawing this tower."),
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
		"Давай сюда край. Пока я сворачиваю парус, выйди в круг и сбей обе мишени.",
		"Pass me that end. Step into the circle and knock down both targets while I roll up the sail."))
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
				"Вижу, ты уже подвесил бинет. Теперь проведи дугу через оба стекла у основания стрелы. Я приму груз на палубе.",
				"I see you’ve hung up the bonnet. Now strike an arc across both lenses at the foot of the crane. I’ll catch the load on deck.")
		"hang":
			order = PrologueFourRoomCatalog._line(
				"Раз уж свёрток у тебя, зацепи сетку за крюк грузовой стрелы. Перебрось мне бинет, я приму на палубе.",
				"Since you’ve got the bundle, slip the net over the crane hook. Swing the bonnet across to me. I’ll catch it on deck.")
		_:
			order = PrologueFourRoomCatalog._line(
				"Я свернул бинет и оставил у сетей. Забери свёрток, подвесь на крюк грузовой стрелы и перебрось мне. Я приму на палубе.",
				"I rolled up the bonnet and left it by the nets. Pick up the bundle, hang it on the crane hook and swing it across to me. I’ll catch it on deck.")
	return [
		PrologueFourRoomCatalog._line(
			"Вот и второй. Я, признаться, не ожидал, что из одного куска коралла и разбитого кристалла ты сумеешь сделать столько мусора.",
			"Here’s the second one. I confess I never thought you could make so much debris out of a single lump of coral and a broken crystal."),
		PrologueFourRoomCatalog._colorless_line(
			"А ты посмотри, как он работает! Я бы и третий сделал, только у меня кристаллы кончились.",
			"Just watch it work! I’d have made a third one, but I ran out of crystals."),
		PrologueFourRoomCatalog._line(
			"Когда переправишь мне парус, выломай третий из помоста у дальних перил. Только сперва погаси оба приёмника по бокам, а то опять до самого дома полетишь.",
			"Once you’ve sent me the sail, pry the third one off the platform by the far railing. Shut down both receivers first, unless you fancy another flight all the way home."),
		order,
		PrologueFourRoomCatalog._colorless_line(
			"А ты успеешь добежать до корабля, учитель?",
			"Think you can reach the ship in time, teacher?"),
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
		lines[i].stone = i >= 2
	lines.append_array(PrologueFourRoomCatalog.story09_dialogue("prologue.astarim.battle.entry").messages)
	return lines


func _talk(language: String) -> Array:
	var lang := 1 if language == "en" else 0
	match _page:
		"advice":
			var q: Array = ADVICE[_advice][0]
			return [PrologueFourRoomCatalog._colorless_line(q[0], q[1]), _reminder()]
		"request":
			return [PrologueFourRoomCatalog._colorless_line(ASK[0], ASK[1])]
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
		_answers.append(LEAVE[lang])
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
		"talk": config.messages = _talk(language)
		"oath": config.messages = _oath()
		"loss": config = PrologueFourRoomCatalog.legacy_dialogue(&"loss")
		"legacy": config = PrologueFourRoomCatalog.legacy_dialogue(&"received")
		"map": config = PrologueFourRoomCatalog.first_map_dialogue()
		_:
			push_error("Unknown prologue dialogue: " + _kind)
			_finish(_kind)
			return
	config.portrait_crop_fraction = .64
	config.in_field = true
	config.start_index = index
	_overlay.show_interlude(config, language)
	_refresh_sheet()


func _refresh_sheet() -> void:
	var line: Dictionary = _overlay._messages[_overlay._message_index]
	_sheet.visible = line.get("chart", false)
	if not _sheet.visible: return
	_stone.visible = line.get("stone", false)
	var field := _overlay._surface.get_global_rect()
	_sheet.position = (Vector2(field.get_center().x, _overlay._panel.global_position.y - 12)
		- Vector2(_sheet.size.x * .5, _sheet.size.y)).round()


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
			_finish("talk")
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
		_page = "topics"
		_present()
		if answered: topic_finished.emit(_topic)
		return
	_finish(_kind)


func _finish(result: String) -> void:
	_kind = ""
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
