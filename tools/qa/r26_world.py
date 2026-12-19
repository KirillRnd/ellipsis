"""Chapter one r26. Conditions and consequences shared by the atlas, QA and Godot.

Only persistent facts live here. The scene detects the interaction itself
(a real salvo, spoken line, hand movement or completed encounter).
"""


def all_of(*args):
    parts = []
    for arg in args:
        for value in arg["all"] if isinstance(arg, dict) and "all" in arg else [arg]:
            if value is not True and value not in parts:
                parts.append(value)
    if not parts:
        return True
    return parts[0] if len(parts) == 1 else {"all": parts}


def any_of(*args):
    return args[0] if len(args) == 1 else {"any": list(args)}


def no(value):
    return {"not": value}


def done(ref):
    return "step:" + ref


def steps(refs):
    return all_of(*map(done, refs.split()))


def some(refs):
    return any_of(*map(done, refs.split()))


def item(name):
    return "item:" + name


def reward(n):
    return any_of(*(f"reward:{n}:{p}" for p in "gso"))


CROSSES = all_of("cross:E", "cross:W", "cross:N")
ANY_CROSS = any_of("cross:E", "cross:W", "cross:N")
MARKS = ("mark:boat", "mark:shell", "mark:old1", "mark:old2")
FIRST = item("Первый Синий")
SECOND = item("Второй Синий")
INTRO = done("S2.1/intro4")
WELL = "clear:d07/B6"
SLUICE = "clear:d04/B8"
FINAL = "flag:ready"
DOOR = "clear:d09/B1"

# The same item can have a caption in the atlas and a shorter inventory name.
NAMES = {
    "Собранный усилитель": "Ребро · полоса",
    "Вставка под плитой": "Ребро · отражение",
    "Первая расписка": "Расписка",
    "Первый Синий резонатор": "Первый Синий",
    "Запечатанное письмо": "Письмо",
    "Вставка с двумя соловьями": "Ребро · повтор",
    "Льняная прядь": "Лён",
    "Маленькая роза": "Роза",
    "Сросшиеся осколки": "Осколки",
    "Центральный усилитель": "Центр · возврат волн",
}
GIVE = {
    "S1.1/J1": "Журнал",
    "P1/R1": "Ребро · полоса",
    "P2/B1": "Ребро · отражение",
    "L1/P10": "Гирька Ладьи",
    "L1/P9": "Расписка",
    "0.2/R1": "Первый Синий",
    "S1.2/P1": "Письмо",
    "S1.2/S2": "Железный палец",
    "L3/S1": "Походные печати",
    "P4/K3": "Ребро · повтор",
    "S2.2/N2": "Рулевое весло",
    "S2.2/N3": "Лодка",
    "S2.2/N4": "Второй Синий",
    "L6/K1": "Роза",
    "P3/P5": "Центр · возврат волн",
    "S1.3/23": "Лента победителя",
}
FLAGS = {
    "S1.1/J1": "journal",
    "L1/G1": "membrane",
    "L1/K03": "sling",
    "L2/G4": "eyes",
    "0.2/P2": "glass signal",
    "S1.2/D1": "field",
    "S1.2/G4": "procession",
    "L3/G2": "audience",
    "L3/G3": "fan",
    "L3/S2": "seals",
    "P4/W1": "branches",
    "P4/W3": "fruit",
    "S2.2/E2": "berth",
    "0.4/K1": "imprint aligned",
    "0.4.4/K42": "ready",
    "L4/P3": "deck",
    "L4/K07": "repaired",
    "L4/G3": "water",
    "L4/G4": "mounted canal gardens",
    "L5/B2": "defeated",
    "L5/28": "peace",
    "L6/P2": "ladder",
    "L6/M1": "shards",
    "L6/G1": "arch",
    "L6/G2": "graft",
    "L6/G3": "span",
    "P3/P4": "pane",
    "P3/R1": "varn",
    "S2.4/P3": "credits",
}
# 0.1 and L2 describe the same crossing. The first is a projection for the map.
SEA = dict(
    zip("P1 O1 G1 G2 G3 G4 K1 S2 A1 A2 A3 C1 P3".split(), "H1 O1 G1 G1 G2 G3 S1 S2 A1 A2 A3 C1 P3".split())
)
PATH = {"W": "s", "E": "g", "N": "o"}
LOCKS = {
    "S1.1": ("G1", "S1", "O3"),
    "L1": ("B6", "08", "09"),
    "L2": ("G4", "S2", "13"),
    "S1.2": ("G2", "S4", "O1"),
    "L3": ("G3", "S2", "O2"),
    "L4": ("G5", "S3", "O4"),
    "L5": ("28", "S1", "O1"),
    "L6": ("G2", "S2", "O2"),
    "S1.3": ("fight:g", "fight:s", "O1"),
}
VIOLET = ["player-violet-tyrian", "player-violet-lissajous", "player-violet-third"]
EQUIPMENT = {
    "initial": VIOLET,
    "vertices": {**dict.fromkeys(VIOLET, True), "player-blue-first": FIRST, "player-blue-second": SECOND},
    "edges": {
        "cron": item("Ребро · полоса"),
        "niche": item("Ребро · отражение"),
        "garden": item("Ребро · повтор"),
        **{p: all_of(item("Путевой усилитель"), "reward:5:" + p) for p in "gso"},
    },
    "centers": {"varn": item("Центр · возврат волн")},
}
OBSERVATIONS = {
    "flag:invited": dict(
        screen="camp",
        when=all_of(done("S1.2/G1"), item("Письмо")),
        title="Пригласить Рахна со свитой",
        before="S1.2/G2",
    ),
    "flag:span_down": dict(
        screen="market",
        when=all_of(done("S1.2/S2"), item("Письмо")),
        title="Отпустить противовес и опустить пролёт",
        before="S1.2/S4",
    ),
    "flag:heard_reply": dict(screen="port", when=no("result:L2"), title="Запомнить ответ грузчиков"),
    "flag:answered": dict(
        screen="z10",
        when=all_of("flag:knock", no(done("P3/I1"))),
        title="Дважды стукнуть по камню. Варн отзывается.",
    ),
    **{
        m: dict(screen="d01/hold", when=True, title="Клеймо · " + label)
        for m, label in zip(MARKS, ("Ладья", "Раковина", "Старый дом I", "Старый дом II"))
    },
    "flag:glass": dict(screen="beacon", when=FIRST, title="Стекло поста зажжено волной С"),
    "flag:fan": dict(screen="garden", when=FIRST, title="Павлин раскрыл хвост"),
    "flag:imprint": dict(screen="z06", when=SECOND, title="Отпечаток на модели Тиу"),
    "flag:branch_left": dict(screen="garden", when=True, title="Первый соловей у плода"),
    "flag:branch_right": dict(screen="garden", when=True, title="Второй соловей у плода"),
}

