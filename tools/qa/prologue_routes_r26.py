"""Exercise the prologue geography. Python 3.10+ and Node.js, no game assets required.

    python tools/qa/prologue_routes_r26.py

Navigation, names, pickups and reference walk labels come from the published HTML.
The HTML describes preconditions in Russian. Their executable interpretation lives in
World, separately from decision-making and from the three hand-written examples.
"""
import argparse
from collections import Counter, defaultdict, deque
import hashlib
import json
import os
from pathlib import Path
import random
from statistics import median
import subprocess
from typing import NamedTuple

ROOT = Path(__file__).resolve().parents[2]
ATLAS = ROOT / 'docs/prologue_geography.html'
TEMPLATE = Path(__file__).with_name('prologue_report_r26.html')
EXTRACT = """
const fs=require('fs'),vm=require('vm'),[src,requests]=JSON.parse(fs.readFileSync(0,'utf8'))
function part(a,b){
 const start=src.indexOf(a),end=src.indexOf(b,start+1)
 if(start<0||end<0)throw Error('Missing atlas block: '+a)
 return src.slice(start,end)
}
const program=part('const places={','const pictures=')+
 part('const lines=[','const $=s=>')+part('const edges=[','const layers=')
const result=requests
 ? 'requests.map(([id,keys])=>stageView(id,keys))'
 : '({places,edges,phases,responses,lastCamp,aftView,quietHome,lessons,topics:lines.map(x=>x[0]),'+
   'examples:Object.fromEntries(Object.keys(variants).map(k=>[k,passage(k)]))})'
process.stdout.write(vm.runInNewContext(program+';JSON.stringify('+result+')',{requests},{timeout:3000}))
"""

ACTIONS = {
    'first':'Взять первый самодельный Ф со стола',
    'one':'Чертёж · установить первый Ф',
    'handle':'Забрать рукоять В–01',
    'pin':'Забрать клин В–03 у сундука',
    'glass':'Волна Ф · спустить бинет с арок. Сразу начинается разговор с Астаримом. Он обещает за время боя увязать бинет в сетку и отнести под кран. Поднимаются мишени',
    'a1':'Сбить обе мишени. Они ложатся на помост. Бинет в сетке уже под крюком',
    'bag':'Первая деталь лебёдки летит к значку Сумки',
    'bag_lesson':'Урок Сумки · выбрать деталь, взять в руку и применить на лебёдке',
    'hung':'Нажать на крюк. Он опускается и сам подцепляет сетку с бинетом',
    'second':'Астарим передаёт второй самодельный Ф. Сразу открывается Чертёж',
    'two':'Чертёж · установить второй Ф и закрыть лист. Астарим уже на палубе',
    'part':'Снять с крана сдвоенный приёмник В–02',
    'a2':'Сбить те же мишени под ответным огнём. Пока мишень стоит, она выпускает сплошные круги. Разрывы появляются только при столкновении с волнами Бесцветного. Р–03 обесточен. Астарим подвязал бинет к парусу',
    'turn':'Вставить рукоять в квадрат слева на оси барабана',
    'mount':'Установить В–02 в оправу перед барабаном на палубе',
    'fix':'Поставить клин В–03 у барабана, чтобы он не раскручивался обратно',
    'wind':'Провернуть рукоять, выбрав слабину фала',
    'third':'На площадке у дальних перил между сетями и краном выломать Р–03 Ковырялкой',
    'three':'Чертёж · заполнить последнюю вершину',
    'crossbar':'Увернуться от летящих обломков и подхватить Ковырялку на бегу. Подбор сразу завершает А–03',
    'oath':'«Я готов. Можно отвязывать.» Астарим убирает сходни. Карта и клятва',
    'won':'Победить Астарима. После боя Бесцветный замечает три Ф учителя',
    'bundle':'Подойти к связке и забрать три Ф учителя',
    'replace':'Чертёж · заменить учебные приборы настоящими',
    'alone':'Один на корабле · Бесцветный решает сам отдать швартов',
    'course':'Карта Астарима · выбрать Фиолетовый диск и сразу вылететь',
    'landing':'Монолог у корабля на мели · спросить в городе о Таши-Ло',
    'loose':'Отдать швартов',
    'fly':'5.2 · провести корабль между обломками. У берега рвётся парус',
    'stack':'Осмотреть тюки и зарисовки городов',
    'arch':'Осмотреть сети на двойной арке',
    'berths':'Осмотреть две койки и стекло у штурвала',
    'look':'На палубе осмотреть квадрат оси и оправу лебёдки',
    'wreck':'Осмотреть разбитый корабль',
    'tideline':'Осмотреть кромку воды',
    'thread':'Осмотреть фиолетовые нити',
    'back':'Вернуться к кораблю с набережной',
    'check':'После пробы зайти в опустевшую хижину',
    'rahn':'Встретить Рахна. Остановиться до решения S1.1',
    'bow':'4.1 · поставить два Ф у носовой пары',
    'retreat':'Отступить на общий план площадки',
    'again':'Поражение в поединке. Начать бой заново',
}
FLAGS = {
    'firstShip':'На корабль до первого боя',
    'crankBack':'За рукоятью после осмотра лебёдки',
    'complete':'Все три детали до первого выхода на палубу',
    'direct':'Забрать В–02 до второго боя',
    'early':'Выбрать слабину фала до А–02',
    'earlyWedge':'Установить клин до приёмника',
    'manual':'Провернуть рукоять до установки приёмника',
    'rattle':'Проба без клина · барабан откатывается',
    'empty':'Проба до подвязки бинета Астаримом',
    'slack':'Проба без рукояти',
    'retreat':'Отступить с А–03 до подбора и вернуться',
    'quiz':'Хотя бы одна тема опроса',
    'nets':'Увидеть сети на двойной арке',
    'after':'Вернуться в хижину после пробы 4.1',
    'detour':'Вернуться к кораблю на мели',
}
BATTLES = ('a1','a2','a3')
DETAILS = ('table',)
# Item, scene and accepted click targets. The winch accepts any of its three parts.
USES = {
    'turn': ('handle', 'ship', ('axle', 'winch')),
    'mount': ('part', 'ship', ('socket', 'winch')),
    'fix': ('pin', 'ship', ('pawl', 'winch')),
}
BAG_ITEMS = {item for item, _, _ in USES.values()}
PARENTS = dict(table='home', a1='camp', a2='camp', a3='camp')
# States of the same physical deck, not extra locations.
def physical(node):
    return 'ship' if node in ('pair','solo') else node


