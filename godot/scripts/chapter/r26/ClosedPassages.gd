extends RefCounted

const War := preload("res://scripts/chapter/r26/War.gd")

## What the traveller can see from here. Only visible approaches belong here.
## Hidden paths (e.g. behind the four seals), completed detours and alternate
## destinations at an already active door must not gain a second marker.
static func visible_at(h, exits: Dictionary) -> Dictionary:
	var w = h.world
	match w.screen:
		"ferry":
			return {"shore":"С берега на берег я, пожалуй, докричусь. А вот доплыву ли в этом наплечнике?"}
		"d01/entry":
			if not w.has_fact("result:L1"):
				return {"port":"Вон порт. Отсюда бы напрямик вдоль стены… Как раз мимо его зубов."}
		"d01/gap":
			if not w.has_fact("result:L1"):
				return {"d01/A4":"Слышно, как бьётся. Прямо за этой плёнкой. Интересно, она с обеих сторон так натянута?"}
		"beacon":
			if w.has_fact("flag:signal"):
				return {"camp":"Вон откуда мне ответили! Где же у Учителя на Карте эта башня?"}
			return {"camp":"Вдоль берега тянутся красные шатры. А за стеной торчит башня. Видно им оттуда наш маяк?"}
		"parade":
			if not w.has_fact("result:S1.2") and not h.step("S1.2/O1"):
				if h.step("S1.2/G3"):
					return {"town":"Рахн со всей свитой ждёт поклона трёх птиц. А если они так и будут кланяться по очереди?"}
				if h.step("S1.2/G2"):
					return {"town":"Я-то думал, дорогу открывает дозор. А тут у них целая церемония со штандартами."}
				return {"town":"Под аркой места на целый обоз. А меня одного дозор разворачивает."}
		"pilots":
			return {"line":"От моста я увижу весь караван. А как узнать, на каком корабле меня ждут?"}
		"wharf":
			if h.step("S2.2/N2") and not w.has_fact("cross:N"):
				return {"strait":"Течение уже тянет лодку к проливу. Сперва прилажу рулевое весло."}
		"red":
			if not w.has_fact("flag:deck") and not w.has_fact("result:L4"):
				return {"d04/deck":"Лестница до самого настила. Пожалуй, сверху я бы и спустился. Снизу меня туда вряд ли пустят."}
		"d05/entry":
			if not exits.has("d05/workers") and exits.has("d05/A1"):
				return {"d05/light":"Лестница уходит под мост. В темноте что-то звенит. Опять латы?"}
		"d05/light":
			return {"d05/dawn":"Три ступеньки я ещё различаю. А дальше? Хоть бы сюда немного света."}
		"d05/dawn":
			if not w.has_fact("result:L5") and not h.step("L5/G1") and not h.step("L5/S1"):
				if not War.guards(w) or w.recall("o231").has("order"):
					return {"d05/workers":"Эти ступеньки ведут под мост. И что я там в темноте разгляжу?"}
		"d05/helm":
			return {"d05/remains":"Там ещё лежат латники. Посмотрю сперва, как у этого шлем держится."}
		"d05/remains":
			return {"d05/entry":"Во двор по этой лестнице. Погодите, мы же ещё не всех собрали."}
		"cat":
			return {"road":"За лесами видна дорога к морю. А мне, выходит, опять в обход через мастерские."}
		"glass":
			if not w.has_fact("result:L6") and not h.step("L6/O2"):
				return {"d06/lift":"Прямо над двором лебёдка. Сюда бы лестницу."}
		"d06/lift":
			return {"d06/A4":"За лебёдкой ещё одна балка. А если я туда уйду, как потом сюда вернуться?"}
		"d06/A5":
			if w.cleared("d06/A5") and not h.step("L6/S2") and not h.step("L6/O2") and not w.has_fact("result:L6"):
				return {"d06/rose":"Отсюда до верхнего ребра всего ничего. Птичка вон одним взмахом долетела."}
		"d06/outside":
			return {"d06/down":"За углом ещё один настил. Мимо этой перекладины разве что боком. И то без наплечника."}
		"d06/down":
			return {"cat":"Вниз-то я и сейчас спущусь. А площадки так и останутся висеть перед носом у всех, кто придёт полюбоваться собором?"}
		"d06/mould":
			return {"cat":"Вниз и опять наверх? Уж лучше за один раз со всеми пролётами управлюсь."}
		"d06/rose":
			return {"cat":"Вот тут бы я и перешёл на ту сторону. Будь у меня ноги раза в три длиннее."}
		"d07/pane":
			return {"hub":"Лестница наверх. Погоди, а кто это там за стеклом?"}
		"line":
			if w.has_fact("result:S1.3:g"):
				return {"d09/entry":"Через мост теперь хоть бегом. Только Карту унесёт, пока я до него добегу."}
			if h.step("0.4.4/P4") and not w.has_fact("result:S1.3"):
				if w.cleared("d08/A3"):
					return {"d08/entry":"Если пойти ещё раз так же, назад я уже вряд ли дойду. Где там наша Карта?"}
				return {"d08/entry":"Отсюда вся дорога как на ладони. Дай-ка я сначала погляжу, что Крон разложил на камне."}
		"d08/entry":
			if w.cleared("d08/A3"):
				return {"d08/A4":"Пока здесь передышка, вернусь к камню. Надо решить, как идти дальше."}
		"start":
			if h.step("S1.3/O4"):
				if h.step("S2.3/O1"):
					return {"d09/entry":"Крон еле на ногах стоит. Кто же его потащит по этим ступенькам?"}
				return {"d09/entry":"До самого верха пешком? Я только что выиграл гонку. Где моя колесница?"}
			if w.has_fact("item:Лодка") and not w.has_fact("visited:d08/A1"):
				return {"d08/A9":"Первый поворот я отсюда вижу. И лодка моя стоит прямо у старта."}
	return {}
