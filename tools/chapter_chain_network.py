"""Shared chapter nodes. An itinerary is a walk, a dependency never is."""
from collections import Counter
import heapq


LAYOUT = """
bank R bank Ближний берег
ferry S ferry Переправа
journal I ferry Журнал
shore R shore Дальний берег
kron N vh Крон
varn N vh Живой Варн
edge P vh Вставка Крона
port R port Портовая улица
vh R vh Хаб Шлемоголовых
niche R secret Ниша за верстаком
treasure D treasure Проглоченная казна
store R stores Складская пристань
song L song Последняя песня
sea D sea Морской путь
extra P secret Вставка из ниши
silver I treasure Серебро
merchant L lev Казна Левиафана
out R vout Выход из порта
landing R vout Берег высадки
course I song Створы и строки

blue I camp Первый Синий
flag S camp Белый флаг
letter I camp Письмо Рахна
wall R gates У ворот
rider N gates Рахн у ворот
third P zoom-04 Вставка галереи
gallery D zoom-04 Верхняя галерея
siege D siege Осадный мосток
street R town Внутренний проход
gate R town Служебная калитка
plates R town Две пластины
cityexit R iout Выход из города
court L court Мёртвый правитель
seal I zoom-05 Распоряжение
orum N court Орум

boss D varn Подземелье Варна
hub R hub Хаб Крона и Тиу
blue2 I hub Второй Синий
case I zoom-06 Футляр Тиу
tongue I zoom-06 Латунный язычок
core P varn Вставка Варна
fork R district У мастерских
river L river Город у реки
sluice D sluice Старый Шлюз
sector I zoom-07 Зубчатый сектор
drawing P hub Три ребра и центр
cat L cat Собор без свода
war L war Две истории войны
descent R district Обход у переправы
traces D traces Следы войны
road R road Дорога к рубежу
vault D vault Леса и своды
measure I cat Мерка каменщика
yardgate R war Засов между домами
wax I zoom-08 Накладка и слепок

scout R road Осмотр рубежа
line S line Последняя линия
post D battle Первый пост
walk R battle Под напором
post2 D battle Второй пост
peg I line Колышек
race D race Отменённая гонка
block D battle Горловина
after R after После остановки
ribbon I after Лента победителя
exit R exit Отправление
return S return Крон догоняет
rescue N fight Вмешательство Крона
fight D fight Бой на выживание
recogn S recogn Стальная Поперечина
"""