class State(NamedTuple):
    at: str
    done: frozenset = frozenset()

    @property
    def fitting_second(self):
        return self.at=='camp' and 'second' in self.done and 'two' not in self.done


class World:
    def atlas_data(self, requests=None):
        """The HTML and all agent journals use exactly the same scene projection."""
        args = json.dumps([self.src, requests], ensure_ascii=False).encode('utf8')
        return json.loads(subprocess.run(['node', '-e', EXTRACT], input=args,
                                         stdout=subprocess.PIPE, check=True).stdout)

    def __init__(self, src):
        self.sha = hashlib.sha256(src).hexdigest()
        self.src = src.decode('utf-8-sig')
        atlas = self.atlas_data()
        self.phases = [row[0] for row in atlas['phases']]
        self.signal = dict(atlas['responses'],space=atlas['lastCamp'],flyover=atlas['aftView'])
        self.quiet_home = atlas['quietHome']
        self.signal['test'] = '4.1 · ' + self.signal['test']
        self.signal['solo'] = '4.2 · Поставить пару у носа и свой Ф у штурвала. '+self.signal['solo']
        self.signal['cargo'] = 'Ф/Ф · '+self.signal['cargo']
        self.signal['sail'] = 'Ф/Ф · '+self.signal['sail']
        self.names = {k: v[:2] for k,v in atlas['places'].items()
                      if k not in ('pair','solo','far','bp','chart')}
        self.lessons = atlas['lessons']
        assert set(self.lessons) == set(BATTLES)
        assert [(self.lessons[k]['targets'], self.lessons[k]['receivers'], self.lessons[k]['counterfire'])
                for k in BATTLES] == [(2, 0, False), (2, 0, True), (0, 0, False)]
        self.examples = atlas['examples']
        self.topics = {'q'+str(i): 'Опрос · '+t for i,t in enumerate(atlas['topics'])}
        self.edges = defaultdict(list)
        for a,b,direction,*_ in atlas['edges']:
            if b == 'far':  # boundary: stop at the first meeting with Rahn
                continue
            self.edges[a].append(b)
            if direction in (2,4):
                self.edges[b].append(a)
        self.items = {}
        for k,v in atlas['places'].items():
            for text in v[6].split('|'):
                if text.startswith('i '):
                    self.items[text.split()[1]] = k
        assert self.items == {'Р–01':'table','Р–03':'camp','В–01':'table','Ковырялка':'a3',
                              'В–02':'camp','В–03':'camp','Р–04…06':'duel'}, self.items
        assert len(self.names)==12 and len(self.topics)==5
        assert set(self.edges['ship']) == {'camp','pair'}
        assert set(self.edges['camp']) == {'home','ship',*BATTLES}
        assert all(self.edges[k] == ['camp'] for k in BATTLES)
        assert 'с первым учебным Ф' in atlas['places']['a1'][4]
        assert 'после разгрузки' in atlas['places']['camp'][6]
        assert 'после А–03' in atlas['places']['camp'][6]
        assert 'двух Ф' in atlas['places']['ship'][5]

    def exits(self, s):
        """All legal edges. In the trial state the gangway remains open."""
        p,d = s
        if s.fitting_second: return
        for dest in self.edges[p]:
            if p=='duel' and 'replace' not in d: continue
            if p=='solo' and 'course' not in d: continue
            if p=='flight' and 'fly' not in d: continue
            if p in BATTLES and p not in d: continue  # retreat is an explicit action
            if p=='pair':
                if ('oath' in d) != (dest=='duel'): continue
            if dest=='pair' and not {'a3','three'} <= d: continue
            if dest in BATTLES:
                if dest in d: continue
                if dest=='a1' and 'glass' not in d: continue
                if dest=='a2' and 'cargo' not in d: continue
                if dest=='a3' and 'sail' not in d: continue
            yield dest

    def choices(self, s):
        p,d = s
        # Astarim's gift opens the Blueprint. It cannot close before fitting.
        if s.fitting_second:
            yield 'two'
            return
        if p in ('home','camp','ship',*DETAILS):
            for have,fit in [('first','one'),('third','three')]:
                if have in d and fit not in d: yield fit
        if p=='table':
            if 'first' not in d: yield 'first'
            if 'handle' not in d: yield 'handle'
        elif p=='camp':
            if 'pin' not in d: yield 'pin'
            if 'glass' not in d and 'one' in d: yield 'glass'
            if 'a1' in d and 'hung' not in d: yield 'hung'
            if {'a3','crossbar'} <= d and 'third' not in d: yield 'third'
            if 'cargo' in d:
                if 'part' not in d: yield 'part'
            elif {'hung','two'} <= d: yield 'cargo'
        elif p=='ship':
            yield from self.item_actions(s)
            if {'turn','fix'} <= d and 'wind' not in d: yield 'wind'
            if {'wind','a2','mount'} <= d and 'sail' not in d:
                yield 'sail'
        elif p in BATTLES:
            if p not in d:
                yield 'crossbar' if p=='a3' else p
                yield 'retreat'
        elif p=='pair':
            if 'test' not in d: yield 'test'
            elif 'oath' not in d: yield 'oath'
        elif p=='duel':
            if 'won' not in d: yield 'again'
            for k in ('won','bundle','replace'):
                if k not in d:
                    yield k
                    break
        elif p=='solo':
            if 'loose' not in d: yield 'loose'
            elif 'solo' not in d: yield 'solo'
            elif 'course' not in d: yield 'course'
        elif p=='flight' and 'fly' not in d:
            yield 'fly'

    @staticmethod
    def item_actions(s):
        for action, (item, room, _) in USES.items():
            if room == s.at and item in s.done and action not in s.done:
                yield action

    def apply_item(self, s, held, target):
        """A miss changes neither hand nor world, even over an exit."""
        for action in self.item_actions(s):
            item, _, targets = USES[action]
            if item == held and target in targets:
                return State(s.at, s.done | {action}), None
        return s, held

    def act(self, s, key):
        if key in USES:
            item, _, targets = USES[key]
            result, held = self.apply_item(s, item, targets[0])
            assert held is None
            return result
        if key=='retreat': return State('camp',s.done)
        # Astarim hands over the second device on victory. No pickup at the nets.
        if key=='a1': return State(s.at, s.done|{'a1','second'})
        # A3 has no finish point. Grabbing the find is the entire objective
        # and returns directly to Adventure, before the teacher speaks.
        if key=='crossbar': return State('camp', s.done|{'crossbar','a3'})
        if key=='again': return s
        return State(s.at, s.done|{key})

    @staticmethod
    def feedback(s):
        """First visible response of the winch. A failed probe consumes no parts."""
        d = s.done
        if 'turn' not in d: return 'slack'
        if 'fix' not in d: return 'rattle'
        if 'wind' not in d: return 'wind'
        if 'mount' not in d: return 'missing'
        if 'a2' not in d: return 'empty'
        return 'raised' if 'sail' in d else 'sail'

    def next(self, s):
        for node in self.exits(s):
            yield '>'+node, State(node, s.done)
        for k in self.choices(s):
            yield k, self.act(s,k)

    def walk(self, s, sequence):
        for k in sequence.split():
            legal = dict(self.next(s))
            assert k in legal, (s,k,list(legal))
            s = legal[k]
        return s