# Order-independent journal. Lines record only things the player already knows.
JOURNAL = {
    "S1.1/J1": "Рахн. Местный правитель.",
    "S1.1/P3": "Чтобы добраться до Таши-Ло, надо найти дорогу с Фиолетового диска.",
    "S2.1/V2": "Уговор с Варном. Встретиться у Светового колодца.",
    "P1/T1": "Крон отдаст мне усилитель, если я соберу и откалибрую его.",
    "L1/P4": "Разносчику не заплатили. Тележка пуста, хотя оба склада полны.",
    "L1/P1": "В погрузочной книге два клейма. Раковина и Ладья отправили серебро на одном судне.",
    "L1/P2": "Ряд клейм отразился в серебре. В переборке виден пролом.",
    "L1/K03": "Сундуки Ладьи и Раковины в трюме. Под обшивкой есть и более старые слитки. Строп ведёт к складам.",
    "L2/P1": "Старый кормчий больше не поёт. Большие корабли стоят со вчерашнего дня.",
    "L2/G1": "Преемница помнит ответ с лодки. Как начинали с берега?",
    "L2/G2": "«Мыс за мысом, глаз за глазом…» На улице ответили «Третью пену пропусти!»",
    "0.2/R1": "Снял с маяка первый Синий. На эмали скол, в швах соль.",
    "0.2/M1": "За стеной ответила башня с полей Карты Астарима.",
    "S1.2/P1": "У меня письмо Рахна для городского дозора.",
    "L3/K2": "Брат и сестра оба хотели уступить трон. Орум отказался обращать их ради этого.",
    "S2.2/J0": "С Синего есть три дороги. Проверю каждую.",
    "S2.2/W2": "Капитан взял меня на борт во Внешней гавани.",
    "S2.2/E2": "В книге рейсов нашлось место корабля Астарима в караване.",
    "S2.2/N2": "Со Старых пристаней я смогу уйти на собственной лодке.",
    "S2.2/W4": "× Внешняя гавань. Красные перекрыли рейд.",
    "S2.2/E4": "× Караванный пролив. У моста стоят Красные.",
    "S2.2/N4": "× Узкий пролив. Вернулся к причалу. Снял с лодки второй Синий.",
    "S2.2/P3": "Все три выхода перекрыты. Попробую договориться с Красными.",
    "0.4/K1": "К следующему Сближению берега снова совпадут.",
    "0.4/P3": "Красные не пропустят Империю. Золотые не отдадут пролив. Ждать можно годами.",
    "L4/P1": "От мельницы видна пустая опора. У Красных на суше застряла баржа.",
    "L4/P3": "С настила можно вернуться к барже или спуститься под площадь.",
    "L5/P1": "У одного дома сохранилась клятва, у другого — двое с поднятыми забралами в луче солнца.",
    "L5/T2": "С первым лучом бой прервался. Оба старших по-прежнему в шлемах.",
    "L5/G1": "Каждый боится заключить мир с самозванцем. Кто за них поручится?",
    "L6/P1": "Каменщик показал мне будущий собор в зеркале. Наверху все пролёты разные.",
    "L6/P2": "Лестница опущена. Из двора можно вернуться к подъёмнику.",
    "P3/P1": "В книге Тиу две подписи Варна. Первая зачёркнута.",
    "P3/P4": "Варн у колодца. Теперь можно спуститься прямо от Тиу.",
    "P3/R1": "В колодце тихо. Винтовка Варна осталась у стены.",
    "P3/T1": "Тиу зачеркнул вторую строку Варна.",
    "0.4.4/K42": "Крон расстелил карту у камня. Дозор ещё за мостом. Моя лодка у трибун.",
    "S2.3/P1": "Крон открыл дорогу к проливу. Он обещал догнать меня.",
    "S2.4/P1": "Крон догнал меня у скамьи.",
    "S1.1/03": "Фиолетовая дуга дотянулась до Приёмника. Паром пришёл за нами сам.",
    "S1.1/04": "Освободил тормоз. Переправились вдвоём с Рахном.",
    "S1.1/05": "До другого берега дошли пешком.",
    "L1/07": "Левиафан мёртв. К вечеру портовые краны разгрузили только часть казны.",
    "L1/08": "Ладья отдала зерно за пурпур Раковины. Серебро осталось в Левиафане.",
    "L1/09": "За зерно я отдал долю в проглоченной казне. Сдачу мне дали той же казной.",
    "L2/11": "На корме она подхватила песню и взяла румпель.",
    "L2/12": "Когда огни сошлись, она повернула. В следующий раз здесь пройдут и без песни.",
    "L2/13": "Двадцать одна гряда. Прошёл без песни.",
    "S1.2/14": "Город первым признал Рахна правителем Фиолетового диска.",
    "S1.2/15": "Красные идут над рынком. Внизу снова торгуют.",
    "S1.2/16": "Рахн сам отвёз своё письмо. Пока он ехал, обе стороны перестали стрелять.",
    "L3/17": "Государыня выслушала первого просителя прямо за верстаком. Она видела его в перьях павлина.",
    "L3/18": "Государь в отъезде. Канцелярии сами ставят печати.",
    "L3/19": "«Высочайших возражений не последовало». Так длилось уже три года.",
    "L4/24": "Воду провели к мельнице и садам. Красные увели баржу своим ходом.",
    "L4/25": "Каменные плиты сомкнулись в стену. Река осталась в старом русле.",
    "L4/26": "Нижние улицы стали каналами. Теперь у каждой верхней двери причал.",
    "L5/28": "Семьи назвали обоих старших. Те заключили мир, так и не сняв шлемов.",
    "L5/29": "В проломе тихо. Оба дома готовятся хоронить своих.",
    "L5/30": "Обе реликвии разбиты. Воевать соседи так и не пошли.",
    "L6/31": "Свет сквозь сросшееся стекло упал точно туда, куда указал дед каменщика.",
    "L6/32": "Кружало переставили к следующей арке. Подошли все камни.",
    "L6/33": "Леса сняты. Птица пролетела между рёбрами собора и вернулась в гнездо.",
    "S1.3/21": "Рыцарь прикрыл меня от Рахна. За столом вместе сидят Синие и Золотые.",
    "S1.3/22": "Крон принял сдачу Рахна. У Золотых остался целый свежий отряд.",
    "S1.3/23": "Я пришёл первым. «Ты ведь видел нас с воды?»",
    "S2.3/S2": "Рыцарь убил сдавшегося Рахна.",
}