# The order in each tuple is the order of the encounters, including revisits.
CHAINS = [
    ("S1", "Три встречи с Рахном", "ferry",
     "На переправе человек в закрытом шлеме для Рахна свой. Лишь в хабе Крон объяснит, что «местный правитель» уже захватил диск.",
     "Спутник на настиле становится посредником у ворот, а у рубежа сам решает, участвовать ли в обороне. Рахн переживает все три развязки.",
     "Журнал у Бесцветного до первого решения. Шесть местных дел и четыре находки можно оставить в стороне.",
     [
        ("Напрямую через три диска", "bank ferry journal shore vh port out flag letter wall siege street cityexit hub road scout line"),
        ("Передать условия · №14 / 15", "flag letter wall siege street"),
        ("После переговоров вернуть письмо · №16", "flag letter wall letter rider siege street"),
        ("Сразу вернуть · №16", "flag letter rider siege street")
     ]),
    ("S2", "Крон и Рыцарь Двух Фонарей", "line",
     "Крон и Рыцарь вместе держат подход. В стороне стартовый флажок отсчитывает пустые интервалы. Осмотр старта оставляет время вернуться к Тиу или к Варну.",
     "После остановки Красных Рыцарь узнаёт Ковырялку. Нужно выжить до вмешательства Крона. Бесцветный уходит по его требованию. Гибель Крона остаётся за кадром. Догнавший героя Крон своей смерти не заметил.",
     "В гонке есть время, первое место и награда. Ленту вручают после финиша. В каждой версии Крон спасает героя, Рыцарь ищет именно Поперечину.",
     [
        ("№21 · Связать оба поста", "road scout line post walk post2 after recogn fight rescue return exit"),
        ("№22 · Вывести людей и закрыть проход", "road scout line block after recogn fight rescue return exit"),
        ("№23 · Пройти круг", "road scout line race after ribbon after recogn fight rescue return exit"),
        ("Отложить решение", "road scout hub road scout line"),
        ("Колышек для разметки", "line peg line post walk post2 after")
     ]),
    ("L1", "Казна Левиафана", "lev",
     "У купца на чаше одна гиря. Со склада виден подход к проглоченной казне. Можно сначала полезть за серебром, а уже потом узнать, кому оно нужно.",
     "Возвращаясь через порт, я вижу, чем за один и тот же мешок зерна заплатили сегодня. Для меня это одна сделка. Для города меняется само мерило стоимости.",
     "Строп и чека держат салазки. Ковырялка заменяет оба действия по отдельности. Для обмена можно принести размеченную полоску от Крона или снять тюк и взвесить подвеску.",
     [
        ("№07 · Сначала забрать серебро", "port store treasure silver merchant store port"),
        ("№07 · Узнать о долге у купца", "port store merchant treasure silver merchant store port"),
        ("№08 · Восстановить тару и обменять пурпур", "port store merchant store port vh port store port"),
        ("№09 · Записать долю в книге", "port store merchant store port"),
        ("Мимо купца", "port out flag")
     ]),
    ("L2", "Последняя песня", "song",
     "Кормчие помнят разные строки. Старший слабеет. Швартов здесь же, до первого разговора.",
     "Я могу выйти сразу и сам вести судно между грядами. Другие корабли решатся на это лишь после моего возвращения. Помогала ли песня, так и останется неизвестно.",
     "Строки и створы попадают в Журнал. Поплавок помогает увидеть течение, пену видно и без него. После высадки можно вернуться за незаконченной казной.",
     [
        ("№11 · Услышать и вернуть песню", "port song port song course song landing out"),
        ("№12 · Свести ориентиры", "port song store song course song landing out"),
        ("№13 · Отдать швартов сразу", "port song sea landing out"),
        ("После моря вернуться к купцу", "song sea landing out port store merchant"),
        ("Оставить судно у причала", "port out flag")
     ]),
    ("L3", "Мёртвый правитель", "court",
     "За решёткой калитки видно дорогу. У окна ждёт посыльный, на столе писца осталось место под последнюю печать. Орум требует назвать того, кто отвечает за решение.",
     "Пропуск, который я получу, выдаст уже новая власть. Судьбу государства видно по тому, к чьему столу посыльный понесёт следующее дело.",
     "Выйти можно по открытой улице. Печать даёт короткий выход через калитку после любого из трёх решений. Разговор с Орумом не выбирает преемника за игрока.",
     [
        ("Увидеть решётку и вернуться с пропуском", "street gate street court seal gate cityexit"),
        ("Выслушать Орума и уйти через улицу", "street court orum court street cityexit"),
        ("Пройти мимо двора", "street cityexit")
     ]),
    ("L4", "Город у реки", "river",
     "Мастерская готова принять груз через верхнюю дверь. У Тиу можно взять язычок, который запомнит наивысший уровень воды. Поставить его нужно до спуска.",
     "На обратном пути я иду вдоль колеса, ступаю по сухому настилу или подплываю к окну. Если пик остался на шкале, хозяева опускают рабочую полку. Я ухожу дальше, им здесь жить.",
     "Синие можно переставлять от маяка к маяку. Сектор выправляется на месте Ковырялкой или в тисках Тиу. Способ ремонта оставляет открытыми все три положения затворов.",
     [
        ("Установить указатель и увидеть пик", "hub tongue hub fork river sluice river fork"),
        ("Увидеть маяки, вернуться за прибором", "hub fork river sluice river fork hub blue2 hub fork river sluice river fork"),
        ("Извлечь сектор и выправить у Тиу", "river sluice sector sluice river fork hub fork river sluice river fork"),
        ("Выправить на месте", "river sluice sector sluice river fork"),
        ("Пройти к рубежу", "hub road scout line")
     ]),
    ("L5", "Две истории одной войны", "war",
     "У двух домов по реликвии и своя версия войны. Через запертые ворота виден спуск. К старой переправе можно пройти с другой стороны.",
     "Целый край слепка позволяет сверить знаки за один визит. Если обе реликвии разбиты, впервые нужно решить, хотят ли дома воевать сегодня. Засов они снимают вместе.",
     "Без футляра можно привести хозяина к опоре. Ковырялкой можно открыть забитый паз для исследования или сразу разбить обе реликвии при семьях. Это разные поступки.",
     [
        ("№28 / 29 · Принести слепок целым", "hub case hub fork war fork descent traces wax traces descent fork war fork"),
        ("Ещё раз сходить с хозяином", "war fork descent traces wax traces descent fork war fork descent traces descent fork war"),
        ("№30 · Увидеть и открыть короткий проход", "fork war yardgate war fork war yardgate traces descent fork"),
        ("К опоре до встречи с семьями", "fork descent traces wax traces descent fork war"),
        ("Оставить спор открытым", "fork hub road")
     ]),
    ("L6", "Собор без свода", "cat",
     "Снизу каменщик указывает на скол. Вверху можно приложить мерку и посмотреть по отвесу, куда приходится вес. Снаружи видны крепления лесов.",
     "Спускаюсь к тому же каменщику и впервые вижу собор целиком. Под небом уже стоят люди, даже если всё, что я сделал, — снял леса.",
     "Цепочка от Тиу заменяет поиски петли на лесах. После любого решения открыт выход через нижний двор. Вернуться к мастерским по-прежнему можно.",
     [
        ("№31 / 32 · С меркой наверх", "fork cat measure cat vault cat road scout"),
        ("№33 · Освободить крепления", "fork cat vault cat road scout"),
        ("Спуститься и вернуться к мастерским", "fork cat vault cat fork"),
        ("По обычной дороге", "fork hub road scout")
     ]),
    ("P1", "Вставка Крона", "vh",
     "Крон освобождает место рядом с собой за верстаком. Соседняя плита с двумя бороздами видна отсюда же. У Крона уже можно собирать собственную тройку.",
     "Кандидат 1.1 удваивает ширину попадания выбранной пары. У края пробной пластины можно сравнить два залпа при одной расстановке. Дальше тот же запас пригодится у движущихся целей.",
     "Если уйти сразу, вернуться можно от портовой улицы. Переправа уже пройдена до этой находки.",
     [
        ("Сразу у верстака", "shore vh kron edge vh port"),
        ("Вернуться из порта", "port vh kron edge vh port"),
        ("Уйти без вставки", "shore vh port")
     ]),
    ("P2", "Ниша за верстаком", "secret",
     "На Фиолетовом две борозды обрываются под крышкой. Первый Синий даёт нужную пару Ф + С. Возврат открывается у выхода из города после осады.",
     "Кандидат 4.4 даёт одно отражение от края поля. На следующем диске можно попробовать поставить Синие вдоль стены и достать ближний к ней маяк отражённой дугой.",
     "Подсказка и вставка Крона независимы. Без находки достаточно штатной постановки. В пустую нишу можно вернуться, второй копии вставки там нет.",
     [
        ("Заметить борозды в начале", "vh niche vh port"),
        ("Забрать после осады", "flag blue flag letter wall siege street cityexit niche extra niche cityexit hub"),
        ("Из Синего хаба до рубежа", "hub cityexit niche extra niche cityexit hub"),
        ("Вернуться налегке", "cityexit niche cityexit hub"),
        ("Пропустить тайник", "street cityexit hub")
     ]),
    ("P3", "Варн", "varn",
     "В первом хабе Варн ещё жив. На Синем у люка видны зарубки изнутри. Развернув треснувший отражатель у колодца, можно рассмотреть силуэт до входа.",
     "За победу над знакомым Шлемоголовым я получаю единственную центральную вставку. Потом Крон догонит меня на дороге. Я уже видел, что происходит со Шлемоголовыми после смерти.",
     "Можно уйти от люка, отступить из боя или вовсе пройти мимо. Ранний заход даёт больше времени освоить обратный ход. Судьба Крона от победы над Варном не зависит.",
     [
        ("Встретить живого Варна", "shore vh varn vh port"),
        ("Войти сразу", "cityexit hub boss core hub road scout"),
        ("Отступить и вернуться после осмотра", "hub boss hub road scout hub boss core hub road scout line"),
        ("Обойти подземелье", "hub road scout line")
     ]),
    ("P4", "Верхняя галерея осады", "siege",
     "За мостком между щитами виден старый ворот. Можно спуститься во внутренний проход или подняться за вставкой и вернуться к тому же выходу.",
     "Кандидат 4.3 сохраняет прежнюю точку излучения ещё на один залп после перестановки. У двух городских пластин можно переставить общий Фиолетовый и на следующем такте сохранить старое попадание.",
     "Петля от щита позволяет тянуть скобу из укрытия. Железный палец возвращает зацепление, Ковырялкой можно удержать собачку. К галерее можно вернуться с улицы.",
     [
        ("Забрать из ворота", "wall siege gallery third street plates street"),
        ("Вернуться от пластин", "street plates street siege gallery third street"),
        ("Оставить на месте", "wall siege street cityexit")
     ])
]