def exhaustive(world):
    """Exact solvability from every reachable state, with free document actions."""
    start = State('home')
    dist, queue, prev = {start:1}, deque([start]), defaultdict(set)
    wins = set()
    while queue:
        state = queue.popleft()
        if state.at=='ferry': wins.add(state)
        for action, dst in world.next(state):
            prev[dst].add(state)
            cost = int(physical(dst.at)!=physical(state.at))
            if dist[state]+cost < dist.get(dst,10**6):
                dist[dst] = dist[state]+cost
                (queue.append if cost else queue.appendleft)(dst)
    viable, queue = set(wins), deque(wins)
    while queue:
        for p in prev[queue.popleft()]:
            if p not in viable:
                viable.add(p)
                queue.append(p)
    # Compare the atlas response against actual available operations for every
    # reachable arrangement, including the states missed by sample playthroughs.
    layouts=[s for s in dist if s.at=='ship']
    views=world.atlas_data([['ship', sorted(s.done|{'left'})] for s in layouts])
    assert {v['feedback'] for v in views}=={'missing','rattle','slack','wind','empty','sail','raised'}
    for s,v in zip(layouts,views,strict=True):
        assert v['feedback']==world.feedback(s)
        assert (v['feedback']=='sail') == ('sail' in world.choices(s))
        assert (v['feedback']=='wind') == ('wind' in world.choices(s))
        assert ('pair' in world.exits(s)) == ('three' in s.done)
        assert ('В–02 в Сумке' in v['mechanism']) == ('part' in s.done and 'mount' not in s.done)
        assert ('В–03 в Сумке' in v['mechanism']) == ('pin' in s.done and 'fix' not in s.done)
        assert ('Рукоять на столе' in v['home']) == ('handle' not in s.done)
    assert wins and set(world.names)=={physical(s.at) for s in dist}
    assert all(('a1' in s.done) == ('second' in s.done) for s in dist)
    assert all(('a3' in s.done) == ('crossbar' in s.done) for s in dist)
    assert all('crossbar' not in s.done for s in dist if s.at=='a3')
    camps = [s for s in dist if s.at == 'camp']
    for state,view in zip(camps,world.atlas_data([['camp',sorted(s.done)] for s in camps]),strict=True):
        d = state.done
        assert 'Сумк' not in view['net']
        assert ('под крюком' in view['net']) == ('a1' in d and 'hung' not in d)
        assert ('на крюке крана' in view['net']) == ('hung' in d and 'cargo' not in d)
        assert ('hung' in world.choices(state)) == ('two' in d and 'hung' not in d)
        assert 'second' not in world.choices(state)
        assert ('cargo' in world.choices(state)) == ({'two','hung'} <= d and 'cargo' not in d)
        assert ('third' in world.choices(state)) == ('a3' in d and 'third' not in d)
        if 'a3' in d:
            assert ('third' in world.choices(state)) == ('Ковырялка' in view['fixture'])
        # The same two hinged targets lie flat between lessons and throughout A3.
        active = next((trial for gate,trial in zip(('glass','cargo','sail'), BATTLES)
                       if gate in d and trial not in d), '')
        assert view['exercise'] == active
        assert 'дальних перил' in view['fixture']
        assert ('под напряжением' in view['fixture']) == (active=='a2')
        assert ('Мишени лежат' in view['camp']) == (active not in ('a1','a2'))
        assert ('выломан кусок доски' in view['fixture']) == ('third' in d)
        assert ('a3' in world.exits(state)) == ('sail' in d and 'a3' not in d)
        for trial in set(world.exits(state)) & set(BATTLES):
            assert trial == active
            arena = State(trial, d)
            assert world.act(arena, 'retreat') == state
            if trial=='a3':
                assert set(world.choices(arena)) == {'crossbar','retreat'}
                found = world.walk(arena, 'crossbar')
                assert found.at == 'camp' and 'third' in world.choices(found)
                assert 'a3' not in world.exits(found)
                continue
            assert list(world.exits(world.walk(arena, trial))) == ['camp']
        assert ('part' in world.choices(state)) == ('cargo' in d and 'part' not in d)
        assert bool(view['advice']) == ('test' not in d)
    common = frozenset.intersection(*(s.done for s in wins))
    assert set('first one glass a1 second two hung cargo part pin mount fix handle turn wind a2 sail '
               'crossbar a3 third three test oath won bundle replace loose solo course fly'.split()) == common
    minima = {'Ф':min(dist[s] for s in wins)}
    return dict(states=len(dist), dead=len(dist)-len(viable), min=min(minima.values()), drives=len(layouts),
                minima=dict(sorted(minima.items())), endings=len(wins))