# The paper records routes. Only the journal crosses out failed attempts.
ROUTES = {"W": "Внешняя гавань", "E": "Караванный пролив", "N": "Старые пристани · Узкий пролив"}
MAP_NOTES = {
    "0.1/M1": dict(when=done("0.1/M1"), title="Другой заход у двойной арки"),
    "0.2/M1": dict(when=done("0.2/M1"), title="Башня у действующей гавани"),
    **{key: dict(when=done("S2.2/J0"), title=title) for key, title in ROUTES.items()},
}
TASKS = {key: dict(when=done("S2.2/J0"), title=title, closed="cross:" + key) for key, title in ROUTES.items()}


def build_events(w):
    # A step describes one interaction. Travel columns in the atlas can include
    # several screens. Only the screen where the action concludes can commit it.
    events = {}
    locations = {
        "S1.1/03": "ferry",
        "S1.1/04": "ferry",
        "S1.1/05": "ferry",
        "L1/07": "d01/entry",
        "L1/08": "z02",
        "L1/09": "stores",
        "L2/O1": "song",
        "L2/13": "beacon",
        "S1.2/16": "camp",
        "S1.2/S4": "gates",
        "S1.2/G2": "gates",
        "S1.2/P3": "town",
        "S2.2/J1": "harbor z28 line",
        "S2.2/P3": "harbor z28 line",
        "S2.2/E2": "z26",
        "S2.2/N2": "z27",
        "S2.2/W3": "roads",
        "0.4/P3": "quay",
        "0.4.4/P2": "district",
        "S2.3/P3": "d09/entry",
        "L3/K1": "z05",
        "L3/S2": "z05",
        "L4/G3": "d04/barge",
        "L4/G4": "d04/mill",
        "L5/B1": "d05/A1 d05/A2 d05/A3 d05/A4",
        "L5/28": "d05/dawn",
        "L6/S3": "d06/mould",
        "P3/P4": "z10",
        "P3/X1": "hub",
        "P3/P8": "hub",
        "P3/J1": "d07/pane",
    }
    # Prerequisites follow the first forward arc unless the diagram shows a
    # branch, hint, return or shared screen. Explicit joins below never require
    # the player to use a hint, read the journal or select a future ending.
    rules = {}
    automatic = set()

    def chain(k, seq, initial=True):
        expr = initial
        for n in seq.split():
            key = k + "/" + n
            rules[key] = expr
            expr = done(key)

    def auto(k, seq):
        automatic.update(k + "/" + n for n in seq.split())

    for k, quest in w.quests.items():
        for a, b, *_ in quest.get("edges", []):
            rules.setdefault(k + "/" + b, done(k + "/" + a))
    chain("S1.1", "P1 J1 H1")
    auto("S1.1", "P1 H1 03 04 05 P3")
    rules["S1.1/P3"] = "result:S1.1"
    chain("S2.1", "intro1 intro2 intro3 intro4", "result:S1.1")
    auto("S2.1", "intro1 intro2 intro3 intro4")
    topics = {}
    for topic in w.quests["S2.1"]["topics"]:
        ref = "S2.1/" + topic["id"]
        topics[ref] = topic
        rules[ref] = all_of(
            INTRO,
            {
                "": True,
                "new": no("flag:name"),
                "alive": all_of("flag:name", no("flag:death")),
                "name": "flag:name",
                "death": "flag:death",
            }[topic["when"]],
        )
    chain("P1", "W0", INTRO)
    chain("P1", "T1 K1 K2 F1 K3 F2 R1", "flag:bench")
    auto("P1", "W0 T1")
    chain("P2", "T1")
    chain("P2", "F1", no(FIRST))
    chain("P2", "L1", all_of(FIRST, no(done("P2/M1"))))
    chain("P2", "M1 X1", all_of(FIRST, done("P2/T1"), no(done("P2/L1"))))
    chain("P2", "R1", done("P2/M1"))
    chain("P2", "K1 B1", FIRST)
    auto("P2", "T1 L1 M1 R1")
    chain("0.1", "M1", no("visited:hub"))
    rules["0.1/P1"] = True
    auto("0.1", "P1")
    chain("L1", "P4")
    chain("L1", "P1 P3")
    chain("L1", "K11 P6 P7 P8 P9", done("L1/P1"))
    chain("L1", "P2 K03", all_of(*MARKS))
    chain("L1", "G1", all_of(*MARKS))
    chain("L1", "P10", "flag:sling")
    chain("L1", "K02 P11", all_of(item("Гирька Ладьи"), item("Мерная полоска")))
    rules["L1/P8"] = any_of(done("L1/P7"), "flag:sling")
    rules["L1/P5"] = "result:L1"
    auto("L1", "P2 07 P5")
    chain("L2", "P1")
    chain("L2", "G1 G2 G3 G4 11", done("L2/P1"))
    rules["L2/G3"] = all_of(done("L2/G1"), any_of(done("L2/G2"), "flag:heard_reply"))
    chain("L2", "K1 S2 12", done("L2/P1"))
    chain("L2", "C1", any_of("result:L2:g", "result:L2:s"))
    rules["L2/P3"] = "result:L2"
    auto("L2", "P1 11 12 13 C1 P3")
    chain("0.2", "P1 K1 K2 B1 R1 P2 M1 P3", "result:L2")
    auto("0.2", "P1 P3")
    chain("S1.2", "P1", "flag:signal")
    chain("S1.2", "O1 O2 16", item("Письмо"))
    chain("S1.2", "G1 G2 G3 G4 14", "flag:field")
    chain("S1.2", "S1 K04 S2 S4 15", "flag:field")
    for key, rule in OBSERVATIONS.items():
        if "before" in rule:
            ref = rule["before"]
            rules[ref] = all_of(rules[ref], key, item("Письмо"))
    chain("S1.2", "P3 P5", "result:S1.2")
    auto("S1.2", "D1 14 15 16 P3 P5")
    chain("L3", "P1")
    chain("L3", "P2")
    chain("L3", "P3")
    chain("L3", "K1 K2", steps("L3/P2 L3/P3"))
    rules["L3/X1"] = "result:L3"
    auto("L3", "17 18 19 X1")
    chain("P4", "P1")
    chain("P4", "W1 K1 K2")
    chain("P4", "W2", "flag:branches")
    chain("P4", "W3 K3 R1", all_of("flag:branches", FIRST))
    auto("P4", "W2")
    chain("S2.2", "P1 M1 J0", "result:S1.2")
    chain("S2.2", "W2 W3 W4", done("S2.2/J0"))
    chain("S2.2", "N2 N3", done("S2.2/J0"))
    chain("S2.2", "N4", all_of("visited:strait", item("Лодка")))
    chain("S2.2", "E2 E3 E4", done("S2.2/J0"))
    rules.update({"S2.2/J1": ANY_CROSS, "S2.2/P3": CROSSES})
    auto("S2.2", "J0 W3 W4 E3 E4 J1 P3")
    chain("0.4", "P1 P2 K1 P3 P4", CROSSES)
    chain("0.4.4", "P1", done("0.4/P4"))
    for i, cond in enumerate([no("flag:pane"), all_of("flag:pane", no(WELL)), WELL]):
        rules["0.4.4/V" + str(i)] = all_of(done("0.4.4/P1"), cond, no(some("0.4.4/V0 0.4.4/V1 0.4.4/V2")))
    chain("0.4.4", "P2 P3 P4 K42", some("0.4.4/V0 0.4.4/V1 0.4.4/V2"))
    auto("0.4.4", "V0 V1 V2 P2 P3 P4")
    chain("S1.3", "P1", FINAL)
    chain("S1.3", "O1", all_of(FINAL, done("S1.3/P1"), no("visited:d08/A1")))
    auto("S1.3", "P1 G4 S4 21 22 23")
    for p in "gso":
        chain("S2.3", " ".join(p.upper() + str(i) for i in range(1, 5)), "result:S1.3:" + p)
    chain("S2.3", "P1 P3", some("S2.3/G4 S2.3/S4 S2.3/O4"))
    auto("S2.3", "G4 S4 O4 P1 P3")
    chain("S2.4", "R1 W1 P1 K1 P2 P3", DOOR)
    auto("S2.4", "R1 P1 K1 P2 P3")
    chain("L4", "P1")
    chain("L4", "K07", item("Лён"))
    chain("L4", "P3", "clear:d04/A5")
    chain("L4", "G2 G3", all_of("flag:deck", done("L4/G1")))
    chain("L4", "G4 G5", all_of(SLUICE, "flag:water", item("Синий маяк")))
    chain("L4", "S2 S3", all_of(SLUICE, no("flag:water")))
    chain("L4", "O1 O3 O4")
    auto("L4", "P3 G3 24 25 26")
    chain("L5", "P1")
    chain("L5", "O1")
    chain("L5", "T1 T2 G1 G2 G3 28", "clear:d05/A4")
    chain("L5", "K1 S1 S2 29", done("L5/B2"))
    auto("L5", "T2 29 30")
    chain("L6", "P1")
    chain("L6", "K1")
    chain("L6", "P2", "clear:d06/A3")
    chain("L6", "K09", "clear:d06/A5")
    chain("L6", "M1", all_of(item("Роза"), item("Осколки")))
    chain("L6", "G1 G2 G3 31", all_of(SECOND, done("L6/M1")))
    chain("L6", "S1 S2 S3 32", done("L6/M1"))
    chain("L6", "O1 O2 O3 O4 33", done("L6/K09"))
    chain("L6", "P3", "result:L6")
    auto("L6", "31 32 33")
    chain("P3", "J0", "flag:knock")
    chain("P3", "P1", all_of(done("S2.2/P1"), no(done("P3/T1"))))
    chain("P3", "H1")
    chain("P3", "P4 I1", "clear:d07/A3")
    chain("P3", "P8 J1", all_of("flag:pane", no(WELL)))
    chain("P3", "R1 P5", WELL)
    chain("P3", "X1", all_of(WELL, no(item("Центр · возврат волн"))))
    chain("P3", "T1", WELL)
    auto("P3", "J0 I1 P8 J1 R1 X1")

    if __package__:
        from . import r26_gates as gates
    else:
        import r26_gates as gates
    for ref, (title, text) in w.actions.items():
        k, n = ref.split("/")
        route = [w.canon(i) for i in w.steps[ref].split()]
        sites = locations.get(ref, route[-1]).split()
        condition = rules.get(ref, True)
        if sites[-1] in w.arena:
            condition = any_of(*("clear:" + s for s in sites))
            if k == "S1.3" and n[0] in "GSO":
                condition = all_of(condition, "fight:" + n[0].lower())
            if k == "S2.3":
                condition = all_of(condition, rules[ref])
            if k == "L4" and n.startswith("B8"):
                condition = all_of(condition, "flag:water" if n.endswith("G") else no("flag:water"))
            if ref == "L5/B2":
                condition = all_of(condition, done("L5/B1"), "flag:posts_clear")
            if ref == "L5/B1":
                condition = "clear:d05/A4"
            automatic.add(ref)
        # One physical transition seen from the two views of the crossing.
        if k == "0.1" and n not in ("M1", "P1"):
            source = next(a for a, b in SEA.items() if b == n)
            condition = done("L2/" + source)
            sites = locations.get("L2/" + source, w.steps["L2/" + source].split()[-1]).split()
            automatic.add(ref)
        if k in ("L1", "L3", "L4", "L6", "S1.2", "S1.3") and ref not in (
            "L1/P5",
            "L3/X1",
            "L6/P3",
            "S1.2/P3",
            "S1.2/P5",
            "S1.2/U1",
            "S1.2/U2",
        ):
            condition = all_of(condition, no("result:" + k))
        if k in ("L4", "L6", "S1.2", "L3") and n not in ("P3", "P5", "U1", "U2", "X1"):
            branch = w.ends.get(ref, n[0].lower())
            for path, lock in zip("gso", LOCKS[k]):
                if path != branch:
                    condition = all_of(condition, no(done(k + "/" + lock)))
        effects = ["flag:" + flag for flag in FLAGS.get(ref, "").split()]
        if ref in GIVE:
            effects.append(item(GIVE[ref]))
        if ref in topics and topics[ref]["event"]:
            effects.append("flag:" + topics[ref]["event"])
        if ref in w.ends:
            effects.extend(["result:" + k, "result:" + k + ":" + w.ends[ref]])
        if k == "S2.2" and n[0] in PATH:
            if n[1] == "2":
                effects.append("point:" + n[0] + ":" + PATH[n[0]])
            elif n[1] == "4":
                effects.append("cross:" + n[0])
        journal = JOURNAL.get(ref, "")
        if ref in w.ends:
            assert journal, ref
        events[ref] = {
            "title": title,
            "text": text,
            "screens": sites,
            "route": route,
            "when": all_of(condition, gates.choice_open(ref)),
            "set": effects,
            "auto": ref in automatic,
            "journal": journal,
            "remove": [],
        }
        if ref in w.reg["on_site"]:
            events[ref]["interaction"] = w.reg["on_site"][ref]
        if ref in w.skip:
            normal = events[ref]["when"]
            events[ref]["bypass"] = dict(
                screen=w.skip_at[ref], text=w.skip[ref], when=no("result:L4") if ref == "L4/K07" else normal
            )
            if ref == "L4/K07":
                events[ref]["bypass"]["remove"] = []
    for ref, names in {
        "L1/08": ["Гирька Ладьи"],
        "L1/09": ["Расписка"],
        "S1.2/O1": ["Письмо"],
        "S1.2/G2": ["Письмо"],
        "S1.2/S4": ["Письмо", "Железный палец"],
        "L3/S2": ["Походные печати"],
        "L4/K07": ["Лён"],
        "L4/G4": ["Синий маяк"],
        "L6/M1": ["Роза", "Осколки"],
    }.items():
        events[ref]["remove"] = list(map(item, names))
    for screen, kind, name, text, _, id in w.reg["objects"]:
        if kind == "item" and name in ("Мерная полоска", "Льняная прядь"):
            events["pickup/" + id] = dict(
                title=name,
                text=text,
                screens=[screen],
                route=[screen],
                when=no(item(NAMES.get(name, name))),
                auto=False,
                journal="",
                remove=[],
                set=[item(NAMES.get(name, name))],
            )
        if kind == "item" and name == "Синий маяк":
            events["pickup/" + id] = dict(
                title=name,
                text=text,
                screens=[screen],
                route=[screen],
                when=all_of(SLUICE, "flag:water"),
                auto=True,
                journal="",
                remove=[],
                set=[item(name)],
            )
        if kind == "item" and name == "Сросшиеся осколки":
            events["pickup/" + id] = dict(
                title=name,
                text=text,
                screens=[screen],
                route=[screen],
                when=all_of(done("L6/K09"), no(done("L6/O2"))),
                auto=False,
                journal="",
                remove=[],
                set=[item("Осколки")],
            )
    return events