EXTRA_WALKS = [
    "store port vh kron vh",
    "niche vh",
    "cityexit street",
    "street siege wall flag",
    "hub drawing hub",
    "line peg line race",
    "scout road hub",
    "line scout",
    "gallery street",
    "siege wall",
    "flag blue flag",
    "hub fork cat fork",
    "treasure store",
    "sea landing",
    "boss hub",
    "out port",
    "fork war yardgate war",
    "line race after",
    "river fork hub",
    "road hub"
]

DEPENDENCIES = """
journal song Сопоставить строки разных кормчих и привязать их к берегу.
varn boss Узнать в нежити знакомого из первого хаба.
varn return После встречи с Варном иначе читается возвращение Крона.
blue niche Открыть пластину Ф + С после осады. Получение Синего само по себе дороги не открывает.
blue plates Сочетать Ф + Ф и Ф + С в одном каскаде.
blue2 sluice Два Синих дают одну пару С + С. Её можно переставлять.
case wax Футляр сохранит тонкий край. Иначе хозяин спускается к опоре вместе с Бесцветным.
tongue river Снять показание пика после перевода воды и опустить полку к верстаку.
sector hub Отнести сектор в тиски Тиу или выправить на месте Ковырялкой.
measure vault Перенести профиль нижнего обломка на скол верхнего ребра.
wax war Сопоставить оттиск и клейма в семейном дворе.
peg post Выставить пост по колышку или по риске в камне.
peg race Обозначить первый поворот трассы.
edge drawing 1.1 · Увеличить поперечный допуск выбранной пары.
extra drawing 4.4 · Разрешить один зеркальный отскок от границы поля.
third drawing 4.3 · После перестановки на один залп сохранить прошлую позицию прибора.
core drawing 1.3 · Добавить обратный ход всем первичным волнам.
edge plates Попробовать зацепить край второй пластины смешанной парой.
third plates Сохранить первое попадание ещё на такт, пока наводишь пару на вторую пластину.
extra sluice Найти отражённое пересечение у края поля рядом с боковым маяком.
core sluice Встретить новый залп возвратным у другого маяка.
drawing fight Состав тройки меняет геометрию прикрытия. Цель боя — продержаться до Крона.
"""