def reference(world, style):
    """Replay the author's rows as an independent control, restoring implicit exits."""
    s = State('home')
    path, inserts = ['home'], []
    rows = world.examples[style]
    assert [r['view']['phase'] for r in rows if 'change' in r['tag']]==world.phases
    # Check order without coupling the rules to the numbering of the illustrations.
    events = [op for row in rows for op in row['ops']]
    drive = dict(normal='mount turn fix wind sail', early='turn mount rattle fix wind empty sail',
                 lever='turn fix wind mount sail')[style].split()
    assert [op for op in events if op in drive] == drive, (style,events)
    story = 'glass hit a1 second two hung cargo a2 sail search crossbar found space third three teacher test oath won bundle replace loose solo course fly'.split()
    assert [op for op in events if op in story] == story, (style,events)
    assert events.index('search') == events.index('sail') + 1
    assert events.index('found') == events.index('crossbar') + 1
    for row in rows:
        dest = row['id']
        if dest not in ('bp','chart',s.at):
            if dest not in world.exits(s):
                mid = PARENTS.get(s.at,'ship' if dest=='pair' else None)
                assert mid is not None,(style,row,s)
                s = world.walk(s,'>'+mid)
                inserts.append(mid)
                path.append(mid)
            s = world.walk(s,'>'+dest)
            if path[-1]!=physical(dest): path.append(physical(dest))
        for op in row['ops']:
            if op in ('rattle','empty','slack','missing'):
                assert s.at=='ship' and world.feedback(s)==op
            elif op=='hit': assert s.at=='a1' and 'one' in s.done
            elif op=='second': assert s.at=='a1' and {'a1','second'} <= s.done
            elif op=='flash': assert s.at=='camp' and 'two' in s.done
            elif op=='search': assert s.at=='ship' and 'sail' in s.done
            elif op=='found': assert s.at=='camp' and 'crossbar' in s.done
            elif op=='teacher': assert s.at=='pair' and 'test' not in s.done
            elif op=='space': assert s.at=='camp' and 'a3' in s.done
            else:
                s=world.walk(s,op)
                if op=='crossbar':
                    assert s.at=='camp'
                    path.append('camp')
        assert s.done <= set(row['keys'])
        if s.at=='ship': assert row['view']['feedback']==world.feedback(s)
        assert row['view']['departed'] == ('course' in s.done)
        if 'course' in row['ops']: assert dest=='chart' and s.at=='solo'
    assert s.at=='ferry'
    return len(rows),len(path),inserts