def build_states(reg):
    # vNNN keys are part of the authored atlas. They survive sorting and renaming.
    tests = {}

    def put(start, *conditions):
        for i, cond in enumerate(conditions, start):
            key = f"v{i:03d}"
            assert key not in tests, key
            tests[key] = cond

    def paths(line):
        return ["result:" + line + ":" + p for p in "gso"]

    def until(ref, end):
        return all_of(done(ref), no(done(end)))

    marks = all_of(*MARKS)
    upper = "flag:water"
    lower = no(upper)
    open_l5 = all_of(no("result:L5"), no(some("L5/S1 L5/O1")))
    fronts = any_of("fight:g", "fight:s")
    put(
        0,
        True,
        all_of(some("S1.1/O1 S1.1/O2"), no("result:S1.1")),
        done("S1.1/O3"),
        *paths("S1.1"),
        INTRO,
        "flag:name",
        FIRST,
        all_of("threshold:1", INTRO),
    )
    put(
        10,
        until("P1/F1", "P1/F2"),
        done("P1/F2"),
        no(done("0.1/M1")),
        no(FIRST),
        FIRST,
        no("result:L1"),
        *paths("L1"),
        done("L1/P8"),
    )
    put(
        20,
        no("flag:sling"),
        "flag:sling",
        "result:L1:s",
        "result:L1",
        done("L1/K11"),
        done("L1/P6"),
        done("L1/P9"),
        no(done("L1/K02")),
        done("L1/K02"),
        done("L1/P11"),
    )
    put(
        30,
        True,
        True,
        True,
        all_of(any_of(*MARKS), no(marks)),
        marks,
        no("flag:membrane"),
        "flag:membrane",
        "clear:d01/A5",
        "flag:sling",
        True,
    )
    put(
        40,
        "clear:d01/A5",
        "battle:active",
        "clear:d01/B6",
        no("result:L2"),
        done("L2/G2"),
        all_of("visited:d02/A1", no("result:L2")),
        done("L2/G3"),
        "flag:eyes",
        *paths("L2")[:2],
    )
    put(
        50,
        done("L2/K1"),
        done("L2/S2"),
        *paths("L2")[:2],
        True,
        True,
        "battle:defeat",
        "clear:d02/A3",
        *paths("L2"),
    )
    put(
        61,
        FIRST,
        all_of("flag:glass", no("flag:signal")),
        "flag:signal",
        done("0.2/M1"),
        done("0.2/K2"),
        done("0.2/M1"),
        "flag:field",
        done("S1.2/O2"),
        True,
        True,
        True,
    )
    put(
        72,
        all_of(item("Письмо"), no("result:S1.2")),
        done("S1.2/G2"),
        until("S1.2/G3", "S1.2/G4"),
        "flag:procession",
        *paths("S1.2")[:2],
        done("S1.2/S2"),
        "result:S1.2",
    )
    put(
        80,
        *paths("L3"),
        until("L3/P3", "L3/P2"),
        "result:L3:s",
        done("L3/K2"),
        "result:L3:o",
        done("L3/K1"),
        done("L3/S1"),
        all_of("flag:fan", no("flag:audience")),
    )
    put(
        90,
        "flag:audience",
        no("flag:fruit"),
        "flag:fruit",
        done("P4/R1"),
        until("L3/P2", "L3/P3"),
        *paths("L3")[:2],
        reward(3),
        done("P4/K3"),
        "result:S1.2",
    )
    put(
        100,
        done("S2.2/P1"),
        done("S2.2/J0"),
        "cross:W",
        done("S2.2/N2"),
        SECOND,
        "flag:berth",
        SECOND,
        "cross:N",
        "cross:E",
        all_of(ANY_CROSS, no(CROSSES)),
    )
    put(
        110,
        CROSSES,
        done("0.4/P2"),
        done("0.4/P3"),
        done("0.4/P4"),
        *[done("0.4.4/V" + str(i)) for i in range(3)],
        done("0.4.4/P2"),
        FINAL,
        no("result:L4"),
    )
    put(
        120,
        "flag:deck",
        lower,
        done("L4/S1"),
        all_of(done("L4/G2"), lower),
        upper,
        no(SLUICE),
        all_of(SLUICE, lower),
        until("L4/G4", "L4/G5"),
        all_of(done("L4/O3"), no("result:L4")),
        "result:L4:g",
    )
    put(
        130,
        "result:L4:s",
        "result:L4:s",
        "result:L4:o",
        "result:L4",
        no(FINAL),
        all_of("threshold:5", no(reward(5))),
        reward(5),
        open_l5,
        True,
        all_of(open_l5, no("flag:posts_clear")),
    )
    put(
        140,
        done("L5/T1"),
        all_of(open_l5, done("L5/G1")),
        done("L5/G1"),
        "flag:peace",
        all_of(open_l5, done("L5/K1")),
        *paths("L5"),
        no("result:L6"),
        "flag:ladder",
    )
    put(
        150,
        no("flag:graft"),
        all_of(done("L6/M1"), no(some("L6/G2 L6/S2 L6/O2"))),
        "flag:graft",
        done("L6/S2"),
        *paths("L6"),
        "result:L6",
        True,
        True,
        True,
    )
    put(
        161,
        no(WELL),
        done("P3/I1"),
        all_of("flag:pane", no(WELL)),
        WELL,
        "equipped:varn",
        done("P3/T1"),
        "clear:d08/A3",
        *([fronts] * 5),
        *paths("S1.3")[:2],
    )
    put(
        175,
        "fight:o",
        "fight:o",
        "fight:o",
        "result:S1.3:o",
        no(DOOR),
        DOOR,
        done("S2.4/P1"),
        done("S2.4/P2"),
        no("clear:d01/B6"),
        "clear:d01/B6",
    )
    put(
        185,
        any_of(*paths("L2")[:2]),
        all_of(done("L2/O1"), no("result:L2")),
        all_of(item("Письмо"), no("flag:field")),
        True,
        True,
        True,
        True,
        all_of(FINAL, no("visited:d08/A1")),
        "clear:d08/A3",
        *paths("S1.3"),
        no(DOOR),
        DOOR,
        done("S2.3/P1"),
    )
    assert set(tests) == {s[4] for s in reg["states"]}
    return {
        id: dict(screen=r, label=label, text=text, when=tests[id], refs=refs.split())
        for r, label, text, refs, id in reg["states"]
    }