CONDITIONS = {
    "ferry journal": "При первой встрече Рахн вручает Журнал до выбора способа переправы.",
    "journal shore": "Пройти переправу любым из трёх способов. На подъёме обернуться к причалу.",
    "shore vh": "В хабе узнать, кого Рахн имел в виду под местным правителем.",
    "niche cityexit": "Только обратная дорога после осады, когда открыт выход из города.",
    "cityexit niche": "После осады вернуться к тайнику. Ф + С нужны для крышки.",
    "niche extra": "Первый Синий и Фиолетовый должны встретиться волнами на пластине.",
    "out port": "Вернуться после высадки. Уже выбранный исход песни сохраняется.",
    "song sea": "№13 · Отдать швартов, не дожидаясь кормчих.",
    "song landing": "После №11 или №12 перейти с кормчими.",
    "silver merchant": "Выйти с грузом и предложить расчёт серебром.",
    "wall letter": "Вернуться к Рахну с непереданным письмом.",
    "letter rider": "№16 · В лагере вернуть письмо, к воротам Рахн едет сам.",
    "wall siege": "№14 или №15 · С колонной либо через рынок к мостку.",
    "gate cityexit": "Предъявить распоряжение через служебную калитку.",
    "court seal": "Получить пропуск у преемника, в канцелярии или при покойном.",
    "gallery third": "Снять вставку с ворота за движущимися щитами. Только один экземпляр.",
    "boss core": "Забрать единственную вставку центра после победы над Варном.",
    "boss hub": "Отступить без вставки и сохранить возможность вернуться.",
    "yardgate traces": "После №30 и общей уборки у развилки проход открыт с обеих сторон.",
    "cat road": "Из нижнего двора после любого решения наверху.",
    "line scout": "До запуска гонки или начала обороны вернуться к дороге.",
    "line post": "№21 · Связать оба поста при поддержке Синих и Золотых.",
    "line block": "№22 · Сначала вывести людей, затем закрыть горловину.",
    "line race": "№23 · Самому запустить исправный старт.",
    "after ribbon": "После финиша Проводники вручают награду за первое место.",
    "after recogn": "После любого исхода Рыцарь замечает Ковырялку.",
    "fight rescue": "Дождаться вмешательства Крона и по его требованию уйти.",
    "rescue return": "За кадром Рыцарь убивает Крона. Спустя время тот догоняет Бесцветного уже нежитью.",
    "return exit": "Крон продолжает путь как прежде."
}