def check(world):
    walk = lambda s,code: world.walk(s,code)
    start = State('home')
    ship = walk(start,'>camp >ship')
    assert 'pair' not in world.exits(ship)
    assert 'turn' not in world.choices(ship)
    prepared=walk(start,'>table handle >home >camp >ship turn')
    assert walk(prepared,'>camp >ship') == prepared
    assert world.feedback(prepared)=='rattle' and 'wind' not in world.choices(prepared)
    manual = walk(prepared,'>camp pin >ship fix wind')
    assert manual == walk(start,'>table handle >home >camp pin >ship fix turn wind')
    assert world.feedback(manual)=='missing' and 'sail' not in world.choices(manual)
    assert walk(manual,'>camp >ship') == manual
    c = walk(start,'>camp')
    assert 'glass' not in world.choices(c)
    assert 'a1' not in world.exits(c)
    c = walk(c,'>home >table first handle one >home >camp pin glass')
    assert 'a1' in world.exits(c)
    assert not {'hung','cargo','part','two'} & set(world.choices(c))
    assert walk(c,'>a1 retreat')==c
    c = walk(c,'>a1 a1 >camp')
    assert {'a1','second'} <= c.done
    assert list(world.choices(c)) == ['two'] and not list(world.exits(c))
    ready = walk(c,'two')
    assert 'cargo' not in world.choices(ready)
    assert walk(ready,'>ship >camp') == ready
    for target in ('', 'nets', 'ship', 'astarim', 'crane_hook', 'crane', 'case'):
        assert world.apply_item(ready, 'pin', target) == (ready, 'pin')
    c = walk(ready,'hung')
    assert c == walk(c,'>ship >camp')
    assert 'a2' not in world.exits(c)
    assert 'part' not in world.choices(c)
    c = walk(c,'cargo')
    assert walk(c,'part >a2 a2 >camp') == walk(c,'>a2 a2 >camp part')
    c = walk(c,'part >ship')
    assert world.apply_item(c, 'pin', 'socket') == (c, 'pin')
    assert world.apply_item(c, 'pin', 'pawl') == (walk(c,'fix'), None)
    assert walk(c,'mount fix turn') == walk(c,'turn mount fix')
    assert world.feedback(walk(c,'mount fix')) == 'slack'
    assert walk(c,'turn fix wind mount') == walk(c,'mount turn fix wind')
    c = walk(c,'turn mount fix wind')
    assert world.feedback(c)=='empty' and 'sail' not in world.choices(c)
    c = walk(c,'>camp')
    assert walk(c,'>a2 retreat')==c
    c = walk(c,'>a2 a2 >camp')
    assert 'third' not in world.choices(c) and 'a3' not in world.exits(c)
    c = walk(c,'>ship sail >camp')
    assert walk(c,'>a3 retreat')==c
    assert 'a3' not in world.choices(walk(c,'>a3'))
    assert 'third' not in world.choices(walk(c,'>a3 retreat'))
    assert walk(c,'>a3 retreat >a3 crossbar') == walk(c,'>a3 crossbar')
    c = walk(c,'>a3 crossbar')
    assert c.at=='camp' and 'third' in world.choices(c)
    assert 'a3' not in world.exits(c)
    assert 'pair' not in world.exits(walk(c,'>ship'))
    assert 'pair' not in world.exits(walk(c,'third >ship'))
    c = walk(c,'third three >ship >pair')
    assert 'oath' not in world.choices(c)
    c = walk(c,'test')
    assert walk(c,'>ship >camp >home >table >home >camp >ship >pair')==c
    c = walk(c,'oath')
    assert set(world.exits(c))=={'duel'}
    c = walk(c,'>duel')
    assert walk(c,'again')==c and not list(world.exits(c))
    c = walk(c,'won bundle replace')
    assert list(world.exits(c)) == ['solo'] and not list(world.choices(c))
    c = walk(c,'>solo')
    for key in ('loose', 'solo', 'course'):
        assert not list(world.exits(c)) and list(world.choices(c)) == [key]
        c = walk(c,key)
    assert list(world.exits(c)) == ['flight'] and not list(world.choices(c))
    c = walk(c,'>flight fly >crash >bank')
    assert walk(c,'>crash >bank')==c
    assert walk(c,'>ferry').at=='ferry'
    assert not list(world.next(walk(c,'>ferry')))
    tests = [
        'У бинета нужен Р–01 в Чертёже. Вернуться в хижину за прибором можно.',
        'Крюк сам подцепляет сетку с бинетом. Клин в руке на крюк не действует и не подходит в гнездо сдвоенного приёмника.',
        'Рукоять и клин можно установить в любом порядке. Без клина барабан откатывается. Вручную выбрать слабину можно и без В–02.',
        'Забрать В–02 до переноса груза нельзя. Подъём паруса требует натянутого фала, приёмника и помощи Астарима в А–02.',
        'После А–01 мишени лежат до разгрузки. В А–02 те же мишени отвечают огнём. В–02 можно снять до или после А–02.',
        'На палубе после подъёма паруса Астарим просит поискать что-нибудь полезное среди обломков. На А–03 входят с двумя Ф.',
        'До подбора можно отступить и вернуться. Подбор Ковырялки немедленно завершает А–03, разговор о находке начинается на площадке.',
        'Р–03 выламывают на площадке после А–03. Без третьего Ф в Чертёже нельзя начать совместную пробу.',
        'Астарим передаёт Р–02 сразу после А–01. Установить Р–02 в Чертёж, опустить крюк и дать дугу Ф/Ф. Сетка остаётся на крюке при переходах.',
        'Проверены отступления со всех трёх занятий, повтор поединка и возвращение с набережной к кораблю.',
        'После 4.1 разговор начинается сам. Можно отложить отплытие, дойти до стола в хижине и вернуться без повторного пуска. Сходни убирают только после согласия.',
        'После замены тройки нужны швартов и полный залп 4.2. Карта открывается только после залпа. Выбор курса ведёт прямо в перелёт.',
    ]
    for key,name in [('normal','Типичный'),('early','Сбор заранее'),('lever','Ранняя натяжка')]:
        n,v,via = reference(world,key)
        tests.append(f'{name} · {n} шагов журнала, {v} фактических входов. Восстановлены промежуточные переходы через '+', '.join(world.names[k][0] for k in via)+'.')
    return tests


class Style(NamedTuple):
    name: str
    desc: str
    take: float       # take loose parts before seeing their sockets
    look: float       # optional details and checking the empty home
    chat: float       # willingness to start and continue the oral quiz
    retreat: float    # retreat once from the debris before reaching the find
    curiosity: float  # follow a new exit ahead of a familiar task
    rush: bool = False
    training: bool = False


STYLES = [
    Style('Путник','В первую очередь занимается текущей задачей. За деталями чаще возвращается.',.18,.20,.40,.10,.18),
    Style('Свидетель','Рассматривает хижину и корабль, часто просит об опросе и возвращается после пробы.',.30,.88,.92,.04,.45),
    Style('Механик','Собирает детали заранее. Проверяет работу лебёдки до подвески паруса.',.98,.28,.55,.02,.30),
    Style('Исследователь','Старается сначала увидеть соседние экраны. Заглядывает обратно к кораблю на мели.',.64,.79,.65,.20,.92),
    Style('Сразу на борт','Сначала идёт по мосткам и сходням до мачты. Потом ищет знакомые детали.',.22,.25,.08,.15,.42,True),
    Style('Осторожный','При первом пролёте отступает на площадку. Снова входит в круг и подбирает находку.',.22,.18,.10,1.,.20),
    Style('Боец','Идёт в круг, как только открыт следующий бой. Корабль оставляет на потом.',.50,.18,.12,.25,.12,training=True),
]