def bind_objects(objects, events):
    # IDs identify people across appearances. A group on the same screen may
    # include more than one speaker, even if the click opens only one dialogue.
    roles = {
        "rahn": ("Рахн", "001 006 084 095 194 275"),
        "varn": ("Варн", "010 268"),
        "irvel": ("Ирвель", "009"),
        "kron": ("Крон", "011 185 188 192 271 273 283 285 289"),
        "knight": ("Рыцарь Двух Фонарей", "186 188 273 281 284"),
        "tiu": ("Тиу", "146"),
        "orum": ("Орум", "114 121"),
        "daughter": ("Старшая дочь", "121 131"),
        "son": ("Младший сын", "119 121"),
        "porter": ("Разносчик", "025 045"),
        "successor": ("Преемница", "068"),
    }
    actors = {"player": dict(name="Бесцветный", objects=[])}
    for role, (name, numbers) in roles.items():
        ids = ["o" + n for n in numbers.split()]
        actors[role] = dict(name=name, objects=ids)
        for id in ids:
            assert objects[id]["kind"] == "npc"
            objects[id].setdefault("actors", []).append(role)
    alive = no("result:S1.3")
    leaving = done("0.4.4/P2")
    npc = {
        "001": no("visited:shore"),
        "006": no("visited:beacon"),
        "010": no("visited:beacon"),
        "011": no("visited:hub"),
        "025": no(done("L1/P6")),
        "045": all_of(done("L1/P6"), no("result:L1")),
        "084": no("visited:camp"),
        "095": no("result:S1.2"),
        "099": no("result:S1.2"),
        "114": any_of(no(done("L3/K1")), "result:L3:s"),
        "119": any_of(no(done("L3/K1")), "result:L3"),
        "121": all_of(done("L3/K1"), no(done("L3/K2"))),
        "131": any_of(no(done("L3/K1")), done("L3/K2")),
        "185": all_of(done("0.4/P3"), no(done("0.4/P4"))),
        "186": all_of(done("0.4/P4"), no(leaving)),
        "188": all_of(done("0.4.4/P1"), no(done("0.4.4/P4"))),
        "192": all_of(done("0.4.4/P4"), no("fight:o"), no("fight:s")),
        "194": all_of(done("0.4.4/P4"), alive),
        "235": done("L5/G3"),
        "268": no(WELL),
        "271": any_of(no(done("S2.2/P1")), all_of(done("0.4/P4"), no(leaving))),
        "273": True,
        "275": no(done("S2.3/S2")),
        "278": "result:S1.3:o",
        "281": all_of(done("0.4.4/P4"), no("fight:s"), no("fight:o")),
        "283": any_of(all_of(FINAL, no("visited:d08/A1"), no("fight:o")), "result:S1.3:o"),
        "284": "result:S1.3:o",
        "285": DOOR,
        "289": done("S2.4/W1"),
    }
    decor = {
        "o003": no("result:S1.1"),
        "o016": all_of("flag:bench", no(done("P1/R1"))),
        "o017": all_of(done("P1/K1"), no(done("P1/R1"))),
        "o039": all_of("flag:sling", no("result:L1")),
        "o043": no("result:L1:g"),
        "o086": all_of(done("0.2/K2"), no(FIRST)),
        "o097": item("Письмо"),
        "o101": all_of(item("Письмо"), "flag:invited"),
        "o102": all_of(item("Письмо"), "flag:span_down"),
        "o148": no(done("S2.2/P1")),
        "o154": no(reward(5)),
        "o156": no(reward(5)),
        "o164": all_of(done("S2.2/W2"), no("cross:W")),
        "o168": no(done("S2.2/N2")),
        "o172": all_of(item("Рулевое весло"), no("cross:N")),
        "o187": done("0.4/P4"),
        "o193": no("result:S1.3"),
        "o219": no("flag:mounted"),
        "o220": "flag:mounted",
        "o223": no(done("L5/O1")),
        "o224": no(done("L5/O1")),
        "o225": all_of(no("result:L5"), no(some("L5/O1 L5/S1"))),
        "o266": OBSERVATIONS["flag:answered"]["when"],
        "o274": "result:S1.3:g",
        "o276": all_of(item("Лодка"), no("result:S1.3")),
        "o280": "result:S1.3:g",
        "o286": done("S2.3/P1"),
        "o290": done("S2.4/P1"),
        "o291": no("clear:d01/B6"),
        "o292": "clear:d01/B6",
    }
    for id, o in objects.items():
        if o["kind"] == "npc":
            if "actors" not in o:
                key = "local_" + id
                actors[key] = dict(name=o["name"], objects=[id])
                o["actors"] = [key]
            o["when"] = npc.get(id[1:], True)
        elif o["kind"] == "item":
            name = NAMES.get(o["name"], o["name"])
            event = next((r for r, e in events.items() if item(name) in e["set"]), None)
            if event:
                o["pickup"] = event
                o["when"] = all_of(no(done(event)), events[event]["when"])
            else:
                assert name == "Путевой усилитель"
                o["when"] = all_of(reward(5), no(item(name)))
        else:
            o["when"] = decor.get(id, True)
    return actors