BANDS = [
    ("Фиолетовый", "Тир", 4), ("Сине-фиолетовый", "Византия", 3),
    ("Синий", "Готическая Франция", 4), ("Рубеж", "Финал Синего диска", 3)
]


def routes():
    for key, title, screen, lead, result, bypass, variants in CHAINS:
        yield dict(id=key, title=title, screen=screen, lead=lead, result=result,
                   bypass=bypass, variants=[(label, walk.split()) for label, walk in variants])


def layout():
    nodes = {}
    top = 0
    bands = []
    for index, block in enumerate(LAYOUT.strip().split("\n\n")):
        title, place, rows = BANDS[index]
        bands.append(dict(title=title, place=place, top=top * 8, height=(rows * 16 + 7) * 8))
        assert len(block.splitlines()) == rows * 5
        for position, line in enumerate(block.splitlines()):
            key, kind, screen, label = line.split(" ", 3)
            row, col = divmod(position, 5)
            assert key not in nodes
            nodes[key] = dict(kind=kind, screen=screen, label=label, band=index,
                              x=14 + col * 26, y=top + 13 + row * 16)
        top += rows * 16 + 7
    return nodes, bands, top


def connections(chains):
    links = {}
    walks = [path for chain in chains for _, path in chain["variants"]]
    walks.extend(path.split() for path in EXTRA_WALKS)
    for path in walks:
        for start, end in zip(path, path[1:]):
            kind = "way"
            if path is walks[0] or start in {"after", "recogn", "fight", "rescue", "return"} and end != "ribbon":
                kind = "main"
            key = f"{start} {end}"
            links.setdefault(key, dict(a=start, b=end, kind=kind, note=CONDITIONS.get(key, "")))
    for line in DEPENDENCIES.strip().splitlines():
        start, end, note = line.split(" ", 2)
        assert f"{start} {end}" not in links
        links[f"{start} {end}"] = dict(a=start, b=end, kind="benefit", note=note)
    assert CONDITIONS.keys() <= links.keys()
    return links