class Agent:
    """A local policy. Perceived exits are expanded on arrival, never from the log.

    Travel uses only the routes seen so far. A candidate action at a remote location
    is a remembered affordance, not a query to World.choices on an unseen room.
    """
    def __init__(self, world, style, seed):
        self.w, self.style, self.seed = world, style, seed
        self.rng = rng = random.Random(seed)
        self.state = State('home')
        self.log = [['home', [], 0]]
        self.history = Counter(home=1)
        self.known = defaultdict(list)
        self.flags = set()
        self.travel = []
        self.wait = 0
        self.seen_actions = set()
        samples = [rng.random() for _ in world.topics]
        self.quizzes = [q for q,r in zip(world.topics,samples)
                        if samples[0]<style.chat and r<style.chat]
        self.personal = {k for k in ['stack','arch','berths','wreck','thread','tideline']
                         if rng.random()<style.look}
        self.early = {k for k in ['handle','pin','part'] if rng.random() < style.take}
        self.back_out = rng.random() < style.retreat
        self.recheck = rng.random() < style.look**2
        self.revisit = rng.random() < style.curiosity*style.look
        self.try_wave = rng.random() < .65
        # An optional turn before the wedge locks the drum.
        # Independent random stream preserves the existing movement comparison.
        self.try_handle = random.Random(5000+seed).random() < style.curiosity
        self.try_drum = rng.random() < (.9 if style.name=='Механик' else .55)
        self.try_two = rng.random() < .4
        self.progress = 0
        self.searched = set()

    def note(self, key, useful=True):
        self.log[-1][1].append(key)
        self.seen_actions.add(key)
        if key in ('empty','slack','rattle','retreat'):
            self.flags.add(key)
        if useful and self.log[-1][2]:
            self.log[-1][2] = 1

    def go(self, dest):
        s = self.state
        assert dest in self.w.exits(s),(s,dest)
        self.state = State(dest,s.done)
        self.record_entry(s.at, self.state)
        if dest=='solo': self.note('alone')
        if dest=='crash' and 'landing' not in self.seen_actions: self.note('landing')
        self.wait+=1

    def record_entry(self, previous, current):
        dest, done = current
        loc = physical(dest)
        if physical(previous)!=loc:
            if loc=='ship' and 'a1' not in done: self.flags.add('firstShip')
            # Leaving a zoom/arena for its parent, or using a hub in transit,
            # does not count as a search. Returning empty to a zoom does.
            reason = 0 if not self.history[loc] else (
                2 if PARENTS.get(previous)==loc or self.travel else 3)
            self.log.append([loc, [], reason])
            self.history[loc]+=1

    def use(self, key):
        s = self.state
        assert key in self.w.choices(s),(s,key)
        if key=='handle' and 'look' in self.seen_actions:
            self.flags.add('crankBack')
        if key=='part' and 'a2' not in s.done: self.flags.add('direct')
        if key=='fix' and 'mount' not in s.done: self.flags.add('earlyWedge')
        if key=='wind' and 'a2' not in s.done: self.flags.add('early')
        if key=='wind' and 'mount' not in s.done: self.flags.add('manual')
        if key=='a1':
            self.note('hit')
        elif key=='test':
            self.note('teacher')
            self.note('bow')
        elif key=='fly':
            self.note('flyover')
        self.note(key, useful=key!='retreat')
        self.state = self.w.act(s,key)
        self.record_entry(s.at,self.state)
        if key=='a1': self.note('second')
        if key in BAG_ITEMS and s.done.isdisjoint(BAG_ITEMS):
            self.note('bag')
            self.note('bag_lesson')
        if key=='sail':
            self.note('search')
        if key=='crossbar':
            self.note('found')
        if key=='retreat':
            self.wait+=1
            return
        self.progress+=1
        self.wait=0

    def observe(self):
        p,d = self.state
        if self.state.fitting_second: return
        if p=='camp' and 'a3' in d and 'space' not in self.seen_actions:
            self.note('space')
        for n in self.w.exits(self.state):
            if n not in self.known[p]: self.known[p].append(n)
        optional = {'home':['stack'],'camp':['arch'] if 'glass' in d else [],'ship':['berths'],
                    'crash':['wreck','tideline'],'bank':['thread']}
        for k in optional.get(p,[]):
            if k in self.personal and k not in self.seen_actions:
                self.note(k)
                if k=='arch': self.flags.add('nets')
        if p=='ship' and 'look' not in self.seen_actions:
            if {'handle','part','pin'}<=d: self.flags.add('complete')
            self.note('look')
        if p=='home' and 'test' in d and 'check' not in self.seen_actions:
            self.note('check')
            self.flags.add('after')
        if p=='crash' and self.history[p]>1 and 'back' not in self.seen_actions:
            self.note('back')
            self.flags.add('detour')
        if p=='camp' and 'hung' in d and 'cargo' not in d and self.try_wave:
            self.note('flash',False)
            self.try_wave=False
        if p=='ship':
            reaction=self.w.feedback(self.state)
            if self.try_handle and reaction=='rattle':
                self.note(reaction,False)
                self.try_handle=False
            if self.try_drum and reaction in ('slack','empty') and reaction not in self.seen_actions:
                self.note(reaction,False)
        if p=='solo' and 'loose' in d and self.try_two:
            self.note('dark',False)
            self.try_two=False
        mentor = ('home' if 'glass' not in d else 'camp' if 'second' not in d else
                  None if 'sail' in d and 'a3' not in d else 'ship')
        if self.quizzes and p==mentor and 'oath' not in d:
            if not self.style.rush or 'look' in self.seen_actions:
                self.note(self.quizzes.pop(0))
                self.flags.add('quiz')

    def routes(self):
        """First hop and path to each discovered room, excluding stale one-way exits."""
        p,d = self.state
        paths={p:[]}
        q=deque([p])
        while q:
            k=q.popleft()
            if k in (*BATTLES,'duel','solo','flight','ferry') and k!=p: continue
            for n in self.known[k]:
                if n in paths or n in d and n in BATTLES: continue
                if k==p and n not in self.w.exits(self.state): continue
                paths[n]=paths[k]+[n]
                q.append(n)
        return paths

    def decide(self):
        """Rank local options, open tasks the agent remembers, and unexplored exits."""
        p,d = self.state
        st = self.style
        legal = list(self.w.choices(self.state))
        exits = list(self.w.exits(self.state))
        if 'two' in legal: return 'two'
        if p=='a3' and self.back_out:
            self.back_out=False
            return 'retreat'
        if p in (*BATTLES,'duel','solo','flight'):
            return next((k for k in legal if k not in ('retreat','again')),None) or '>'+exits[0]
        if self.travel:
            return '>'+self.travel.pop(0)
        if st.rush and 'look' not in self.seen_actions:
            return '>'+{'home':'camp','camp':'ship'}[p]
        if st.training:
            if p=='camp':
                for arena in BATTLES:
                    if arena in exits: return '>'+arena
        if p=='pair' and 'test' in d and 'oath' not in d and self.recheck and 'check' not in self.seen_actions:
            return '>ship'
        if p=='bank' and self.revisit and 'back' not in self.seen_actions:
            return '>crash'
        if p=='bank': return '>ferry'
        if p=='crash': return '>bank'
        if 'oath' in d: return '>duel'
        if p=='pair': return legal[0]
        candidates=[]
        def add(score, key):
            candidates.append((score+self.rng.uniform(-12,12), key))
        recognized = 'look' in self.seen_actions
        # Delayed pickups are reconsidered once the corresponding slot has been seen.
        for key in legal:
            if key in ('one','three','first','third','hung'):
                add(150,key)
            elif key in ('handle','pin','part'):
                if recognized or key in self.early:
                    add(115 if recognized else 105,key)
            elif key=='turn':
                add(110,key)
            elif key=='glass':
                add(90,key)
            elif key in ('mount','fix','wind','sail','cargo'): add(108,key)
        paths=self.routes()
        def intend(loc,score):
            if loc==p or loc not in paths: return
            add(score-4*len(paths[loc]),'@'+loc)
        # Only pursue exits that were revealed, even if the ideal solution is elsewhere.
        for n in paths:
            if n in BATTLES and n not in d: intend(n,98)
            elif n=='pair' and 'three' in d: intend(n,130)
            elif not self.history[n]:
                score = (88 if n=='table' else 52)+55*st.curiosity
                if n=='ship' and 'cargo' in d: score=115
                intend(n,score)
        if 'test' in d and self.recheck and 'check' not in self.seen_actions:
            intend('home',190)
        if 'first' not in d: intend('table',94)
        if 'one' in d and 'glass' not in d: intend('camp',92)
        if 'a1' in d and 'cargo' not in d: intend('camp',107)
        if recognized:
            if 'handle' not in d: intend('table',90)
            if 'pin' not in d: intend('camp',88)
            if 'cargo' in d and 'part' not in d: intend('camp',102)
            if (('handle' in d and 'turn' not in d)
                or ('part' in d and 'mount' not in d)
                or ('pin' in d and 'fix' not in d)
                or ({'fix','turn'}<=d and 'wind' not in d)
                or ({'mount','a2','wind'}<=d and 'sail' not in d)):
                intend('ship',93)
        if 'sail' in d and 'third' not in d: intend('camp',104)
        if 'three' in d: intend('ship',100)
        # A rare, unproductive recheck of a nearby object, at most once per progress state.
        for n in exits:
            if (n in DETAILS and self.history[n] and (self.progress,n) not in self.searched
                    and self.rng.random()<.075*st.curiosity):
                self.searched.add((self.progress,n))
                intend(n,130)
        if not candidates:
            # No route oracle. The least recently checked neighbouring screen gets a visit.
            if not exits: return None
            return '>'+min(exits,key=lambda n:self.history[physical(n)]+self.rng.random())
        _,what=max(candidates)
        if what.startswith('@'):
            self.travel=paths[what[1:]][:]
            return '>'+self.travel.pop(0)
        return what

    def run(self):
        reason=''
        for _ in range(240):
            if self.state.at=='ferry':
                self.note('rahn')
                break
            self.observe()
            if self.wait>=30:
                reason='30 переходов подряд без продвижения'
                break
            action=self.decide()
            if not action:
                reason='Нет доступного намерения'
                break
            if action.startswith('>'): self.go(action[1:])
            else: self.use(action)
        else:
            reason='Исчерпан запас решений'
        for i,(room,ops,status) in enumerate(self.log):
            if status==3 and not ops and 0<i<len(self.log)-1:
                if room in ('camp','ship','home','bank') and self.log[i-1][0]!=self.log[i+1][0]:
                    self.log[i][2]=2
        return dict(seed=self.seed,ok=self.state.at=='ferry',reason=reason,
                    log=self.log,flags=sorted(self.flags))


def attach_views(world, report):
    """Use the same presentation as the atlas, after all decisions are made.
    Deduplicate the resulting snapshots across routes and repeated visits.
    """
    changes = set('first one handle pin glass a1 second two hung cargo part a2 turn mount '
                  'fix wind sail crossbar third three test oath won bundle replace loose solo course fly'.split())
    queries = {}
    for profile in report['profiles']:
        for run in profile['runs']:
            flags = set()
            run['view'] = []
            for room, ops, _ in run['log']:
                if room=='camp': flags.add('left')
                for op in ops:
                    if op in ('empty','slack','rattle','wind','sail'):
                        assert room=='ship' and world.feedback(State(room,flags))==op
                    if op in changes: flags.add(op)
                    if op=='crossbar': flags.add('a3')
                key = (room,tuple(sorted(flags)))
                run['view'].append(queries.setdefault(key,len(queries)))
    views=world.atlas_data(list(queries))
    for profile in report['profiles']:
        for run in profile['runs']:
            if not run['ok']: continue
            observed=[]
            for index,(room,ops,_) in zip(run['view'],run['log'],strict=True):
                v=views[index]
                if not observed or v['phase']!=observed[-1]:
                    observed.append(v['phase'])
                if 'space' in ops: assert v['phase']=='V' and room=='camp'
                if 'search' in ops: assert room=='ship' and 'sail' in ops
                if 'found' in ops: assert room=='camp' and ops[0]=='found'
                if room=='a3': assert ops in (['crossbar'],['retreat'])
                if room=='flight': assert v['departed'] and v['phase']=='V'
                if 'check' in ops: assert room=='home' and v['phase']=='V' and v['local']==world.quiet_home
            assert observed==world.phases
    report['views']=views