def reachable(links, excluded=()):
    seen = {"bank"}
    todo = ["bank"]
    while todo:
        current = todo.pop()
        for edge in links.values():
            dest = edge["b"]
            if edge["a"] != current or dest in seen or dest in excluded or edge["kind"] == "benefit":
                continue
            if (current, dest) == ("niche", "cityexit") and "cityexit" not in seen:
                continue
            seen.add(dest)
            todo.append(dest)
    return seen


def validate(nodes, links):
    assert set(nodes) == reachable(links)
    for required in ("journal", "letter", "siege", "recogn", "fight", "rescue", "return"):
        assert "exit" not in reachable(links, {required}), required
    optional = {"merchant", "song", "court", "river", "war", "cat", "edge", "core", "extra", "third"}
    for branch in ("post", "block", "race"):
        assert "exit" in reachable(links, optional | ({"post", "block", "race"} - {branch}))
    for node in nodes:
        if node != "exit":
            assert any(link["a"] == node and link["kind"] != "benefit" for link in links.values()), node


def route_lines(nodes, links, height):
    blocked = set()
    for node in nodes.values():
        x, y = node["x"], node["y"]
        blocked.update((u, v) for u in range(x - 10, x + 11) for v in range(y - 5, y + 6))
    traffic = Counter()

    def ports(node):
        x, y = node["x"], node["y"]
        return {(x - 11, y): (x - 10, y), (x + 11, y): (x + 10, y),
                (x, y - 6): (x, y - 5), (x, y + 6): (x, y + 5)}

    def trace(start, end):
        starts, goals = ports(nodes[start]), ports(nodes[end])
        queue, previous, cost = [], {}, {}

        def estimate(point):
            return min(abs(point[0] - x) + abs(point[1] - y) for x, y in goals)

        for point in starts:
            axis = int(point[0] == nodes[start]["x"])
            key = (point, axis)
            cost[key] = 0
            previous[key] = None
            heapq.heappush(queue, (estimate(point), 0, key))
        while queue:
            _, distance, key = heapq.heappop(queue)
            point, axis = key
            if distance != cost[key]:
                continue
            if point in goals:
                break
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                neighbor = (point[0] + dx, point[1] + dy)
                direction = int(bool(dy))
                new = (neighbor, direction)
                if neighbor in blocked or not (1 <= neighbor[0] < 132 and 1 <= neighbor[1] < height):
                    continue
                new_cost = distance + 1 + 4 * (axis != direction) + 2 * traffic[new]
                if new_cost < cost.get(new, float("inf")):
                    cost[new] = new_cost
                    previous[new] = key
                    heapq.heappush(queue, (new_cost + estimate(neighbor), new_cost, new))
        else:
            raise ValueError((start, end))
        points = []
        while key:
            traffic[key] += 1
            points.append(key[0])
            key = previous[key]
        points.reverse()
        points = [starts[points[0]], *points, goals[points[-1]]]
        bends = [p for a, p, b in zip(points, points[1:], points[2:])
                 if (a[0] == p[0]) != (b[0] == p[0])]
        return [[x * 8, y * 8] for x, y in [points[0], *bends, points[-1]]]

    for link in links.values():
        reverse = links.get(f"{link['b']} {link['a']}")
        if reverse and "points" in reverse:
            link["points"] = list(reversed(reverse["points"]))
        else:
            link["points"] = trace(link["a"], link["b"])


def network():
    nodes, bands, height = layout()
    chains = list(routes())
    links = connections(chains)
    validate(nodes, links)
    route_lines(nodes, links, height)
    return dict(nodes=nodes, bands=bands, chains=chains, links=list(links.values()), height=height * 8)