def simulate(w, seeds):
    data = exhaustive(w)
    data.update(sha=w.sha, rooms=w.names, actions={**ACTIONS,**w.topics,**w.signal}, tests=check(w),
                flags=FLAGS, profiles=[])
    for st in STYLES:
        runs = []
        for seed in range(seeds):
            agent=Agent(w,st,seed)
            result=agent.run()
            log=result['log']
            actions=[a for _,ops,_ in log for a in ops]
            assert all(a in data['actions'] for a in actions)
            if result['ok']:
                assert len(log)>=data['min']
                assert {x[0] for x in log}==set(w.names)
                assert all(actions.count(k)==1 for k in (
                    'first','one','a1','second','two','hung','cargo','part','pin','mount','handle','turn',
                    'glass','fix','wind','a2','sail','search','crossbar','found','third','three','test','oath','won',
                    'bundle','replace','alone','loose','solo','course','fly','landing','rahn','bag','bag_lesson'))
                assert max(actions.index('turn'),actions.index('fix')) < actions.index('wind') < actions.index('sail')
                assert actions.index('mount') < actions.index('sail')
                assert actions.index('bag') == 1 + min(actions.index(k) for k in BAG_ITEMS)
                assert actions.index('bag_lesson') == actions.index('bag') + 1
                assert actions.index('second') == actions.index('a1') + 1
                assert actions.index('two') == actions.index('second') + 1
                if 'arch' in actions: assert actions.index('arch') > actions.index('glass')
                if 'retreat' in actions: assert actions.index('retreat') < actions.index('crossbar')
                assert actions.index('search') == actions.index('sail')+1
                assert actions.index('found') == actions.index('crossbar')+1
                assert all(actions.count(k)==1 for k in ('hit','space','teacher','bow','flyover'))
                required=('glass hit a1 second two hung cargo a2 sail search crossbar found space third three '
                          'teacher bow test oath won bundle replace alone loose solo course flyover fly landing').split()
                assert [k for k in actions if k in required] == required
            runs.append(result)
        data['profiles'].append(dict(name=st.name,desc=st.desc,runs=runs,params=list(st[2:])))
    attach_views(w,data)
    data['tests'].extend([
        f"Проверены все состояния палубы ({data['drives']}). Для подъёма паруса нужны и ручная натяжка, и Ф/Ф на В–02, и помощь учителя.",
        'Во всех завершённых прогонах совпадают пять последовательных фаз. Проба начинается с одиночной волны Астарима. Возвращение на корабль её не повторяет.',
        'Вылет показывает опустевшую стоянку. Состояние хижины и снятых деталей не сбрасывается при переходах.',
    ])
    data['notes']=[
        'Граф даёт переходы, имена, предметы и три контрольных журнала. Условия из описаний перенесены в правила Python. Ранее написанные журналы не подсказывают агенту путь.',
        'Профиль меняет склонность к раннему подбору, осмотрам, вопросам на экзамене и новым выходам. Агент видит местные возможности, запоминает их и ходит по открытым связям. При 30 переходах без продвижения прогон останавливается.',
        'Один вход учитывается при смене экрана. Хижина в начале и причал с Рахном в конце включены. Листы, реплики и смена состояния палубы отдельного входа не дают. Каждый бой и каждый крупный план учитываются отдельно.',
        'Возврат по делу содержит новое действие, наблюдение или разговор. Выход из крупного плана и пересечение хаба без действий считаются транзитом. Пустая повторная проверка или неудачная проба без дальнейшего результата отмечены отдельно.',
        'Перебор учитывает положение и действия, от которых зависит доступ. Осмотры, опрос, пустые пробы и осведомлённость агента в число состояний не входят. Минимум рассчитан по всем разрешённым переходам, включая возвраты.',
        'Ковырялка попадает к Бесцветному на А–03. Подбор сразу возвращает его на площадку. Просьба учителя на палубе и разговор о находке на площадке срабатывают сами. Модель учитывает отступление до подбора, но не рассчитывает траектории обломков.',
        'Каждый бой в основных сериях завершается победой за один вход. Агент умеет решать доступные задачи. Ранние пробы привода и повтор носовой пары заданы как проверки реакции механизма. Доли относятся к этой выборке. Оценить поведение реальных игроков, точность, время и видимость предметов можно только в игре.',
    ]
    return data


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--seeds', type=int, default=256)
    cli.add_argument('--out', type=Path, default=ROOT/'build/prologue-agents')
    args=cli.parse_args()
    if args.seeds<1: cli.error('Укажите хотя бы один прогон на профиль')
    data=simulate(World(ATLAS.read_bytes()),args.seeds)
    print('Состояния',data['states'],'без выхода',data['dead'],'минимум входов',data['min'])
    for p in data['profiles']:
        runs=p['runs']
        lengths=sorted(len(r['log']) for r in runs if r['ok'])
        print(p['name'],len(lengths),'/',len(runs), 'медиана',median(lengths) if lengths else None,
              Counter(f for r in runs for f in r['flags']))
    args.out.mkdir(exist_ok=True,parents=True)
    raw=json.dumps(data,ensure_ascii=False,separators=(',',':')).replace('</','<\\/')
    template=TEMPLATE.read_text(encoding='utf8')
    assert template.count('__REPORT__')==1
    try:
        atlas_link = Path(os.path.relpath(ATLAS, args.out)).as_posix()
    except ValueError:  # output and repository on different Windows drives
        atlas_link = ATLAS.as_uri()
    template = template.replace('__ATLAS__', atlas_link)
    (args.out/'runs.json').write_text(raw,encoding='utf8')
    (args.out/'report.html').write_bytes(template.replace('__REPORT__',raw).encode('utf8'))
    print(args.out/'report.html')
    if data['dead'] or any(not r['ok'] for p in data['profiles'] for r in p['runs']):
        raise SystemExit('Есть незавершённые состояния или прогоны, см. отчёт.')


if __name__=='__main__':
    main()
